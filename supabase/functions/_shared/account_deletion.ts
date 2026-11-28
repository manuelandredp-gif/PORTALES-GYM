// Orquestación de la baja de un socio, sin dependencias de Deno ni de
// supabase-js para poder probarla con dobles (node --test o deno test).
// El orden y la idempotencia están descritos en la migración
// 20261102000400_account_deletion.sql.

export const DELETION_CONFIRMATION = 'ELIMINAR';

/** Entrada de un listado de Storage: archivo o subcarpeta (sin id en supabase-js). */
export type StorageEntry = {name: string; folder: boolean};

export interface DeletionPorts {
  begin(memberId: string): Promise<{gymId: string; profileRemoved: boolean}>;
  /**
   * Una página del contenido directo de [folder], ordenada por nombre.
   * [search] es un filtro de prefijo opcional; el recorrido no depende de
   * que el servidor lo respete.
   */
  list(
    bucket: string,
    folder: string,
    page: {offset: number; limit: number; search?: string},
  ): Promise<StorageEntry[]>;
  remove(bucket: string, paths: string[]): Promise<void>;
  deleteUser(memberId: string): Promise<void>;
  finish(memberId: string, photosRemoved: number): Promise<void>;
}

export type DeletionOutcome = {status: number; body: Record<string, unknown>};

export class PortError extends Error {
  code: string | undefined;
  constructor(code: string | undefined, message = 'Error del servicio') {
    super(message);
    this.code = code;
  }
}

/** Se alcanzó un límite del recorrido: el borrado no se puede dar por completo. */
export class StorageLimitError extends Error {}

/** Límites explícitos; agotarlos es un fallo recuperable, nunca un éxito. */
export type SweepLimits = {
  pageSize: number;
  maxPages: number;
  maxObjects: number;
  maxDepth: number;
  maxSweeps: number;
};

export const DEFAULT_LIMITS: SweepLimits = {
  pageSize: 1000,
  maxPages: 200,
  maxObjects: 20000,
  maxDepth: 4,
  maxSweeps: 5,
};

export const AVATAR_EXTENSIONS = ['jpg', 'jpeg', 'png', 'webp'];

/**
 * Todos los objetos bajo [root] (subcarpetas incluidas), página a página.
 * Lanza StorageLimitError si el recorrido no cabe en los límites.
 */
export async function listTree(
  ports: DeletionPorts,
  bucket: string,
  root: string,
  limits: SweepLimits = DEFAULT_LIMITS,
): Promise<string[]> {
  const files: string[] = [];
  const pending: Array<{folder: string; depth: number}> = [{folder: root, depth: 0}];
  let pages = 0;
  while (pending.length > 0) {
    const {folder, depth} = pending.shift()!;
    for (let offset = 0; ; offset += limits.pageSize) {
      if (++pages > limits.maxPages) throw new StorageLimitError('Demasiadas páginas en Storage');
      const entries = await ports.list(bucket, folder, {offset, limit: limits.pageSize});
      for (const entry of entries) {
        if (!entry.name || entry.name.includes('/') || entry.name === '.' || entry.name === '..') {
          throw new StorageLimitError('Nombre de objeto inesperado');
        }
        const path = `${folder}/${entry.name}`;
        if (entry.folder) {
          if (depth + 1 > limits.maxDepth) throw new StorageLimitError('Carpetas demasiado profundas');
          pending.push({folder: path, depth: depth + 1});
        } else {
          files.push(path);
          if (files.length > limits.maxObjects) throw new StorageLimitError('Demasiados objetos');
        }
      }
      if (entries.length < limits.pageSize) break;
    }
  }
  return files;
}

/** Nombres exactos del avatar del socio: `{member_id}.{ext}` (ARQUITECTURA §4.7). */
export function avatarNames(memberId: string): Set<string> {
  return new Set(AVATAR_EXTENSIONS.map((ext) => `${memberId}.${ext}`));
}

/** Avatares exactos del socio en la carpeta del gimnasio, recorriendo todas las páginas. */
export async function findAvatars(
  ports: DeletionPorts,
  gymId: string,
  memberId: string,
  limits: SweepLimits = DEFAULT_LIMITS,
): Promise<string[]> {
  const wanted = avatarNames(memberId);
  const found: string[] = [];
  for (let offset = 0, pages = 0; ; offset += limits.pageSize) {
    if (++pages > limits.maxPages) throw new StorageLimitError('Demasiadas páginas de avatares');
    const entries = await ports.list('avatars', gymId, {offset, limit: limits.pageSize, search: memberId});
    for (const entry of entries) {
      if (!entry.folder && wanted.has(entry.name)) found.push(`${gymId}/${entry.name}`);
    }
    if (entries.length < limits.pageSize) return found;
  }
}

async function removeInBatches(ports: DeletionPorts, bucket: string, paths: string[], size: number) {
  for (let i = 0; i < paths.length; i += size) {
    await ports.remove(bucket, paths.slice(i, i + size));
  }
}

/**
 * Borra todo bajo la carpeta del socio y comprueba que quede vacía.
 * Devuelve cuántos objetos retiró.
 */
export async function sweepMemberFolder(
  ports: DeletionPorts,
  bucket: string,
  folder: string,
  limits: SweepLimits = DEFAULT_LIMITS,
): Promise<number> {
  let removed = 0;
  for (let sweep = 0; sweep < limits.maxSweeps; sweep++) {
    const paths = await listTree(ports, bucket, folder, limits);
    if (paths.length === 0) return removed;
    if (paths.some((path) => !path.startsWith(`${folder}/`))) {
      throw new StorageLimitError('Ruta fuera de la carpeta del socio');
    }
    await removeInBatches(ports, bucket, paths, limits.pageSize);
    removed += paths.length;
  }
  throw new StorageLimitError('La carpeta no quedó vacía');
}

export async function deleteMemberAccount(
  memberId: string,
  body: unknown,
  ports: DeletionPorts,
  limits: SweepLimits = DEFAULT_LIMITS,
): Promise<DeletionOutcome> {
  if (
    body === null || typeof body !== 'object' || Array.isArray(body) ||
    Object.keys(body).length !== 1 ||
    (body as Record<string, unknown>).confirmation !== DELETION_CONFIRMATION
  ) {
    return {status: 400, body: {error: `Escribe ${DELETION_CONFIRMATION} para confirmar la eliminación`}};
  }
  return completeDeletion(memberId, ports, limits);
}

/**
 * Pasos 1–4 sin pedir la confirmación: los usa la baja del socio y la
 * reanudación de bajas interrumpidas. Cada paso es idempotente.
 */
export async function completeDeletion(
  memberId: string,
  ports: DeletionPorts,
  limits: SweepLimits = DEFAULT_LIMITS,
): Promise<DeletionOutcome> {
  let begun: {gymId: string; profileRemoved: boolean};
  try {
    begun = await ports.begin(memberId);
  } catch (error) {
    const code = error instanceof PortError ? error.code : undefined;
    if (code === '42501') {
      return {status: 403, body: {error: 'Las cuentas del personal se gestionan con el dueño del gimnasio'}};
    }
    if (code === 'P0002') return {status: 404, body: {error: 'Cuenta no encontrada'}};
    return {status: 500, body: {error: 'No se pudo iniciar la eliminación. Inténtalo de nuevo.'}};
  }
  let photosRemoved = 0;
  try {
    photosRemoved = await sweepMemberFolder(ports, 'progress-photos', `${begun.gymId}/${memberId}`, limits);
    const avatars = await findAvatars(ports, begun.gymId, memberId, limits);
    if (avatars.length > 0) await ports.remove('avatars', avatars);
    if ((await findAvatars(ports, begun.gymId, memberId, limits)).length > 0) {
      throw new StorageLimitError('El avatar sigue existiendo');
    }
  } catch {
    // La cuenta ya está bloqueada y sin datos de salud; un reintento repite el barrido.
    return {status: 502, body: {error: 'Tu cuenta quedó bloqueada, pero faltan fotos por borrar. Vuelve a intentarlo.', retry: true}};
  }
  try {
    if (!begun.profileRemoved) await ports.deleteUser(memberId);
  } catch {
    return {status: 502, body: {error: 'No se pudo cerrar el acceso de la cuenta. Vuelve a intentarlo.', retry: true}};
  }
  try {
    await ports.finish(memberId, photosRemoved);
  } catch {
    // El usuario ya no existe; solo queda pendiente cerrar el registro operativo.
  }
  return {status: 200, body: {deleted: true, photos_removed: photosRemoved}};
}

export interface ResumePorts extends DeletionPorts {
  /** Socios con baja `en_proceso` pedida antes de [olderThan], como mucho [limit]. */
  pending(olderThan: Date, limit: number): Promise<string[]>;
}

/** Margen para no pisar una baja que el socio está reintentando en ese momento. */
export const RESUME_AFTER_MINUTES = 15;
export const RESUME_BATCH = 20;

/**
 * Termina las bajas que quedaron a medias (el socio cerró la app tras un
 * error). Una a una; un fallo no detiene las demás y se reintenta en la
 * siguiente ejecución programada.
 */
export async function resumePendingDeletions(
  ports: ResumePorts,
  now: Date = new Date(),
  limits: SweepLimits = DEFAULT_LIMITS,
): Promise<{pending: number; completed: number; failed: number}> {
  const cutoff = new Date(now.getTime() - RESUME_AFTER_MINUTES * 60_000);
  const ids = await ports.pending(cutoff, RESUME_BATCH);
  let completed = 0;
  for (const id of ids) {
    try {
      if ((await completeDeletion(id, ports, limits)).status === 200) completed++;
    } catch {
      // Se reintenta en la próxima ejecución.
    }
  }
  return {pending: ids.length, completed, failed: ids.length - completed};
}

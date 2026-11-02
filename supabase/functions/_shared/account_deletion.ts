// Orquestación de la baja de un socio, sin dependencias de Deno ni de
// supabase-js para poder probarla con dobles (node --test o deno test).
// El orden y la idempotencia están descritos en la migración
// 20261102000400_account_deletion.sql.

export const DELETION_CONFIRMATION = 'ELIMINAR';

export interface DeletionPorts {
  begin(memberId: string): Promise<{gymId: string; profileRemoved: boolean}>;
  /** Rutas completas de los objetos dentro de una carpeta del bucket. */
  list(bucket: string, folder: string): Promise<string[]>;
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

const MAX_SWEEPS = 20;

export async function deleteMemberAccount(
  memberId: string,
  body: unknown,
  ports: DeletionPorts,
): Promise<DeletionOutcome> {
  if (
    body === null || typeof body !== 'object' || Array.isArray(body) ||
    Object.keys(body).length !== 1 ||
    (body as Record<string, unknown>).confirmation !== DELETION_CONFIRMATION
  ) {
    return {status: 400, body: {error: `Escribe ${DELETION_CONFIRMATION} para confirmar la eliminación`}};
  }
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
    photosRemoved = await sweepFolder(ports, 'progress-photos', `${begun.gymId}/${memberId}`);
    // Avatar: {gym_id}/{member_id}.ext (ARQUITECTURA §4.7).
    const avatars = (await ports.list('avatars', begun.gymId))
      .filter((path) => (path.split('/').pop() ?? '').startsWith(memberId));
    if (avatars.length > 0) await ports.remove('avatars', avatars);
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

async function sweepFolder(ports: DeletionPorts, bucket: string, folder: string): Promise<number> {
  let removed = 0;
  for (let i = 0; i < MAX_SWEEPS; i++) {
    const paths = await ports.list(bucket, folder);
    if (paths.length === 0) return removed;
    if (paths.some((path) => !path.startsWith(`${folder}/`))) throw new Error('Ruta fuera de la carpeta del socio');
    await ports.remove(bucket, paths);
    removed += paths.length;
  }
  throw new Error('La carpeta no quedó vacía');
}

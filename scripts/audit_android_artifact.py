"""Auditoría portable y repetible de un APK Android de Portales Gym.

Solo biblioteca estándar de Python. No extrae entradas del ZIP a disco, no ejecuta
contenido del APK, no usa red ni shell. Las herramientas del SDK se invocan con
listas de argumentos (nunca con comandos de texto ni ``shell=True``)::

    python scripts/audit_android_artifact.py --apk RUTA.apk --source-root . \
        --build-tools "C:/.../Sdk/build-tools/36.0.0" --java-home "C:/.../jbr" \
        --abi arm64-v8a --application-id com.ejemplo.app --min-version-code 2001 \
        --track dev [--expected-cert-sha256 HEX] [--json]

Códigos de salida: 0 verificación correcta · 1 verificación fallida (incluye
herramientas ausentes o error interno: falla cerrado) · 2 argumentos inválidos.

Límites: no es una certificación de Google Play ni de iOS, ni una auditoría de
seguridad completa, ni sustituye la prueba en un teléfono físico. Solo imprime
datos públicos del artefacto (firmante, hash de certificado, recuentos); nunca
lee ni muestra configuraciones privadas o dart-defines.
"""
from __future__ import annotations

import argparse
import dataclasses
import hashlib
import json
import os
import re
import subprocess
import sys
import unicodedata
import zipfile
from pathlib import Path, PurePosixPath
from typing import BinaryIO, Callable, Iterable

SCHEMA = 1
TRACKS = ('dev', 'production')
ABIS = ('arm64-v8a', 'armeabi-v7a', 'x86_64', 'x86')
# Certificado de pruebas actual (debug). Público; nunca vale para producción,
# aunque se renombre la clave o el APK.
TEST_CERT_SHA256 = 'f9bd28f5c133c66c24654d05d44ef93c3448ea80def4b8ba54ca08fe6e8b1fbc'
MAX_VERSION_CODE = 2100000000
TOOL_TIMEOUT_SECONDS = 300
CHUNK = 1 << 20

FLUTTER_ASSETS = 'assets/flutter_assets/'
APP_DIR = 'portales_gym'
RECIPES_MANIFEST = 'RECURSOS_FOTOGRAFICOS_RECETAS.json'
VIDEOS_MANIFEST = 'RECURSOS_ANIMACIONES_MAQUINAS.json'
RECIPES_PREFIX = 'assets/images/recipes/'
VIDEOS_PREFIX = 'assets/videos/machines/'
MACHINE_THUMBS_DIR = 'assets/images/machines'
FONTS_DIR = 'assets/fonts'
FORBIDDEN_SUFFIXES = ('.blend', '.blend1', '.fbx')
# Rutas donde una colisión por mayúsculas/normalización haría ambigua la
# comprobación. Fuera de ellas (p. ej. res/ ofuscado por AGP) solo se exigen
# nombres exactos únicos y bien formados.
CASE_SENSITIVE_SCOPES = (FLUTTER_ASSETS, 'lib/', 'META-INF/', 'AndroidManifest.xml', 'classes')


@dataclasses.dataclass(frozen=True)
class Expectations:
    """Recuentos esperados del catálogo offline; los tests usan valores pequeños."""

    recipe_images: int = 2400
    machine_videos: int = 6
    machine_thumbs: int = 12  # six 3D posters and six real machine photographs
    ofl_files: tuple[str, ...] = ('OFL-Inter.txt', 'OFL-BigShoulders.txt')


@dataclasses.dataclass(frozen=True)
class ToolResult:
    returncode: int
    stdout: str
    stderr: str


Runner = Callable[[list[str], float], ToolResult]


class UsageError(Exception):
    """Argumentos inválidos (código de salida 2)."""


def default_runner(argv: list[str], timeout: float) -> ToolResult:
    """Ejecuta una herramienta sin shell; ``argv`` es siempre una lista."""
    completed = subprocess.run(  # noqa: S603 - lista explícita, sin shell
        argv,
        shell=False,
        stdin=subprocess.DEVNULL,
        capture_output=True,
        text=True,
        encoding='utf-8',
        errors='replace',
        timeout=timeout,
        check=False,
    )
    return ToolResult(completed.returncode, completed.stdout, completed.stderr)


# --------------------------------------------------------------------------- CLI


class _Parser(argparse.ArgumentParser):
    def error(self, message: str):  # type: ignore[override]
        raise UsageError(message)


def build_parser() -> argparse.ArgumentParser:
    p = _Parser(
        prog='audit_android_artifact.py',
        description='Audita un APK ya compilado: firma real (apksigner), identidad/versión/ABI '
                    '(aapt), integridad ZIP/CRC y medios offline contra la fuente por SHA-256.',
        epilog='Salida: 0 correcto, 1 verificación fallida, 2 argumentos inválidos. '
               'No es certificación de Play/iOS ni prueba física.',
    )
    p.add_argument('--apk', required=True, help='APK a auditar (se acepta ruta con espacios).')
    p.add_argument('--source-root', required=True, help='Raíz del repositorio (contiene portales_gym/).')
    p.add_argument('--build-tools', help='Directorio build-tools del SDK (aapt y lib/apksigner.jar).')
    p.add_argument('--aapt', help='Ruta explícita a aapt/aapt2 (prevalece sobre --build-tools).')
    p.add_argument('--apksigner-jar', help='Ruta explícita a apksigner.jar (prevalece sobre --build-tools).')
    p.add_argument('--java-home', help='JDK para apksigner; por defecto la variable JAVA_HOME.')
    p.add_argument('--java', help='Ejecutable java explícito (prevalece sobre --java-home).')
    p.add_argument('--abi', required=True, choices=ABIS, help='ABI única esperada.')
    p.add_argument('--application-id', required=True, help='applicationId esperado.')
    p.add_argument('--min-version-code', required=True, help='versionCode mínimo aceptado (entero).')
    p.add_argument('--expected-cert-sha256', help='SHA-256 del certificado firmante esperado (obligatorio en production).')
    p.add_argument('--track', required=True, choices=TRACKS, help='Pista: dev o production.')
    p.add_argument('--json', action='store_true', help='Imprime el informe en JSON.')
    return p


@dataclasses.dataclass(frozen=True)
class Options:
    apk: Path
    source_root: Path
    aapt: Path | None
    apksigner_jar: Path | None
    java: Path | None
    abi: str
    application_id: str
    min_version_code: int
    expected_cert: str | None
    track: str
    json: bool


def _exe(directory: Path, name: str) -> Path:
    return directory / (name + '.exe' if os.name == 'nt' else name)


def normalize_cert(value: str) -> str:
    cleaned = re.sub(r'[\s:]', '', value).lower()
    if not re.fullmatch(r'[0-9a-f]{64}', cleaned):
        raise UsageError('--expected-cert-sha256 debe ser un SHA-256 de 64 hexadecimales')
    return cleaned


def parse_options(argv: list[str], environ: dict[str, str] | None = None) -> Options:
    environ = os.environ if environ is None else environ
    ns = build_parser().parse_args(argv)
    apk = Path(ns.apk)
    if not apk.is_file():
        raise UsageError(f'--apk no es un archivo existente: {apk.name}')
    root = Path(ns.source_root)
    if not (root / APP_DIR).is_dir():
        raise UsageError(f'--source-root no contiene {APP_DIR}/')
    if not re.fullmatch(r'[A-Za-z][A-Za-z0-9_]*(\.[A-Za-z][A-Za-z0-9_]*)+', ns.application_id):
        raise UsageError('--application-id no tiene forma de paquete Android (a.b.c)')
    try:
        min_code = int(ns.min_version_code, 10)
    except ValueError:
        raise UsageError('--min-version-code debe ser un entero') from None
    if not 1 <= min_code <= MAX_VERSION_CODE:
        raise UsageError(f'--min-version-code debe estar entre 1 y {MAX_VERSION_CODE}')
    expected = normalize_cert(ns.expected_cert_sha256) if ns.expected_cert_sha256 else None
    if ns.track == 'production':
        if expected is None:
            raise UsageError('production exige --expected-cert-sha256 explícito')
        if expected == TEST_CERT_SHA256:
            raise UsageError('production no acepta el certificado de pruebas actual como esperado')
    build_tools = Path(ns.build_tools) if ns.build_tools else None
    aapt = Path(ns.aapt) if ns.aapt else None
    if aapt is None and build_tools is not None:
        aapt = _exe(build_tools, 'aapt')
        if not aapt.is_file() and _exe(build_tools, 'aapt2').is_file():
            aapt = _exe(build_tools, 'aapt2')
    jar = Path(ns.apksigner_jar) if ns.apksigner_jar else (
        build_tools / 'lib' / 'apksigner.jar' if build_tools is not None else None)
    java = Path(ns.java) if ns.java else None
    java_home = ns.java_home or environ.get('JAVA_HOME')
    if java is None and java_home:
        java = _exe(Path(java_home) / 'bin', 'java')
    return Options(apk, root, aapt, jar, java, ns.abi, ns.application_id, min_code,
                   expected, ns.track, ns.json)


# ----------------------------------------------------------------------- informe


class Report:
    def __init__(self) -> None:
        self.checks: list[dict] = []
        self.counts: dict[str, int] = {}
        self.artifact: dict[str, object] = {}

    def add(self, check_id: str, status: str, title: str, detail: str = '') -> None:
        assert status in ('ok', 'fail', 'warning', 'info')
        self.checks.append({'id': check_id, 'status': status, 'title': title, 'detail': detail})

    @property
    def passed(self) -> bool:
        return not any(c['status'] == 'fail' for c in self.checks)

    def to_dict(self, track: str) -> dict:
        tally = {s: sum(c['status'] == s for c in self.checks) for s in ('ok', 'fail', 'warning', 'info')}
        return {
            'schema': SCHEMA,
            'track': track,
            'passed': self.passed,
            'summary': tally,
            'artifact': self.artifact,
            'counts': self.counts,
            'checks': self.checks,
            'limits': 'No certifica Google Play/iOS, seguridad completa ni funcionamiento en un teléfono físico.',
        }


def _short(text: str, limit: int = 300) -> str:
    text = ' '.join(text.split())
    return text if len(text) <= limit else text[:limit] + '…'


# ------------------------------------------------------------------- herramientas


def _run_tool(runner: Runner, argv: list[str]) -> ToolResult | str:
    try:
        return runner(argv, TOOL_TIMEOUT_SECONDS)
    except subprocess.TimeoutExpired:
        return f'tiempo agotado ({TOOL_TIMEOUT_SECONDS} s)'
    except OSError as error:
        return f'no se pudo ejecutar ({error.__class__.__name__})'


def check_signature(opts: Options, runner: Runner, report: Report) -> None:
    missing = [label for label, path in (('java', opts.java), ('apksigner.jar', opts.apksigner_jar))
               if path is None or not path.is_file()]
    if missing:
        report.add('SIG_TOOL', 'fail', 'apksigner no disponible: no se puede verificar la firma',
                   'Ausente: ' + ', '.join(missing) + '. Indica --build-tools/--apksigner-jar y --java-home/--java.')
        return
    argv = [str(opts.java), '-jar', str(opts.apksigner_jar), 'verify', '--verbose', '--print-certs', str(opts.apk)]
    result = _run_tool(runner, argv)
    if isinstance(result, str):
        report.add('SIG_TOOL', 'fail', 'apksigner no se pudo ejecutar', result)
        return
    out = result.stdout
    lines = [line.strip() for line in out.splitlines()]
    if result.returncode != 0 or 'Verifies' not in lines:
        report.add('SIG_VERIFY', 'fail', 'apksigner no verifica la firma del APK',
                   f'código {result.returncode}: {_short(result.stderr or out)}')
        return
    schemes = {m.group(1): m.group(2) == 'true'
               for m in re.finditer(r'^Verified using (v[0-9.]+) scheme[^:]*: (true|false)$', out, re.M)}
    signers = re.search(r'^Number of signers: (\d+)$', out, re.M)
    digests = re.findall(r'^Signer #(\d+) certificate SHA-256 digest: ([0-9a-f]{64})$', out, re.M)
    dns = re.findall(r'^Signer #(\d+) certificate DN: (.+)$', out, re.M)
    other_certs = [line for line in lines if 'certificate SHA-256 digest' in line
                   and not re.match(r'^(Signer #\d+|Source Stamp Signer) certificate SHA-256 digest', line)]
    warnings = sum(line.startswith('WARNING') for line in lines)
    used = sorted(k for k, v in schemes.items() if v)
    report.artifact['signature_schemes'] = used
    if not (schemes.get('v2') or schemes.get('v3') or schemes.get('v3.1')):
        report.add('SIG_VERIFY', 'fail', 'La firma no usa esquema v2/v3', f'Esquemas verificados: {used or "ninguno"}')
        return
    if signers is None or int(signers.group(1)) != 1 or len(digests) != 1 or other_certs:
        report.add('SIG_VERIFY', 'fail', 'Se esperaba exactamente un firmante sin rotación de claves',
                   f'firmantes={signers.group(1) if signers else "?"}, digests={len(digests)}, '
                   f'otras líneas de certificado={len(other_certs)}. Revisar manualmente.')
        return
    digest = digests[0][1]
    report.artifact['signer_cert_sha256'] = digest
    if dns:
        report.artifact['signer_dn'] = dns[0][1]
    report.add('SIG_VERIFY', 'ok', 'apksigner verifica la firma', f'Esquemas: {", ".join(used)}; avisos: {warnings}')
    if opts.track == 'production' and digest == TEST_CERT_SHA256:
        report.add('SIG_CERT', 'fail', 'Producción firmada con el certificado de pruebas actual', digest)
    elif opts.expected_cert is None:
        note = ' (certificado de pruebas actual)' if digest == TEST_CERT_SHA256 else ''
        report.add('SIG_CERT', 'warning', 'Certificado no comparado: falta --expected-cert-sha256', digest + note)
    elif digest != opts.expected_cert:
        report.add('SIG_CERT', 'fail', 'El certificado firmante no es el esperado',
                   f'real {digest} ≠ esperado {opts.expected_cert}')
    else:
        report.add('SIG_CERT', 'ok', 'Certificado firmante igual al esperado', digest)


def parse_badging(text: str) -> dict:
    info: dict[str, object] = {'native_code': None, 'alt_native_code': [], 'debuggable': False}
    for line in text.splitlines():
        if line.startswith('package:'):
            info['package'] = dict(re.findall(r"(\w+)='([^']*)'", line))
        elif line.startswith('native-code:'):
            info['native_code'] = re.findall(r"'([^']*)'", line)
        elif line.startswith('alt-native-code:'):
            info['alt_native_code'] = re.findall(r"'([^']*)'", line)
        elif line.startswith('sdkVersion:'):
            info['min_sdk'] = line.split(':', 1)[1].strip().strip("'")
        elif line.startswith('targetSdkVersion:'):
            info['target_sdk'] = line.split(':', 1)[1].strip().strip("'")
        elif line.strip() == 'application-debuggable':
            info['debuggable'] = True
    return info


def check_badging(opts: Options, runner: Runner, report: Report) -> None:
    if opts.aapt is None or not opts.aapt.is_file():
        report.add('AAPT_TOOL', 'fail', 'aapt no disponible: no se puede leer identidad/versión',
                   'Indica --build-tools o --aapt.')
        return
    result = _run_tool(runner, [str(opts.aapt), 'dump', 'badging', str(opts.apk)])
    if isinstance(result, str):
        report.add('AAPT_TOOL', 'fail', 'aapt no se pudo ejecutar', result)
        return
    if result.returncode != 0:
        report.add('AAPT_TOOL', 'fail', 'aapt dump badging falló', f'código {result.returncode}: {_short(result.stderr)}')
        return
    info = parse_badging(result.stdout)
    package = info.get('package')
    if not isinstance(package, dict) or 'name' not in package:
        report.add('AAPT_TOOL', 'fail', 'Salida de aapt sin línea package:', _short(result.stdout))
        return
    name = package['name']
    report.artifact.update({
        'application_id': name, 'version_code': package.get('versionCode'),
        'version_name': package.get('versionName'), 'min_sdk': info.get('min_sdk'),
        'target_sdk': info.get('target_sdk'), 'native_code': info['native_code'],
    })
    if name == opts.application_id:
        report.add('ID_PACKAGE', 'ok', f'applicationId {name}')
    else:
        report.add('ID_PACKAGE', 'fail', 'applicationId distinto del esperado', f'real {name} ≠ esperado {opts.application_id}')
    raw = package.get('versionCode', '')
    if not raw.isdigit():
        report.add('VER_CODE', 'fail', 'versionCode ausente o no numérico', raw)
    elif int(raw) < opts.min_version_code:
        report.add('VER_CODE', 'fail', 'versionCode menor que el mínimo', f'{raw} < {opts.min_version_code}')
    else:
        report.add('VER_CODE', 'ok', f'versionCode {raw} ≥ {opts.min_version_code}')
    native = info['native_code']
    if native == [opts.abi] and not info['alt_native_code']:
        report.add('ABI_BADGING', 'ok', f'aapt declara solo {opts.abi}')
    else:
        report.add('ABI_BADGING', 'fail', 'aapt no declara exactamente la ABI esperada',
                   f'native-code={native}, alt-native-code={info["alt_native_code"]}')
    if info['debuggable']:
        report.add('DEBUGGABLE', 'fail' if opts.track == 'production' else 'warning',
                   'El APK es depurable (application-debuggable)')
    else:
        report.add('DEBUGGABLE', 'ok', 'El APK no es depurable')


# --------------------------------------------------------------------------- ZIP


def ambiguous_reason(name: str) -> str | None:
    if not name or '\x00' in name:
        return 'nombre vacío o con NUL'
    if '\\' in name:
        return 'contiene barra invertida'
    if name.startswith('/') or re.match(r'^[A-Za-z]:', name):
        return 'ruta absoluta'
    parts = name[:-1].split('/') if name.endswith('/') else name.split('/')
    if any(part in ('', '.', '..') for part in parts):
        return 'segmento vacío, "." o ".."'
    return None


def _in_case_scope(name: str) -> bool:
    return name.startswith(CASE_SENSITIVE_SCOPES)


def scan_zip(apk: Path | BinaryIO, report: Report) -> dict[str, str] | None:
    """Recorre el ZIP una sola vez en streaming: CRC + SHA-256 de cada entrada.

    Acepta el descriptor ya abierto por [ArtifactGuard] para que los medios se
    lean del mismo archivo cuyo SHA-256 se informó.
    """
    try:
        archive = zipfile.ZipFile(apk)
    except (zipfile.BadZipFile, OSError) as error:
        report.add('ZIP_OPEN', 'fail', 'El APK no es un ZIP válido', _short(str(error)))
        return None
    with archive:
        infos = archive.infolist()
        # orig_filename: en Windows zipfile convierte '\\' en '/' dentro de filename.
        names = [info.orig_filename for info in infos]
        report.counts['zip_entries'] = len(names)
        seen: set[str] = set()
        folded: dict[str, str] = {}
        problems: list[str] = []
        for name in names:
            reason = ambiguous_reason(name)
            if reason:
                problems.append(f'{name!r}: {reason}')
            if name in seen:
                problems.append(f'{name!r}: duplicada')
            seen.add(name)
            if _in_case_scope(name):
                key = unicodedata.normalize('NFC', name).casefold()
                if key in folded and folded[key] != name:
                    problems.append(f'{name!r}: colisiona con {folded[key]!r}')
                folded.setdefault(key, name)
        if problems:
            report.add('ZIP_NAMES', 'fail', 'Rutas ZIP ambiguas o duplicadas',
                       f'{len(problems)}: ' + '; '.join(problems[:5]))
            return None
        report.add('ZIP_NAMES', 'ok', 'Rutas ZIP únicas y no ambiguas')
        hashes: dict[str, str] = {}
        errors: list[str] = []
        total = 0
        for info in infos:
            if info.is_dir():
                continue
            digest = hashlib.sha256()
            try:
                with archive.open(info) as stream:
                    while chunk := stream.read(CHUNK):
                        digest.update(chunk)
                        total += len(chunk)
            except (zipfile.BadZipFile, zipfile.LargeZipFile, NotImplementedError, RuntimeError,
                    OSError, EOFError, ValueError) as error:
                errors.append(f'{info.filename}: {_short(str(error), 120)}')
                continue
            hashes[info.filename] = digest.hexdigest()
        report.counts['zip_uncompressed_bytes'] = total
        if errors:
            report.add('ZIP_CRC', 'fail', 'Entradas ZIP corruptas o ilegibles', f'{len(errors)}: ' + '; '.join(errors[:5]))
            return None
        report.add('ZIP_CRC', 'ok', f'CRC correcto en {len(hashes)} archivos')
        return hashes


def check_zip_abi(hashes: dict[str, str], abi: str, report: Report) -> None:
    abis = sorted({name.split('/')[1] for name in hashes if name.startswith('lib/') and name.count('/') >= 2})
    report.counts['native_libraries'] = sum(name.startswith('lib/') for name in hashes)
    report.artifact['zip_abis'] = abis
    if abis != [abi]:
        report.add('ABI_ZIP', 'fail', 'El ZIP no contiene exactamente una ABI (la esperada)', f'ABIs en lib/: {abis or "ninguna"}')
        return
    missing = [lib for lib in ('libflutter.so', 'libapp.so') if f'lib/{abi}/{lib}' not in hashes]
    if missing:
        report.add('ABI_ZIP', 'fail', f'Faltan bibliotecas Flutter release en lib/{abi}/', ', '.join(missing))
    else:
        report.add('ABI_ZIP', 'ok', f'ABI única {abi} con libflutter.so y libapp.so')


def check_forbidden(hashes: dict[str, str], report: Report) -> None:
    found = sorted(name for name in hashes if name.lower().endswith(FORBIDDEN_SUFFIXES))
    if found:
        report.add('NO_3D_SOURCES', 'fail', 'El APK contiene archivos fuente 3D (.blend/.fbx)', ', '.join(found[:5]))
    else:
        report.add('NO_3D_SOURCES', 'ok', 'Sin archivos .blend/.fbx')


# --------------------------------------------------------------------- medios


class SourceError(Exception):
    pass


def _source_asset(root: Path, asset: object) -> Path:
    if not isinstance(asset, str) or ambiguous_reason(asset) or not asset.startswith('assets/'):
        raise SourceError(f'ruta de asset inválida en la fuente: {asset!r}')
    return root / APP_DIR / PurePosixPath(asset)


def _sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open('rb') as handle:
        while chunk := handle.read(CHUNK):
            digest.update(chunk)
    return digest.hexdigest()


def _load_json(path: Path) -> object:
    try:
        return json.loads(path.read_text(encoding='utf-8'))
    except (OSError, ValueError) as error:
        raise SourceError(f'{path.name} ilegible: {error.__class__.__name__}') from None


def recipe_assets(root: Path) -> list[str]:
    records = _load_json(root / RECIPES_MANIFEST)
    if not isinstance(records, list):
        raise SourceError(f'{RECIPES_MANIFEST} no es una lista')
    assets: list[str] = []
    for record in records:
        if not isinstance(record, dict) or not isinstance(record.get('asset'), str):
            raise SourceError(f'{RECIPES_MANIFEST}: registro sin asset')
        asset = record['asset']
        assets += [asset, record.get('thumbnail', asset.replace('recipes/', 'recipes/thumbs/'))]
    return assets


def video_assets(root: Path) -> list[tuple[str, str]]:
    records = _load_json(root / VIDEOS_MANIFEST)
    if not isinstance(records, list):
        raise SourceError(f'{VIDEOS_MANIFEST} no es una lista')
    out = []
    for record in records:
        if not isinstance(record, dict) or not isinstance(record.get('sha256'), str):
            raise SourceError(f'{VIDEOS_MANIFEST}: registro sin sha256')
        out.append((record.get('asset'), record['sha256'].lower()))
    return out


def _dir_assets(root: Path, rel_dir: str, pattern: str) -> list[str]:
    base = root / APP_DIR / PurePosixPath(rel_dir)
    if not base.is_dir():
        raise SourceError(f'falta {APP_DIR}/{rel_dir}/')
    return sorted(f'{rel_dir}/{p.name}' for p in base.glob(pattern) if p.is_file())


def compare_group(check_id: str, title: str, assets: Iterable[str], expected_count: int, prefix: str | None,
                  root: Path, hashes: dict[str, str], report: Report,
                  declared: dict[str, str] | None = None) -> None:
    """Compara un grupo de assets de la fuente con el APK por SHA-256."""
    try:
        wanted = list(assets)
        if len(wanted) != len(set(wanted)):
            raise SourceError('rutas repetidas en la fuente')
        source_hashes = {}
        for asset in wanted:
            path = _source_asset(root, asset)
            if not path.is_file():
                raise SourceError(f'falta en la fuente: {asset}')
            source_hashes[asset] = _sha256_file(path)
    except (SourceError, OSError) as error:
        report.add(check_id, 'fail', f'{title}: fuente inconsistente', _short(str(error)))
        return
    if len(wanted) != expected_count:
        report.add(check_id, 'fail', f'{title}: la fuente tiene {len(wanted)}, se esperaban {expected_count}')
        return
    altered_source = sorted(a for a, h in (declared or {}).items() if source_hashes.get(a) != h)
    missing = sorted(a for a in wanted if FLUTTER_ASSETS + a not in hashes)
    altered = sorted(a for a in wanted if FLUTTER_ASSETS + a in hashes and hashes[FLUTTER_ASSETS + a] != source_hashes[a])
    extra = []
    if prefix is not None:
        expected_names = {FLUTTER_ASSETS + a for a in wanted}
        extra = sorted(n[len(FLUTTER_ASSETS):] for n in hashes
                       if n.startswith(FLUTTER_ASSETS + prefix) and n not in expected_names)
    matched = len(wanted) - len(missing) - len(altered)
    report.counts[check_id.lower()] = matched
    issues = []
    for label, items in (('fuente distinta del manifiesto', altered_source), ('faltan', missing),
                         ('alterados', altered), ('inesperados', extra)):
        if items:
            issues.append(f'{label} {len(items)} (p. ej. {", ".join(items[:3])})')
    if issues:
        report.add(check_id, 'fail', f'{title}: {matched}/{expected_count} coinciden', '; '.join(issues))
    else:
        report.add(check_id, 'ok', f'{title}: {matched}/{expected_count} idénticos a la fuente (SHA-256)')


def check_media(root: Path, hashes: dict[str, str], expect: Expectations, report: Report) -> None:
    try:
        recipes = recipe_assets(root)
    except SourceError as error:
        report.add('MEDIA_RECIPES', 'fail', 'Imágenes de recetas: fuente inconsistente', str(error))
    else:
        compare_group('MEDIA_RECIPES', 'Imágenes de recetas', recipes, expect.recipe_images,
                      RECIPES_PREFIX, root, hashes, report)
    try:
        videos = video_assets(root)
    except SourceError as error:
        report.add('MEDIA_VIDEOS', 'fail', 'Vídeos de máquinas: fuente inconsistente', str(error))
    else:
        compare_group('MEDIA_VIDEOS', 'Vídeos MP4 de máquinas', [a for a, _ in videos], expect.machine_videos,
                      VIDEOS_PREFIX, root, hashes, report, declared=dict(videos))
    try:
        thumbs = _dir_assets(root, MACHINE_THUMBS_DIR, '*')
    except SourceError as error:
        report.add('MEDIA_MACHINE_THUMBS', 'fail', 'Miniaturas de máquinas: fuente inconsistente', str(error))
    else:
        compare_group('MEDIA_MACHINE_THUMBS', 'Miniaturas de máquinas', thumbs, expect.machine_thumbs,
                      MACHINE_THUMBS_DIR + '/', root, hashes, report)
    ofl = [f'{FONTS_DIR}/{name}' for name in expect.ofl_files]
    compare_group('FONTS_OFL', 'Licencias OFL de fuentes', ofl, len(ofl), None, root, hashes, report)
    for asset in ofl:
        path = _source_asset(root, asset)
        if path.is_file() and 'open font license' not in path.read_text(encoding='utf-8', errors='replace').lower():
            report.add('FONTS_OFL_TEXT', 'fail', f'{asset} no contiene el texto de la SIL Open Font License')
    try:
        fonts = _dir_assets(root, FONTS_DIR, '*.ttf')
    except SourceError as error:
        report.add('FONTS_TTF', 'fail', 'Fuentes: fuente inconsistente', str(error))
    else:
        compare_group('FONTS_TTF', 'Archivos de fuente TTF', fonts, len(fonts) or 1, None, root, hashes, report)


# ------------------------------------------------------------------------ main


def _identity(st: os.stat_result) -> tuple[int, int, int, int]:
    return (st.st_dev, st.st_ino, st.st_size, st.st_mtime_ns)


def _sha256_stream(handle: BinaryIO) -> str:
    handle.seek(0)
    digest = hashlib.sha256()
    while chunk := handle.read(CHUNK):
        digest.update(chunk)
    return digest.hexdigest()


class ArtifactGuard:
    """Detecta si el APK cambia entre etapas de la auditoría.

    Mantiene un descriptor abierto durante toda la auditoría (el ZIP se lee de
    él) y compara, tras cada etapa, la identidad de la ruta (dispositivo,
    inode/índice de archivo, tamaño, mtime) y la del descriptor con las
    iniciales. Al final vuelve a calcular el SHA-256 por la ruta en streaming.
    Detecta reemplazos por otro archivo y modificaciones en sitio, incluso si se
    restauran tamaño y mtime. No es resistente a un atacante con acceso de
    escritura que modifique y restaure el contenido entre dos comprobaciones.
    """

    def __init__(self, apk: Path) -> None:
        self.apk = apk
        self.handle: BinaryIO = apk.open('rb')
        self.path_id = _identity(os.stat(apk))
        self.handle_id = _identity(os.fstat(self.handle.fileno()))
        self.sha256 = _sha256_stream(self.handle)
        self.changes: list[str] = []
        if self.path_id[1] and self.handle_id[1] and self.path_id[:2] != self.handle_id[:2]:
            self.changes.append('apertura: la ruta y el descriptor no son el mismo archivo')

    def check(self, stage: str) -> None:
        try:
            path_now = _identity(os.stat(self.apk))
        except OSError:
            self.changes.append(f'{stage}: la ruta ya no es accesible')
            return
        if path_now[:2] != self.path_id[:2]:
            self.changes.append(f'{stage}: la ruta apunta a otro archivo (reemplazo)')
        elif path_now != self.path_id:
            self.changes.append(f'{stage}: tamaño o fecha de modificación distintos')
        if _identity(os.fstat(self.handle.fileno())) != self.handle_id:
            self.changes.append(f'{stage}: el archivo abierto se modificó en sitio')

    def finish(self, report: Report) -> None:
        self.check('final')
        try:
            final_sha = _sha256_file(self.apk)
        except OSError:
            final_sha = None
        if final_sha != self.sha256:
            self.changes.append('final: el SHA-256 de la ruta difiere del inicial')
        if self.changes:
            report.add('ARTIFACT_STABLE', 'fail', 'El APK cambió durante la auditoría: resultados no fiables',
                       '; '.join(dict.fromkeys(self.changes)))
        else:
            report.add('ARTIFACT_STABLE', 'ok', 'El APK no cambió entre etapas (identidad y SHA-256 final)')

    def close(self) -> None:
        self.handle.close()


def audit(opts: Options, runner: Runner = default_runner, expect: Expectations = Expectations()) -> Report:
    report = Report()
    guard = ArtifactGuard(opts.apk)
    try:
        report.artifact.update({'file': opts.apk.name, 'bytes': guard.handle_id[2], 'sha256': guard.sha256})
        guard.check('hash inicial')
        check_signature(opts, runner, report)
        guard.check('apksigner')
        check_badging(opts, runner, report)
        guard.check('aapt')
        hashes = scan_zip(guard.handle, report)
        guard.check('lectura ZIP')
        if hashes is None:
            report.add('MEDIA', 'fail', 'Medios no comprobados: el ZIP no superó la integridad')
        else:
            check_zip_abi(hashes, opts.abi, report)
            check_forbidden(hashes, report)
            check_media(opts.source_root, hashes, expect, report)
        guard.finish(report)
    finally:
        guard.close()
    return report


def format_text(data: dict) -> str:
    icon = {'ok': 'OK    ', 'fail': 'FALLO ', 'warning': 'AVISO ', 'info': 'INFO  '}
    art = data['artifact']
    lines = [f'Auditoría de APK — pista {data["track"]}',
             f'Archivo: {art.get("file")}  ({art.get("bytes")} bytes)  sha256 {art.get("sha256")}']
    for key in ('application_id', 'version_code', 'version_name', 'target_sdk', 'native_code',
                'signer_dn', 'signer_cert_sha256'):
        if key in art:
            lines.append(f'  {key}: {art[key]}')
    lines.append('')
    for check in data['checks']:
        lines.append(f'{icon[check["status"]]}{check["id"]}: {check["title"]}')
        if check['detail']:
            lines.append(f'        {check["detail"]}')
    lines.append('')
    lines.append('Recuentos: ' + ', '.join(f'{k}={v}' for k, v in data['counts'].items()))
    s = data['summary']
    lines.append(f'Resultado: {"CORRECTO" if data["passed"] else "FALLIDO"} '
                 f'({s["fail"]} fallos, {s["warning"]} avisos, {s["ok"]} correctos)')
    lines.append(data['limits'])
    return '\n'.join(lines)


def main(argv: list[str] | None = None, runner: Runner = default_runner,
         expect: Expectations = Expectations(), environ: dict[str, str] | None = None,
         out=None, err=None) -> int:
    out = out or sys.stdout
    err = err or sys.stderr
    args = sys.argv[1:] if argv is None else argv
    if '-h' in args or '--help' in args:
        build_parser().print_help(out)
        return 0
    try:
        opts = parse_options(args, environ)
    except UsageError as error:
        print(f'Uso incorrecto: {error}', file=err)
        print('Ejecuta con --help para ver las opciones.', file=err)
        return 2
    try:
        report = audit(opts, runner, expect)
    except Exception as error:  # noqa: BLE001 - falla cerrado sin traza con datos locales
        print(f'Error interno: {error.__class__.__name__}. La auditoría NO se considera superada.', file=err)
        return 1
    data = report.to_dict(opts.track)
    if opts.json:
        print(json.dumps(data, ensure_ascii=False, indent=2), file=out)
    else:
        print(format_text(data), file=out)
    return 0 if report.passed else 1


if __name__ == '__main__':
    for stream in (sys.stdout, sys.stderr):
        if hasattr(stream, 'reconfigure'):
            stream.reconfigure(errors='replace')
    sys.exit(main())

"""Pruebas de audit_android_artifact.py (unittest, solo biblioteca estándar).

Usan APK ficticios (ZIP temporales) y un runner inyectable que simula aapt y
apksigner. Un certificado de fixture NO equivale a una comprobación real: la
firma real solo se demuestra ejecutando apksigner contra el APK compilado.

    python -m unittest discover -s scripts -p "audit_android_artifact_test.py" -v
"""
from __future__ import annotations

import hashlib
import io
import json
import os
import shutil
import sys
import tempfile
import unittest
import warnings
import zipfile
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parent))
import audit_android_artifact as audit  # noqa: E402

GOOD_CERT = 'ab' * 32
APP_ID = 'com.portales.gym'
EXPECT = audit.Expectations(recipe_images=2, machine_videos=2, machine_thumbs=2)
OFL_TEXT = b'Copyright 2020 Authors\nThis Font Software is licensed under the SIL Open Font License, Version 1.1.\n'


def apksigner_output(*digests: str, extra: str = '', schemes=('v2', 'v3')) -> str:
    lines = ['Verifies']
    for scheme in ('v1', 'v2', 'v3', 'v3.1', 'v4'):
        lines.append(f'Verified using {scheme} scheme (APK Signature Scheme {scheme}): '
                     f'{"true" if scheme in schemes else "false"}')
    lines.append(f'Number of signers: {len(digests)}')
    for i, digest in enumerate(digests, 1):
        lines += [f'Signer #{i} certificate DN: CN=Portales Prueba, O=Portales, C=PE',
                  f'Signer #{i} certificate SHA-256 digest: {digest}',
                  f'Signer #{i} certificate SHA-1 digest: {"cd" * 20}']
    return '\n'.join(lines) + '\n' + extra


def badging_output(name=APP_ID, code='2001', abis=("arm64-v8a",), alt=(), debuggable=False) -> str:
    lines = [f"package: name='{name}' versionCode='{code}' versionName='1.0.0' platformBuildVersionName='16'",
             "sdkVersion:'24'", "targetSdkVersion:'36'",
             "application-label:'Portales Gym'"]
    if debuggable:
        lines.append('application-debuggable')
    lines.append('native-code: ' + ' '.join(f"'{a}'" for a in abis))
    if alt:
        lines.append('alt-native-code: ' + ' '.join(f"'{a}'" for a in alt))
    return '\n'.join(lines) + '\n'


class FakeRunner:
    """Simula las herramientas y registra los argv recibidos."""

    def __init__(self, signer=None, badging=None, on_call=None):
        self.calls: list[list[str]] = []
        self.signer = signer or audit.ToolResult(0, apksigner_output(GOOD_CERT), '')
        self.badging = badging or audit.ToolResult(0, badging_output(), '')
        self.on_call = on_call  # simula que otro proceso toca el APK durante la herramienta

    def __call__(self, argv, timeout):
        assert isinstance(argv, list) and all(isinstance(a, str) for a in argv)
        self.calls.append(argv)
        tool = 'apksigner' if '-jar' in argv else 'aapt'
        if self.on_call:
            self.on_call(tool)
        result = self.signer if tool == 'apksigner' else self.badging
        if isinstance(result, BaseException):
            raise result
        return result


class Fixture:
    """Fuente y APK en carpetas con espacios."""

    def __init__(self) -> None:
        self.tmp = Path(tempfile.mkdtemp(prefix='auditoria apk '))
        self.root = self.tmp / 'fuente con espacios'
        self.app = self.root / 'portales_gym'
        self.tools = self.tmp / 'build tools 36.0.0'
        self.java_home = self.tmp / 'Android Studio' / 'jbr'
        self.apk = self.tmp / 'salida apk' / 'app arm64 release.apk'
        self.media: dict[str, bytes] = {}
        recipes = []
        for i in range(2):
            asset = f'assets/images/recipes/receta-{i}.webp'
            recipes.append({'id': str(i), 'asset': asset})
            self.media[asset] = f'detalle {i}'.encode()
            self.media[f'assets/images/recipes/thumbs/receta-{i}.webp'] = f'mini {i}'.encode()
        videos = []
        for name in ('pectoral-fly', 'reverse-fly'):
            asset = f'assets/videos/machines/{name}.mp4'
            data = f'mp4 {name}'.encode()
            self.media[asset] = data
            videos.append({'asset': asset, 'sha256': hashlib.sha256(data).hexdigest()})
        for i in (1, 2):
            self.media[f'assets/images/machines/PORTALES-00{i}-photo.webp'] = f'maquina {i}'.encode()
        for name in EXPECT.ofl_files:
            self.media[f'assets/fonts/{name}'] = OFL_TEXT
        self.media['assets/fonts/Inter-Regular.ttf'] = b'ttf inter'
        for asset, data in self.media.items():
            path = self.app / asset
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(data)
        (self.root / audit.RECIPES_MANIFEST).write_text(json.dumps(recipes), encoding='utf-8')
        (self.root / audit.VIDEOS_MANIFEST).write_text(json.dumps(videos), encoding='utf-8')
        for tool in (self.tools / 'aapt.exe', self.tools / 'aapt', self.tools / 'lib' / 'apksigner.jar',
                     self.java_home / 'bin' / 'java.exe', self.java_home / 'bin' / 'java'):
            tool.parent.mkdir(parents=True, exist_ok=True)
            tool.write_bytes(b'')
        self.apk.parent.mkdir(parents=True)
        self.entries = self.default_entries()
        self.write_apk()

    def default_entries(self) -> list[tuple[str, bytes]]:
        entries = [('AndroidManifest.xml', b'<binario>'), ('classes.dex', b'dex'),
                   ('lib/arm64-v8a/libflutter.so', b'motor'), ('lib/arm64-v8a/libapp.so', b'aot'),
                   ('META-INF/MANIFEST.MF', b'Manifest-Version: 1.0\n'),
                   ('res/aB.xml', b'a'), ('res/Ab.xml', b'b')]  # res/ ofuscado: no es colisión auditada
        entries += [(audit.FLUTTER_ASSETS + asset, data) for asset, data in self.media.items()
                    if '/recipes/thumbs/' not in asset]
        return entries

    def write_apk(self, entries=None, compression=zipfile.ZIP_DEFLATED) -> None:
        with warnings.catch_warnings():
            warnings.simplefilter('ignore')  # duplicados intencionados
            with zipfile.ZipFile(self.apk, 'w', compression) as zf:
                for name, data in entries if entries is not None else self.entries:
                    info = zipfile.ZipInfo(name, date_time=(2026, 11, 2, 0, 0, 0))
                    info.filename = name  # ZipInfo convierte '\\' en Windows; se conserva literal
                    info.compress_type = compression
                    zf.writestr(info, data)

    def args(self, *extra: str, track='dev', cert=GOOD_CERT) -> list[str]:
        argv = ['--apk', str(self.apk), '--source-root', str(self.root), '--build-tools', str(self.tools),
                '--java-home', str(self.java_home), '--abi', 'arm64-v8a', '--application-id', APP_ID,
                '--min-version-code', '2001', '--track', track]
        if cert is not None:
            argv += ['--expected-cert-sha256', cert]
        return argv + list(extra)

    def cleanup(self) -> None:
        shutil.rmtree(self.tmp, ignore_errors=True)


class AuditTest(unittest.TestCase):
    def setUp(self) -> None:
        self.fx = Fixture()
        self.addCleanup(self.fx.cleanup)

    def run_main(self, argv, runner=None, environ=None):
        out, err = io.StringIO(), io.StringIO()
        code = audit.main(argv, runner or FakeRunner(), EXPECT, environ or {}, out, err)
        return code, out.getvalue(), err.getvalue()

    def run_json(self, argv, runner=None):
        code, out, err = self.run_main(argv + ['--json'], runner)
        return code, (json.loads(out) if out else None), err

    def statuses(self, data) -> dict[str, list[str]]:
        result: dict[str, list[str]] = {}
        for check in data['checks']:
            result.setdefault(check['id'], []).append(check['status'])
        return result

    def assert_fails(self, data, check_id):
        self.assertIn('fail', self.statuses(data).get(check_id, []), json.dumps(data['checks'], indent=1))

    # ----------------------------------------------------------- caso correcto

    def test_happy_path_passes_and_counts_real_media(self):
        runner = FakeRunner()
        code, data, _ = self.run_json(self.fx.args(), runner)
        self.assertEqual(code, 0, json.dumps(data['checks'], indent=1))
        self.assertTrue(data['passed'])
        self.assertEqual(data['counts']['media_recipes'], 2)
        self.assertEqual(data['counts']['media_videos'], 2)
        self.assertEqual(data['counts']['media_machine_thumbs'], 2)
        self.assertEqual(data['artifact']['signer_cert_sha256'], GOOD_CERT)
        self.assertEqual(data['artifact']['zip_abis'], ['arm64-v8a'])
        self.assertEqual(data['artifact']['sha256'], hashlib.sha256(self.fx.apk.read_bytes()).hexdigest())

    def test_tools_receive_argument_lists_with_spaces_intact(self):
        runner = FakeRunner()
        self.run_main(self.fx.args(), runner)
        self.assertEqual(len(runner.calls), 2)
        signer, badging = runner.calls
        self.assertEqual(signer[1:3], ['-jar', str(self.fx.tools / 'lib' / 'apksigner.jar')])
        self.assertEqual(signer[3:], ['verify', '--verbose', '--print-certs', str(self.fx.apk)])
        self.assertEqual(badging[1:], ['dump', 'badging', str(self.fx.apk)])
        self.assertIn(' ', badging[-1])

    def test_default_runner_never_uses_shell(self):
        completed = mock.Mock(returncode=0, stdout='x', stderr='')
        with mock.patch.object(audit.subprocess, 'run', return_value=completed) as run:
            result = audit.default_runner(['C:/Program Files/x/aapt.exe', 'dump', 'badging', 'a b.apk'], 5)
        self.assertEqual(result.stdout, 'x')
        args, kwargs = run.call_args
        self.assertIsInstance(args[0], list)
        self.assertIs(kwargs['shell'], False)
        self.assertEqual(kwargs['timeout'], 5)

    def test_text_output_is_readable_and_has_no_source_paths(self):
        code, out, _ = self.run_main(self.fx.args())
        self.assertEqual(code, 0)
        self.assertIn('Resultado: CORRECTO', out)
        self.assertIn(GOOD_CERT, out)
        self.assertNotIn(str(self.fx.root), out)
        self.assertNotIn(str(self.fx.tmp), out)

    def test_help_exits_zero(self):
        code, out, _ = self.run_main(['--help'])
        self.assertEqual(code, 0)
        self.assertIn('--expected-cert-sha256', out)

    # ------------------------------------------------------------- argumentos

    def test_invalid_arguments_exit_two(self):
        cases = [
            self.fx.args(cert='xyz'),
            self.fx.args('--min-version-code', 'diez'),
            self.fx.args('--min-version-code', '0'),
            self.fx.args('--abi', 'mips'),
            self.fx.args('--track', 'beta'),
            self.fx.args('--application-id', 'sin_punto'),
            self.fx.args('--desconocido'),
            ['--apk', str(self.fx.tmp / 'no existe.apk')] + self.fx.args()[2:],
            self.fx.args('--source-root', str(self.fx.tmp)),
        ]
        for argv in cases:
            with self.subTest(argv=argv[-2:]):
                code, out, err = self.run_main(argv)
                self.assertEqual(code, 2)
                self.assertEqual(out, '')
                self.assertIn('Uso incorrecto', err)

    def test_production_requires_explicit_non_test_certificate(self):
        self.assertEqual(self.run_main(self.fx.args(track='production', cert=None))[0], 2)
        renamed = audit.TEST_CERT_SHA256.upper()
        renamed = ':'.join(renamed[i:i + 2] for i in range(0, 64, 2))
        self.assertEqual(self.run_main(self.fx.args(track='production', cert=renamed))[0], 2)

    def test_java_home_falls_back_to_environment(self):
        argv = [a for a in self.fx.args() if a not in ('--java-home', str(self.fx.java_home))]
        code, _, _ = self.run_main(argv, environ={'JAVA_HOME': str(self.fx.java_home)})
        self.assertEqual(code, 0)

    # ------------------------------------------------------------------ firma

    def test_production_signed_with_test_certificate_fails_even_if_renamed(self):
        runner = FakeRunner(signer=audit.ToolResult(0, apksigner_output(audit.TEST_CERT_SHA256), ''))
        code, data, _ = self.run_json(self.fx.args(track='production'), runner)
        self.assertEqual(code, 1)
        self.assert_fails(data, 'SIG_CERT')

    def test_wrong_certificate_fails(self):
        code, data, _ = self.run_json(self.fx.args(cert='cd' * 32))
        self.assertEqual(code, 1)
        self.assert_fails(data, 'SIG_CERT')

    def test_dev_without_expected_certificate_only_warns(self):
        code, data, _ = self.run_json(self.fx.args(cert=None))
        self.assertEqual(code, 0)
        self.assertEqual(self.statuses(data)['SIG_CERT'], ['warning'])

    def test_unverified_signature_fails(self):
        runner = FakeRunner(signer=audit.ToolResult(1, 'DOES NOT VERIFY\n', 'ERROR: JAR signer CERT.RSA: digest mismatch'))
        code, data, _ = self.run_json(self.fx.args(), runner)
        self.assertEqual(code, 1)
        self.assert_fails(data, 'SIG_VERIFY')
        self.assertNotIn('signer_cert_sha256', data['artifact'])

    def test_exit_zero_without_verifies_line_still_fails(self):
        runner = FakeRunner(signer=audit.ToolResult(0, 'Signer #1 certificate SHA-256 digest: ' + GOOD_CERT, ''))
        code, data, _ = self.run_json(self.fx.args(), runner)
        self.assertEqual(code, 1)
        self.assert_fails(data, 'SIG_VERIFY')

    def test_v1_only_signature_fails(self):
        runner = FakeRunner(signer=audit.ToolResult(0, apksigner_output(GOOD_CERT, schemes=('v1',)), ''))
        code, data, _ = self.run_json(self.fx.args(), runner)
        self.assertEqual(code, 1)
        self.assert_fails(data, 'SIG_VERIFY')

    def test_multiple_signers_or_rotation_fail_closed(self):
        for output in (apksigner_output(GOOD_CERT, 'cd' * 32),
                       apksigner_output(GOOD_CERT, extra='Signer (minSdkVersion=33) certificate SHA-256 digest: ' + 'ef' * 32)):
            with self.subTest():
                code, data, _ = self.run_json(self.fx.args(), FakeRunner(signer=audit.ToolResult(0, output, '')))
                self.assertEqual(code, 1)
                self.assert_fails(data, 'SIG_VERIFY')

    # ----------------------------------------------------------- herramientas

    def test_missing_tools_fail_closed(self):
        argv = [a for a in self.fx.args() if a not in ('--build-tools', str(self.fx.tools))]
        code, data, _ = self.run_json(argv)
        self.assertEqual(code, 1)
        self.assert_fails(data, 'SIG_TOOL')
        self.assert_fails(data, 'AAPT_TOOL')

    def test_tool_launch_errors_and_timeouts_fail_closed(self):
        for error in (FileNotFoundError('java'), PermissionError('denegado'),
                      audit.subprocess.TimeoutExpired('java', 1)):
            with self.subTest(error=type(error).__name__):
                code, data, _ = self.run_json(self.fx.args(), FakeRunner(signer=error, badging=error))
                self.assertEqual(code, 1)
                self.assert_fails(data, 'SIG_TOOL')
                self.assert_fails(data, 'AAPT_TOOL')

    # -------------------------------------------------------- identidad / ABI

    def test_identity_version_and_abi_from_badging(self):
        cases = {
            'ID_PACKAGE': badging_output(name='com.otra.app'),
            'VER_CODE': badging_output(code='2000'),
            'ABI_BADGING': badging_output(abis=('armeabi-v7a', 'arm64-v8a')),
        }
        for check_id, output in cases.items():
            with self.subTest(check=check_id):
                runner = FakeRunner(badging=audit.ToolResult(0, output, ''))
                code, data, _ = self.run_json(self.fx.args(), runner)
                self.assertEqual(code, 1)
                self.assert_fails(data, check_id)
        runner = FakeRunner(badging=audit.ToolResult(0, badging_output(alt=('armeabi-v7a',)), ''))
        self.assert_fails(self.run_json(self.fx.args(), runner)[1], 'ABI_BADGING')

    def test_debuggable_fails_in_production_and_warns_in_dev(self):
        runner = FakeRunner(badging=audit.ToolResult(0, badging_output(debuggable=True), ''))
        code, data, _ = self.run_json(self.fx.args(), runner)
        self.assertEqual((code, self.statuses(data)['DEBUGGABLE']), (0, ['warning']))
        code, data, _ = self.run_json(self.fx.args(track='production'), runner)
        self.assertEqual(code, 1)
        self.assert_fails(data, 'DEBUGGABLE')

    def test_mixed_abi_in_zip_fails(self):
        self.fx.write_apk(self.fx.entries + [('lib/armeabi-v7a/libflutter.so', b'motor32')])
        code, data, _ = self.run_json(self.fx.args())
        self.assertEqual(code, 1)
        self.assert_fails(data, 'ABI_ZIP')
        self.assertEqual(data['artifact']['zip_abis'], ['arm64-v8a', 'armeabi-v7a'])

    def test_missing_flutter_release_library_fails(self):
        self.fx.write_apk([e for e in self.fx.entries if e[0] != 'lib/arm64-v8a/libapp.so'])
        self.assert_fails(self.run_json(self.fx.args())[1], 'ABI_ZIP')

    # -------------------------------------------------------------------- ZIP

    def test_non_zip_file_fails_and_skips_media(self):
        self.fx.apk.write_bytes(b'no es un zip')
        code, data, _ = self.run_json(self.fx.args())
        self.assertEqual(code, 1)
        self.assert_fails(data, 'ZIP_OPEN')
        self.assert_fails(data, 'MEDIA')

    def test_crc_corruption_is_detected(self):
        target = audit.FLUTTER_ASSETS + 'assets/videos/machines/reverse-fly.mp4'
        self.fx.write_apk(compression=zipfile.ZIP_STORED)
        blob = bytearray(self.fx.apk.read_bytes())
        payload = self.fx.media['assets/videos/machines/reverse-fly.mp4']
        offset = blob.find(payload, blob.find(target.encode()))
        blob[offset] ^= 0xFF
        self.fx.apk.write_bytes(bytes(blob))
        code, data, _ = self.run_json(self.fx.args())
        self.assertEqual(code, 1)
        self.assert_fails(data, 'ZIP_CRC')

    def test_duplicate_and_ambiguous_names_are_rejected(self):
        asset = audit.FLUTTER_ASSETS + 'assets/images/machines/PORTALES-001-photo.webp'
        cases = {
            'duplicada': [(asset, b'otro contenido')],
            'mayúsculas': [(asset.upper().replace('ASSETS/FLUTTER_ASSETS', 'assets/flutter_assets'), b'x')],
            'barra invertida': [('assets\\flutter_assets\\x.webp', b'x')],
            'punto punto': [('assets/flutter_assets/../evil.webp', b'x')],
            'absoluta': [('/assets/flutter_assets/x.webp', b'x')],
        }
        for label, extra in cases.items():
            with self.subTest(label=label):
                self.fx.write_apk(self.fx.entries + extra)
                code, data, _ = self.run_json(self.fx.args())
                self.assertEqual(code, 1)
                self.assert_fails(data, 'ZIP_NAMES')
                self.assertNotIn('media_machine_thumbs', data['counts'])

    def test_forbidden_3d_sources_fail(self):
        for name in ('assets/flutter_assets/assets/models/maquina.BLEND', 'assets/flutter_assets/x/escena.fbx'):
            with self.subTest(name=name):
                self.fx.write_apk(self.fx.entries + [(name, b'3d')])
                self.assert_fails(self.run_json(self.fx.args())[1], 'NO_3D_SOURCES')

    # ----------------------------------------------------------------- medios

    def _without(self, asset):
        return [e for e in self.fx.entries if e[0] != audit.FLUTTER_ASSETS + asset]

    def test_missing_altered_or_extra_media_fail(self):
        recipe = 'assets/images/recipes/receta-1.webp'
        video = 'assets/videos/machines/pectoral-fly.mp4'
        thumb = 'assets/images/machines/PORTALES-002-photo.webp'
        cases = {
            'MEDIA_RECIPES': self._without(recipe),
            'MEDIA_VIDEOS': self._without(video) + [(audit.FLUTTER_ASSETS + video, b'alterado')],
            'MEDIA_MACHINE_THUMBS': self.fx.entries + [(audit.FLUTTER_ASSETS + 'assets/images/machines/PORTALES-099.webp', b'x')],
            'FONTS_OFL': self._without('assets/fonts/OFL-Inter.txt'),
            'FONTS_TTF': self._without('assets/fonts/Inter-Regular.ttf'),
        }
        for check_id, entries in cases.items():
            with self.subTest(check=check_id):
                self.fx.write_apk(entries)
                code, data, _ = self.run_json(self.fx.args())
                self.assertEqual(code, 1)
                self.assert_fails(data, check_id)
        self.fx.write_apk(self._without(thumb))
        self.assert_fails(self.run_json(self.fx.args())[1], 'MEDIA_MACHINE_THUMBS')

    def test_extra_recipe_image_in_apk_fails(self):
        extra = audit.FLUTTER_ASSETS + 'assets/images/recipes/receta-vieja.webp'
        self.fx.write_apk(self.fx.entries + [(extra, b'vieja')])
        code, data, _ = self.run_json(self.fx.args())
        self.assertEqual(code, 1)
        self.assertIn('inesperados 1', [c for c in data['checks'] if c['id'] == 'MEDIA_RECIPES'][0]['detail'])

    def test_source_video_not_matching_manifest_fails(self):
        (self.fx.app / 'assets/videos/machines/reverse-fly.mp4').write_bytes(b'cambiado en la fuente')
        self.assert_fails(self.run_json(self.fx.args())[1], 'MEDIA_VIDEOS')

    def test_source_count_mismatch_fails(self):
        expect = audit.Expectations(recipe_images=1255, machine_videos=6, machine_thumbs=6)
        out, err = io.StringIO(), io.StringIO()
        code = audit.main(self.fx.args('--json'), FakeRunner(), expect, {}, out, err)
        data = json.loads(out.getvalue())
        self.assertEqual(code, 1)
        for check_id in ('MEDIA_RECIPES', 'MEDIA_VIDEOS', 'MEDIA_MACHINE_THUMBS'):
            self.assert_fails(data, check_id)

    def test_ofl_without_license_text_fails(self):
        path = self.fx.app / 'assets/fonts/OFL-Inter.txt'
        path.write_bytes(b'licencia desconocida')
        self.fx.media['assets/fonts/OFL-Inter.txt'] = b'licencia desconocida'
        self.fx.write_apk(self.fx.default_entries())
        self.assert_fails(self.run_json(self.fx.args())[1], 'FONTS_OFL_TEXT')

    # ------------------------------------------------- estabilidad del artefacto

    def stable_status(self, data):
        return self.statuses(data).get('ARTIFACT_STABLE')

    def test_stable_artifact_reports_final_sha(self):
        code, data, _ = self.run_json(self.fx.args())
        self.assertEqual(code, 0)
        self.assertEqual(self.stable_status(data), ['ok'])
        self.assertEqual(data['artifact']['sha256'], hashlib.sha256(self.fx.apk.read_bytes()).hexdigest())

    def test_in_place_append_during_aapt_fails_closed(self):
        """Reproducción R1 de Codex: se añade res/added.xml conservando los medios."""
        def append(tool):
            if tool == 'aapt':
                with zipfile.ZipFile(self.fx.apk, 'a') as zf:
                    zf.writestr('res/added.xml', b'<nuevo/>')
        code, data, _ = self.run_json(self.fx.args(), FakeRunner(on_call=append))
        self.assertEqual(code, 1)
        self.assertFalse(data['passed'])
        self.assertEqual(self.stable_status(data), ['fail'])
        detail = [c for c in data['checks'] if c['id'] == 'ARTIFACT_STABLE'][0]['detail']
        self.assertIn('aapt', detail)
        self.assertNotEqual(data['artifact']['sha256'], hashlib.sha256(self.fx.apk.read_bytes()).hexdigest())

    def test_in_place_change_keeping_size_and_mtime_fails_closed(self):
        """Cambia un campo no cubierto por CRC y restaura mtime: lo detecta el SHA final."""
        original = self.fx.apk.stat()

        def tamper(tool):
            if tool != 'apksigner':
                return
            with self.fx.apk.open('r+b') as handle:
                handle.seek(10)  # hora de modificación de la primera cabecera local
                byte = handle.read(1)[0]
                handle.seek(10)
                handle.write(bytes([byte ^ 0x01]))
            os.utime(self.fx.apk, ns=(original.st_atime_ns, original.st_mtime_ns))
        code, data, _ = self.run_json(self.fx.args(), FakeRunner(on_call=tamper))
        self.assertEqual(self.fx.apk.stat().st_size, original.st_size)
        self.assertEqual(code, 1)
        self.assertEqual(self.stable_status(data), ['fail'])
        self.assertIn('ZIP_CRC', [c['id'] for c in data['checks'] if c['status'] == 'ok'])

    def test_replacement_by_another_file_fails_closed(self):
        """Reemplazo atómico con el mismo contenido. Windows lo impide mientras el
        descriptor está abierto; en ambos casos la auditoría no puede pasar."""
        copy = self.fx.apk.with_name('reemplazo.apk')
        shutil.copy2(self.fx.apk, copy)
        outcome = {}

        def replace(tool):
            if tool == 'apksigner':
                try:
                    os.replace(copy, self.fx.apk)
                    outcome['replaced'] = True
                except PermissionError:
                    outcome['replaced'] = False
                    raise
        code, data, _ = self.run_json(self.fx.args(), FakeRunner(on_call=replace))
        self.assertEqual(code, 1)
        if outcome['replaced']:
            self.assertEqual(self.stable_status(data), ['fail'])
        else:
            self.assert_fails(data, 'SIG_TOOL')

    def test_replacement_with_same_size_and_mtime_is_detected_by_identity(self):
        """Simula otro inode con igual tamaño/mtime/contenido (portable a Windows)."""
        real_stat = os.stat

        def fake_stat(path, *args, **kwargs):
            st = real_stat(path, *args, **kwargs)
            if Path(path) == self.fx.apk and self.fx_replaced:
                values = list(st)
                values[1] = st.st_ino + 1  # st_ino
                return os.stat_result(values, {'st_mtime_ns': st.st_mtime_ns,
                                               'st_atime_ns': st.st_atime_ns, 'st_ctime_ns': st.st_ctime_ns})
            return st
        self.fx_replaced = False

        def mark(tool):
            if tool == 'aapt':
                self.fx_replaced = True
        with mock.patch.object(audit.os, 'stat', side_effect=fake_stat):
            code, data, _ = self.run_json(self.fx.args(), FakeRunner(on_call=mark))
        self.assertEqual(code, 1)
        detail = [c for c in data['checks'] if c['id'] == 'ARTIFACT_STABLE'][0]['detail']
        self.assertIn('otro archivo', detail)

    def test_unsafe_asset_path_in_source_manifest_fails(self):
        records = [{'asset': '../../fuera.webp'}, {'asset': 'assets/images/recipes/receta-1.webp'}]
        (self.fx.root / audit.RECIPES_MANIFEST).write_text(json.dumps(records), encoding='utf-8')
        self.assert_fails(self.run_json(self.fx.args())[1], 'MEDIA_RECIPES')

    def test_source_thumbnail_must_not_leak_into_apk(self):
        asset = 'assets/images/recipes/thumbs/receta-1.webp'
        self.assertTrue((self.fx.app / asset).is_file())
        self.fx.write_apk(self.fx.entries + [(audit.FLUTTER_ASSETS + asset, self.fx.media[asset])])
        self.assert_fails(self.run_json(self.fx.args())[1], 'MEDIA_RECIPES')


if __name__ == '__main__':
    unittest.main()

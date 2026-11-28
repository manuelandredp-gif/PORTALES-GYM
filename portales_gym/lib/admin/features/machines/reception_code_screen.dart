import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../operations/admin_operations_providers.dart';

/// Contenido del QR de recepción: enlace https si hay URL pública; si no, la
/// ruta, que el escáner de la app también entiende.
String receptionQrData(String publicAppUrl, String slug, String code) {
  final path = '/entrada/$slug?c=$code';
  final base = Uri.tryParse(publicAppUrl.trim());
  return base != null && base.scheme == 'https' && base.host.isNotEmpty
      ? base.resolve(path).toString()
      : path;
}

/// Pantalla para dejar abierta en recepción: QR de entrada que cambia cada
/// 5 minutos. Con "Exigir código" activo, el QR impreso deja de registrar
/// asistencia y solo vale el de esta pantalla (no se puede usar desde casa).
class ReceptionCodeScreen extends ConsumerStatefulWidget {
  const ReceptionCodeScreen({super.key, required this.publicAppUrl});

  /// URL pública de la app del socio; si no es https, el QR lleva solo la ruta.
  final String publicAppUrl;

  @override
  ConsumerState<ReceptionCodeScreen> createState() =>
      _ReceptionCodeScreenState();
}

class _ReceptionCodeScreenState extends ConsumerState<ReceptionCodeScreen> {
  Map<String, dynamic>? _info;
  String? _error;
  bool _busy = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _load();
    // Se consulta cada 30 s: el código cambia cada 5 min y se acepta el anterior.
    _timer = Timer.periodic(const Duration(seconds: 30), (_) => _load());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final result = await ref.read(adminOperationsProvider).entranceCode();
    if (!mounted) return;
    setState(() {
      _info = result.valorOnull ?? _info;
      _error = result.falloOnull?.mensaje;
    });
  }

  Future<void> _setRequired(bool value) async {
    setState(() => _busy = true);
    final result = await ref.read(adminOperationsProvider).call(
      'admin_set_entrance_code_required',
      {'p_required': value},
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = result.falloOnull?.mensaje;
    });
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final info = _info;
    final code = info?['code'] as String?;
    final slug = info?['slug'] as String?;
    final required = info?['required'] == true;
    return Scaffold(
      appBar: AppBar(title: const Text('Pantalla de recepción')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          if (_error != null) Text(_error!),
          if (code == null || slug == null)
            const Center(child: CircularProgressIndicator())
          else ...[
            Center(
              child: Container(
                color: Colors.white,
                padding: const EdgeInsets.all(16),
                child: QrImageView(
                  data: receptionQrData(widget.publicAppUrl, slug, code),
                  size: 320,
                  semanticsLabel: 'Código QR de entrada $code',
                ),
              ),
            ),
            const SizedBox(height: 16),
            Center(
              child: SelectableText(
                code,
                style: theme.textTheme.displaySmall?.copyWith(
                  letterSpacing: 6,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: 8),
            const Center(
              child: Text(
                'Escanéalo con la app al llegar. Cambia cada 5 minutos.',
              ),
            ),
          ],
          const SizedBox(height: 24),
          SwitchListTile(
            value: required,
            onChanged: _busy || info == null ? null : _setRequired,
            title: const Text('Exigir este código para registrar asistencia'),
            subtitle: Text(
              required
                  ? 'Activo: el QR impreso ya no registra asistencia.'
                  : 'Inactivo: el QR impreso de la entrada sigue funcionando.',
            ),
          ),
        ],
      ),
    );
  }
}

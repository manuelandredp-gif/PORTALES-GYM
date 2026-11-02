import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/repositories/account_deletion_repository.dart';
import '../../../data/feature_providers.dart';
import '../../../data/providers.dart';
import '../../../data/repositories/supabase_account_deletion_repository.dart';
import '../../../design_system/design_system.dart';

final accountDeletionRepositoryProvider = Provider<AccountDeletionRepository>(
  (_) => SupabaseAccountDeletionRepository(Supabase.instance.client),
);

/// `/perfil/eliminar`: baja definitiva con confirmación explícita. El servidor
/// valida identidad y confirmación; aquí solo se limpia el teléfono después.
class DeleteAccountScreen extends ConsumerStatefulWidget {
  const DeleteAccountScreen({super.key});
  @override
  ConsumerState<DeleteAccountScreen> createState() =>
      _DeleteAccountScreenState();
}

class _DeleteAccountScreenState extends ConsumerState<DeleteAccountScreen> {
  final _confirmation = TextEditingController();
  bool _understood = false, _busy = false;
  String? _error;

  /// Cuenta abierta en esta pantalla; nada se aplica a otra sesión.
  String? _owner;

  @override
  void initState() {
    super.initState();
    _owner = ref.read(authRepositoryProvider).userId;
    _confirmation.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _confirmation.dispose();
    super.dispose();
  }

  bool get _ready =>
      _understood &&
      _confirmation.text.trim() == accountDeletionConfirmation &&
      !_busy;

  bool get _sameSession =>
      _owner != null && ref.read(authRepositoryProvider).userId == _owner;

  void _sessionChanged() => setState(() {
    _busy = false;
    _error = 'La sesión cambió mientras confirmabas. No se eliminó ninguna cuenta; vuelve a abrir esta pantalla.';
  });

  Future<void> _delete() async {
    if (!_sameSession) return _sessionChanged();
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Última confirmación'),
        content: const Text(
          'Tu cuenta y tus datos se eliminarán ahora. No podrás volver a entrar con este correo hasta que el gimnasio te dé de alta otra vez.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Conservar mi cuenta'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Eliminar definitivamente'),
          ),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    if (!_sameSession) return _sessionChanged();
    setState(() {
      _busy = true;
      _error = null;
    });
    // Keep the cleanup dependencies alive across navigation. A confirmed
    // deletion must clear A even if this screen was closed while awaiting it.
    final auth = ref.read(authRepositoryProvider);
    final database = ref.read(localDatabaseProvider);
    final result = await ref
        .read(accountDeletionRepositoryProvider)
        .deleteMyAccount(_confirmation.text.trim(), expectedMemberId: _owner!);
    final receipt = result.valorOnull;
    if (receipt == null) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = result.falloOnull!.mensaje;
      });
      return;
    }
    // Solo la cuenta confirmada por el servidor pierde sus datos locales.
    try {
      await database.forgetAccount(receipt.memberId);
    } catch (_) {
      // Sin usuario en el servidor, esa caché no se vuelve a servir: todo
      // acceso local se filtra por identidad y gimnasio.
    }
    if (auth.userId != receipt.memberId) {
      // La sesión pasó a otra cuenta durante la espera: no se cierra ni se
      // anuncia como eliminada.
      if (mounted) {
        setState(() {
          _busy = false;
          _error = 'La cuenta que pediste eliminar ya no existe. La sesión actual es de otra cuenta y no se modificó.';
        });
      }
      return;
    }
    await auth.cerrarSesion();
    if (!mounted) return;
    ref.invalidate(memberContextProvider);
    context.go('/login');
    ScaffoldMessenger.maybeOf(
      context,
    )?.showSnackBar(const SnackBar(content: Text('Tu cuenta fue eliminada.')));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Eliminar cuenta')),
      body: MobilePage(
        children: [
          const MobileHeading(
            title: 'Eliminar mi cuenta',
            description: 'Esta acción es definitiva y no se puede deshacer.',
          ),
          MobileFeaturePanel(
            calm: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Se borra', style: theme.textTheme.titleMedium),
                const SizedBox(height: 6),
                const Text(
                  '• Tus fotos de progreso y tu foto de perfil.\n'
                  '• Tu perfil, cuestionario y datos de salud.\n'
                  '• Rutinas, series, récords, nutrición, peso y medidas.\n'
                  '• Tus avisos leídos, logros y preferencias.\n'
                  '• Tu acceso: no podrás volver a entrar con esta cuenta.',
                ),
                const SizedBox(height: 12),
                Text(
                  'Se conserva sin tu nombre',
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 6),
                const Text(
                  '• Las entradas al gimnasio, como estadística anónima.\n'
                  '• El costo de las generaciones con IA, sin su contenido.',
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          CheckboxListTile(
            value: _understood,
            onChanged: _busy
                ? null
                : (v) => setState(() => _understood = v ?? false),
            controlAffinity: ListTileControlAffinity.leading,
            contentPadding: EdgeInsets.zero,
            title: const Text(
              'Entiendo que mis datos se eliminan y no se pueden recuperar.',
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _confirmation,
            enabled: !_busy,
            autocorrect: false,
            textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(
              labelText: 'Escribe ELIMINAR para confirmar',
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
          ],
          const SizedBox(height: 16),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: theme.colorScheme.error,
              foregroundColor: theme.colorScheme.onError,
            ),
            onPressed: _ready ? _delete : null,
            child: Text(_busy ? 'Eliminando…' : 'Eliminar mi cuenta'),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: _busy ? null : () => context.pop(),
            child: const Text('Volver sin eliminar'),
          ),
        ],
      ),
    );
  }
}

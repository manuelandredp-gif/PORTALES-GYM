import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../core/models/member_context.dart';
import '../../../data/feature_providers.dart';
import '../../../design_system/design_system.dart';
import '../auth/member_sign_out.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(memberContextProvider)
      .when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) =>
            const Center(child: Text('No se pudo cargar tu perfil.')),
        data: (member) => ProfileForm(key: ValueKey(member.id), member: member),
      );
}

/// Perfil: cabecera con tus datos y una lista de accesos. Editar nombre y
/// teléfono se hace en una hoja aparte para no mostrar un formulario enorme.
class ProfileForm extends ConsumerStatefulWidget {
  const ProfileForm({super.key, required this.member});
  final MemberContext member;
  @override
  ConsumerState<ProfileForm> createState() => _ProfileFormState();
}

class _ProfileFormState extends ConsumerState<ProfileForm> {
  bool _busy = false;
  String? _message;

  Future<void> _logout() async {
    setState(() => _busy = true);
    final result = await signOutMember(ref);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _message = result.falloOnull?.mensaje;
    });
    if (result.esExito) ref.invalidate(memberContextProvider);
  }

  Future<void> _edit() async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (_) => _EditProfileSheet(member: widget.member),
    );
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Perfil guardado.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final member = widget.member;
    final colors = Theme.of(context).colorScheme;
    return MobilePage(
      children: [
        const SizedBox(height: 8),
        Text('Perfil', style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 16),
        _ProfileHeader(member: member),
        const SizedBox(height: 20),
        _ProfileOption(
          icon: Icons.edit_outlined,
          title: 'Editar perfil',
          detail: 'Nombre y teléfono',
          onTap: _busy ? null : _edit,
        ),
        _ProfileOption(
          icon: Icons.badge_outlined,
          title: 'Mi tarjeta',
          detail: 'Tu QR de socio',
          onTap: () => context.push('/tarjeta'),
          trailing: member.memberCode == null
              ? null
              : IconButton(
                  tooltip: 'Mostrar mi QR de socio',
                  onPressed: () => _showQr(context, member),
                  icon: const Icon(Icons.qr_code),
                ),
        ),
        _ProfileOption(
          icon: Icons.flag_outlined,
          title: 'Mis objetivos',
          detail: 'Tus datos físicos y metas',
          onTap: _busy ? null : () => context.push('/preferencias'),
        ),
        _ProfileOption(
          icon: Icons.tune,
          title: 'Preferencias',
          detail: 'Personaliza tu inicio',
          onTap: () => context.push('/inicio/personalizar'),
        ),
        _ProfileOption(
          icon: Icons.notifications_outlined,
          title: 'Notificaciones',
          detail: 'Avisos y recordatorios',
          onTap: () => context.push('/notificaciones'),
        ),
        _ProfileOption(
          icon: Icons.kitchen_outlined,
          title: 'Mis alimentos disponibles',
          onTap: () => context.push('/despensa'),
        ),
        _ProfileOption(
          icon: Icons.privacy_tip_outlined,
          title: 'Privacidad y ayuda',
          onTap: () => context.push('/informacion'),
        ),
        if (_message != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(_message!, style: TextStyle(color: colors.error)),
          ),
        _ProfileOption(
          icon: Icons.logout,
          title: 'Cerrar sesión',
          danger: true,
          onTap: _busy ? null : _logout,
        ),
        const SizedBox(height: 8),
        ListTile(
          leading: const Icon(Icons.info_outline),
          title: const Text('Licencias de la aplicación'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push('/licencias'),
        ),
        TextButton.icon(
          onPressed: _busy ? null : () => context.push('/perfil/eliminar'),
          icon: const Icon(Icons.delete_forever_outlined),
          label: const Text('Eliminar mi cuenta'),
        ),
      ],
    );
  }
}

class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({required this.member});
  final MemberContext member;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (icon, color, label) = switch (member.membershipStatus) {
      'activa' => (Icons.check_circle, const Color(0xFF16C784), 'Activa'),
      'por_vencer' => (
        Icons.warning_amber_rounded,
        theme.colorScheme.primary,
        'Por vencer',
      ),
      'vencida' => (Icons.cancel_outlined, const Color(0xFFF06B62), 'Vencida'),
      _ => (
        Icons.help_outline,
        theme.colorScheme.onSurfaceVariant,
        'Sin membresía',
      ),
    };
    return Column(
      children: [
        _ProfileAvatar(member: member),
        const SizedBox(height: 14),
        Text(
          member.name,
          textAlign: TextAlign.center,
          style: theme.textTheme.titleLarge,
        ),
        const SizedBox(height: 2),
        Text(
          member.email,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 12),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            if (member.memberCode != null)
              _Pill(
                icon: Icons.badge_outlined,
                label: 'Socio ${member.memberCode}',
                color: theme.colorScheme.primary,
              ),
            _Pill(icon: icon, label: 'Membresía: $label', color: color),
          ],
        ),
      ],
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.icon, required this.label, required this.color});
  final IconData icon;
  final String label;
  final Color color;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: color.withValues(alpha: .12),
      borderRadius: BorderRadius.circular(30),
      border: Border.all(color: color.withValues(alpha: .5)),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              style: Theme.of(context).textTheme.labelMedium
                  ?.copyWith(color: color, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    ),
  );
}

class _ProfileOption extends StatelessWidget {
  const _ProfileOption({
    required this.icon,
    required this.title,
    required this.onTap,
    this.detail,
    this.trailing,
    this.danger = false,
  });
  final IconData icon;
  final String title;
  final String? detail;
  final VoidCallback? onTap;
  final Widget? trailing;
  final bool danger;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final tint = danger ? const Color(0xFFF06B62) : colors.primary;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(
            color: danger ? tint.withValues(alpha: .5) : colors.outlineVariant,
          ),
        ),
        child: ListTile(
          minVerticalPadding: 12,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          leading: Icon(icon, color: tint),
          title: Text(title, style: TextStyle(color: danger ? tint : null)),
          subtitle: detail == null ? null : Text(detail!),
          trailing:
              trailing ?? (danger ? null : const Icon(Icons.chevron_right)),
          onTap: onTap,
        ),
      ),
    );
  }
}

class _EditProfileSheet extends ConsumerStatefulWidget {
  const _EditProfileSheet({required this.member});
  final MemberContext member;
  @override
  ConsumerState<_EditProfileSheet> createState() => _EditProfileSheetState();
}

class _EditProfileSheetState extends ConsumerState<_EditProfileSheet> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.member.name);
  late final _phone = TextEditingController(text: widget.member.phone ?? '');
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  String? _validateName(String? value) =>
      (value ?? '').trim().length < 2 ? 'Escribe tu nombre completo.' : null;

  String? _validatePhone(String? value) {
    final text = (value ?? '').trim();
    if (text.isEmpty) return null;
    final digits = text.replaceAll(RegExp(r'\D'), '');
    final valid = RegExp(r'^[+\d\s()-]+$').hasMatch(text);
    return valid && digits.length >= 6 && digits.length <= 15
        ? null
        : 'Escribe un teléfono válido.';
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await ref
        .read(memberRepositoryProvider)
        .updateProfile(name: _name.text, phone: _phone.text);
    if (!mounted) return;
    if (result.esExito) {
      ref.invalidate(memberContextProvider);
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _busy = false;
      _error = result.falloOnull?.mensaje ?? 'No se pudo guardar.';
    });
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(
      20,
      0,
      20,
      20 + MediaQuery.viewInsetsOf(context).bottom,
    ),
    child: SingleChildScrollView(
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Editar perfil',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _name,
              enabled: !_busy,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: 'Nombre completo',
                prefixIcon: Icon(Icons.person_outline),
              ),
              validator: _validateName,
            ),
            const SizedBox(height: 12),
            TextFormField(
              initialValue: widget.member.email,
              readOnly: true,
              decoration: const InputDecoration(
                labelText: 'Correo electrónico',
                prefixIcon: Icon(Icons.mail_outline),
                helperText: 'El correo no se puede cambiar aquí.',
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _phone,
              enabled: !_busy,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'Teléfono',
                prefixIcon: Icon(Icons.phone_outlined),
              ),
              validator: _validatePhone,
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              CajaError(mensaje: _error!),
            ],
            const SizedBox(height: 18),
            BotonPrimario(
              texto: 'Guardar perfil',
              cargando: _busy,
              onPressed: _save,
            ),
          ],
        ),
      ),
    ),
  );
}

class _ProfileAvatar extends StatelessWidget {
  const _ProfileAvatar({required this.member});
  final MemberContext member;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final url = Uri.tryParse(member.avatarUrl ?? '');
    final fallback = CircleAvatar(
      radius: 44,
      backgroundColor: colors.primary,
      child: Text(
        member.name.trim().isEmpty ? '?' : member.name.trim()[0].toUpperCase(),
        style: Theme.of(context).textTheme.headlineMedium
            ?.copyWith(color: colors.onPrimary),
      ),
    );
    return Container(
      width: 96,
      height: 96,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: colors.primary, width: 2),
      ),
      child: ClipOval(
        child: url?.scheme == 'https' && url!.host.isNotEmpty
            ? Image.network(
                url.toString(),
                fit: BoxFit.cover,
                cacheWidth: 192,
                errorBuilder: (_, _, _) => fallback,
                loadingBuilder: (_, child, progress) =>
                    progress == null ? child : fallback,
                semanticLabel: 'Foto de perfil',
              )
            : fallback,
      ),
    );
  }
}

void _showQr(BuildContext context, MemberContext member) => showDialog<void>(
  context: context,
  builder: (context) => AlertDialog(
    scrollable: true,
    title: const Text('Mi QR de socio'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox.square(
          dimension: 220,
          child: QrImageView(
            data: jsonEncode({
              'type': 'member_identity',
              'gym_id': member.gymId,
              'member_code': member.memberCode,
            }),
            backgroundColor: Colors.white,
          ),
        ),
        const SizedBox(height: 16),
        Text('${member.gymName} · Socio ${member.memberCode}'),
        const SizedBox(height: 12),
        const Text(
          'Identificación del socio. Recepción verifica tu membresía; este QR no sustituye esa validación.',
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Cerrar'),
      ),
    ],
  ),
);

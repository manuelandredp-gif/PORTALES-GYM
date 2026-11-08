import 'package:go_router/go_router.dart';

import 'dart:convert';

import 'package:qr_flutter/qr_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/member_context.dart';
import '../../../data/feature_providers.dart';
import '../../../data/providers.dart';
import '../../../design_system/design_system.dart';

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

class ProfileForm extends ConsumerStatefulWidget {
  const ProfileForm({super.key, required this.member});
  final MemberContext member;
  @override
  ConsumerState<ProfileForm> createState() => _ProfileFormState();
}

class _ProfileFormState extends ConsumerState<ProfileForm> {
  late final _name = TextEditingController(text: widget.member.name);
  late final _phone = TextEditingController(text: widget.member.phone ?? '');
  bool _busy = false;
  String? _message;
  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    final result = await ref
        .read(memberRepositoryProvider)
        .updateProfile(name: _name.text, phone: _phone.text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _message = result.falloOnull?.mensaje ?? 'Perfil guardado.';
    });
    if (result.esExito) ref.invalidate(memberContextProvider);
  }

  Future<void> _logout() async {
    setState(() => _busy = true);
    final result = await ref.read(authRepositoryProvider).cerrarSesion();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _message = result.falloOnull?.mensaje;
    });
    if (result.esExito) ref.invalidate(memberContextProvider);
  }

  @override
  Widget build(BuildContext context) => MobilePage(
    children: [
      const GymHero(
        title: 'Mi perfil',
        accent: '',
        compact: true,
        description: 'Tu cuenta y tus datos de contacto.',
      ),
      MobileFeaturePanel(calm: true, child: _MemberPass(member: widget.member)),
      const SizedBox(height: 16),
      _MembershipCard(member: widget.member),
      ListTile(
        leading: const Icon(Icons.notifications_outlined),
        title: const Text('Notificaciones'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => context.push('/notificaciones'),
      ),
      ListTile(
        leading: const Icon(Icons.privacy_tip_outlined),
        title: const Text('Privacidad y ayuda'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => context.push('/informacion'),
      ),
      ListTile(
        leading: const Icon(Icons.kitchen_outlined),
        title: const Text('Mis alimentos disponibles'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => context.push('/despensa'),
      ),
      const SizedBox(height: 12),
      Row(
        children: [
          Expanded(
            child: FilledButton.icon(
              onPressed: () => context.push('/tarjeta'),
              icon: const Icon(Icons.badge_outlined),
              label: const Text('Mi tarjeta'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: _busy ? null : () => context.push('/preferencias'),
              icon: const Icon(Icons.tune),
              label: const Text('Mis datos'),
            ),
          ),
        ],
      ),
      const SizedBox(height: 16),
      _ProfileField(
        label: 'Nombre completo',
        icon: Icons.person_outline,
        controller: _name,
      ),
      const SizedBox(height: 10),
      _ProfileField(
        label: 'Correo electrónico',
        icon: Icons.mail_outline,
        value: widget.member.email,
        readOnly: true,
      ),
      const SizedBox(height: 10),
      _ProfileField(
        label: 'Teléfono',
        icon: Icons.phone_outlined,
        controller: _phone,
        keyboardType: TextInputType.phone,
      ),
      const SizedBox(height: 16),
      if (_message != null) Text(_message!),
      BotonPrimario(texto: 'Guardar perfil', cargando: _busy, onPressed: _save),
      const SizedBox(height: 16),
      OutlinedButton(
        onPressed: _busy ? null : _logout,
        child: const Text('Cerrar sesión'),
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

class _MemberPass extends StatelessWidget {
  const _MemberPass({required this.member});
  final MemberContext member;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final info = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(member.name, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 6),
          Text(member.gymName),
          const SizedBox(height: 6),
          Text(member.email, style: Theme.of(context).textTheme.bodySmall),
          if (member.memberCode != null) ...[
            const SizedBox(height: 12),
            Text(
              'Socio ${member.memberCode}',
              style: Theme.of(context).textTheme.labelMedium
                  ?.copyWith(color: Theme.of(context).colorScheme.primary),
            ),
          ],
        ],
      );
      if (constraints.maxWidth < 250 ||
          MediaQuery.textScalerOf(context).scale(16) > 24) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _ProfileAvatar(member: member),
            const SizedBox(height: 16),
            info,
            if (member.memberCode != null) _MemberQr(member: member),
          ],
        );
      }
      return Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          _ProfileAvatar(member: member),
          const SizedBox(width: 18),
          Expanded(child: info),
          if (member.memberCode != null) ...[
            const SizedBox(width: 12),
            _MemberQr(member: member),
          ],
        ],
      );
    },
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
      radius: 30,
      backgroundColor: colors.primary,
      child: Text(
        member.name.trim().isEmpty ? '?' : member.name.trim()[0].toUpperCase(),
        style: Theme.of(context).textTheme.headlineMedium
            ?.copyWith(color: colors.onPrimary),
      ),
    );
    return Container(
      width: 80,
      height: 80,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: colors.primary, width: 2),
      ),
      child: ClipOval(
        child: url?.scheme == 'https' && url!.host.isNotEmpty
            ? Image.network(
                url.toString(),
                fit: BoxFit.cover,
                cacheWidth: 160,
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

class _ProfileField extends StatelessWidget {
  const _ProfileField({
    required this.label,
    required this.icon,
    this.controller,
    this.value,
    this.readOnly = false,
    this.keyboardType,
  });
  final String label;
  final IconData icon;
  final TextEditingController? controller;
  final String? value;
  final bool readOnly;
  final TextInputType? keyboardType;
  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                icon,
                size: 18,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          TextFormField(
            controller: controller,
            initialValue: controller == null ? value : null,
            readOnly: readOnly,
            keyboardType: keyboardType,
            decoration: InputDecoration(
              constraints: const BoxConstraints(minHeight: 48),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 10,
              ),
              labelText: label,
              floatingLabelBehavior: FloatingLabelBehavior.never,
              suffixIcon: readOnly ? null : const Icon(Icons.edit_outlined),
            ),
          ),
        ],
      ),
    ),
  );
}

class _MembershipCard extends StatelessWidget {
  const _MembershipCard({required this.member});
  final MemberContext member;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final status = member.membershipStatus;
    final (icon, color, label) = switch (status) {
      'activa' => (Icons.check_circle, const Color(0xFF34C759), 'Activa'),
      'por_vencer' => (
        Icons.warning_amber_rounded,
        const Color(0xFFFF9F0A),
        'Por vencer',
      ),
      'vencida' => (Icons.cancel_outlined, const Color(0xFFFF453A), 'Vencida'),
      _ => (
        Icons.help_outline,
        theme.colorScheme.onSurfaceVariant,
        'Sin membresía',
      ),
    };

    return MobileFeaturePanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 22),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Membresía: $label',
                  style: theme.textTheme.titleSmall?.copyWith(color: color),
                ),
              ),
            ],
          ),
          if (member.membershipStart != null ||
              member.membershipEnd != null) ...[
            const SizedBox(height: 8),
            if (member.membershipStart != null)
              _InfoRow(
                label: 'Desde',
                value: _formatDate(member.membershipStart!),
              ),
            if (member.membershipEnd != null)
              _InfoRow(
                label: 'Hasta',
                value: _formatDate(member.membershipEnd!),
              ),
          ],
        ],
      ),
    );
  }

  static String _formatDate(DateTime date) =>
      '${date.day}/${date.month.toString().padLeft(2, '0')}/${date.year}';
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});
  final String label, value;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 4),
    child: Row(
      children: [
        SizedBox(
          width: 60,
          child: Text(label, style: Theme.of(context).textTheme.bodySmall),
        ),
        Expanded(
          child: Text(value, style: Theme.of(context).textTheme.bodyMedium),
        ),
      ],
    ),
  );
}

class _MemberQr extends StatelessWidget {
  const _MemberQr({required this.member});
  final MemberContext member;
  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      IconButton(
        tooltip: 'Mostrar mi QR de socio',
        iconSize: 34,
        onPressed: () => showDialog<void>(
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
        ),
        icon: const Icon(Icons.qr_code),
      ),
      Text(
        'Mi QR\nde socio',
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.labelSmall,
      ),
    ],
  );
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/notification_preferences.dart';
import '../../../data/feature_providers.dart';
import 'notification_providers.dart';

class NotificationSettingsScreen extends ConsumerWidget {
  const NotificationSettingsScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(title: const Text('Notificaciones')),
    body: SafeArea(
      child: ref
          .watch(notificationSettingsProvider)
          .when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, _) => Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('No pudimos consultar tus preferencias.'),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: () =>
                          ref.invalidate(notificationSettingsProvider),
                      child: const Text('Reintentar'),
                    ),
                  ],
                ),
              ),
            ),
            data: (settings) => _SettingsForm(settings: settings),
          ),
    ),
  );
}

class _SettingsForm extends ConsumerWidget {
  const _SettingsForm({required this.settings});
  final NotificationSettings settings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(notificationSettingsProvider.notifier);
    final value = settings.preferences;
    void edit(NotificationPreferences next) => notifier.edit(next);
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Text('A tu ritmo.', style: Theme.of(context).textTheme.headlineLarge),
        const SizedBox(height: 8),
        const Text(
          'Elige qué recibir y cuándo. No incluimos datos de salud en los avisos.',
        ),
        const SizedBox(height: 20),
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          title: const Text('Recibir notificaciones'),
          value: value.enabled,
          onChanged: settings.busy
              ? null
              : (v) => edit(value.copyWith(enabled: v)),
        ),
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          title: const Text('Avisos del gimnasio'),
          value: value.notices,
          onChanged: settings.busy
              ? null
              : (v) => edit(value.copyWith(notices: v)),
        ),
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          title: const Text('Mi plan está listo'),
          value: value.planReady,
          onChanged: settings.busy
              ? null
              : (v) => edit(value.copyWith(planReady: v)),
        ),
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          title: const Text('Recordatorios de entrenamiento'),
          value: value.reminders,
          onChanged: settings.busy
              ? null
              : (v) => edit(value.copyWith(reminders: v)),
        ),
        if (value.reminders) ...[
          const SizedBox(height: 12),
          const _WeekdayHeading(),
          Wrap(
            spacing: 8,
            children: [
              for (final (index, label) in const [
                'Lunes',
                'Martes',
                'Miércoles',
                'Jueves',
                'Viernes',
                'Sábado',
                'Domingo',
              ].indexed)
                FilterChip(
                  label: Text(label),
                  selected: value.days.contains(index + 1),
                  onSelected: settings.busy
                      ? null
                      : (selected) {
                          final days = value.days.toSet();
                          selected
                              ? days.add(index + 1)
                              : days.remove(index + 1);
                          edit(value.copyWith(days: days.toList()..sort()));
                        },
                ),
            ],
          ),
          _TimeTile(
            label: 'Hora del recordatorio',
            time: value.reminderAt,
            enabled: !settings.busy,
            onChanged: (v) => edit(value.copyWith(reminderAt: v)),
          ),
        ],
        const Divider(height: 32),
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          title: const Text('Horario silencioso'),
          subtitle: const Text('Los avisos esperarán hasta que termine.'),
          value: value.quietFrom != null,
          onChanged: settings.busy
              ? null
              : (v) => edit(value.copyWith(quiet: v)),
        ),
        if (value.quietFrom != null) ...[
          _TimeTile(
            label: 'Desde',
            time: value.quietFrom!,
            enabled: !settings.busy,
            onChanged: (v) => edit(value.copyWith(quietFrom: v)),
          ),
          _TimeTile(
            label: 'Hasta',
            time: value.quietTo!,
            enabled: !settings.busy,
            onChanged: (v) => edit(value.copyWith(quietTo: v)),
          ),
        ],
        Text(
          'Horario del gimnasio: ${ref.watch(memberContextProvider).value?.gymTimezone ?? 'consulta con recepción'}.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 24),
        if (settings.message case final message?) ...[
          Semantics(liveRegion: true, child: Text(message)),
          const SizedBox(height: 16),
        ],
        if (!value.valid)
          const Padding(
            padding: EdgeInsets.only(bottom: 16),
            child: Text(
              'Elige al menos un día y dos horas distintas para el horario silencioso.',
            ),
          ),
        FilledButton.icon(
          onPressed: settings.busy || !value.valid
              ? null
              : () => notifier.save(requestPermission: value.enabled),
          icon: Icon(settings.busy ? Icons.hourglass_top : Icons.check),
          label: Text(settings.busy ? 'Guardando…' : 'Guardar preferencias'),
        ),
        const SizedBox(height: 16),
        const Text(
          'No se confirma ningún cambio sin respuesta del servidor. Puedes volver a esta pantalla para desactivarlas.',
        ),
      ],
    );
  }
}

class _WeekdayHeading extends StatelessWidget {
  const _WeekdayHeading();
  @override
  Widget build(BuildContext context) => const Text('Días de entrenamiento');
}

class _TimeTile extends StatelessWidget {
  const _TimeTile({
    required this.label,
    required this.time,
    required this.enabled,
    required this.onChanged,
  });
  final String label, time;
  final bool enabled;
  final ValueChanged<String> onChanged;
  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(label),
    trailing: Text(time),
    enabled: enabled,
    onTap: !enabled
        ? null
        : () async {
            final parts = time.split(':').map(int.parse).toList();
            final result = await showTimePicker(
              context: context,
              initialTime: TimeOfDay(hour: parts[0], minute: parts[1]),
              helpText: label,
              cancelText: 'Cancelar',
              confirmText: 'Aceptar',
              hourLabelText: 'Hora',
              minuteLabelText: 'Minutos',
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(alwaysUse24HourFormat: true),
                child: child!,
              ),
            );
            if (result == null || !context.mounted) return;
            onChanged(
              '${result.hour.toString().padLeft(2, '0')}:${result.minute.toString().padLeft(2, '0')}',
            );
          },
  );
}

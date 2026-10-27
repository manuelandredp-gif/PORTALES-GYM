import 'dart:async';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

class MachineAnimation {
  const MachineAnimation(
    this.title,
    this.file,
    this.primaryMuscles,
    this.secondaryMuscles,
  );
  final String title, file, primaryMuscles, secondaryMuscles;
  String get asset => 'assets/videos/machines/$file.mp4';
}

abstract final class MachineAnimationCatalog {
  static const byCode = <String, List<MachineAnimation>>{
    'PORTALES-001': [
      MachineAnimation(
        'Aperturas de pecho',
        'pectoral-fly',
        'Pectoral mayor',
        'Deltoides anterior',
      ),
      MachineAnimation(
        'Deltoides posterior',
        'reverse-fly',
        'Deltoides posterior',
        'Romboides y trapecio medio',
      ),
    ],
    'PORTALES-003': [
      MachineAnimation(
        'Press de hombros',
        'shoulder-press',
        'Deltoides anterior y medio',
        'Tríceps',
      ),
    ],
    'PORTALES-005': [
      MachineAnimation(
        'Abducción de cadera',
        'hip-abduction',
        'Glúteo medio',
        'Glúteo mayor y tensor de la fascia lata',
      ),
      MachineAnimation(
        'Aducción de cadera',
        'hip-adduction',
        'Aductores mayor, largo y corto',
        'Pectíneo',
      ),
    ],
    'PORTALES-006': [
      MachineAnimation(
        'Curl de bíceps',
        'biceps-curl',
        'Bíceps braquial',
        'Braquial',
      ),
    ],
  };
}

class MachineDemonstration extends StatefulWidget {
  const MachineDemonstration({super.key, required this.machineCode});
  final String machineCode;
  @override
  State<MachineDemonstration> createState() => _MachineDemonstrationState();
}

class _MachineDemonstrationState extends State<MachineDemonstration> {
  int _selected = 0;
  @override
  void didUpdateWidget(covariant MachineDemonstration oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.machineCode != widget.machineCode) _selected = 0;
  }

  @override
  Widget build(BuildContext context) {
    final clips = MachineAnimationCatalog.byCode[widget.machineCode];
    if (clips == null) {
      return const Text(
        'Demostración pendiente de confirmar el tipo de máquina.',
      );
    }
    final clip = clips[_selected];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (clips.length > 1)
          Wrap(
            spacing: 8,
            children: [
              for (var i = 0; i < clips.length; i++)
                ChoiceChip(
                  label: Text(clips[i].title),
                  selected: i == _selected,
                  onSelected: (_) => setState(() => _selected = i),
                ),
            ],
          ),
        Text(clip.title, style: Theme.of(context).textTheme.titleSmall),
        Text('Principal: ${clip.primaryMuscles}'),
        Text('También trabaja: ${clip.secondaryMuscles}'),
        const SizedBox(height: 8),
        MachineVideo(key: ValueKey(clip.asset), url: clip.asset),
        const Text(
          'Animación orientativa del movimiento. Comprueba los ajustes y seguros con tu entrenador.',
        ),
      ],
    );
  }
}

class MachineVideo extends StatefulWidget {
  const MachineVideo({super.key, required this.url});
  final String url;
  @override
  State<MachineVideo> createState() => _MachineVideoState();
}

class _MachineVideoState extends State<MachineVideo> {
  VideoPlayerController? _controller;
  bool _failed = false;
  int _request = 0;
  @override
  void initState() {
    super.initState();
    unawaited(_initialize());
  }

  @override
  void didUpdateWidget(covariant MachineVideo oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) unawaited(_initialize());
  }

  Future<void> _initialize() async {
    final request = ++_request;
    final previous = _controller;
    _controller = null;
    _failed = false;
    if (previous != null) await previous.dispose();
    if (!mounted || request != _request) return;
    final source = widget.url;
    final uri = Uri.tryParse(source);
    final local = MachineAnimationCatalog.byCode.values
        .expand((clips) => clips)
        .any((clip) => clip.asset == source);
    final remote =
        uri != null &&
        uri.scheme == 'https' &&
        uri.userInfo.isEmpty &&
        uri.path.toLowerCase().endsWith('.mp4');
    if (!local && !remote) {
      setState(() => _failed = true);
      return;
    }
    final controller = local
        ? VideoPlayerController.asset(source)
        : VideoPlayerController.networkUrl(uri!);
    _controller = controller;
    try {
      await controller.initialize();
      if (!mounted || request != _request) return;
      await controller.setLooping(true);
      if (local) await controller.setVolume(0);
      if (mounted && request == _request) setState(() {});
    } catch (_) {
      if (mounted && request == _request) setState(() => _failed = true);
    }
  }

  Future<void> _toggle() async {
    final controller = _controller;
    if (controller == null) return;
    if (controller.value.isPlaying) {
      await controller.pause();
    } else {
      await controller.play();
    }
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _request++;
    final controller = _controller;
    if (controller != null) unawaited(controller.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (_failed) return const Text('Demostración no disponible.');
    if (controller == null || !controller.value.isInitialized) {
      return const AspectRatio(
        aspectRatio: 1.5,
        child: Center(child: CircularProgressIndicator()),
      );
    }
    return Column(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: AspectRatio(
            aspectRatio: controller.value.aspectRatio,
            child: VideoPlayer(controller),
          ),
        ),
        IconButton(
          tooltip: controller.value.isPlaying
              ? 'Pausar'
              : 'Reproducir en bucle',
          onPressed: _toggle,
          icon: Icon(
            controller.value.isPlaying ? Icons.pause : Icons.play_arrow,
          ),
        ),
      ],
    );
  }
}

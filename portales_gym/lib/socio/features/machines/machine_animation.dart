import 'dart:async';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import 'machine_usage_guide.dart';
import 'machine_guide_catalog.dart';

class MachineAnimation {
  const MachineAnimation(
    this.title,
    this.file,
    this.primaryMuscles,
    this.secondaryMuscles,
  );
  final String title, file, primaryMuscles, secondaryMuscles;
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
  const MachineDemonstration({
    super.key,
    required this.machineCode,
    this.videoUrl,
  });
  final String machineCode;
  final String? videoUrl;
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
    final guide = MachineUsageGuide.byExercise[clip.file]!;
    final remote = widget.videoUrl;
    final asset = MachineMediaAssets.byExercise[clip.file];
    final video =
        clips.length == 1 && remote != null && MachineVideo.isSupported(remote)
        ? remote
        : asset;
    final bundled = video != null && MachineMediaAssets.contains(video);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Cómo usar esta máquina',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 12),
        if (video != null && (bundled || MachineVideo.isSupported(video))) ...[
          Text(
            bundled
                ? 'Demostración 3D de equipo equivalente'
                : 'Video publicado por el gimnasio',
          ),
          MachineVideo(key: ValueKey(video), url: video),
        ] else
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.ondemand_video_outlined),
                  SizedBox(height: 8),
                  Text('Video de demostración pendiente'),
                  Text(
                    'Pide al entrenador que te muestre los ajustes '
                    'y el movimiento antes de usar esta máquina.',
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 12),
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
        for (final section in [
          ('1. Prepara la máquina', guide.setup),
          ('2. Colócate', guide.posture),
          ('3. Haz el movimiento', guide.movement),
          ('Errores que debes evitar', guide.mistakes),
        ])
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    section.$1,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 8),
                  Text(section.$2),
                ],
              ),
            ),
          ),
        const Text(
          'Si sientes dolor, detén el ejercicio. Los ajustes y seguros '
          'de tu equipo deben confirmarse con el entrenador.',
        ),
      ],
    );
  }
}

class MachineVideo extends StatefulWidget {
  const MachineVideo({super.key, required this.url});
  final String url;
  static bool isSupported(String source) {
    final uri = Uri.tryParse(source);
    return uri != null &&
        uri.scheme == 'https' &&
        uri.host.isNotEmpty &&
        uri.userInfo.isEmpty &&
        uri.path.toLowerCase().endsWith('.mp4');
  }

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
    if (!MachineVideo.isSupported(source) &&
        !MachineMediaAssets.contains(source)) {
      setState(() => _failed = true);
      return;
    }
    final controller = MachineMediaAssets.contains(source)
        ? VideoPlayerController.asset(source)
        : VideoPlayerController.networkUrl(Uri.parse(source));
    _controller = controller;
    try {
      await controller.initialize();
      if (!mounted || request != _request) return;
      await controller.setLooping(false);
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
      if (controller.value.position >= controller.value.duration) {
        await controller.seekTo(Duration.zero);
      }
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
    return MachineTutorialPlayer(controller: controller, onToggle: _toggle);
  }
}

class MachineTutorialPlayer extends StatelessWidget {
  const MachineTutorialPlayer({
    super.key,
    required this.controller,
    required this.onToggle,
    this.fullscreen = false,
  });
  final VideoPlayerController controller;
  final Future<void> Function() onToggle;
  final bool fullscreen;

  static String _time(Duration duration) =>
      '${duration.inMinutes}:${(duration.inSeconds % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(
    BuildContext context,
  ) => ValueListenableBuilder<VideoPlayerValue>(
    valueListenable: controller,
    builder: (context, value, child) {
      final length = value.duration.inMilliseconds.toDouble();
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          child!,
          if (length > 0)
            Slider(
              semanticFormatterCallback: (position) =>
                  _time(Duration(milliseconds: position.round())),
              label: 'Posición del video',
              value: value.position.inMilliseconds.toDouble().clamp(0, length),
              max: length,
              onChanged: (position) =>
                  controller.seekTo(Duration(milliseconds: position.round())),
            ),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              IconButton(
                tooltip: value.isPlaying ? 'Pausar' : 'Reproducir',
                onPressed: onToggle,
                icon: Icon(value.isPlaying ? Icons.pause : Icons.play_arrow),
              ),
              IconButton(
                tooltip: 'Volver al inicio',
                onPressed: () => controller.seekTo(Duration.zero),
                icon: const Icon(Icons.replay),
              ),
              Text('${_time(value.position)} / ${_time(value.duration)}'),
              if (!fullscreen)
                IconButton(
                  tooltip: 'Ver en pantalla completa',
                  icon: const Icon(Icons.fullscreen),
                  onPressed: () => Navigator.of(context).push<void>(
                    MaterialPageRoute(
                      builder: (_) => Scaffold(
                        appBar: AppBar(title: const Text('Demostración')),
                        body: Center(
                          child: SingleChildScrollView(
                            child: MachineTutorialPlayer(
                              controller: controller,
                              onToggle: onToggle,
                              fullscreen: true,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      );
    },
    child: ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: AspectRatio(
        aspectRatio: controller.value.aspectRatio,
        child: VideoPlayer(controller),
      ),
    ),
  );
}

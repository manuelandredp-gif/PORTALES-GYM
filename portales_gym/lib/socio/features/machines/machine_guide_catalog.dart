/// Read-only educational inventory. It does not grant gym access or assert that
/// an item is operational; those checks still belong to the server.
class MachineGuideEntry {
  const MachineGuideEntry({
    required this.code,
    required this.name,
    required this.zone,
    required this.summary,
    required this.evidence,
    this.provisional = false,
  });
  final String code, name, zone, summary;
  final List<String> evidence;
  final bool provisional;
  String get photoAsset => 'assets/images/machines/$code-photo.webp';
  String get thumbnail => 'assets/images/machines/$code.webp';
}

abstract final class MachineGuideCatalog {
  static const entries = <MachineGuideEntry>[
    MachineGuideEntry(
      code: 'PORTALES-001',
      name: 'Aperturas de pecho y deltoides',
      zone: 'Pecho · Hombros',
      summary: 'Dos configuraciones: aperturas de pecho y aperturas inversas.',
      evidence: [
        'Placa REAR DELTOID / PECTORAL FLY',
        'Marca visible: Active Life',
      ],
    ),
    MachineGuideEntry(
      code: 'PORTALES-002',
      name: 'Sentadilla por palanca',
      zone: 'Piernas',
      summary: 'La estructura observada sugiere una sentadilla por palanca. Falta confirmar el tipo y sus seguros.',
      evidence: [
        'Apoyos de hombros y respaldo',
        'Plataforma para los pies',
        'Brazos de palanca y discos laterales',
      ],
      provisional: true,
    ),
    MachineGuideEntry(
      code: 'PORTALES-003',
      name: 'Press de hombros',
      zone: 'Hombros · Tríceps',
      summary:
          'Empuje hacia arriba con asiento, respaldo y trayectoria guiada.',
      evidence: ['Placa SHOULDER PRESS', 'Marca visible: Active Life'],
    ),
    MachineGuideEntry(
      code: 'PORTALES-004',
      name: 'Sentadilla Hack sobre guías',
      zone: 'Piernas',
      summary: 'El respaldo y los apoyos se encuentran entre guías inclinadas. Falta confirmar el tipo y sus seguros.',
      evidence: [
        'Guías inclinadas paralelas',
        'Plataforma inferior',
        'Respaldo y apoyos de hombros con discos',
      ],
      provisional: true,
    ),
    MachineGuideEntry(
      code: 'PORTALES-005',
      name: 'Abductores y aductores',
      zone: 'Cadera · Piernas',
      summary: 'Dos configuraciones: separar o juntar los muslos contra resistencia.',
      evidence: [
        'Placa HIP ABDUCTION / ADDUCTION',
        'Referencia visible de etiqueta: A0020',
      ],
    ),
    MachineGuideEntry(
      code: 'PORTALES-006',
      name: 'Curl de bíceps con apoyo',
      zone: 'Brazos',
      summary: 'Flexión de codos con los brazos apoyados sobre la almohadilla.',
      evidence: ['Placa BICEPS CURL', 'Referencia visible de etiqueta: A0006'],
    ),
  ];

  static MachineGuideEntry? byCode(String code) {
    for (final entry in entries) {
      if (entry.code == code) return entry;
    }
    return null;
  }
}

abstract final class MachineMediaAssets {
  static const byExercise = <String, String>{
    'pectoral-fly': 'assets/videos/machines/pectoral-fly.mp4',
    'reverse-fly': 'assets/videos/machines/reverse-fly.mp4',
    'shoulder-press': 'assets/videos/machines/shoulder-press.mp4',
    'hip-abduction': 'assets/videos/machines/hip-abduction.mp4',
    'hip-adduction': 'assets/videos/machines/hip-adduction.mp4',
    'biceps-curl': 'assets/videos/machines/biceps-curl.mp4',
  };
  static bool contains(String source) => byExercise.values.contains(source);
}

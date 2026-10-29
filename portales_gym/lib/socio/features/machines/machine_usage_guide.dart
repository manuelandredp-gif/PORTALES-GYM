class MachineUsageGuide {
  const MachineUsageGuide({
    required this.setup,
    required this.posture,
    required this.movement,
    required this.mistakes,
  });

  final String setup, posture, movement, mistakes;

  // Movement guidance for the photographed equipment types. Exact adjustment
  // controls depend on the machine; the gym must confirm them before filming.
  static const byExercise = <String, MachineUsageGuide>{
    'pectoral-fly': MachineUsageGuide(
      setup:
          'Con la máquina detenida, selecciona la carga y ajusta el asiento '
          'para que las empuñaduras queden aproximadamente a la altura del pecho. '
          'Pide al entrenador que te enseñe el ajuste de los brazos.',
      posture:
          'Apoya la espalda, deja los pies firmes en el suelo y sujeta '
          'las empuñaduras con los codos ligeramente flexionados.',
      movement:
          'Acerca los brazos por delante del pecho sin cambiar mucho '
          'la flexión de los codos. Regresa despacio hasta una apertura cómoda.',
      mistakes:
          'Evita separar la espalda del apoyo, encoger los hombros, '
          'abrir más de lo que puedes controlar o dejar caer las placas.',
    ),
    'reverse-fly': MachineUsageGuide(
      setup:
          'Pide al entrenador que configure los brazos para aperturas '
          'inversas. Ajusta el asiento para sujetar las empuñaduras '
          'aproximadamente a la altura de los hombros.',
      posture:
          'Siéntate mirando el apoyo, con el pecho apoyado y los pies '
          'firmes. Mantén una pequeña flexión en los codos.',
      movement:
          'Abre los brazos hacia los lados con control. Vuelve '
          'lentamente al inicio sin despegar el pecho del apoyo.',
      mistakes:
          'Evita impulsarte con el tronco, elevar los hombros '
          'o llevar los brazos hacia atrás más allá de un recorrido cómodo.',
    ),
    'shoulder-press': MachineUsageGuide(
      setup:
          'Con las placas en reposo, ajusta el asiento para que las '
          'empuñaduras queden aproximadamente a la altura de los hombros. '
          'Comprueba con el entrenador la posición del selector de carga.',
      posture:
          'Apoya la espalda y deja los pies firmes. Sujeta las '
          'empuñaduras con las muñecas alineadas con los antebrazos.',
      movement:
          'Empuja las empuñaduras hacia arriba de forma controlada, '
          'sin golpear el final del recorrido. Baja lentamente al inicio.',
      mistakes:
          'Evita arquear la zona lumbar para levantar el peso, '
          'adelantar la cabeza, doblar las muñecas o bajar con impulso.',
    ),
    'hip-abduction': MachineUsageGuide(
      setup:
          'Configura la máquina para abrir las piernas: los apoyos deben '
          'contactar con la parte exterior de los muslos, cerca de las rodillas. '
          'Pide ayuda para ajustar la apertura inicial y los seguros.',
      posture:
          'Siéntate con la espalda apoyada, los pies en sus soportes '
          'y las manos en las asas laterales.',
      movement:
          'Separa las piernas empujando los apoyos hacia fuera '
          'hasta una apertura cómoda. Regresa despacio, sin soltar la carga.',
      mistakes:
          'Evita balancear el tronco, forzar la apertura o usar '
          'la misma configuración de apoyos que para cerrar las piernas.',
    ),
    'hip-adduction': MachineUsageGuide(
      setup:
          'Configura la máquina para cerrar las piernas: los apoyos deben '
          'contactar con la parte interior de los muslos, cerca de las rodillas. '
          'El entrenador debe enseñarte a fijar una apertura inicial cómoda.',
      posture:
          'Apoya la espalda, coloca los pies en sus soportes '
          'y sujeta las asas laterales sin levantar la pelvis.',
      movement:
          'Acerca las piernas empujando los apoyos hacia dentro. '
          'Después vuelve lentamente a la apertura inicial.',
      mistakes:
          'Evita empezar con una apertura forzada, dar tirones '
          'o confundir los apoyos interiores con los de abducción.',
    ),
    'biceps-curl': MachineUsageGuide(
      setup:
          'Ajusta el asiento para apoyar los brazos sobre la almohadilla '
          'inclinada y alinear los codos con el eje de giro de la máquina. '
          'Comprueba la posición con el entrenador.',
      posture:
          'Mantén los brazos apoyados, los pies firmes y las muñecas '
          'alineadas. Sujeta las empuñaduras con las palmas hacia arriba.',
      movement:
          'Flexiona los codos para acercar las empuñaduras '
          'sin levantar los brazos del apoyo. Baja despacio hasta '
          'una extensión cómoda, sin forzar los codos.',
      mistakes:
          'Evita levantar los codos, impulsarte con la espalda '
          'o doblar las muñecas para terminar la repetición.',
    ),
  };
}

/**
 * Portales Gym 2026 - Catálogos y Datos Estáticos Desacoplados
 * Extraídos para mantener la capa de vista liviana y limpia.
 */
const PortalesGymData = {
  PANTRY: [
    ['Proteínas', ['Pollo', 'Huevos', 'Atún', 'Carne de res', 'Pescado', 'Queso fresco', 'Lentejas', 'Frejoles']],
    ['Carbohidratos', ['Arroz', 'Quinua', 'Camote', 'Avena', 'Papa', 'Fideos', 'Pan integral', 'Choclo']],
    ['Verduras', ['Tomate', 'Cebolla', 'Zanahoria', 'Brócoli', 'Espinaca', 'Palta', 'Limón', 'Ajo']],
    ['Lácteos', ['Yogur', 'Leche', 'Leche de almendras']],
    ['Despensa', ['Aceite de oliva', 'Maní', 'Canela', 'Sal y pimienta', 'Plátano', 'Manzana']]
  ],

  GOALS: [
    { k: 'grasa', t: 'Bajar grasa', d: 'Déficit moderado y fuerza para no perder músculo.', b: 'Verás la cintura antes que la balanza' },
    { k: 'musculo', t: 'Ganar músculo', d: 'Superávit controlado y más volumen de trabajo.', b: 'Más carga en la barra cada tres semanas' },
    { k: 'mantener', t: 'Recomposición', d: 'Calorías cerca del gasto, foco en calidad.', b: 'Mismo peso, otra forma' },
    { k: 'rendimiento', t: 'Rendimiento', d: 'Fuerza y potencia con menos volumen accesorio.', b: 'Levantar más, no pesar más' },
    { k: 'salud', t: 'Salud', d: 'Tres días, articulaciones cuidadas y hábito primero.', b: 'Llegar sin dolor al final del día' }
  ],

  ZONES: [
    { k: 'Pecho', x: 30, y: 34, w: 30, h: 18, r: 8 },
    { k: 'Espalda', x: 12, y: 34, w: 14, h: 26, r: 7 },
    { k: 'Hombros', x: 64, y: 34, w: 14, h: 26, r: 7 },
    { k: 'Brazos', x: 30, y: 54, w: 30, h: 14, r: 7 },
    { k: 'Core', x: 30, y: 70, w: 30, h: 20, r: 8 },
    { k: 'Piernas', x: 30, y: 94, w: 30, h: 56, r: 12 }
  ],

  STEPS_ALL: ['welcome', 'goal', 'body', 'trainMode', 'level', 'days', 'zones', 'limits', 'dietMode', 'pantry', 'food', 'summary', 'gen', 'result'],

  TPL: {
    'Push / Pull / Legs': [
      { day: 'Día 1', name: 'Push', list: [['Bench Press (Barbell)', 4, 8, 60], ['Seated Shoulder Press (Machine)', 3, 10, 35], ['Lateral Raise (Dumbbell)', 3, 14, 8], ['Triceps Rope Pushdown', 3, 12, 25]] },
      { day: 'Día 2', name: 'Pull', list: [['Lat Pulldown (Cable)', 4, 10, 50], ['Seated Cable Row - Bar Grip', 4, 10, 55], ['Bent Over Row (Dumbbell)', 3, 12, 22], ['Hammer Curl (Dumbbell)', 3, 12, 12]] },
      { day: 'Día 3', name: 'Legs', list: [['Squat (Barbell)', 4, 8, 80], ['Romanian Deadlift (Barbell)', 3, 10, 70], ['Leg Extension (Machine)', 3, 12, 45], ['Calf Press (Machine)', 4, 15, 90]] }
    ],
    'Torso / Pierna': [
      { day: 'Día 1', name: 'Torso', list: [['Bench Press (Barbell)', 4, 8, 60], ['Lat Pulldown (Cable)', 4, 10, 50], ['Seated Shoulder Press (Machine)', 3, 10, 35], ['Bicep Curl (Dumbbell)', 3, 12, 12]] },
      { day: 'Día 2', name: 'Pierna', list: [['Leg Press (Machine)', 4, 10, 120], ['Seated Leg Curl (Machine)', 3, 12, 40], ['Hip Thrust (Barbell)', 3, 10, 70], ['Standing Calf Raise (Machine)', 4, 15, 60]] }
    ],
    'Cuerpo completo': [
      { day: 'Día 1', name: 'Completo A', list: [['Leg Press (Machine)', 3, 12, 90], ['Chest Press (Machine)', 3, 12, 30], ['Lat Pulldown (Cable)', 3, 12, 40], ['Plank', 3, 30, 0]] },
      { day: 'Día 2', name: 'Completo B', list: [['Goblet Squat', 3, 10, 16], ['Overhead Press (Dumbbell)', 3, 10, 12], ['Seated Cable Row - Bar Grip', 3, 12, 45], ['Cable Crunch', 3, 15, 15]] }
    ]
  },

  FOODS: [
    ['Pechuga de pollo', '150 g', 248, 47, 0, 5],
    ['Huevo', '1 unidad', 78, 6, 1, 5],
    ['Arroz cocido', '1 taza', 205, 4, 45, 0],
    ['Quinua cocida', '1 taza', 222, 8, 39, 4],
    ['Atún en agua', '1 lata', 128, 29, 0, 1],
    ['Palta', 'media', 160, 2, 9, 15],
    ['Plátano', '1 unidad', 105, 1, 27, 0],
    ['Yogur griego', '200 g', 130, 20, 8, 3],
    ['Lentejas cocidas', '1 taza', 230, 18, 40, 1],
    ['Pan integral', '2 rebanadas', 160, 8, 28, 2],
    ['Camote horneado', '200 g', 180, 4, 41, 0],
    ['Maní tostado', '30 g', 170, 7, 6, 14],
    ['Queso fresco', '80 g', 200, 14, 3, 15],
    ['Avena', '60 g', 228, 8, 40, 4]
  ],

  PRS: {
    diego: [
      ['Leg Press (Machine)', '145 kg × 10', '28 ago'],
      ['Bench Press (Barbell)', '65 kg × 8', '21 ago'],
      ['Romanian Deadlift (Barbell)', '80 kg × 10', '15 ago'],
      ['Lat Pulldown (Cable)', '55 kg × 10', '4 sep']
    ],
    rosa: [
      ['Hip Thrust (Barbell)', '45 kg × 12', '30 ago'],
      ['Leg Press (Machine)', '45 kg × 12', '2 sep'],
      ['Chest Press (Machine)', '22.5 kg × 12', '26 ago'],
      ['Lat Pulldown (Cable)', '27.5 kg × 12', '4 sep']
    ]
  },

  RPE: ['Fácil', 'Justo', 'Al límite'],

  AVISOS: [
    { id: 'a1', tipo: 'evento', t: 'Reto de sentadilla · sábado 13', d: 'Competencia interna por categorías de peso. Tres intentos por persona, jueces de la casa y premio en membresía para el primero de cada categoría.', cuando: 'Sábado 13 de septiembre · 10:00', lugar: 'Zona de peso libre', cupos: 40, tomados: 27, fecha: 'hace 2 horas', nuevo: 1 },
    { id: 'a2', tipo: 'horario', t: 'Cierre por mantenimiento el domingo', d: 'El domingo 7 cerramos de 6:00 a 12:00 para el mantenimiento anual de máquinas de cardio. Abrimos normal desde el mediodía.', cuando: 'Domingo 7 · 6:00 a 12:00', lugar: 'Todo el local', cupos: 0, tomados: 0, fecha: 'ayer', nuevo: 1 },
    { id: 'a3', tipo: 'evento', t: 'Clase abierta de movilidad', d: 'Sesión gratuita de 40 minutos para socios y un invitado. Trae ropa cómoda; las colchonetas las ponemos nosotros.', cuando: 'Miércoles 10 · 20:00', lugar: 'Sala 2', cupos: 25, tomados: 25, fecha: 'hace 2 días', nuevo: 0 },
    { id: 'a4', tipo: 'promo', t: 'Trae un amigo esta semana', d: 'Del 8 al 14, cada socio puede traer a una persona sin costo un día. Se registra en recepción con tu número de socio.', cuando: 'Del 8 al 14 de septiembre', lugar: 'Recepción', cupos: 0, tomados: 0, fecha: 'hace 3 días', nuevo: 0 },
    { id: 'a5', tipo: 'aviso', t: 'Nueva prensa de piernas en sala', d: 'Reemplazamos la prensa 14. Ya tiene su QR pegado, así que puedes escanearla para ver el ajuste correcto del asiento.', cuando: 'Desde hoy', lugar: 'Zona de piernas', cupos: 0, tomados: 0, fecha: 'hace 4 días', nuevo: 0 }
  ],

  CLASSES: [
    ['06:30', 'Funcional', 'Luis Vargas', 20, 14, 45],
    ['08:00', 'Spinning', 'Mia Quispe', 16, 16, 50],
    ['12:30', 'Full body express', 'Luis Vargas', 18, 6, 30],
    ['18:00', 'HIIT', 'Mia Quispe', 22, 21, 45],
    ['19:00', 'Fuerza guiada', 'Luis Vargas', 14, 9, 60],
    ['20:00', 'Movilidad', 'Ana Loayza', 20, 4, 40]
  ],

  LEADERS: [
    ['Marco Aguilar', 18, 0],
    ['Diego Mamani', 16, 1],
    ['Carlos Chávez', 15, 0],
    ['Rosa Ticona', 12, 0],
    ['Julio Ayca', 11, 0]
  ],

  PLANS: [
    ['Congelar un mes', 'Por viaje o lesión. Se recorre la fecha de vencimiento.', 'Sin costo'],
    ['Pasar a trimestral', 'Tres meses pagando dos y medio.', 'S/ 245'],
    ['Sumar un familiar', 'Segundo carné al 60 % del precio.', 'S/ 58 / mes']
  ],

  SUBS: {
    'Pechuga de pollo': [['Filete de pescado', '200 g', 'casi el mismo perfil'], ['Carne de res magra', '180 g', 'más hierro, algo más de grasa'], ['Huevos', '4 unidades', 'más barato'], ['Pavo', '200 g', 'igual de magro']],
    'Huevos': [['Queso fresco', '120 g', 'misma proteína'], ['Atún en agua', '1 lata', 'más proteína, menos grasa'], ['Yogur griego', '250 g', 'más rápido']],
    'Arroz': [['Quinua', '90 g', 'más proteína'], ['Camote', '250 g', 'más fibra'], ['Fideos integrales', '90 g', 'igual de práctico']],
    'Lentejas': [['Frejoles', '150 g', 'muy parecido'], ['Garbanzos', '150 g', 'un poco más de grasa'], ['Quinua', '100 g', 'proteína completa']],
    'Avena': [['Pan integral', '3 rebanadas', 'mismos carbos'], ['Plátano y maní', '1 y 20 g', 'sin cocinar']],
    'Yogur griego': [['Yogur natural', '250 g', 'más económico'], ['Queso fresco', '100 g', 'misma proteína']],
    'Quinua': [['Arroz integral', '100 g', 'más barato'], ['Camote', '250 g', 'más fibra']],
    'Queso fresco': [['Huevos', '3 unidades', 'misma proteína'], ['Yogur griego', '250 g', 'menos grasa']]
  },

  SPARKS: [[6,90,3,'5.2s','0s'],[14,97,2,'6.4s','.8s'],[23,92,4,'4.6s','1.6s'],[31,99,2,'7.1s','.4s'],[39,93,3,'5.8s','2.3s'],[47,98,2,'6.9s','1.1s'],[55,91,4,'4.9s','3.1s'],[63,96,2,'6.2s','.2s'],[71,93,3,'5.5s','2.7s'],[79,99,2,'7.4s','1.9s'],[87,94,3,'5.1s','.6s'],[94,97,2,'6.6s','3.4s']]
    .map(([x,y,s,dur,delay]) => ({ x, y, s, dur, delay })),

  LOADS: {
    diego: [110, 115, 120, 125, 130, 130, 135, 140],
    rosa: [30, 32.5, 35, 37.5, 40, 45]
  },

  PROF: {
    diego: {
      name: 'Diego', full: 'Diego Mamani Quispe', edad: 29, peso: 84.5, talla: 172,
      goal: 'Bajar grasa', nivel: 'Intermedio', dias: 4, kcal: 2010, p: 170, c: 180, g: 62,
      note: 'Intermedio · 4 días · prioriza espalda · molestia leve de rodilla',
      pantry: ['Pollo', 'Huevos', 'Arroz', 'Avena', 'Palta', 'Lentejas'],
      week: [
        { day: 'Lunes', name: 'Torso A', list: [
          { n: 'Bench Press (Barbell)', m: 'Pecho', s: 4, r: 8, kg: 62.5, d: 90 },
          { n: 'Lat Pulldown (Cable)', m: 'Espalda', s: 4, r: 10, kg: 50, d: 75, why: 'Por tu prioridad de espalda' },
          { n: 'Seated Cable Row - Bar Grip', m: 'Espalda', s: 4, r: 10, kg: 55, d: 75, why: 'Segundo jalón semanal por la misma prioridad' },
          { n: 'Seated Shoulder Press (Machine)', m: 'Hombro', s: 3, r: 10, kg: 35, d: 60 },
          { n: 'Triceps Rope Pushdown', m: 'Tríceps', s: 3, r: 12, kg: 25, d: 45 }
        ] },
        { day: 'Martes', name: 'Pierna A', list: [
          { n: 'Leg Press (Machine)', m: 'Cuádriceps', s: 4, r: 10, kg: 140, d: 90, why: 'Sustituye a la sentadilla por tu molestia de rodilla' },
          { n: 'Romanian Deadlift (Barbell)', m: 'Isquiotibiales', s: 4, r: 10, kg: 75, d: 90 },
          { n: 'Seated Leg Curl (Machine)', m: 'Isquiotibiales', s: 3, r: 12, kg: 40, d: 60 },
          { n: 'Calf Press (Machine)', m: 'Gemelos', s: 4, r: 15, kg: 90, d: 45, why: 'En prensa, sin impacto en la rodilla' }
        ] },
        { day: 'Jueves', name: 'Torso B', list: [
          { n: 'Incline Bench Press (Barbell)', m: 'Pecho', s: 4, r: 8, kg: 50, d: 90 },
          { n: 'Pull Up (Assisted)', m: 'Espalda', s: 4, r: 8, kg: 25, d: 75, why: 'Por tu prioridad de espalda' },
          { n: 'Bent Over Row (Dumbbell)', m: 'Espalda', s: 3, r: 12, kg: 22, d: 60 },
          { n: 'Lateral Raise (Dumbbell)', m: 'Hombro', s: 3, r: 14, kg: 8, d: 45 },
          { n: 'Hammer Curl (Dumbbell)', m: 'Bíceps', s: 3, r: 12, kg: 12, d: 45 }
        ] },
        { day: 'Viernes', name: 'Pierna B', list: [
          { n: 'Hip Thrust (Barbell)', m: 'Glúteos', s: 4, r: 10, kg: 80, d: 90 },
          { n: 'Leg Extension (Machine)', m: 'Cuádriceps', s: 3, r: 12, kg: 45, d: 60, why: 'Rango parcial para no forzar la rodilla' },
          { n: 'Good Morning (Barbell)', m: 'Isquiotibiales', s: 3, r: 10, kg: 40, d: 75, why: 'Reemplaza la sentadilla búlgara, que te molesta' },
          { n: 'Standing Calf Raise (Machine)', m: 'Gemelos', s: 4, r: 15, kg: 60, d: 45 }
        ] }
      ],
      meals: [
        { slot: 'Desayuno', hora: '7:00', name: 'Avena con plátano y huevos revueltos', kcal: 520, p: 40, c: 58, g: 14, min: 12, port: 1, dif: 'Fácil', img: 'uploads/meal_desayuno.jpg',
          ing: [['Avena', '80 g', 1], ['Huevos', '3 unidades', 1], ['Plátano', '1 unidad', 0], ['Leche', '200 ml', 0], ['Canela', '1 pizca', 0]],
          steps: [['Hierve la leche con la avena a fuego bajo, moviendo.', 300], ['Corta el plátano en rodajas y mézclalo con la avena.', 0], ['Bate los huevos con sal y cuájalos a fuego bajo.', 180], ['Sirve la avena con la canela y los huevos aparte.', 0]] },
        { slot: 'Almuerzo', hora: '13:00', name: 'Pollo a la plancha con arroz y ensalada criolla', kcal: 700, p: 62, c: 72, g: 18, min: 25, port: 1, dif: 'Fácil', img: 'uploads/meal_almuerzo.jpg',
          ing: [['Pechuga de pollo', '200 g', 1], ['Arroz', '100 g en crudo', 1], ['Cebolla', 'media', 0], ['Tomate', '1 unidad', 0], ['Limón', '1 unidad', 0]],
          steps: [['Sazona la pechuga con sal, pimienta y limón.', 0], ['Cocina el arroz con el doble de agua.', 900], ['Plancha la pechuga 6 minutos por lado.', 360], ['Corta la cebolla en pluma y remójala en agua con limón.', 300], ['Mezcla cebolla, tomate y limón. Sirve todo junto.', 0]] },
        { slot: 'Snack', hora: '17:00', name: 'Yogur griego con maní', kcal: 250, p: 24, c: 16, g: 10, min: 2, port: 1, dif: 'Fácil', img: 'uploads/meal_snack.jpg',
          ing: [['Yogur griego', '200 g', 0], ['Maní tostado', '20 g', 0]],
          steps: [['Sirve el yogur en un tazón.', 0], ['Machaca el maní por encima.', 0]] },
        { slot: 'Cena', hora: '20:30', name: 'Lentejas guisadas con arroz', kcal: 540, p: 44, c: 34, g: 20, min: 35, port: 2, dif: 'Media', img: 'uploads/meal_cena.jpg',
          ing: [['Lentejas', '150 g', 1], ['Arroz', '80 g en crudo', 1], ['Zanahoria', '1 unidad', 0], ['Cebolla', 'media', 0], ['Ajo', '2 dientes', 0]],
          steps: [['Remoja las lentejas mientras picas todo.', 1800], ['Sofríe cebolla y ajo hasta que doren.', 240], ['Agrega lentejas, zanahoria y agua. Cocina tapado.', 1500], ['Cocina el arroz aparte y sirve.', 900]] }
      ]
    },
    rosa: {
      name: 'Rosa', full: 'Rosa Ticona Flores', edad: 34, peso: 61, talla: 158,
      goal: 'Ganar músculo', nivel: 'Principiante', dias: 3, kcal: 1950, p: 110, c: 267, g: 49,
      note: 'Principiante · 3 días · vegetariana · prioriza glúteos',
      pantry: ['Lentejas', 'Quinua', 'Huevos', 'Queso fresco', 'Yogur', 'Plátano'],
      week: [
        { day: 'Lunes', name: 'Cuerpo completo A', list: [
          { n: 'Leg Press (Machine)', m: 'Cuádriceps', s: 3, r: 12, kg: 45, d: 90, why: 'Empezamos en máquina para que aprendas el patrón' },
          { n: 'Chest Press (Machine)', m: 'Pecho', s: 3, r: 12, kg: 20, d: 75, why: 'Recorrido guiado, más seguro sin experiencia' },
          { n: 'Lat Pulldown (Cable)', m: 'Espalda', s: 3, r: 12, kg: 25, d: 75 },
          { n: 'Seated Shoulder Press (Machine)', m: 'Hombro', s: 2, r: 12, kg: 12, d: 60 },
          { n: 'Plank', m: 'Core', s: 3, r: 30, kg: 0, d: 45, why: 'Isométrico, sin carga externa' }
        ] },
        { day: 'Miércoles', name: 'Cuerpo completo B', list: [
          { n: 'Goblet Squat', m: 'Cuádriceps', s: 3, r: 10, kg: 12, d: 90 },
          { n: 'Hip Thrust (Barbell)', m: 'Glúteos', s: 3, r: 12, kg: 40, d: 90, why: 'Por tu prioridad de glúteos' },
          { n: 'Chest Supported Incline Row (Dumbbell)', m: 'Espalda', s: 3, r: 12, kg: 8, d: 60 },
          { n: 'Seated Leg Curl (Machine)', m: 'Isquiotibiales', s: 3, r: 12, kg: 20, d: 60 },
          { n: 'Cable Crunch', m: 'Core', s: 3, r: 15, kg: 15, d: 45 }
        ] },
        { day: 'Viernes', name: 'Cuerpo completo C', list: [
          { n: 'Leg Extension (Machine)', m: 'Cuádriceps', s: 3, r: 12, kg: 25, d: 60 },
          { n: 'Hip Thrust (Barbell)', m: 'Glúteos', s: 3, r: 12, kg: 40, d: 90, why: 'Segunda dosis semanal de glúteo' },
          { n: 'Seated Cable Row - Bar Grip', m: 'Espalda', s: 3, r: 12, kg: 25, d: 60 },
          { n: 'Calf Press (Machine)', m: 'Gemelos', s: 3, r: 15, kg: 50, d: 45 },
          { n: 'Plank', m: 'Core', s: 3, r: 30, kg: 0, d: 45 }
        ] }
      ],
      meals: [
        { slot: 'Desayuno', hora: '7:30', name: 'Avena con plátano y yogur', kcal: 470, p: 22, c: 72, g: 10, min: 8, port: 1, dif: 'Fácil', img: 'uploads/meal_desayuno.jpg',
          ing: [['Yogur', '200 g', 1], ['Plátano', '1 unidad', 1], ['Avena', '70 g', 0], ['Maní', '15 g', 0]],
          steps: [['Mezcla la avena con el yogur y deja reposar.', 600], ['Agrega el plátano en rodajas y el maní.', 0]] },
        { slot: 'Almuerzo', hora: '13:00', name: 'Quinua con queso fresco y palta', kcal: 600, p: 30, c: 80, g: 18, min: 25, port: 1, dif: 'Fácil', img: 'uploads/meal_almuerzo.jpg',
          ing: [['Quinua', '120 g en crudo', 1], ['Queso fresco', '120 g', 1], ['Palta', 'media', 0], ['Tomate', '1 unidad', 0]],
          steps: [['Lava bien la quinua y cocínala con el doble de agua.', 900], ['Corta el queso y el tomate en cubos.', 0], ['Mezcla todo y corona con la palta.', 0]] },
        { slot: 'Snack', hora: '17:30', name: 'Plátano con maní', kcal: 280, p: 10, c: 42, g: 9, min: 2, port: 1, dif: 'Fácil', img: 'uploads/meal_snack.jpg',
          ing: [['Plátano', '1 unidad', 1], ['Maní tostado', '25 g', 0]],
          steps: [['Corta el plátano y acompáñalo con el maní.', 0]] },
        { slot: 'Cena', hora: '20:00', name: 'Lentejas guisadas con huevo', kcal: 600, p: 48, c: 73, g: 12, min: 35, port: 2, dif: 'Media', img: 'uploads/meal_cena.jpg',
          ing: [['Lentejas', '160 g', 1], ['Huevos', '2 unidades', 1], ['Zanahoria', '1 unidad', 0], ['Cebolla', 'media', 0]],
          steps: [['Remoja las lentejas mientras picas la verdura.', 1800], ['Sofríe cebolla y zanahoria.', 240], ['Agrega lentejas y agua, cocina tapado.', 1500], ['Sirve con los huevos cocidos encima.', 480]] }
      ]
    }
  },

  ALT: {
    'Cuádriceps': [['Hack Squat (Machine)', 'Mismo patrón, más apoyo lumbar'], ['Belt Squat (Machine)', 'Sin carga en la columna'], ['Goblet Squat', 'Si no hay máquina libre']],
    'Pecho': [['Chest Press (Machine)', 'Recorrido guiado'], ['Incline Bench Press (Dumbbell)', 'Más rango, menos carga'], ['Push Up', 'Sin equipo']],
    'Espalda': [['Seated Cable Row - Bar Wide Grip', 'Agarre ancho'], ['Bent Over Row (Dumbbell)', 'Un lado a la vez'], ['Straight Arm Lat Pulldown (Cable)', 'Si el jalón está ocupado']],
    'Isquiotibiales': [['Lying Leg Curl (Machine)', 'Otra máquina, mismo músculo'], ['Good Morning (Barbell)', 'Bisagra con barra'], ['Single Leg Romanian Deadlift (Dumbbell)', 'Menos carga, más control']],
    'Glúteos': [['Glute Bridge', 'Sin barra'], ['Cable Pull Through', 'Bisagra con polea'], ['Step Up', 'Una pierna a la vez']],
    'Hombro': [['Overhead Press (Dumbbell)', 'Libre en vez de máquina'], ['Arnold Press (Dumbbell)', 'Más rango'], ['Lateral Raise (Cable)', 'Tensión constante']],
    'Tríceps': [['Overhead Triceps Extension (Cable)', 'Porción larga'], ['Triceps Dip (Assisted)', 'Peso corporal asistido'], ['Bench Press - Close Grip (Barbell)', 'Si las poleas están llenas']],
    'Bíceps': [['Preacher Curl (Machine)', 'Codo fijo'], ['Seated Incline Curl (Dumbbell)', 'Estira el bíceps'], ['Bicep Curl (Cable)', 'Tensión constante']],
    'Gemelos': [['Seated Calf Raise', 'Rodilla flexionada'], ['Standing Calf Raise (Dumbbell)', 'Sin máquina'], ['Single Leg Standing Calf Raise', 'Una pierna']],
    'Core': [['Cable Crunch', 'Con carga progresiva'], ['Hanging Leg Raise', 'Colgado de la barra'], ['Lying Leg Raise', 'En el suelo']]
  },

  CATALOG: ['Bench Press (Barbell)', 'Chest Press (Machine)', 'Incline Bench Press (Barbell)', 'Push Up', 'Lat Pulldown (Cable)', 'Pull Up (Assisted)', 'Seated Cable Row - Bar Grip', 'Bent Over Row (Dumbbell)', 'Seated Shoulder Press (Machine)', 'Lateral Raise (Dumbbell)', 'Overhead Press (Dumbbell)', 'Leg Press (Machine)', 'Squat (Barbell)', 'Goblet Squat', 'Leg Extension (Machine)', 'Seated Leg Curl (Machine)', 'Romanian Deadlift (Barbell)', 'Hip Thrust (Barbell)', 'Calf Press (Machine)', 'Standing Calf Raise (Machine)', 'Bicep Curl (Dumbbell)', 'Hammer Curl (Dumbbell)', 'Triceps Rope Pushdown', 'Cable Crunch', 'Plank', 'Hanging Leg Raise'],

  MSTEPS: [
    'Ajusta el respaldo para que la rodilla quede cerca de 90° al apoyar los pies.',
    'Pies al ancho de los hombros, talón completo sobre la plataforma.',
    'Baja controlado sin que la cadera se despegue del asiento.',
    'Exhala al empujar y deja la rodilla casi extendida, nunca bloqueada.'
  ],

  MERR: [
    'Bloquear las rodillas de golpe arriba.',
    'Levantar la cadera del asiento al bajar.',
    'Empujar con la punta del pie y despegar el talón.'
  ]
};

if (typeof window !== 'undefined') {
  window.PortalesGymData = PortalesGymData;
}
if (typeof module !== 'undefined' && module.exports) {
  module.exports = PortalesGymData;
}

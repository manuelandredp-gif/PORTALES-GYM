"""200 preparaciones originales; las 50 identidades anteriores se conservan.

Los gramos son de porción comestible, en el estado de la ficha INS. Agua de
cocción no aporta energía; no se permiten aceites/aderezos implícitos.
"""

FRUITS = [('fresas', 'C18', 140), ('manzana', 'C42', 140),
          ('mango', 'C41', 130), ('papaya', 'C59', 180),
          ('piña', 'C69', 140), ('durazno', 'C7', 140),
          ('mandarina', 'C40', 160), ('naranja', 'C48', 160)]
PROTEINS = [('Pollo', 'F26', 150), ('Pavo', 'F25', 140),
            ('Res', 'F35', 150), ('Bonito', 'E29', 160),
            ('Huevo', 'J3', 150), ('Lentejas', 'T53', 240),
            ('Garbanzos', 'T43', 200)]


def protein_step(code):
    if code in ('F26', 'F25'):
        return ('Pesa la carne cruda, sin huesos ni piel; corta en tiras y cocina '
                'en sartén antiadherente con un poco de agua hasta que el centro '
                'alcance 74 °C, comprobado con termómetro. No laves la carne cruda.')
    if code == 'F35':
        return ('Pesa la pulpa de res cruda y sin huesos. Cocina el corte entero '
                'hasta 63 °C en el centro, deja reposar 3 minutos y corta en tiras; '
                'no sustituyas por carne molida en esta preparación.')
    if code == 'E29':
        return ('Pesa el filete de bonito crudo, sin piel ni espinas. Cocínalo en '
                'sartén antiadherente con unas cucharadas de agua hasta 63 °C '
                'en el centro y desmenúzalo; no lo sirvas crudo.')
    if code == 'J3':
        return ('Utiliza huevos sancochados, con clara y yema firmes. Pélalos '
                'y pesa la parte comestible ya cocida antes de cortarlos.')
    if code in ('T43', 'T53'):
        return ('Utiliza las legumbres completamente cocidas, sin aceite ni '
                'aderezo. Escúrrelas y pesa la cantidad cocida indicada.')
    if code == 'F82':
        return ('Utiliza pechuga de pollo sancochada sin piel ni sal, pesa ya '
                'cocida y desmenuza con utensilios limpios.')
    return 'Usa queso fresco pasteurizado; pesa y corta, conservándolo refrigerado.'


START = ('Pesa todos los ingredientes en gramos de porción comestible, sin '
         'cáscaras, pepas ni huesos, respetando el estado crudo/cocido indicado. '
         'Lava frutas y verduras bajo agua corriente antes de cortarlas.')
END = ('Sirve toda la preparación como una porción. Usa únicamente el aceite '
       'y aderezo pesados de la lista; no añadas mantequilla, azúcar ni salsas '
       'adicionales. El agua de cocción no aporta calorías.')


def expand(recipe):
    # 40 desayunos: cinco técnicas diferentes y ocho frutas.
    for name, code, grams in FRUITS:
        forms = [
            (f'Porridge de fresas y almendras' if code == 'C18' else
             f'Porridge de {name} y almendras',
             [('A7', 50), ('G11', 180), (code, grams), ('D10', 15)],
             ['Vierte la leche en una olla y añade la avena pesada en seco. '
              'Cocina a fuego bajo 6–8 minutos, removiendo; agrega agua si se espesa.',
              f'Corta {name} en trozos y las almendras en láminas. '
              'Colócalas sobre la avena tibia y sirve sin endulzar.'], 15),
            (f'Avena fría de {name} y nueces',
             [('A7', 40), ('G20', 200), (code, grams), ('D22', 12)],
             ['Cocina la avena seca con 120 ml de agua durante 6–8 minutos. '
              'Deja enfriar y mezcla con yogur natural pasteurizado.',
              f'Corta {name}, pica las nueces e incorpóralas al bol. '
              'Sirve frío; refrigera si no se consume inmediatamente.'], 20),
            (f'Quinua cremosa con {name} y maní',
             [('A53', 180), ('G11', 150), (code, grams), ('D16', 15)],
             ['Pesa la quinua ya cocida sin aceite ni sal. Caliéntala con '
              'la leche a fuego bajo durante 4 minutos, sin hervir en exceso.',
              f'Corta {name} y añade junto con el maní tostado sin azúcar. '
              'Sirve en un bol con todo el líquido.'], 10),
            (f'Batido de {name}, yogur y avena',
             [('A7', 30), ('G20', 220), (code, grams), ('D10', 10)],
             ['Cocina la avena seca en 100 ml de agua 6–8 minutos y deja enfriar.',
              f'Licúa {name}, la avena enfriada y el yogur pasteurizado '
              'hasta que no haya grumos; añade agua para ajustar la textura.',
              'Vierte sin colar, incorpora las almendras finamente picadas '
              'y bebe toda la porción.'], 15),
            (f'Bol de quinua, queso y {name}',
             [('A53', 170), ('G14', 50), (code, grams), ('D22', 10)],
             ['Pesa la quinua ya cocida, sin aceite ni sal, y deja enfriar.',
              f'Corta {name} y queso fresco pasteurizado en cubos. '
              'Mezcla con quinua y nueces picadas; sirve fresco.'], 10),
        ]
        for title, items, steps, minutes in forms:
            recipe(title, ['desayuno'], items, [START] + steps + [END], minutes)

    # 70 platos: no son cambios de tamaño; cada formato cambia la preparación.
    formats = [
        ('en arroz con pimiento', [('A2', 180), ('B69', 100), ('B29', 40)],
         ['Pica cebolla y pimiento, cocina 5 minutos con la mitad del aceite '
          'medido y dos cucharadas de agua.',
          'Añade arroz ya cocido, la proteína preparada y el resto del aceite; '
          'remueve 3 minutos a fuego medio hasta que esté caliente.']),
        ('con quinua y espinaca al ajo', [('A53', 200), ('B44', 90), ('B79', 90)],
         ['Cocina ajo picado con el aceite medido y una cucharada de agua '
          'durante un minuto. Añade espinaca cruda pesada y tomate en cubos.',
          'Cuando las hojas se ablanden, incorpora quinua cocida y la proteína. '
          'Calienta 3 minutos y sirve con todo el jugo de la sartén.']),
        ('con yuca y ensalada cítrica', [('U37', 180), ('B79', 100), ('B53', 70), ('C34', 15)],
         ['Pesa la yuca ya sancochada y sin fibra central. Caliéntala al vapor '
          '3 minutos; no la frías.',
          'Mezcla tomate y lechuga cortados con aceite, limón y ajo medidos. '
          'Sirve al lado de la yuca y la proteína preparada.']),
        ('en guiso de zapallo y arroz', [('B89', 180), ('A2', 150), ('B29', 40)],
         ['Pesa el zapallo pelado crudo y córtalo en cubos de 2 cm. Cocina '
          'cebolla y ajo con todo el aceite medido durante 2 minutos.',
          'Añade zapallo y 120 ml de agua; tapa y cocina 12–15 minutos '
          'hasta ablandar. Incorpora la proteína preparada y sirve con arroz cocido.']),
        ('en zapallito relleno', [('B87', 220), ('A53', 140), ('B79', 80), ('B29', 30)],
         ['Corta el zapallito italiano a lo largo y vacía el centro con una '
          'cuchara; conserva la pulpa. Hornea las mitades a 180 °C 12 minutos.',
          'Cocina la pulpa, cebolla, tomate y ajo con el aceite medido 5 minutos. '
          'Mezcla con quinua cocida y proteína preparada, rellena y hornea 8 minutos.']),
        ('con mote de trigo en salsa de tomate', [('A67', 200), ('B79', 150), ('B29', 40), ('B14', 5)],
         ['Pesa el mote de trigo pelado ya cocido y escurrido, sin aceite.',
          'Cocina cebolla y ajo con el aceite medido 2 minutos; añade tomate '
          'picado y 50 ml de agua. Cocina 8 minutos y machaca para formar salsa.',
          'Añade mote de trigo, proteína preparada y albahaca picada. '
          'Mezcla y calienta 2 minutos, sin añadir queso.']),
        ('con papa al horno y vainitas', [('U18', 180), ('B133', 100), ('C34', 12)],
         ['Pesa papa amarilla pelada cruda, corta en gajos y mezcla con todo '
          'el aceite y ajo medidos. Hornea a 200 °C 25–30 minutos, volteando a mitad.',
          'Pesa las vainitas ya sancochadas; calienta al vapor y rocía con '
          'el limón medido. Sirve con las papas y la proteína preparada.']),
        ('en bol de lentejas y pimiento verde', [('T53', 180), ('B116', 90), ('B79', 90)],
         ['Pesa lentejas ya cocidas y escurridas. Corta pimiento verde y tomate '
          'en cubos y cocínalos con ajo y el aceite medido 5 minutos.',
          'Añade lentejas y la proteína preparada, mezcla y calienta 3 minutos. '
          'Si la proteína también es lenteja, usa la suma total indicada en la lista.']),
        ('con garbanzos, palta y limón', [('T43', 160), ('C55', 60), ('B79', 90), ('C34', 15)],
         ['Pesa garbanzos ya cocidos y escurridos. Corta palta y tomate '
          'y mezcla con limón, ajo finamente picado y todo el aceite medido.',
          'Añade la proteína preparada y garbanzos; sirve tibio o frío. '
          'Si la proteína es garbanzo, usa la suma total indicada en la lista.']),
        ('en salteado de verduras con arroz', [('A2', 170), ('B85', 70), ('B87', 100), ('B116', 70)],
         ['Corta zanahoria en láminas finas, zapallito y pimiento en tiras. '
          'Saltea con ajo y todo el aceite medido 6 minutos; añade agua si se pega.',
          'Incorpora arroz ya cocido y proteína preparada. '
          'Calienta 3 minutos, mezclando sin añadir sillao ni salsa.']),
    ]
    for name, code, grams in PROTEINS:
        for title, sides, steps in formats:
            dish = f'{name} {title}'
            if code == 'T53' and title.startswith('en bol de lentejas'):
                dish = 'Bol de lentejas con pimiento verde y tomate'
            if code == 'T43' and title.startswith('con garbanzos'):
                dish = 'Bol de garbanzos, palta y tomate al limón'
            recipe(dish, ['almuerzo', 'cena'],
                   [(code, grams)] + sides + [('D44', 7), ('B13', 3)],
                   [START, protein_step(code)] + steps + [END], 40)

    # 20 sopas con caldo de agua y verduras; sin cubitos ni crema escondida.
    soups = [
        ('zapallo y quinua', [('B89', 180), ('A53', 120)]),
        ('papa y espinaca', [('U18', 130), ('B44', 70)]),
        ('zanahoria y arroz', [('B85', 130), ('A2', 130)]),
        ('zapallito y mote de trigo', [('B87', 180), ('A67', 140)]),
        ('tomate y yuca', [('B79', 160), ('U37', 120)]),
    ]
    for name, code, grams in [PROTEINS[0], PROTEINS[1], PROTEINS[5], PROTEINS[6]]:
        for title, sides in soups:
            recipe(f'Sopa de {name.lower()}, {title}', ['almuerzo', 'cena'],
                   [(code, grams)] + sides + [('B29', 30), ('B13', 3), ('D44', 5)],
                   [START, protein_step(code),
                    'Pica cebolla y ajo; sofríe con todo el aceite medido 2 minutos. '
                    'Agrega las verduras crudas cortadas en cubos y 350 ml de agua.',
                    'Hierve suavemente 15–20 minutos hasta que las verduras estén '
                    'tiernas. Añade el cereal o la yuca ya cocidos, si aparecen.',
                    'Incorpora la proteína preparada, hierve suavemente 3 minutos '
                    'y sirve toda la sopa, incluido el caldo; no añadas cubitos.'], 35)

    # 30 ensaladas con seis composiciones, cinco proteínas.
    salads = [
        ('de quinua y palta', [('A53', 160), ('C55', 60), ('B79', 100)]),
        ('de arroz y vainitas', [('A2', 160), ('B133', 100), ('B69', 70)]),
        ('de papa y tomate', [('U18', 160), ('B79', 110), ('B53', 60)]),
        ('de garbanzos y pimiento', [('T43', 140), ('B69', 90), ('B53', 70)]),
        ('de lentejas y zanahoria', [('T53', 180), ('B85', 70), ('B79', 90)]),
        ('de yuca y hojas verdes', [('U37', 150), ('B53', 80), ('B79', 100)]),
    ]
    for name, code, grams in [('pollo', 'F82', 130), ('huevo', 'J3', 120),
                              ('bonito', 'E29', 150), ('queso fresco', 'G14', 65),
                              ('lentejas', 'T53', 170)]:
        for title, sides in salads:
            dish = f'Ensalada {title} con {name}'
            if code == 'T53' and title.startswith('de lentejas'):
                dish = 'Ensalada de lentejas, zanahoria y tomate al limón'
            recipe(dish, ['almuerzo', 'cena'],
                   [(code, grams)] + sides + [('C34', 15), ('D44', 5)],
                   [START, protein_step(code),
                    'Si hay papa, pésala pelada cruda y sancóchala en agua '
                    '15–20 minutos hasta ablandar; deja enfriar. Los cereales, '
                    'legumbres, vainitas y yuca de la lista se pesan ya cocidos.',
                    'Corta las verduras en piezas pequeñas; ralla la zanahoria '
                    'si aparece. Mezcla con la base y la proteína preparadas.',
                    'Bate todo el aceite y el limón medidos, vierte sobre la '
                    'ensalada y mezcla. Sirve una porción sin mayonesa.'], 30)

    # 25 snacks, combinaciones originales con preparación propia.
    for name, code, grams in FRUITS[:5]:
        snacks = [
            (f'Yogur con {name} y almendras', [('G20', 180), (code, grams), ('D10', 12)],
             [f'Corta {name} en cubos y pica las almendras. '
              'Coloca sobre el yogur natural pasteurizado y mezcla al servir.']),
            (f'Verrine de {name}, avena y yogur', [('G20', 150), ('A7', 25), (code, grams)],
             ['Cocina la avena seca con 90 ml de agua 6–8 minutos y deja enfriar.',
              f'En un vaso alterna avena cocida, yogur pasteurizado y {name} '
              'en cubos. Consume todas las capas, sin azúcar.']),
            (f'Queso fresco con {name} y maní', [('G14', 45), (code, grams), ('D16', 12)],
             [f'Corta queso fresco pasteurizado y {name} en cubos. '
              'Sirve con el maní tostado sin azúcar; refrigera hasta consumir.']),
            (f'Copa de {name} con quinua y nueces', [('A53', 100), (code, grams), ('D22', 12)],
             [f'Pesa quinua ya cocida sin aderezo y deja enfriar. Corta {name} '
              'en trozos, mezcla con quinua y nueces picadas y sirve en una copa.']),
            (f'Batido de {name}, leche y maní', [('G11', 180), (code, grams), ('D16', 12)],
             [f'Licúa {name}, leche pasteurizada y maní tostado sin azúcar. '
              'Añade agua si hace falta, no cueles y bebe todo el batido.']),
        ]
        for title, items, steps in snacks:
            recipe(title, ['snack'], items, [START] + steps + [END], 15)

    # 15 rollitos: hojas de lechuga, rellenos realmente distintos, sin tortillas.
    for name, code, grams in [('pollo', 'F82', 130), ('huevo', 'J3', 120),
                              ('garbanzos', 'T43', 180)]:
        for title, filling in [
                ('palta y tomate', [('C55', 60), ('B79', 90)]),
                ('quinua y pimiento', [('A53', 150), ('B69', 80)]),
                ('arroz y zanahoria', [('A2', 140), ('B85', 60)]),
                ('lentejas y tomate', [('T53', 160), ('B79', 90)]),
                ('papa y palta', [('U18', 140), ('C55', 50)])]:
            recipe(f'Rollitos de lechuga con {name}, {title}', ['almuerzo', 'cena'],
                   [(code, grams), ('B53', 100)] + filling + [('C34', 12), ('D44', 5)],
                   [START, protein_step(code),
                    'Separa hojas enteras de lechuga y seca con papel limpio. '
                    'Si hay papa, pésala pelada cruda y sancóchala hasta ablandar; '
                    'arroz, quinua y lentejas se pesan ya cocidos y escurridos.',
                    'Corta los ingredientes del relleno en cubos pequeños y '
                    'mezcla con la proteína preparada, el aceite y el limón medidos.',
                    'Reparte todo el relleno entre las hojas y enrolla doblando '
                    'los bordes hacia dentro. Todos los rollitos forman una porción.'], 30)


def refine_original(recipe):
    """Retira frases genéricas sobre alimentos que no existen en esa receta."""
    codes = {item['source_code'] for item in recipe['ingredients']}
    steps = [START]
    if 'A7' in codes:
        steps.append('Pesa la avena en seco y cocina en agua durante 6–8 minutos '
                     'hasta ablandar; si hay leche, úsala junto al agua. '
                     'Deja enfriar antes de mezclar con yogur.')
    cooked = [name for code, name in [('A2', 'arroz'), ('A53', 'quinua'),
              ('T43', 'garbanzos'), ('T53', 'lentejas')] if code in codes]
    if cooked:
        steps.append('Pesa '+', '.join(cooked)+' ya cocidos y escurridos, '
                     'sin aceite ni aderezo; calienta al vapor si vas a servir tibio.')
    for code in ['F26', 'J3', 'G14']:
        if code in codes:
            steps.append(protein_step(code))
    fresh = [i['name'] for i in recipe['ingredients']
             if i['source_code'][0] in ('B', 'C') and i['source_code'] != 'C34']
    if fresh:
        steps.append('Trocea '+', '.join(fresh)+'. Retira las partes no comestibles '
                     'antes de pesar, y conserva toda la cantidad medida.')
    if 'D16' in codes:
        steps.append('Pica el maní tostado sin azúcar; no añadas aceite para tostarlo.')
    if codes & {'G11', 'G20'}:
        steps.append('Utiliza los lácteos pasteurizados de la lista, sin azúcar '
                     'añadida ni saborizantes; conserva refrigerado hasta servir.')
    steps.append('Combina todos los ingredientes preparados, sin descartar '
                 'ninguna de las cantidades pesadas.')
    if codes & {'D4', 'D44', 'C34'}:
        steps.append('Añade todo el aceite o jugo de limón pesado de la lista '
                     'como aderezo. No añadas un segundo aceite al cocinar.')
    recipe['instructions'] = steps + [END]


COOKED = {'A2', 'A17', 'A53', 'A67', 'B133', 'U37', 'T13', 'T16',
          'T43', 'T53', 'T58', 'T61', 'T69', 'J3', 'F82'}
READY = {'G11', 'G14', 'G20', 'D4', 'D44', 'D10', 'D16', 'D22', 'C34',
         'ISO-WHEY-90', 'T85', 'T72', 'G21', 'G31', 'H16', 'L6', 'L20', 'A98', 'A186',
         'C105', 'D24', 'D25'}


def preparation_state(code):
    if code in COOKED:
        return 'Cocido; pesar escurrido y sin partes no comestibles'
    if code in READY:
        return 'Listo para consumir; pesar la cantidad indicada'
    return 'Crudo; pesar solo la parte comestible antes de cocinar'

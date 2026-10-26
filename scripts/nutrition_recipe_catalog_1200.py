"""Preparaciones originales, no una copia de calorías agregadas de otra web.

Cada receta añadida tiene una composición de alimentos distinta (no se cuentan
cambios de peso como recetas nuevas). Gramos comestibles y estados INS explícitos.
Las fotografías de referencia se gestionan aparte, con licencia y atribución.
"""
from collections import defaultdict
from decimal import Decimal
from itertools import combinations, product
from random import Random

from nutrition_recipe_expansion import START, END, protein_step


PROTEINS = [
    ('pollo', 'F26', 140), ('pavo', 'F25', 140),
    ('res', 'F35', 140), ('bonito', 'E29', 150),
    ('huevo sancochado', 'J3', 120), ('garbanzos', 'T43', 190),
    ('lentejas', 'T53', 220), ('frejol negro', 'T69', 190),
    ('queso fresco', 'G14', 70), ('pallares', 'T58', 190),
]
GRAINS = [
    ('arroz', 'A2', 160), ('quinua', 'A53', 180),
    ('mote de trigo', 'A67', 200), ('cebada', 'A17', 200),
    ('yuca', 'U37', 140), ('papa amarilla', 'U18', 170),
    ('camote', 'U3', 160), ('choclo', 'A34', 140),
]
VEGETABLES = [
    ('tomate y espinaca', [('B79', 100), ('B44', 50), ('B29', 25)]),
    ('zanahoria y vainitas', [('B85', 75), ('B133', 75), ('B29', 25)]),
    ('coliflor y pimiento verde', [('B38', 120), ('B116', 65), ('B13', 3)]),
    ('zapallito y zanahoria', [('B87', 140), ('B85', 55), ('B39', 4)]),
    ('champiñones y espinaca', [('L9', 100), ('B44', 60), ('B13', 3)]),
    ('arvejas y choclo', [('T2', 90), ('A34', 90), ('B29', 25)]),
    ('betarraga y tomate', [('U31', 100), ('B79', 90), ('B39', 4)]),
    ('zapallo y coliflor', [('B89', 130), ('B38', 80), ('B62', 2)]),
    ('vainitas y champiñones', [('B133', 100), ('L9', 80), ('B13', 3)]),
]
FRUITS = [
    ('fresa', 'C18', 100), ('manzana', 'C42', 100),
    ('mango', 'C41', 100), ('papaya', 'C59', 130),
    ('piña', 'C69', 100), ('durazno', 'C7', 100),
    ('mandarina', 'C40', 120), ('naranja', 'C48', 120),
    ('plátano', 'C71', 90),
]
NUTS = [('almendras', 'D10', 15), ('maní', 'D16', 15), ('nueces', 'D22', 15)]
LEGUMES = [
    ('garbanzos', 'T43', 200), ('lentejas', 'T53', 230),
    ('frejol negro', 'T69', 200), ('pallares', 'T58', 200),
    ('frejol blanco', 'T13', 220), ('frejol canario', 'T16', 250),
    ('arveja partida', 'T61', 200),
]

COOKED_ADDITIONS = {'A17', 'T13', 'T16', 'T58', 'T61', 'T69'}
OIL = [('D44', 5)]


def merged(items):
    result = defaultdict(int)
    for code, grams in items:
        result[code] += grams
    return list(result.items())


def preparation_steps(items, foods, *, raw_protein_separate=True):
    """Preparar exactamente los alimentos presentes, sin aceites implícitos."""
    codes = {code for code, _ in items}
    result = [START]
    cooked = [foods[c]['name'] for c in sorted(codes & (
        COOKED_ADDITIONS | {'A2', 'A53', 'A67', 'B133', 'U37', 'T43', 'T53'}))]
    if cooked:
        result.append('Utiliza ' + ', '.join(cooked) +
            ' ya cocidos, sin aderezos; pesa después de cocer y escurrir. '
            'El tiempo indicado parte de estos alimentos ya cocidos.')
    roots = [foods[c]['name'] for c in sorted(codes & {'U18', 'U3', 'U31', 'B89'})]
    if roots:
        result.append('Pela y pesa en crudo ' + ', '.join(roots) +
            '. Corta en cubos pequeños y sancócha en agua hasta que un tenedor '
            'entre sin resistencia, aproximadamente 12–20 minutos. '
            'Conserva toda la porción pesada al incorporarla a la receta.')
    if codes & {'A34', 'T2', 'B38', 'L9'}:
        names = ', '.join(foods[c]['name'] for c in sorted(
            codes & {'A34', 'T2', 'B38', 'L9'}))
        result.append('Pesa en crudo ' + names +
            '. Cocina el choclo y las arvejas en agua hasta ablandar; '
            'la coliflor al vapor durante 6–8 minutos y los champiñones '
            'en sartén con unas cucharadas de agua durante 5–7 minutos, '
            'usando únicamente los alimentos que aparecen en tu lista.')
    if raw_protein_separate:
        for code in ['F26', 'F25', 'F35', 'E29']:
            if code in codes:
                result.append(protein_step(code))
    if 'J3' in codes:
        result.append(protein_step('J3'))
    if 'G14' in codes:
        result.append('Utiliza queso fresco pasteurizado y pésalo antes de '
            'cortarlo. Conserva refrigerado hasta incorporarlo.')
    if codes & {'G11', 'G20'}:
        result.append('Usa los lácteos pasteurizados indicados, naturales y sin '
            'azúcar añadida. No sustituyas por productos endulzados sin recalcular.')
    return result


def savory_candidates(foods):
    for protein, grain, vegetable in product(PROTEINS, GRAINS, VEGETABLES):
        pn, pc, pg = protein
        gn, gc, gg = grain
        vn, vegetables = vegetable
        base = [(pc, pg), (gc, gg)] + vegetables + OIL
        common = preparation_steps(base, foods)
        suffix = f'{pn}, {gn} y {vn}'
        yield ('plato_tibio', f'Plato tibio de {suffix}', base,
            common + [
                'Corta las verduras lavadas en trozos pequeños. En una sartén '
                'antiadherente, mezcla el aceite medido con la cebolla o el ajo '
                'si figuran en la lista; cocina 2 minutos a fuego medio.',
                'Añade las verduras y unas cucharadas de agua; tapa 4–6 minutos. '
                'Incorpora el cereal o tubérculo preparado y la proteína. '
                'Calienta 1–2 minutos, mezcla y sirve toda la preparación.'],
            ['almuerzo', 'cena'], 35)
        if gc in {'A2', 'A53', 'A67', 'A17'}:
            items = base + [('B53', 65), ('C34', 12)]
            yield ('ensalada_cereal', f'Ensalada de {suffix}', items,
                preparation_steps(items, foods) + [
                    'Deja entibiar los ingredientes cocinados. Lava y seca '
                    'las hojas de lechuga; corta el tomate, cebolla o pimiento '
                    'que figuren en la lista en cubos pequeños.',
                    'Mezcla el aceite y el jugo de limón medidos. Combina '
                    'cereal, proteína y verduras; coloca sobre la lechuga y '
                    'añade todo el aderezo. Sirve una porción.'],
                ['almuerzo', 'cena'], 30)
        if pc not in {'G14', 'J3'}:
            items = base + [('B14', 3)]
            yield ('sopa_clara', f'Sopa de {suffix}', items,
                preparation_steps(items, foods) + [
                    'Pica las verduras. Calienta el aceite pesado con la '
                    'cebolla o ajo presentes durante 2 minutos; añade las '
                    'verduras y 250 ml de agua potable, sin cubitos de caldo.',
                    'Hierve suavemente 8–12 minutos. Añade el cereal o tubérculo '
                    'y la proteína ya preparados. Cocina 2 minutos, incorpora '
                    'la albahaca lavada y picada y sirve también todo el caldo.'],
                ['almuerzo', 'cena'], 40)
        if pc in {'F26', 'F25', 'F35'} and gc in {'A2', 'A53', 'U3', 'U18'}:
            items = base + [('B116', 55), ('C34', 10)]
            steps = preparation_steps(items, foods, raw_protein_separate=False)
            temperature = '74 °C' if pc in {'F26', 'F25'} else '63 °C'
            rest = ' Deja reposar la res 3 minutos antes de comer.' if pc == 'F35' else ''
            yield ('brochetas', f'Brochetas de {suffix}', items,
                steps + [
                    'Corta la carne cruda en cubos uniformes de unos 2 cm. '
                    'Mantén separados tabla y utensilios de carne cruda; '
                    'no laves pollo ni pavo.',
                    'Ensarta alternando carne y verduras. Unta las brochetas '
                    'con el aceite pesado. Cocina en plancha a fuego medio, '
                    'girando, hasta alcanzar ' + temperature +
                    ' en el centro, comprobado con termómetro.' + rest,
                    'Sirve con el cereal o tubérculo preparado y el jugo de '
                    'limón medido. Utiliza un plato limpio para la carne cocida.'],
                ['almuerzo', 'cena'], 40)
        if pc == 'E29' and gc in {'A2', 'A53', 'U3', 'U18'}:
            items = base + [('C34', 12)]
            yield ('pescado_papillote', f'Bonito en papillote con {gn} y {vn}', items,
                preparation_steps(items, foods, raw_protein_separate=False) + [
                    'Precalienta el horno a 180 °C. Coloca las verduras '
                    'preparadas y el filete de bonito crudo, sin espinas, '
                    'sobre papel de horno; añade el aceite y limón medidos.',
                    'Cierra el paquete y hornea unos 15–20 minutos, hasta '
                    'que el centro del pescado alcance 63 °C, comprobado '
                    'con termómetro. Abre con cuidado del vapor.',
                    'Acompaña con el cereal o tubérculo. Consume los jugos '
                    'del papillote junto con toda la porción.'],
                ['almuerzo', 'cena'], 40)
        if pc not in {'J3', 'G14'} and gc in {'A2', 'A53', 'A67', 'A17'}:
            items = base + [('B69', 140)]
            yield ('pimiento_relleno', f'Pimiento relleno de {suffix}', items,
                preparation_steps(items, foods) + [
                    'Precalienta el horno a 190 °C. Retira tallo y semillas '
                    'del pimiento y pesa su pulpa. Si la mezcla también lleva '
                    'pimiento, reserva 140 g de pulpa para las dos mitades.',
                    'Pica las demás verduras; cocínalas 5–7 minutos con el '
                    'aceite medido y un poco de agua. Mezcla con el cereal '
                    'y la proteína ya cocinados.',
                    'Rellena las mitades, coloca en una fuente con 2 cucharadas '
                    'de agua y hornea 15–20 minutos hasta que el pimiento '
                    'esté tierno. Toda la fuente corresponde a una porción.'],
                ['almuerzo', 'cena'], 45)
            items = base + [('B87', 160), ('G14', 20)]
            yield ('zapallito_relleno', f'Zapallito relleno de {suffix}', items,
                preparation_steps(items, foods) + [
                    'Precalienta el horno a 190 °C. Abre el zapallito '
                    'longitudinalmente y retira parte de la pulpa con una '
                    'cuchara; no la descartes.',
                    'Pica la pulpa y las verduras; cocina con el aceite '
                    'medido y unas cucharadas de agua 6 minutos. Mezcla '
                    'con el cereal y la proteína cocinados.',
                    'Rellena las mitades, reparte encima el queso fresco '
                    'pasteurizado pesado y hornea 15–20 minutos hasta '
                    'ablandar. Sirve todas las mitades y todo el relleno.'],
                ['almuerzo', 'cena'], 45)
        if gc in {'U18', 'U3', 'U37'} and pc not in {'J3', 'G14'}:
            items = base + [('G11', 40)]
            yield ('pure_acompanado', f'Puré de {gn} con {pn} y {vn}', items,
                preparation_steps(items, foods) + [
                    'Tritura el tubérculo ya cocido con toda la leche medida. '
                    'Calienta a fuego bajo y remueve hasta que quede cremoso; '
                    'no añadas mantequilla ni otro aceite.',
                    'Cocina las verduras troceadas con el aceite pesado '
                    'y un poco de agua hasta que estén tiernas. Sirve el '
                    'puré junto a la proteína y las verduras preparadas.'],
                ['almuerzo', 'cena'], 40)
        if gc in {'A2', 'A53', 'A67', 'A17'}:
            items = base + [('C55', 40), ('B39', 4)]
            yield ('bowl_palta', f'Bowl de {suffix} con palta', items,
                preparation_steps(items, foods) + [
                    'Pica las verduras y cocina las que no se consumen '
                    'crudas con el aceite medido y unas cucharadas de agua. '
                    'Lava y pica el culantro; corta la palta al final.',
                    'Distribuye en un bol el cereal y la proteína '
                    'preparados, añade las verduras, la palta y el culantro. '
                    'No agregues mayonesa, vinagretas u otras salsas.'],
                ['almuerzo', 'cena'], 35)
            items = base + [('B53', 90), ('C34', 12), ('D16', 10)]
            yield ('rollitos', f'Rollitos de {suffix}', items,
                preparation_steps(items, foods) + [
                    'Lava las hojas de lechuga enteras y seca con papel '
                    'limpio. Pica las verduras; deja enfriar los ingredientes '
                    'cocinados antes de montar los rollitos.',
                    'Mezcla el aceite y el limón pesados. Trocea el maní '
                    'tostado y combina con proteína, cereal y verduras. '
                    'Distribuye en las hojas, añade el aderezo y enrolla. '
                    'Todos los rollitos juntos forman una porción.'],
                ['almuerzo', 'cena'], 35)

    for legume, grain, vegetable in product(LEGUMES, GRAINS[:4], VEGETABLES):
        ln, lc, lg = legume
        gn, gc, gg = grain
        vn, vegetables = vegetable
        base = [(lc, lg), (gc, gg)] + vegetables + OIL
        items = base + [('B62', 2)]
        yield ('guiso_legumbres', f'Guiso de {ln}, {gn} y {vn}', items,
            preparation_steps(items, foods) + [
                'Pica las verduras y rehoga con el aceite medido 3 minutos. '
                'Añade 150 ml de agua y cocina a fuego bajo 8–10 minutos.',
                'Añade las legumbres cocidas, el orégano lavado y el cereal. '
                'Tritura una cucharada de legumbres en el propio caldo '
                'para espesar y hierve suavemente 3 minutos. Sirve todo.'],
            ['almuerzo', 'cena'], 30)
        items = base + [('A7', 25), ('B39', 4)]
        yield ('tortitas_legumbres', f'Tortitas de {ln} con {gn} y {vn}', items,
            preparation_steps(items, foods) + [
                'Precalienta el horno a 200 °C. Tritura las legumbres '
                'cocidas y mezcla con la avena seca, la mitad de las '
                'verduras picadas y el culantro. Deja hidratar 10 minutos; '
                'añade solo unas cucharadas de agua si la mezcla está seca.',
                'Forma 3–4 tortitas pequeñas sobre papel de horno y '
                'reparte el aceite pesado sobre ellas. Hornea 20–25 minutos, '
                'girando con cuidado a mitad de cocción.',
                'Sirve todas las tortitas con el cereal y el resto de '
                'las verduras. No añadas pan rallado ni más grasa al moldear.'],
            ['almuerzo', 'cena'], 45)
        items = base + [('B89', 160)]
        yield ('crema_zapallo', f'Crema de zapallo con {ln}, {gn} y {vn}', items,
            preparation_steps(items, foods) + [
                'Corta el zapallo en cubos y cocina en 300 ml de agua '
                'potable junto con las verduras troceadas y el aceite '
                'pesado durante 15–20 minutos, hasta ablandar.',
                'Licúa con parte de las legumbres y su propio caldo; '
                'deja entibiar antes de usar una licuadora cerrada para '
                'evitar quemaduras. Devuelve a la olla.',
                'Añade las legumbres restantes y el cereal, calienta '
                '2 minutos y sirve toda la crema. No añadas crema de leche.'],
            ['almuerzo', 'cena'], 35)

    for grain, vegetable in product(GRAINS, VEGETABLES):
        gn, gc, gg = grain
        vn, vegetables = vegetable
        items = [('J4', 130), (gc, gg)] + vegetables + OIL + [('G14', 25)]
        yield ('tortilla', f'Tortilla de {vn} con {gn} y queso fresco', items,
            preparation_steps(items, foods) + [
                'Pesa el contenido del huevo crudo sin cáscara y bátelo. '
                'Pica las verduras y cocínalas con el aceite medido '
                'hasta ablandar; distribuye el queso pesado en cubos.',
                'Vierte los huevos, baja el fuego y tapa. Cocina hasta '
                'que el centro alcance al menos 72 °C y no quede huevo '
                'líquido; comprueba con termómetro. Sirve toda la tortilla '
                'acompañada del cereal o tubérculo preparado.'],
            ['desayuno', 'almuerzo', 'cena'], 35)


def sweet_candidates(foods):
    for first, second in combinations(FRUITS, 2):
        fn, fc, fg = first
        sn, sc, sg = second
        for nn, nc, ng in NUTS:
            fruits = [(fc, fg), (sc, sg), (nc, ng)]
            suffix = f'{fn}, {sn} y {nn}'
            if not {fc, sc} & {'C40', 'C48', 'C69'}:
                items = [('A7', 45), ('G11', 160)] + fruits
                yield ('avena_cremosa', f'Avena cremosa de {suffix}', items,
                    preparation_steps(items, foods) + [
                        'Cocina la avena seca con toda la leche pesada '
                        'y 100 ml de agua a fuego bajo durante 6–8 minutos, '
                        'removiendo hasta que quede cremosa.',
                        'Trocea las frutas lavadas y peladas; retira pepas '
                        'antes de pesarlas. Sirve sobre la avena tibia y '
                        'termina con los frutos secos picados. No endulces.'],
                    ['desayuno'], 15)
                items = [('A53', 170), ('G11', 150)] + fruits
                yield ('quinua_leche', f'Quinua con leche, {suffix}', items,
                    preparation_steps(items, foods) + [
                        'Calienta la quinua ya cocida con toda la leche '
                        'pesada durante 4–5 minutos a fuego bajo. Remueve '
                        'hasta obtener una consistencia de mazamorra suave.',
                        'Deja entibiar y añade la fruta limpia troceada '
                        'y los frutos secos picados. Sirve todo en un bol '
                        'sin azúcar, miel ni leche adicional.'],
                    ['desayuno', 'snack'], 12)
            items = [('A53', 150), ('G20', 170)] + fruits
            yield ('quinua_yogur', f'Bol de quinua y yogur con {suffix}', items,
                preparation_steps(items, foods) + [
                    'Deja enfriar la quinua cocida; no mezcles cereales '
                    'calientes con yogur. Corta las frutas limpias en '
                    'cubos y pica los frutos secos.',
                    'Coloca la quinua en un bol, añade todo el yogur '
                    'natural, distribuye las frutas y termina con los '
                    'frutos secos. Conserva refrigerado hasta consumir.'],
                ['desayuno', 'snack'], 12)
            items = [('G20', 220)] + fruits
            yield ('yogur_frutas', f'Yogur en capas con {suffix}', items,
                preparation_steps(items, foods) + [
                    'Lava y trocea las frutas, retirando cáscaras y pepas '
                    'antes de pesar. Pica los frutos secos; no los caramelices.',
                    'Reparte yogur y frutas alternando capas en un vaso '
                    'o bol. Termina con los frutos secos y sirve toda '
                    'la preparación. No añadas azúcar ni granola comercial.'],
                ['desayuno', 'snack'], 8)
            if not {fc, sc} & {'C40', 'C48', 'C69'}:
                items = [('G11', 180), ('G20', 100), ('A7', 20)] + fruits
                yield ('batido', f'Batido de {suffix} con avena', items,
                    preparation_steps(items, foods) + [
                        'Cocina la avena seca con 80 ml de agua durante '
                        '6–8 minutos hasta ablandar y deja enfriar.',
                        'Licúa la avena cocida con toda la leche, el yogur '
                        'natural, la fruta limpia y los frutos secos. '
                        'No cueles: conserva la pulpa y sirve todo el batido. '
                        'No añadas azúcar ni proteínas en polvo.'],
                    ['desayuno', 'snack'], 15)
            items = [('G14', 65)] + fruits + [('C34', 8)]
            yield ('queso_frutas', f'Queso fresco con {suffix}', items,
                preparation_steps(items, foods) + [
                    'Trocea las frutas limpias y mezcla con el jugo '
                    'de limón pesado. Corta el queso fresco pasteurizado '
                    'en cubos y pica los frutos secos.',
                    'Distribuye fruta y queso en un plato y añade '
                    'todos los frutos secos. Sirve frío, sin miel '
                    'ni mermelada. Toda la cantidad es una porción.'],
                ['desayuno', 'snack'], 8)
            if not {fc, sc} & {'C40', 'C48'}:
                items = [('A7', 30), ('G20', 160)] + fruits + [('C34', 6)]
                yield ('fruta_tibia', f'Fruta tibia de {suffix} con yogur', items,
                    preparation_steps(items, foods) + [
                        'Corta las frutas limpias en cubos y cocina '
                        'con 60 ml de agua y el jugo de limón medido '
                        'durante 5–8 minutos a fuego bajo, hasta ablandar. '
                        'No descartes el líquido de la fruta.',
                        'Añade la avena seca y 60 ml de agua; cocina '
                        'otros 6–8 minutos removiendo hasta ablandar. '
                        'Deja entibiar; sirve con todo el yogur natural '
                        'y los frutos secos picados. No añadas azúcar.'],
                    ['desayuno', 'snack'], 20)


def expand_reviewed(recipe, existing, foods):
    groups = defaultdict(list)
    candidates = list(savory_candidates(foods)) + list(sweet_candidates(foods))
    for candidate in candidates:
        groups[candidate[0]].append(candidate)
    for family, pool in sorted(groups.items()):
        Random('portales-20261018-' + family).shuffle(pool)
    # Diversifica las familias; no llenar el catálogo con un único producto cartesiano.
    seen_foods = {tuple(sorted(i['source_code'] for i in r['ingredients'])) for r in existing}
    seen_names = {r['name'] for r in existing}
    added = 0
    while added < 950 and any(groups.values()):
        for family in sorted(groups):
            if added == 950:
                break
            pool = groups[family]
            while pool:
                _, name, raw, instructions, categories, minutes = pool.pop(0)
                items = merged(raw)
                fingerprint = tuple(sorted(c for c, _ in items))
                energy = sum(Decimal(str(foods[c]['kcal_per_100g'])) * Decimal(g) / 100
                             for c, g in items)
                if (fingerprint in seen_foods or name in seen_names or
                        len(name) > 120 or not 80 <= energy <= 1000 or
                        any(not 0 < g <= 500 for _, g in items)):
                    continue
                recipe(name, categories, items, instructions + [END], minutes)
                existing[-1]['recipe_family'] = family
                existing[-1]['instructions_source'] = (
                    'Preparación original Portales Gym; pesos comestibles y estados INS; '
                    'fotografía de referencia con atribución independiente')
                seen_foods.add(fingerprint)
                seen_names.add(name)
                added += 1
                break
    assert added == 950, (added, {k: len(v) for k, v in groups.items()})

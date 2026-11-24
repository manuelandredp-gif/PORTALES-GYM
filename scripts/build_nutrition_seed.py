"""Genera semillas reproducibles: hechos INS + recetas originales con gramos explícitos."""
import json
import re
import uuid
from decimal import Decimal
from pathlib import Path
from nutrition_recipe_expansion import expand, refine_original, preparation_state
from nutrition_recipe_catalog_1200 import expand_reviewed

ROOT = Path(__file__).resolve().parents[1]
DEST = ROOT / 'supabase/seed/nutrition'
NAMESPACE = uuid.UUID('30c91d0c-c8cb-4f6a-aa36-d465735a045b')

# Hecho declarado por el fabricante, separado de la tabla INS para no atribuirle
# al INS un suplemento comercial. La ficha técnica documenta la etiqueta usada.
SUPPLEMENT_FOODS = [{
    'source_code': 'ISO-WHEY-90',
    'name': 'Proteína aislada de suero de leche ISO WHEY 90',
    'food_group': 'SUPLEMENTOS',
    'kcal_per_100g': 370.0, 'protein_per_100g': 80.0,
    'carbs_per_100g': 6.7, 'fat_per_100g': 1.2, 'fiber_per_100g': 0.0,
    'source_name': 'Etiqueta ISO WHEY 90 (Universe Nutrition)',
    'source_url': 'https://simple.ripley.com.pe/proteina-universe-nutrition-iso-whey-90-11-kg-vainilla-pmp20000022123',
    'retrieved_at': '2026-11-23',
}]
def uid(key): return str(uuid.uuid5(NAMESPACE, key))
def sql(value):
    if value is None: return 'null'
    if isinstance(value, bool): return 'true' if value else 'false'
    if isinstance(value, (int,float)): return str(value)
    return "'" + str(value).replace("'", "''") + "'"
def array(values): return 'array[' + ','.join(sql(v) for v in values) + ']::text[]'
def slug(value):
    import unicodedata
    value = ''.join(c for c in unicodedata.normalize('NFKD', value) if not unicodedata.combining(c))
    return re.sub('[^a-z0-9]+','-',value.lower()).strip('-')

def classify(food):
    group = food['food_group'].casefold()
    name = food['name'].casefold()
    allergens=[]
    for pattern,tag in [(r'trigo|cebada|centeno|avena|pan |fideo','gluten'),
        (r'leche|queso|yogur|crema de leche','leche'),(r'huevo','huevo'),
        (r'maní|mani','mani'),(r'nuez|nuec|almendra|castaña','nueces'),(r'soya|soya|tofu','soya'),
        (r'pescado|atún|sardina|anchoveta','pescado'),(r'camarón|langostino|concha|marisco','mariscos')]:
        if re.search(pattern,name): allergens.append(tag)
    animal=any(x in group for x in ['carne','pescado','marisco'])
    dairy=any(x in group or x in name for x in ['leche','lácte','queso','yogur','crema de leche'])
    if 'pescado' in group or 'marisco' in group:
        allergens.extend(['pescado','mariscos'])
    vegan=not animal and not dairy and 'huevo' not in group
    # Mezclas/procesados: el nombre no prueba su composición ni trazas.
    if any(x in name for x in ['envasad','fortificad','fortiticad','sabor','barra de','galleta','dulce','embutid']):
        allergens.append('desconocido')
    return sorted(set(allergens)),vegan,not animal

def main():
    foods=json.loads((DEST/'ins_foods.json').read_text(encoding='utf-8')) + SUPPLEMENT_FOODS
    by_code={f['source_code']:f for f in foods}
    statements=['-- Datos públicos INS por 100 g; no convertir desconocidos (-1) en cero.','begin;']
    for f in foods:
        allergies,vegan,vegetarian=classify(f)
        values=[uid('ins:'+f['source_code']),f['source_code'],f['name'],f['food_group'],
            f['kcal_per_100g'],f['protein_per_100g'],f['carbs_per_100g'],f['fat_per_100g'],
            f['fiber_per_100g'],f['source_name'],f['source_url'],f['retrieved_at']]
        statements.append('insert into public.food_library(id,source_code,name,food_group,kcal,protein_g,carbs_g,fat_g,fiber_g,source_name,source_url,retrieved_at,allergens,vegan,vegetarian) values('+','.join(sql(v) for v in values)+','+array(allergies)+','+sql(vegan)+','+sql(vegetarian)+') on conflict(source_code) do update set name=excluded.name,food_group=excluded.food_group,kcal=excluded.kcal,protein_g=excluded.protein_g,carbs_g=excluded.carbs_g,fat_g=excluded.fat_g,fiber_g=excluded.fiber_g,source_name=excluded.source_name,source_url=excluded.source_url,retrieved_at=excluded.retrieved_at,allergens=excluded.allergens,vegan=excluded.vegan,vegetarian=excluded.vegetarian;')

    recipes=[]
    def recipe(name,types,items,instructions,minutes=15,tags=()):
        merged = {}
        for code, grams in items:
            merged[code] = merged.get(code, 0) + grams
        items = list(merged.items())
        for code,grams in items:
            assert code in by_code and grams>0,(name,code)
            assert all(by_code[code][key] is not None for key in ['kcal_per_100g','protein_per_100g','carbs_per_100g','fat_per_100g']),(name,code,'nutriente desconocido')
        recipes.append(dict(slug=slug(name),name=name,meal_types=types,servings=1,minutes=minutes,
            ingredients=[dict(source_code=c,grams=g,name=by_code[c]['name']) for c,g in items],
            instructions=instructions,tags=list(tags)))

    # Los pesos corresponden exactamente al estado indicado en el ingrediente INS.
    # Cereales/legumbres cocidos se pesan después de cocer; pollo F26 se pesa crudo.
    breakfast=[('Avena, yogur y plátano',[('A7',50),('G20',200),('C71',120)]),
      ('Avena, leche y maní',[('A7',55),('G11',200),('D16',15)]),
      ('Quinua, yogur y plátano',[('A53',180),('G20',200),('C71',100)]),
      ('Avena y plátano',[('A7',70),('C71',150)]),
      ('Quinua, palta y tomate',[('A53',250),('C55',80),('B79',100)]),
      ('Avena, plátano y maní',[('A7',60),('C71',120),('D16',20)]),
      ('Quinua, plátano y maní',[('A53',220),('C71',120),('D16',25)]),
      ('Huevo, palta y arroz',[('J3',100),('C55',80),('A2',150)]),
      ('Huevo, quinua y tomate',[('J3',100),('A53',200),('B79',100)]),
      ('Queso fresco, palta y quinua',[('G14',60),('C55',70),('A53',200)]),
      ('Yogur, avena y maní',[('G20',250),('A7',50),('D16',20)]),
      ('Avena con leche y plátano',[('A7',60),('G11',200),('C71',100)])]
    for name,items in breakfast:
        steps=['Pesa las cantidades indicadas; usa arroz y quinua ya cocidos, si aparecen en la receta.']
        if any(c=='A7' for c,g in items): steps.append('Cocina la avena con agua hasta que esté blanda; no añadas azúcar ni aceite que no estén en la lista.')
        steps+=['Lava la fruta o verdura, corta y combina con los ingredientes indicados.','Usa el huevo completamente cocido y los lácteos pasteurizados. Sirve una porción.']
        recipe(name,['desayuno'],items,steps,15)

    proteins=[('Pollo', [('F26',160)],['Pesa el pollo crudo antes de cocinarlo. Mantén separadas las superficies y utensilios que toquen carne cruda.','Cocina el pollo completamente hasta alcanzar 74 °C en el centro, comprobado con termómetro.']),
      ('Huevo',[('J3',150)],['Utiliza huevos sancochados completamente; pela y corta.']),
      ('Lentejas',[('T53',250)],['Utiliza lentejas ya cocidas y pesa la cantidad cocida indicada.']),
      ('Garbanzos',[('T43',220)],['Utiliza garbanzos ya cocidos y pesa la cantidad cocida indicada.']),
      ('Queso fresco',[('G14',100)],['Usa queso pasteurizado; corta y conserva refrigerado hasta servir.'])]
    sides=[('arroz',[('A2',200)]),('quinua',[('A53',250)]),('arroz y palta',[('A2',160),('C55',70)]),
      ('quinua y palta',[('A53',200),('C55',70)])]
    for protein,pitems,psteps in proteins:
      for side,sitems in sides:
        items=pitems+sitems+[('B79',100),('B85',60),('D4',5)]
        recipe(f'{protein} con {side} y verduras',['almuerzo','cena'],items,
          ['Pesa los ingredientes en el estado indicado; el arroz y la quinua se pesan cocidos.']+psteps+
          ['Lava tomate y zanahoria; corta y añade el aceite medido de la lista.','Combina con el cereal y la proteína. No incluyas salsas o aceite adicional sin registrarlos.'],25)

    salads=[('Ensalada de garbanzos y palta',[('T43',200),('C55',80),('B79',100),('B29',30),('C34',15)]),
      ('Ensalada de lentejas y quinua',[('T53',220),('A53',160),('B79',100),('D4',5)]),
      ('Ensalada de huevo y quinua',[('J3',150),('A53',180),('B79',100),('C55',50)]),
      ('Ensalada de queso y garbanzos',[('G14',70),('T43',180),('B79',100),('B29',30)]),
      ('Ensalada de pollo y quinua',[('F26',180),('A53',180),('B79',100),('D4',5)]),
      ('Ensalada de quinua y maní',[('A53',250),('D16',30),('B79',100),('C55',70)])]
    for name,items in salads:
      steps=['Usa legumbres, quinua y huevos ya cocidos; pésalos en ese estado.','Lava y corta las verduras; mezcla con los ingredientes medidos.']
      if any(c=='F26' for c,g in items): steps.insert(0,'Pesa el pollo crudo y cocínalo completamente a 74 °C en el centro antes de incorporarlo.')
      steps.append('Sirve una porción. Refrigera los ingredientes perecibles hasta consumir.')
      recipe(name,['almuerzo','cena'],items,steps,20)

    snacks=[('Yogur con plátano',[('G20',200),('C71',120)]),('Plátano con maní',[('C71',150),('D16',25)]),
      ('Quinua y yogur',[('A53',150),('G20',200)]),('Huevo con tomate',[('J3',100),('B79',100)]),
      ('Queso fresco con tomate',[('G14',70),('B79',120)]),('Yogur con avena',[('G20',250),('A7',30)]),
      ('Palta y huevo',[('C55',100),('J3',100)]),('Garbanzos con tomate',[('T43',200),('B79',100),('D4',5)]),
      ('Lentejas y palta',[('T53',200),('C55',80)]),('Quinua y plátano',[('A53',180),('C71',120)]),
      ('Yogur con maní',[('G20',200),('D16',25)]),('Leche con avena',[('G11',250),('A7',40)])]
    for name,items in snacks:
      steps=['Pesa las cantidades y lava frutas o verduras antes de cortarlas.']
      if any(c=='A7' for c,g in items): steps.append('Cocina la avena con agua hasta que esté blanda y deja enfriar antes de mezclar con yogur.')
      steps+=['Usa huevos y legumbres completamente cocidos y lácteos pasteurizados.','Combina los ingredientes y sirve una porción sin añadir azúcar u otros ingredientes no registrados.']
      recipe(name,['snack'],items,steps,10)

    for r in recipes:
      refine_original(r)
    expand(recipe)
    assert len(recipes) == 250
    assert len({r['slug'] for r in recipes}) == 250
    assert len({tuple(sorted((i['source_code'], i['grams']) for i in r['ingredients'])) for r in recipes}) == 250
    expand_reviewed(recipe, recipes, by_code)
    assert len(recipes) == 1200
    assert len({r['slug'] for r in recipes}) == 1200
    # Estas recetas requieren que la persona elija explícitamente un reemplazo
    # con suplemento; el selector automático las excluye por batido_reemplazo.
    shake_tags = ('requiere_suplemento', 'batido_reemplazo', 'opt_in_manual')
    shakes = [
      ('Batido completo de plátano, avena y maní', [('ISO-WHEY-90',35),('A7',55),('C71',120),('D16',20),('G21',300)]),
      ('Batido completo de fresa, avena y chía', [('ISO-WHEY-90',35),('A7',60),('C18',150),('D24',20),('G21',300)]),
      ('Batido completo de mango, avena y almendras', [('ISO-WHEY-90',35),('A7',55),('C41',150),('D10',20),('G21',300)]),
      ('Batido completo de papaya, avena y linaza', [('ISO-WHEY-90',35),('A7',60),('C59',200),('D25',20),('G21',300)]),
      ('Batido completo de manzana, canela, avena y nueces', [('ISO-WHEY-90',35),('A7',55),('C42',150),('D22',18),('L20',2),('G21',300)]),
      ('Batido completo de durazno, avena y almendras', [('ISO-WHEY-90',35),('A7',60),('C7',150),('D10',20),('G21',300)]),
      ('Batido completo de plátano, cacao, avena y maní', [('ISO-WHEY-90',35),('A7',50),('C71',120),('L6',8),('D16',18),('G21',300)]),
      ('Batido completo de café, plátano y avena', [('ISO-WHEY-90',35),('A7',55),('C71',120),('H16',120),('D10',20),('G21',250)]),
      ('Batido completo de lúcuma, avena y nueces', [('ISO-WHEY-90',35),('A7',45),('C35',100),('D22',18),('G21',300)]),
      ('Batido completo de aguaymanto, avena y chía', [('ISO-WHEY-90',35),('A7',55),('C100',120),('D24',20),('G21',300)]),
      ('Batido completo de plátano, palta y avena', [('ISO-WHEY-90',35),('A7',50),('C71',120),('C55',90),('G21',300)]),
      ('Batido verde de espinaca, plátano, avena y maní', [('ISO-WHEY-90',35),('A7',50),('C71',130),('B108',40),('D16',18),('G21',300)]),
    ]
    for name, items in shakes:
      recipe(name, ['almuerzo', 'cena'], items, [
          'Vierte la leche descremada en la licuadora.',
          'Añade todos los ingredientes medidos; incorpora la proteína aislada al final para evitar que se adhiera al vaso.',
          'Licúa 30–45 segundos hasta que quede homogéneo. No cueles y toma al momento.',
      ], 5, shake_tags)
    assert len(recipes) == 1212
    assert len({r['slug'] for r in recipes}) == 1212
    reviewed = sorted({i['source_code'] for r in recipes for i in r['ingredients']})
    for code in reviewed:
      f = by_code[code]
      allergies, vegan, vegetarian = classify(f)
      if code == 'E29': allergies = ['pescado']
      statements.append('update public.food_library set preparation_state='+sql(preparation_state(code))+
          ',allergens='+array(allergies)+',vegan='+sql(vegan)+',vegetarian='+sql(vegetarian)+
          ',ingredient_reviewed=true where source_code='+sql(code)+';')
    for r in recipes:
      rid=uid('recipe:'+r['slug'])
      r['id']=rid
      totals={key:float(sum(Decimal(str(by_code[i['source_code']][key]))*Decimal(str(i['grams']))/100
          for i in r['ingredients'])/Decimal(str(r['servings']))) for key in ['kcal_per_100g','protein_per_100g','carbs_per_100g','fat_per_100g']}
      r['nutrition_basis']='Por porción base; suma INS por ingrediente, no por 100 g de receta'
      r['nutrition_per_serving']={k.removesuffix('_per_100g'):v for k,v in totals.items()}
      # Marca reproducible para cenas ligeras: exige preparación de plato
      # ligero y baja densidad energética; una verdura abundante sola no basta
      # para convertir un plato de fondo en cena ligera.
      total_grams=sum(Decimal(str(i['grams'])) for i in r['ingredients'])
      text=' '.join(r['instructions']).casefold()
      light_preparation=any(word in text for word in
        ('sopa','crema','tortilla','ensalada','rollito'))
      if ('cena' in r['meal_types'] and 'batido_reemplazo' not in r['tags'] and total_grams > 0 and
          Decimal(str(r['nutrition_per_serving']['kcal'])) / total_grams <= Decimal('1.45') and
          light_preparation):
        r['tags']=sorted(set(r['tags']) | {'cena_ligera'})
      r['difficulty']='Fácil' if r['minutes']<=20 else 'Media'
      r['recommended_goals']=['grasa','musculo','mantener','salud','tonificar','rendimiento']
      for i in r['ingredients']:
        i['preparation_state']=preparation_state(i['source_code'])
        i['kcal_per_100g']=by_code[i['source_code']]['kcal_per_100g']
        i['kcal']=float(Decimal(str(i['kcal_per_100g']))*Decimal(str(i['grams']))/100/Decimal(str(r['servings'])))
      statements.append('insert into public.recipe_library(id,slug,name,meal_types,servings,minutes,instructions,tags,status) values('+','.join([sql(rid),sql(r['slug']),sql(r['name']),array(r['meal_types'])+'::public.meal_type[]',str(r['servings']),str(r['minutes']),array(r['instructions']),array(r['tags']),"'published'"])+') on conflict(slug) do update set name=excluded.name,meal_types=excluded.meal_types,servings=excluded.servings,minutes=excluded.minutes,instructions=excluded.instructions,tags=excluded.tags,status=excluded.status;')
      statements.append('update public.recipe_library set difficulty='+sql(r['difficulty'])+',recommended_goals='+array(r['recommended_goals'])+' where id='+sql(rid)+';')
      if r.get('instructions_source'):
        statements.append('update public.recipe_library set instructions_source='+sql(r['instructions_source'])+' where id='+sql(rid)+';')
      food_ids=[uid('ins:'+i['source_code']) for i in r['ingredients']]
      # Quita ingredientes obsoletos: los que ya no pertenecen a la receta.
      statements.append('delete from public.recipe_ingredients where recipe_id='+sql(rid)+' and food_id not in ('+','.join(sql(fid) for fid in food_ids)+');')
      for i in r['ingredients']:
        statements.append('insert into public.recipe_ingredients(recipe_id,food_id,grams,note) values('+','.join([sql(rid),sql(uid('ins:'+i['source_code'])),str(i['grams']),sql(i['preparation_state'])])+') on conflict(recipe_id,food_id) do update set grams=excluded.grams,note=excluded.note;')
    statements.append("update public.food_library set ingredient_reviewed=true where source_code in ('A2','A7','A53','B29','B79','B85','C34','C55','C71','D4','D16','F26','G11','G14','G20','J3','T43','T53');")
    statements.append('commit;')
    (DEST/'catalog.sql').write_text('\n'.join(statements)+'\n',encoding='utf-8')
    (DEST/'recipes.json').write_text(json.dumps(recipes,ensure_ascii=False,indent=2),encoding='utf-8')
    print(f'{len(foods)} alimentos (INS + suplemento documentado); {len(recipes)} recetas originales, nutrientes comprobados por suma ponderada.')

if __name__=='__main__': main()

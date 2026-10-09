const { describe, it } = require('node:test');
const assert = require('node:assert/strict');
const gymData = require('../project/data/gymData.js');

describe('GymData - Catálogos y BBDD Estática Desacoplada', () => {
  it('contiene la despensa completa dividida en categorías', () => {
    assert.ok(Array.isArray(gymData.PANTRY));
    assert.equal(gymData.PANTRY.length, 5);
    const categories = gymData.PANTRY.map(c => c[0]);
    assert.deepEqual(categories, ['Proteínas', 'Carbohidratos', 'Verduras', 'Lácteos', 'Despensa']);
  });

  it('contiene los objetivos de entrenamiento con sus descripciones', () => {
    assert.ok(Array.isArray(gymData.GOALS));
    assert.equal(gymData.GOALS.length, 5);
    const keys = gymData.GOALS.map(g => g.k);
    assert.ok(keys.includes('grasa'));
    assert.ok(keys.includes('musculo'));
  });

  it('contiene las plantillas de entrenamiento para Push/Pull/Legs y Torso/Pierna', () => {
    assert.ok(gymData.TPL['Push / Pull / Legs']);
    assert.equal(gymData.TPL['Push / Pull / Legs'].length, 3);
    assert.ok(gymData.TPL['Torso / Pierna']);
    assert.equal(gymData.TPL['Torso / Pierna'].length, 2);
  });

  it('contiene la lista de alimentos con macros coherentes', () => {
    assert.ok(Array.isArray(gymData.FOODS));
    assert.ok(gymData.FOODS.length >= 14);
    const pollo = gymData.FOODS.find(f => f[0] === 'Pechuga de pollo');
    assert.ok(pollo);
    assert.equal(pollo[2], 248); // kcal
    assert.equal(pollo[3], 47);  // proteína
  });

  it('contiene el diccionario de sustitutos nutricionales', () => {
    assert.ok(gymData.SUBS);
    assert.ok(gymData.SUBS['Pechuga de pollo']);
    assert.ok(gymData.SUBS['Pechuga de pollo'].length >= 3);
  });

  it('contiene los avisos del gimnasio y los horarios de clases', () => {
    assert.ok(Array.isArray(gymData.AVISOS));
    assert.equal(gymData.AVISOS.length, 5);
    assert.ok(Array.isArray(gymData.CLASSES));
    assert.equal(gymData.CLASSES.length, 6);
  });
});

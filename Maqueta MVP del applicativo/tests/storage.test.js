const { describe, it, beforeEach } = require('node:test');
const assert = require('node:assert/strict');
const storage = require('../src/infrastructure/persistence/StorageAdapter');

describe('StorageAdapter - Persistencia Resiliente', () => {
  beforeEach(() => {
    storage.clear();
  });

  it('guarda y recupera datos en memoria/local de manera exacta', () => {
    storage.set('waterMl', 2250);
    const val = storage.get('waterMl', 0);
    assert.equal(val, 2250);
  });

  it('retorna el valor por defecto si la llave no existe', () => {
    const val = storage.get('inexistente', 999);
    assert.equal(val, 999);
  });

  it('persiste estructuras complejas como objetos y arrays', () => {
    const comidas = {
      diegoDesayuno: true,
      diegoAlmuerzo: false
    };
    storage.set('eaten', comidas);
    const res = storage.get('eaten');
    assert.deepEqual(res, comidas);
  });

  it('elimina llaves correctamente', () => {
    storage.set('temp', 'eliminar');
    assert.equal(storage.get('temp'), 'eliminar');
    storage.remove('temp');
    assert.equal(storage.get('temp'), null);
  });
});

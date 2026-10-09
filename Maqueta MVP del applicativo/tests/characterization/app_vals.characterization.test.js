const { test, describe, before, after } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('fs');
const { disposeComponent } = require('../helpers/dc-harness');

describe('Characterization Test Suite: Monolith appVals() Behavior Harness', () => {
  let CompClass;
  const created = [];

  // appVals() arranca un setInterval (tick) que mantiene vivo el proceso de node:test.
  after(() => created.forEach(disposeComponent));

  before(() => {
    const content = fs.readFileSync('project/Portales Gym 2026.dc.html', 'utf8');
    const startTag = '<script type="text/x-dc" data-dc-script';
    const startIndex = content.indexOf(startTag);
    assert.ok(startIndex !== -1, 'Script data-dc-script must exist');
    const codeStart = content.indexOf('>', startIndex) + 1;
    const codeEnd = content.indexOf('</script>', codeStart);
    const rawScript = content.substring(codeStart, codeEnd).trim();

    // Setup global environment mocks required by Component
    global.DCLogic = class {
      constructor() {
        this.state = {};
        this.props = { accent: '#F2D307' };
        this._t = null;
        this._ti = null;
      }
      setState(patch) {
        if (typeof patch === 'function') {
          Object.assign(this.state, patch(this.state));
        } else {
          Object.assign(this.state, patch);
        }
      }
    };
    global._GD = require('../../project/data/gymData.js');
    global.MetabolicCalculator = require('../../src/domain/services/MetabolicCalculator.js');
    global.BarbellPlateCalculator = require('../../src/domain/services/BarbellPlateCalculator.js');
    global.HydrationService = require('../../src/domain/services/HydrationService.js');
    global.ProgressiveOverloadService = require('../../src/domain/services/ProgressiveOverloadService.js');

    global.React = {
      createElement: (tag, props, ...children) => ({ tag, props, children })
    };
    global.window = {
      PortalesGymData: require('../../project/data/gymData.js'),
      localStorage: {
        getItem: () => null,
        setItem: () => null
      }
    };

    global.document = {
      addEventListener: () => {},
      removeEventListener: () => {}
    };
    global.requestAnimationFrame = (fn) => setTimeout(fn, 16);
    global.cancelAnimationFrame = (id) => clearTimeout(id);

    // Parse class declaration
    const factory = new Function(rawScript + '\nreturn Component;');
    const Raw = factory();
    CompClass = class extends Raw { constructor() { super(); created.push(this); } };
  });

  test('Golden Master: Diego Profile - Baseline Characterization Snapshot', () => {
    const comp = new CompClass();
    comp.state.who = 'diego';
    comp.state.tab = 'inicio';
    comp.state.waterMl = 2250;

    const vals = comp.appVals('#F2D307', '#0b0d09', '#121214', '#1a1a1d', '#86868c');
    console.log('--- ACTUAL KEYS IN DIEGO VALS ---');
    console.log(Object.keys(vals).sort().join(', '));


    // 1. Structural Verification: exact key inventory
    assert.ok(vals !== null && typeof vals === 'object', 'appVals must return an object');
    const keys = Object.keys(vals);
    assert.ok(keys.length >= 200, `Expected at least 200 keys, received: ${keys.length}`);

    // 2. Identity and Demographic Baseline
    assert.equal(vals.pName, 'Diego');
    assert.equal(vals.pFull, 'Diego Mamani Quispe');
    assert.equal(vals.kcalTarget, 2010);
    assert.equal(vals.macroP_goal, 170);
    assert.equal(vals.macroC_goal, 180);
    assert.equal(vals.macroG_goal, 62);

    // 3. Tab Routing State
    assert.equal(vals.tInicio, true);
    assert.equal(vals.tNutri, false);
    assert.equal(vals.tRut, false);
    assert.equal(vals.tProg, false);
    assert.equal(vals.tPerfil, false);

    // 4. Meals Subdomain Integrity
    assert.equal(Array.isArray(vals.meals), true);
    assert.equal(vals.meals.length, 4, 'Diego must have 4 daily meals (Desayuno, Almuerzo, Snack, Cena)');
    assert.equal(vals.meals[0].slot, 'Desayuno');
    assert.equal(vals.meals[1].slot, 'Almuerzo');
    assert.equal(vals.meals[2].slot, 'Snack');
    assert.equal(vals.meals[3].slot, 'Cena');

    // 5. Hydration Subdomain Integrity
    assert.equal(vals.waterMl, 2250);
    assert.equal(vals.waterPct, 75, '2250 ml over 3000 ml goal must be exactly 75%');

    // 6. Workout Routine Subdomain Integrity
    assert.equal(Array.isArray(vals.week), true);
    assert.equal(vals.week.length, 4, 'Diego intermediate has a 4-day split (Torso A, Pierna A, Torso B, Pierna B)');
    assert.equal(vals.week[0].name, 'Torso A');
    assert.equal(vals.week[1].name, 'Pierna A');

    // 7. Gamification & Community Integrity
    assert.ok(Array.isArray(vals.leaders), 'Leaders board must be an array');
    assert.equal(vals.leaders.length, 5);
  });

  test('Golden Master: Rosa Profile - Baseline Characterization Snapshot', () => {
    const comp = new CompClass();
    comp.state.who = 'rosa';
    comp.state.tab = 'nutricion';
    comp.state.waterMl = 1500;

    const vals = comp.appVals('#F2D307', '#0b0d09', '#121214', '#1a1a1d', '#86868c');

    // Identity
    assert.equal(vals.pName, 'Rosa');
    assert.equal(vals.pFull, 'Rosa Ticona Flores');
    assert.equal(vals.kcalTarget, 1950);
    assert.equal(vals.macroP_goal, 110);
    assert.equal(vals.macroC_goal, 267);
    assert.equal(vals.macroG_goal, 49);

    // Routing
    assert.equal(vals.tInicio, false);
    assert.equal(vals.tNutri, true);

    // Hydration
    assert.equal(vals.waterMl, 1500);
    assert.equal(vals.waterPct, 50);

    // Routine (3-day split for beginner)
    assert.equal(vals.week.length, 3, 'Rosa beginner has a 3-day split');
  });


  test('Golden Master: Behavioral State Mutation in appVals() Closures', () => {
    const comp = new CompClass();
    comp.state.who = 'diego';
    comp.state.eaten = {};
    comp.state.waterMl = 2000;

    const initialVals = comp.appVals('#F2D307', '#0b0d09', '#121214', '#1a1a1d', '#86868c');
    assert.equal(initialVals.meals[0].eaten, false);

    // Invoke meal eat closure
    initialVals.meals[0].eatIt();
    assert.equal(comp.state.eaten['diegoDesayuno'], true);

    // Recompute appVals with new state and verify meal is marked
    const updatedVals = comp.appVals('#F2D307', '#0b0d09', '#121214', '#1a1a1d', '#86868c');
    assert.equal(updatedVals.meals[0].eaten, true);
    assert.equal(updatedVals.meals[0].mark, '✓ Ya la comí');
  });
});

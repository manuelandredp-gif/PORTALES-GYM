const { describe, it } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('fs');
const vm = require('vm');

describe('Codebase Integrity & Syntax Test', () => {
  it('valida que el script en Portales Gym 2026.dc.html no tiene errores de sintaxis', () => {
    const content = fs.readFileSync('project/Portales Gym 2026.dc.html', 'utf8');
    const match = content.match(/<script type="text\/x-dc"[^>]*>([\s\S]*?)<\/script>/);
    assert.ok(match, 'Debe existir un bloque <script type="text/x-dc">');

    const code = 'class DCLogic {}; ' + match[1];
    assert.doesNotThrow(() => {
      new vm.Script(code);
    }, 'El código de Component debe ser sintácticamente válido');
  });

  it('valida que server.js no tiene errores de sintaxis', () => {
    const code = fs.readFileSync('server.js', 'utf8');
    assert.doesNotThrow(() => {
      new vm.Script(code);
    });
  });
});

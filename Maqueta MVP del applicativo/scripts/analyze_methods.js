const fs = require('fs');
const content = fs.readFileSync('project/Portales Gym 2026.dc.html', 'utf8');
const scriptMatch = content.match(/<script type="text\/x-dc"[^>]*>([\s\S]*?)<\/script>/);
const lines = scriptMatch[1].split('\n');

const methods = [];
let currentMethod = null;
let currentStart = 0;

for (let i = 0; i < lines.length; i++) {
  const line = lines[i];
  const m = line.match(/^\s{2}([a-zA-Z0-9_$]+)\s*\([^)]*\)\s*\{/);
  if (m) {
    if (currentMethod) {
      methods.push({ name: currentMethod, lines: i - currentStart });
    }
    currentMethod = m[1];
    currentStart = i;
  }
}
if (currentMethod) {
  methods.push({ name: currentMethod, lines: lines.length - currentStart });
}

methods.sort((a,b) => b.lines - a.lines);
console.log('Top métodos en Component por líneas:');
methods.forEach(m => console.log(m.lines.toString().padStart(4) + ' líneas | ' + m.name));

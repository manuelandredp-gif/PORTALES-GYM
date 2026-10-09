const fs = require('fs');

function analyzeBindings(file) {
  const content = fs.readFileSync(file, 'utf8');
  const lines = content.split('\n');
  const results = [];
  lines.forEach((l, i) => {
    const lineNum = i + 1;
    // match on*="..." or on*='...' or on*={{...}}
    const regex = /\s(on[a-zA-Z]+)\s*=\s*(?:"([^"]*)"|'([^']*)')/g;
    let match;
    while ((match = regex.exec(l)) !== null) {
      const attr = match[1];
      const val = match[2] !== undefined ? match[2] : match[3];
      results.push({ line: lineNum, attr, val });
    }
  });
  return results;
}

const appBindings = analyzeBindings('project/Portales Gym 2026.dc.html');
const adminBindings = analyzeBindings('project/Portales Gym Admin.dc.html');

console.log('=== APP TOTAL BINDINGS FOUND:', appBindings.length);
const complex = appBindings.filter(b => !/^[a-zA-Z0-9_$.]+$/.test(b.val.trim()));
console.log('Total non-simple identifier bindings in app:', complex.length);
complex.forEach(c => console.log(`L${c.line} [${c.attr}]: ${c.val}`));

const simple = appBindings.filter(b => /^[a-zA-Z0-9_$.]+$/.test(b.val.trim()));
console.log('Total simple identifier references (e.g. {{ g.pick }}):', simple.length);



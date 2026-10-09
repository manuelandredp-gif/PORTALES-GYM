const fs = require('fs');

const content = fs.readFileSync('project/Portales Gym 2026.dc.html', 'utf8');
const lines = content.split('\n');

const closures = [];

lines.forEach((l, idx) => {
  const lineNum = idx + 1;
  // look for arrow functions or methods containing setState
  if (l.includes('setState(')) {
    closures.push({ line: lineNum, code: l.trim() });
  }
});

console.log('Total setState calls in component script:', closures.length);

// Subclassify into:
// 1. PRESENTATION_UI_STATE: toggling a modal, changing a tab, setting toast, flipping card, view switches.
// 2. DOMAIN_BUSINESS_RULE: updating eaten food, adding/removing pantry items, calculating water, updating weight log, booking classes, altering routine exercises.

const presentation = [];
const domain = [];

closures.forEach(c => {
  const code = c.code;
  if (
    code.includes('Open:') || code.includes('Open :') ||
    code.includes('tab:') || code.includes('screen:') ||
    code.includes('toast:') || code.includes('vipFlipped:') ||
    code.includes('torch:') || code.includes('flashSet:') ||
    code.includes('scanFlash:') || code.includes('modal') ||
    code.includes('dragFrom:') || code.includes('loginError:') ||
    code.includes('loginState:') || code.includes('copiedCode:') ||
    code.includes('who:') || code.includes('nutriTab:') ||
    code.includes('routineMode:')
  ) {
    presentation.push(c);
  } else {
    domain.push(c);
  }
});

console.log('--- PRESENTATION UI STATE (' + presentation.length + ') ---');
presentation.slice(0, 15).forEach(p => console.log(`L${p.line}: ${p.code}`));

console.log('\n--- DOMAIN BUSINESS RULE (' + domain.length + ') ---');
domain.slice(0, 20).forEach(d => console.log(`L${d.line}: ${d.code}`));

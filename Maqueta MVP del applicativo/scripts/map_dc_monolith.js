const fs = require('fs');
const content = fs.readFileSync('project/Portales Gym 2026.dc.html', 'utf8');
const lines = content.split('\n');

console.log('--- ESTRUCTURA GLOBAL ---');
console.log('Total líneas:', lines.length);

lines.forEach((l, idx) => {
  const lineNum = idx + 1;
  const t = l.trim();
  if (t === '<head>' || t === '</head>') console.log(`L${lineNum}: ${t}`);
  if (t.startsWith('<x-dc>') || t.startsWith('</x-dc>')) console.log(`L${lineNum}: ${t}`);
  if (t.startsWith('<script type="text/x-dc"')) console.log(`L${lineNum}: ${t.slice(0, 60)}...`);
  if (t === '</script>') console.log(`L${lineNum}: ${t}`);
  if (t.startsWith('class Component')) console.log(`L${lineNum}: ${t}`);
  if (t.startsWith('renderVals(')) console.log(`L${lineNum}: ${t}`);
  if (t.startsWith('appVals(')) console.log(`L${lineNum}: ${t}`);
  if (t.startsWith('<sc-if value="{{ isLogin }}')) console.log(`L${lineNum} [VIEW]: Screen Login`);
  if (t.startsWith('<sc-if value="{{ isOb }}')) console.log(`L${lineNum} [VIEW]: Screen Onboarding Wizard`);
  if (t.startsWith('<sc-if value="{{ isApp }}')) console.log(`L${lineNum} [VIEW]: Screen Main App`);
  if (t.startsWith('<sc-if value="{{ tInicio }}')) console.log(`L${lineNum} [TAB]: Tab Inicio`);
  if (t.startsWith('<sc-if value="{{ tNutri }}')) console.log(`L${lineNum} [TAB]: Tab Nutricion`);
  if (t.startsWith('<sc-if value="{{ tRut }}')) console.log(`L${lineNum} [TAB]: Tab Rutinas`);
  if (t.startsWith('<sc-if value="{{ tProg }}')) console.log(`L${lineNum} [TAB]: Tab Progreso`);
  if (t.startsWith('<sc-if value="{{ tPerfil }}')) console.log(`L${lineNum} [TAB]: Tab Perfil`);
  if (lineNum >= 1125 && lineNum <= 2213) {
    if (t.startsWith('<!--') || t.startsWith('<sc-if') || t.includes('bottom-bar') || t.includes('nav-bar') || t.includes('modal') || t.includes('sheet') || t.includes('drawer')) {
      console.log(`L${lineNum} [MODAL/SHEET/BAR]: ${t.slice(0, 80)}`);
    }
  }
  if (lineNum >= 2615 && lineNum <= 3283) {
    if (t.startsWith('//') || (t.startsWith('/*') && t.endsWith('*/'))) {
      console.log(`L${lineNum} [APPVALS SECTION]: ${t}`);
    }
  }
});



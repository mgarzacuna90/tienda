// Pruebas de estructura de la tienda (sin dependencias). Ejecutar: node tests/estructura.test.js   (desde la carpeta principal)
// Revisan que index.html cargue todos sus archivos, en orden, que no haya archivos sueltos ni errores de sintaxis,
// que cada id usado por el JavaScript exista en index.html y que no se cuelen claves secretas. No prueban la lógica de la tienda.
const assert = require('assert'), fs = require('fs'), path = require('path'), cp = require('child_process');
const RAIZ = path.join(__dirname, '..');
const leer = p => fs.readFileSync(path.join(RAIZ, p), 'utf8');
let ok = 0, mal = 0;
const t = (n, f) => { try { f(); ok++; console.log('  ok   ' + n) } catch (e) { mal++; console.log('  FALLA ' + n + '\n       ' + e.message) } };
const local = u => !/^(https?:)?\/\//.test(u) && !/^(#|mailto:|data:)/.test(u);
const limpia = u => u.replace(/\?.*$/, '');
const idx = leer('index.html');
const scripts = [...idx.matchAll(/<script[^>]*\ssrc="([^"]+)"/g)].map(m => m[1]).filter(local).map(limpia);
const estilos = [...idx.matchAll(/<link[^>]*\shref="([^"]+)"[^>]*>/g)].filter(m => /rel="stylesheet"/.test(m[0])).map(m => m[1]).filter(local).map(limpia);
const listar = (dir, ext) => fs.readdirSync(path.join(RAIZ, dir), { recursive: true }).filter(f => f.endsWith(ext)).map(f => (dir + '/' + f).replace(/\\/g, '/'));

t('index.html: cada script y hoja de estilos local existe', () => { [...scripts, ...estilos].forEach(f => assert.ok(fs.existsSync(path.join(RAIZ, f)), 'falta ' + f)); assert.ok(scripts.length >= 14 && estilos.length === 4) });
t('orden de carga: app.js (núcleo) primero e inicio.js al final', () => { assert.strictEqual(scripts[0], 'js/nucleo/app.js'); assert.strictEqual(scripts[scripts.length - 1], 'js/inicio.js') });
t('no se carga dos veces el mismo archivo', () => assert.strictEqual(new Set(scripts).size, scripts.length));
t('todo .js de js/ está cargado por index.html (no hay archivos sueltos)', () => { const sueltos = listar('js', '.js').filter(f => !scripts.includes(f)); assert.deepStrictEqual(sueltos, []) });
t('todo .css de css/ está enlazado en index.html', () => { const sueltos = listar('css', '.css').filter(f => !estilos.includes(f)); assert.deepStrictEqual(sueltos, []) });
t('en la raíz solo están index.html, catalogo.html y los documentos de proyecto', () => {
  const permitidos = ['index.html', 'catalogo.html', 'README.md', 'CLAUDE.md', '.gitignore'];
  const raiz = fs.readdirSync(RAIZ, { withFileTypes: true }).filter(e => e.isFile()).map(e => e.name);
  assert.deepStrictEqual(raiz.filter(f => !permitidos.includes(f)), []); permitidos.slice(0, 2).forEach(f => assert.ok(raiz.includes(f), 'falta ' + f)) });
t('inicio.js arma el enlace al catálogo con catalogo.html en la raíz', () => { assert.ok(/new URL\("catalogo\.html"/.test(leer('js/inicio.js'))); assert.ok(fs.existsSync(path.join(RAIZ, 'catalogo.html'))) });
t('sintaxis: todos los .js pasan node --check', () => { listar('js', '.js').concat(listar('tests', '.js')).forEach(f => cp.execFileSync(process.execPath, ['--check', path.join(RAIZ, f)], { stdio: 'pipe' })) });
t('cada id que usa el JavaScript ($("id") / getElementById) existe en index.html', () => {
  const ids = new Set([...idx.matchAll(/\bid="([^"]+)"/g)].map(m => m[1]));
  const usados = new Set(); listar('js', '.js').forEach(f => { for (const m of leer(f).matchAll(/(?:\$|getElementById)\(\s*["']([^"']+)["']\s*\)/g)) usados.add(m[1]) });
  assert.deepStrictEqual([...usados].filter(i => !ids.has(i)), []) });
t('sin claves secretas en el código (service_role, sb_secret_, Resend)', () => {
  const archivos = listar('js', '.js').concat(['index.html', 'catalogo.html']);
  archivos.forEach(f => assert.ok(!/service_role|sb_secret_|\bre_[A-Za-z0-9]{20,}/.test(leer(f)), 'posible clave secreta en ' + f)) });
t('catalogo.html es independiente: no depende de los archivos de js/ ni css/', () => { assert.ok(!/(src|href)="(js|css)\//.test(leer('catalogo.html'))) });
console.log(`\n${ok} ok, ${mal} fallas`); process.exit(mal ? 1 : 0);

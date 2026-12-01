// Genera los iconos "con placa" de Aurora: el dibujo de la app (de Papirus) sobre
// un cuadrado redondeado claro, con el mismo estilo que los iconos propios.
// Uso: node generar-iconos-placa.js <carpeta con svg de Papirus 64x64/apps> <salida iconos/Aurora>
const { chromium } = require('playwright');
const fs = require('fs'), path = require('path');
const [SRC, OUT] = process.argv.slice(2);
const APPS = fs.readFileSync(process.env.LISTA || path.join(__dirname, 'iconos-placa.txt'), 'utf8')
  .split('\n').map(l => l.replace(/#.*/, '').trim()).filter(Boolean);
const TAM = [16, 22, 24, 32, 48, 64, 96, 128, 256];

function placa(svgGlifo, size) {
  const g = Buffer.from(svgGlifo).toString('base64');
  const sombra = size < 32 ? 'none' : `drop-shadow(0 ${(size * .025).toFixed(1)}px ${(size * .03).toFixed(1)}px rgba(0,0,0,.3))`;
  return `<svg width="${size}" height="${size}" viewBox="0 0 100 100" style="display:block;filter:${sombra}">
  <defs><linearGradient id="bg" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#ffffff"/><stop offset="1" stop-color="#e6e9f2"/></linearGradient>
  <clipPath id="c"><rect x="4" y="4" width="92" height="92" rx="22"/></clipPath></defs>
  <g clip-path="url(#c)"><rect x="4" y="4" width="92" height="92" fill="url(#bg)"/>
  <image href="data:image/svg+xml;base64,${g}" x="${size < 32 ? 12 : 17}" y="${size < 32 ? 12 : 17}" width="${size < 32 ? 76 : 66}" height="${size < 32 ? 76 : 66}"/></g>
  <rect x="4.5" y="4.5" width="91" height="91" rx="21.5" fill="none" stroke="rgba(0,0,0,.10)"/></svg>`;
}

(async () => {
  const b = await chromium.launch();
  const p = await b.newPage({ viewport: { width: 256, height: 256 } });
  let hechos = 0;
  for (const linea of APPS) {
    // "nombre" o "nombre=dibujo-de-papirus" (cuando Papirus lo llama de otra forma)
    const [app, dibujo] = linea.includes('=') ? linea.split('=') : [linea, linea];
    const f = path.join(SRC, dibujo + '.svg');
    if (!fs.existsSync(f)) { console.log('falta en Papirus:', app); continue; }
    const svg = fs.readFileSync(fs.realpathSync(f), 'utf8');
    for (const s of TAM) {
      const inner = Math.round(s * 0.9);
      await p.setViewportSize({ width: s, height: s });
      await p.setContent(`<html><head><style>html,body{margin:0;background:transparent}</style></head><body><div style="width:${s}px;height:${s}px;display:flex;align-items:center;justify-content:center">${placa(svg, inner)}</div></body></html>`);
      await p.waitForTimeout(20);
      const d = path.join(OUT, `${s}x${s}/apps`); fs.mkdirSync(d, { recursive: true });
      await p.screenshot({ path: path.join(d, `${app}.png`), omitBackground: true });
    }
    hechos++;
  }
  console.log('iconos con placa:', hechos);
  await b.close();
})();

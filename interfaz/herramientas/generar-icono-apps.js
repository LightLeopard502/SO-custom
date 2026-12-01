// Icono «Aplicaciones» (lanzador): cuadrícula de 9 cuadritos de colores de Aurora.
const { chromium } = require('playwright');
const fs = require('fs'), path = require('path');
const OUT = process.argv[2];
const cols = ['#3FE0FF', '#5BB4FF', '#8B5CFF', '#6E7BFF', '#A86BFF', '#C85CFF', '#8B5CFF', '#D84CF5', '#E040FB'];
function svg(size) {
  const cel = cols.map((c, i) => `<rect x="${24 + (i % 3) * 18}" y="${24 + Math.floor(i / 3) * 18}" width="14" height="14" rx="4" fill="${c}"/>`).join('');
  const sombra = size < 32 ? 'none' : `drop-shadow(0 ${(size * .025).toFixed(1)}px ${(size * .03).toFixed(1)}px rgba(0,0,0,.3))`;
  return `<svg width="${size}" height="${size}" viewBox="0 0 100 100" style="display:block;filter:${sombra}">
  <defs><linearGradient id="bg" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#2a2f45"/><stop offset="1" stop-color="#121524"/></linearGradient>
  <linearGradient id="hl" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff" stop-opacity=".25"/><stop offset=".45" stop-color="#fff" stop-opacity="0"/></linearGradient>
  <clipPath id="c"><rect x="4" y="4" width="92" height="92" rx="22"/></clipPath></defs>
  <g clip-path="url(#c)"><rect x="4" y="4" width="92" height="92" fill="url(#bg)"/>${cel}<rect x="4" y="4" width="92" height="92" fill="url(#hl)"/></g>
  <rect x="4.5" y="4.5" width="91" height="91" rx="21.5" fill="none" stroke="rgba(255,255,255,.28)"/></svg>`;
}
(async () => {
  const b = await chromium.launch(); const p = await b.newPage();
  for (const s of [16, 22, 24, 32, 48, 64, 96, 128, 256]) {
    await p.setViewportSize({ width: s, height: s });
    await p.setContent(`<html><head><style>html,body{margin:0;background:transparent}</style></head><body><div style="width:${s}px;height:${s}px;display:flex;align-items:center;justify-content:center">${svg(Math.round(s * .9))}</div></body></html>`);
    const d = path.join(OUT, `${s}x${s}/apps`); fs.mkdirSync(d, { recursive: true });
    await p.screenshot({ path: path.join(d, 'aurora-apps.png'), omitBackground: true });
  }
  await b.close();
})();

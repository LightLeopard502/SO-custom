// Icono «Mi móvil»: un móvil blanco con su pantalla en degradado Aurora, sobre fondo oscuro.
// Uso: node generar-icono-movil.js <salida iconos/Aurora>
const { chromium } = require('playwright');
const fs = require('fs'), path = require('path');
const OUT = process.argv[2];
function svg(size) {
  const sombra = size < 32 ? 'none' : `drop-shadow(0 ${(size * .025).toFixed(1)}px ${(size * .03).toFixed(1)}px rgba(0,0,0,.3))`;
  return `<svg width="${size}" height="${size}" viewBox="0 0 100 100" style="display:block;filter:${sombra}">
  <defs>
    <linearGradient id="bg" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#2a2f45"/><stop offset="1" stop-color="#121524"/></linearGradient>
    <linearGradient id="pan" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#3FE0FF"/><stop offset=".55" stop-color="#8B5CFF"/><stop offset="1" stop-color="#E040FB"/></linearGradient>
    <linearGradient id="hl" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff" stop-opacity=".25"/><stop offset=".45" stop-color="#fff" stop-opacity="0"/></linearGradient>
    <clipPath id="c"><rect x="4" y="4" width="92" height="92" rx="22"/></clipPath>
  </defs>
  <g clip-path="url(#c)">
    <rect x="4" y="4" width="92" height="92" fill="url(#bg)"/>
    <rect x="31" y="16" width="38" height="68" rx="9" fill="#f4f5fb"/>
    <rect x="34" y="20" width="32" height="60" rx="6.5" fill="url(#pan)"/>
    <circle cx="50" cy="24" r="1.7" fill="#121524"/>
    ${size >= 32 ? `<g fill="#fff" opacity=".9">
      <rect x="38" y="33" width="7" height="7" rx="2"/><rect x="47" y="33" width="7" height="7" rx="2"/><rect x="56" y="33" width="7" height="7" rx="2" opacity=".75"/>
      <rect x="38" y="43" width="7" height="7" rx="2" opacity=".75"/><rect x="47" y="43" width="7" height="7" rx="2"/><rect x="56" y="43" width="7" height="7" rx="2"/>
      <rect x="42" y="72" width="16" height="2.4" rx="1.2"/></g>` : ''}
    <rect x="4" y="4" width="92" height="92" fill="url(#hl)"/>
  </g>
  <rect x="4.5" y="4.5" width="91" height="91" rx="21.5" fill="none" stroke="rgba(255,255,255,.28)"/></svg>`;
}
(async () => {
  const b = await chromium.launch(); const p = await b.newPage();
  for (const s of [16, 22, 24, 32, 48, 64, 96, 128, 256]) {
    await p.setViewportSize({ width: s, height: s });
    await p.setContent(`<html><head><style>html,body{margin:0;background:transparent}</style></head><body><div style="width:${s}px;height:${s}px;display:flex;align-items:center;justify-content:center">${svg(Math.round(s * .9))}</div></body></html>`);
    const d = path.join(OUT, `${s}x${s}/apps`); fs.mkdirSync(d, { recursive: true });
    await p.screenshot({ path: path.join(d, 'aurora-movil.png'), omitBackground: true });
  }
  await b.close();
})();

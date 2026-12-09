// Sonda de WebGL: imprime UNMASKED_RENDERER_WEBGL con las mismas opciones que tools/render.mjs en Linux.
// Sale con 0 si es una GPU NVIDIA y con 1 si no (SwiftShader, llvmpipe, sin WebGL...): entonces se cambia de máquina.
import puppeteer from '/opt/fabrica/node_modules/puppeteer-core/lib/esm/puppeteer/puppeteer-core.js';
const angle = process.env.CHROME_ANGLE || 'gl-egl';
const root = []; // --no-sandbox lo pone el lanzador chrome-fabrica
const b = await puppeteer.launch({ executablePath: process.env.CHROME_PATH || '/usr/local/bin/chrome-fabrica', headless: true,
  args: ['--ignore-gpu-blocklist', '--enable-gpu', '--use-angle=' + angle, '--no-first-run', ...root] });
const p = await b.newPage();
const r = await p.evaluate(() => { const c = document.createElement('canvas'); const g = c.getContext('webgl2') || c.getContext('webgl');
  if (!g) return 'SIN WEBGL'; const e = g.getExtension('WEBGL_debug_renderer_info'); return e ? g.getParameter(e.UNMASKED_RENDERER_WEBGL) : g.getParameter(g.RENDERER); });
await b.close();
console.log(r);
process.exit(/NVIDIA/.test(r) ? 0 : 1);

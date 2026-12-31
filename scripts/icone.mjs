// Convertit public/icone.svg en build/icone.icns, sans outil propre à macOS.
import { readFileSync, writeFileSync } from 'node:fs';
import { chromium } from 'playwright-core';
const nav = await chromium.launch({ executablePath: process.env.CHROME || undefined, args: ['--no-sandbox'] }), page = await nav.newPage();
const svg = readFileSync('public/icone.svg', 'utf8'), blocs = [];
for (const [type, t] of [['ic07', 128], ['ic08', 256], ['ic09', 512], ['ic10', 1024]]) {
  await page.setViewportSize({ width: t, height: t });
  await page.setContent(`<style>body{margin:0}svg{display:block;width:${t}px;height:${t}px}</style>${svg}`);
  const png = await page.screenshot({ omitBackground: true }), e = Buffer.alloc(8);
  e.write(type, 0, 'ascii'); e.writeUInt32BE(png.length + 8, 4); blocs.push(e, png);
}
await nav.close();
const corps = Buffer.concat(blocs), tete = Buffer.alloc(8); tete.write('icns', 0, 'ascii'); tete.writeUInt32BE(corps.length + 8, 4);
writeFileSync('build/icone.icns', Buffer.concat([tete, corps]));

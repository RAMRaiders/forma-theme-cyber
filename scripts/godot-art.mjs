// Writes Cyber's own drawings as SVG files for the Godot theme (godot/art): each category's neon
// picture and its circuit board, from the same code the web theme draws them with.
import { mkdirSync, writeFileSync } from 'node:fs';
import { createServer } from 'vite';

const out = new URL('../godot/art/', import.meta.url);
mkdirSync(out, { recursive: true });
const server = await createServer({ server: { middlewareMode: true }, appType: 'custom', logLevel: 'error' });
try {
  const { categoryArt } = await server.ssrLoadModule('/src/ui/art.ts');
  const { circuitSvg } = await server.ssrLoadModule('/src/ui/circuit.ts');
  const { CATEGORIES } = await server.ssrLoadModule('/src/data/catalog.ts');
  for (const { id } of [...CATEGORIES, { id: 'all' }, { id: 'magazines' }]) {
    const art = categoryArt(id);
    if (art) writeFileSync(new URL(`category-${id}.svg`, out), art.replace('<svg ', '<svg xmlns="http://www.w3.org/2000/svg" '));
    writeFileSync(new URL(`circuit-${id}.svg`, out), circuitSvg(`category:${id}`, [], 0));
  }
} finally {
  await server.close();
}

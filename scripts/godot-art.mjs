// Writes Cyber's own drawings as SVG files for the Godot theme (godot/art): each category's neon
// picture and its circuit board, from the same code the web theme draws them with; the made-up
// box for games with none; and each system's case shape (godot/cases.json).
import { copyFileSync, mkdirSync, writeFileSync } from 'node:fs';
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
  for (const side of ['front', 'back']) {
    copyFileSync(new URL(`../public/default/box-${side}.svg`, import.meta.url), new URL(`box-${side}.svg`, out));
  }
  // Each system's case: [width over height, depth over height]; `*` for any other.
  const { caseShape } = await server.ssrLoadModule('/src/data/cases.ts');
  const { readFileSync } = await import('node:fs');
  const listed = readFileSync(new URL('../src/data/cases.ts', import.meta.url), 'utf8');
  const systems = new Set([...listed.matchAll(/'([a-z0-9+_-]+)'/g)].map((m) => m[1]));
  const cases = { '*': [caseShape('').ratio, caseShape('').depth] };
  for (const system of systems) {
    const shape = caseShape(system);
    if (shape !== caseShape('')) cases[system] = [shape.ratio, shape.depth];
  }
  writeFileSync(new URL('../cases.json', out), JSON.stringify(cases) + '\n');
} finally {
  await server.close();
}

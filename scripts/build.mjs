// Builds the static site into ./public (used by Vercel and by `npm run dev`).
import { build } from 'esbuild';
import { mkdir, copyFile, writeFile, rm, readdir } from 'node:fs/promises';

const out = 'public';
// empty ./public (keep the folder itself, so a running preview server doesn't block the build)
await mkdir(out, { recursive: true });
for (const f of await readdir(out)) await rm(`${out}/${f}`, { recursive: true, force: true });
await mkdir(out, { recursive: true });

// Neon SDK (auth + Data API) as one browser script → public/sdk.js
await build({
  entryPoints: ['web/sdk-entry.js'],
  bundle: true,
  minify: true,
  format: 'iife',
  platform: 'browser',
  target: 'es2020',
  outfile: `${out}/sdk.js`,
  logLevel: 'warning',
});

for (const f of ['index.html', 'icon.svg', 'icon.png']) await copyFile(`web/${f}`, `${out}/${f}`);

await writeFile(`${out}/manifest.webmanifest`, JSON.stringify({
  name: 'Daftar', short_name: 'Daftar', start_url: '/', display: 'standalone',
  background_color: '#0b3a36', theme_color: '#0b3a36',
  icons: [{ src: '/icon.png', sizes: '512x512', type: 'image/png' }, { src: '/icon.svg', sizes: 'any', type: 'image/svg+xml' }],
}));

console.log('Built ./public');

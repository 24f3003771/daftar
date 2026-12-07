// Daftar web server (Neon Function).
// Serves the app's files from the public "daftar-web" storage bucket on this branch, same-origin,
// gzip-compressed and with strict security headers. All data goes browser → Neon Auth / Data API.
import { gzipSync } from 'node:zlib';

const BUCKET = 'https://br-wandering-sound-biod2c77.storage.c-5.ap-southeast-1.aws.neon.tech/daftar-web';
const NEON_HOSTS = 'https://ep-solitary-sun-bibjn99r.neonauth.c-5.ap-southeast-1.aws.neon.tech https://ep-solitary-sun-bibjn99r.apirest.c-5.ap-southeast-1.aws.neon.tech';
const TTL_MS = 60_000; // re-read files from the bucket at most once a minute

const SECURITY = {
  'x-content-type-options': 'nosniff',
  'referrer-policy': 'no-referrer',
  'x-frame-options': 'DENY',
  'permissions-policy': 'camera=(), microphone=(), geolocation=()',
  'strict-transport-security': 'max-age=31536000',
  'content-security-policy': [
    "default-src 'self'",
    "script-src 'self' 'unsafe-inline'",
    "style-src 'self' 'unsafe-inline' https://fonts.googleapis.com",
    'font-src https://fonts.gstatic.com',
    "img-src 'self' data:",
    `connect-src 'self' ${NEON_HOSTS}`,
    "frame-ancestors 'none'",
    "base-uri 'none'",
    "form-action 'none'",
  ].join('; '),
};

const ROUTES = {
  '/': { key: 'index.html', type: 'text/html; charset=utf-8', cache: 'no-cache', gzip: true },
  '/sdk.js': { key: 'sdk.js', type: 'text/javascript; charset=utf-8', cache: 'public, max-age=3600', gzip: true },
  '/icon.svg': { key: 'icon.svg', type: 'image/svg+xml', cache: 'public, max-age=86400', gzip: true },
  '/icon.png': { key: 'icon.png', type: 'image/png', cache: 'public, max-age=86400', gzip: false },
};
const MANIFEST = JSON.stringify({
  name: 'Daftar', short_name: 'Daftar', start_url: '/', display: 'standalone',
  background_color: '#0b3a36', theme_color: '#0b3a36',
  icons: [{ src: '/icon.png', sizes: '512x512', type: 'image/png' }, { src: '/icon.svg', sizes: 'any', type: 'image/svg+xml' }],
});

const cache = new Map(); // key -> { at, body: Buffer, gz: Buffer|null }
async function asset(route) {
  const hit = cache.get(route.key);
  if (hit && Date.now() - hit.at < TTL_MS) return hit;
  try {
    const res = await fetch(`${BUCKET}/${route.key}`);
    if (!res.ok) throw new Error(`bucket ${res.status}`);
    const body = Buffer.from(await res.arrayBuffer());
    const entry = { at: Date.now(), body, gz: route.gzip ? gzipSync(body, { level: 9 }) : null };
    cache.set(route.key, entry);
    return entry;
  } catch (err) {
    if (hit) return hit; // serve the last good copy if the bucket hiccups
    throw err;
  }
}

const handler = {
  async fetch(request) {
    if (request.method !== 'GET' && request.method !== 'HEAD') {
      return new Response('Method not allowed', { status: 405, headers: { allow: 'GET, HEAD', ...SECURITY } });
    }
    const path = new URL(request.url).pathname;
    if (path === '/manifest.webmanifest') {
      return new Response(MANIFEST, { headers: { 'content-type': 'application/manifest+json', 'cache-control': 'public, max-age=86400', ...SECURITY } });
    }
    const route = ROUTES[path === '/index.html' ? '/' : path];
    if (!route) return new Response('Not found', { status: 404, headers: { 'content-type': 'text/plain', ...SECURITY } });
    let a;
    try { a = await asset(route); } catch {
      return new Response('Daftar is waking up — please reload in a moment.', { status: 503, headers: { 'content-type': 'text/plain; charset=utf-8', 'retry-after': '5', ...SECURITY } });
    }
    const gz = a.gz && /\bgzip\b/.test(request.headers.get('accept-encoding') || '');
    return new Response(request.method === 'HEAD' ? null : gz ? a.gz : a.body, {
      headers: { 'content-type': route.type, 'cache-control': route.cache, vary: 'accept-encoding', ...(gz ? { 'content-encoding': 'gzip' } : {}), ...SECURITY },
    });
  },
};

export default handler;

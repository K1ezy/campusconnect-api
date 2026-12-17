import http from 'node:http';
import { createReadStream, statSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import path from 'node:path';
import { createBrotliCompress } from 'node:zlib';

const root = fileURLToPath(new URL('./build/presentation/', import.meta.url));
const types = {
  '.html': 'text/html', '.js': 'text/javascript', '.wasm': 'application/wasm',
  '.json': 'application/json', '.css': 'text/css', '.png': 'image/png',
  '.svg': 'image/svg+xml', '.woff2': 'font/woff2', '.ttf': 'font/ttf',
};
const routes = {
  GET: /^\/api\/(students|v1\/(health|auth\/me|chatbot\/(info|history)))$/,
  POST: /^\/api\/v1\/(auth\/(login|register|logout)|chatbot)$/,
  DELETE: /^\/api\/v1\/chatbot\/history\/[\w.-]+$/,
};

let pending = 0;
async function forward(req, res) {
  if (pending >= 5) return res.writeHead(429).end();
  pending++;
  try {
    const headers = { Accept: 'application/json', 'Content-Type': 'application/json' };
    if (req.headers.authorization) headers.Authorization = req.headers.authorization;
    let body;
    if (req.method === 'POST') {
      const chunks = [];
      let size = 0;
      for await (const chunk of req) {
        size += chunk.length;
        if (size > 16384) return res.writeHead(413).end();
        chunks.push(chunk);
      }
      body = Buffer.concat(chunks);
    }
    const response = await fetch('http://127.0.0.1:8177' + req.url, {
      method: req.method, headers, body, redirect: 'error', signal: AbortSignal.timeout(45000),
    });
    const data = await response.json();
    res.writeHead(response.status, { 'Content-Type': 'application/json', 'Cache-Control': 'no-store' });
    res.end(JSON.stringify(data));
  } catch {
    res.writeHead(502).end();
  } finally {
    pending--;
  }
}

http.createServer((req, res) => {
  const pathname = req.url.split('?')[0];
  if (Object.hasOwn(routes, req.method) && routes[req.method].test(pathname)) {
    return forward(req, res);
  }
  if (req.method !== 'GET' || !/^\/[\w./-]*$/.test(pathname) || pathname.includes('..')) {
    return res.writeHead(404).end();
  }
  const file = path.join(root, pathname === '/' ? 'index.html' : pathname);
  if (!statSync(file, { throwIfNoEntry: false })?.isFile()) return res.writeHead(404).end();
  const extension = path.extname(file);
  res.setHeader('Content-Type', types[extension] ?? 'application/octet-stream');
  const stream = createReadStream(file);
  stream.on('error', () => res.destroy());
  if (['.js', '.wasm'].includes(extension) && req.headers['accept-encoding']?.includes('br')) {
    res.setHeader('Content-Encoding', 'br');
    res.setHeader('Vary', 'Accept-Encoding');
    stream.pipe(createBrotliCompress({ params: { 1: 4 } })).pipe(res);
  } else {
    stream.pipe(res);
  }
}).listen(8176, '127.0.0.1');

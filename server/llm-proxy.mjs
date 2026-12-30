import { createServer } from 'node:http';
import { readFile, stat } from 'node:fs/promises';
import { extname, join, resolve, sep } from 'node:path';
import { fileURLToPath } from 'node:url';
import {
  buildSystemPrompt,
  filterForgottenHistory,
  parseModelContent,
  sanitizeContext,
} from './p0-prompt.mjs';

const ROOT = resolve(fileURLToPath(new URL('..', import.meta.url)));
try {
  process.loadEnvFile(join(ROOT, '.env'));
} catch (_) {
  // .env is optional; the key can also come from the process environment.
}
const PORT = Number(process.env.PORT ?? 8766);
const HOST = process.env.HOST ?? '127.0.0.1';
const WEB_DIR = resolve(process.env.WEB_DIR ?? join(ROOT, 'build', 'web'));
const MODEL = process.env.DEEPSEEK_MODEL ?? 'deepseek-flash';
const API = 'https://api.deepseek.com/chat/completions';
const ALLOWED = (process.env.ALLOWED_ORIGIN ?? '')
  .split(',')
  .map((item) => item.trim())
  .filter(Boolean);
const MAX_BODY = 32 * 1024;
const RATE_WINDOW = 60_000;
const RATE_MAX = 30;
const rate = new Map();
const MIME = {
  '.html': 'text/html; charset=utf-8',
  '.js': 'text/javascript; charset=utf-8',
  '.mjs': 'text/javascript; charset=utf-8',
  '.json': 'application/json; charset=utf-8',
  '.css': 'text/css; charset=utf-8',
  '.png': 'image/png',
  '.jpg': 'image/jpeg',
  '.jpeg': 'image/jpeg',
  '.webp': 'image/webp',
  '.svg': 'image/svg+xml',
  '.ico': 'image/x-icon',
  '.wasm': 'application/wasm',
  '.otf': 'font/otf',
  '.ttf': 'font/ttf',
  '.woff': 'font/woff',
  '.woff2': 'font/woff2',
  '.txt': 'text/plain; charset=utf-8',
};

function cors(origin) {
  if (!origin) return {};
  if (!ALLOWED.length || ALLOWED.includes(origin)) {
    return { 'Access-Control-Allow-Origin': origin, Vary: 'Origin' };
  }
  return null;
}

function sendJson(res, status, payload, origin) {
  const headers = cors(origin);
  if (headers === null) {
    res.writeHead(403, { 'content-type': 'application/json; charset=utf-8' });
    res.end(JSON.stringify({ error: 'origin_not_allowed' }));
    return;
  }
  res.writeHead(status, {
    'content-type': 'application/json; charset=utf-8',
    ...headers,
  });
  res.end(JSON.stringify(payload));
}

function allowRequest(ip) {
  const now = Date.now();
  const item = rate.get(ip);
  if (!item || now >= item.reset) {
    rate.set(ip, { count: 1, reset: now + RATE_WINDOW });
    return true;
  }
  if (item.count >= RATE_MAX) return false;
  item.count += 1;
  return true;
}

function sanitizeMessages(raw) {
  if (!Array.isArray(raw)) return null;
  const messages = [];
  for (const item of raw.slice(-12)) {
    if (!item || typeof item !== 'object') continue;
    const role = item.role === 'assistant' || item.role === 'user' ? item.role : null;
    const content = typeof item.content === 'string' ? item.content.trim() : '';
    if (!role || !content) continue;
    messages.push({ role, content: content.slice(0, 2000) });
  }
  if (!messages.length || messages[messages.length - 1].role !== 'user') return null;
  return messages;
}

async function readBody(req) {
  let size = 0;
  const chunks = [];
  for await (const chunk of req) {
    size += chunk.length;
    if (size > MAX_BODY) throw new Error('too_large');
    chunks.push(chunk);
  }
  return Buffer.concat(chunks).toString('utf8');
}

async function serveStatic(req, res, pathname) {
  let decoded;
  try {
    decoded = decodeURIComponent(pathname);
  } catch (_) {
    res.writeHead(400);
    res.end('Bad request');
    return;
  }
  if (!decoded || decoded === '/') decoded = '/index.html';
  if (decoded.endsWith('/')) decoded += 'index.html';
  const target = resolve(WEB_DIR, `.${decoded}`);
  if (target !== WEB_DIR && !target.startsWith(`${WEB_DIR}${sep}`)) {
    res.writeHead(403);
    res.end('Forbidden');
    return;
  }
  let file = target;
  try {
    const info = await stat(file);
    if (info.isDirectory()) file = join(file, 'index.html');
  } catch (_) {
    res.writeHead(404, { 'content-type': 'text/plain; charset=utf-8' });
    res.end('Not found');
    return;
  }
  try {
    const data = await readFile(file);
    res.writeHead(200, {
      'content-type': MIME[extname(file).toLowerCase()] ?? 'application/octet-stream',
      'content-length': data.length,
      'cache-control':
        file.endsWith('index.html') || file.endsWith('sw.js')
          ? 'no-cache'
          : 'public, max-age=3600',
    });
    res.end(req.method === 'HEAD' ? undefined : data);
  } catch (_) {
    res.writeHead(404);
    res.end('Not found');
  }
}

const server = createServer(async (req, res) => {
  const origin = req.headers.origin;
  const url = new URL(req.url ?? '/', `http://${req.headers.host ?? `${HOST}:${PORT}`}`);

  if (url.pathname === '/api/llm/chat') {
    if (req.method === 'OPTIONS') {
      const headers = cors(origin);
      if (headers === null) {
        res.writeHead(403);
        res.end();
        return;
      }
      res.writeHead(204, {
        ...headers,
        'Access-Control-Allow-Methods': 'POST, OPTIONS',
        'Access-Control-Allow-Headers': 'Content-Type',
      });
      res.end();
      return;
    }
    if (req.method !== 'POST') {
      sendJson(res, 405, { error: 'method_not_allowed' }, origin);
      return;
    }
    if (cors(origin) === null) {
      sendJson(res, 403, { error: 'origin_not_allowed' }, origin);
      return;
    }
    const key = process.env.DEEPSEEK_API_KEY;
    if (!key) {
      sendJson(res, 503, { error: 'llm_not_configured' }, origin);
      return;
    }
    const ip = req.socket.remoteAddress ?? 'unknown';
    if (!allowRequest(ip)) {
      sendJson(res, 429, { error: 'rate_limited' }, origin);
      return;
    }
    let messages;
    let context = null;
    try {
      const body = JSON.parse(await readBody(req));
      messages = sanitizeMessages(body?.messages);
      context = sanitizeContext(body?.context);
    } catch (_) {
      sendJson(res, 400, { error: 'bad_request' }, origin);
      return;
    }
    if (messages === null) {
      sendJson(res, 400, { error: 'bad_messages' }, origin);
      return;
    }
    try {
      const upstream = await fetch(API, {
        method: 'POST',
        headers: {
          Authorization: `Bearer ${key}`,
          'Content-Type': 'application/json',
        },
        body: JSON.stringify({
          model: MODEL,
          messages: [
            { role: 'system', content: buildSystemPrompt(context) },
            ...filterForgottenHistory(messages, context?.forgottenMemories),
          ],
          response_format: { type: 'json_object' },
          temperature: 0.5,
          max_tokens: 700,
          stream: false,
          thinking: { type: 'disabled' },
        }),
        signal: AbortSignal.timeout(18_000),
      });
      if (!upstream.ok) {
        console.warn(`[llm-proxy] DeepSeek HTTP ${upstream.status}`);
        sendJson(res, 502, { error: 'upstream_failed' }, origin);
        return;
      }
      const data = await upstream.json();
      const parsed = parseModelContent(data?.choices?.[0]?.message?.content);
      if (!parsed?.reply) {
        sendJson(res, 502, { error: 'empty_reply' }, origin);
        return;
      }
      const onboardingActive =
        context?.onboardingCompleted === false &&
        context?.onboarding &&
        typeof context.onboarding === 'object';
      parsed.onboardingPatch = onboardingActive
        ? parsed.onboardingPatch || null
        : null;
      sendJson(res, 200, parsed, origin);
    } catch (error) {
      console.warn('[llm-proxy] upstream error', error?.name ?? 'unknown');
      sendJson(res, 502, { error: 'upstream_failed' }, origin);
    }
    return;
  }

  if (req.method !== 'GET' && req.method !== 'HEAD') {
    res.writeHead(405);
    res.end();
    return;
  }
  await serveStatic(req, res, url.pathname);
});

server.listen(PORT, HOST, () => {
  console.log(`[llm-proxy] http://${HOST}:${PORT}`);
  if (!process.env.DEEPSEEK_API_KEY) {
    console.warn('[llm-proxy] DEEPSEEK_API_KEY is not configured; free-form turns fall back.');
  }
});

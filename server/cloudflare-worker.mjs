// Cloudflare Worker: forwards free-form turns to DeepSeek with the P0 prompt and
// the current Store snapshot. Deploy: see README ("DeepSeek 代理").
import {
  buildSystemPrompt,
  parseModelContent,
  sanitizeContext,
} from './p0-prompt.mjs';

const API = 'https://api.deepseek.com/chat/completions';
const MAX_BODY = 32 * 1024;
const MAX_MESSAGES = 12;

function cors(origin, env) {
  if (!origin) return {};
  const allowed = (env.ALLOWED_ORIGIN || '')
    .split(',')
    .map((item) => item.trim())
    .filter(Boolean);
  if (!allowed.length || allowed.includes(origin)) {
    return { 'Access-Control-Allow-Origin': origin, Vary: 'Origin' };
  }
  return null;
}

function sendJson(payload, status, origin, env) {
  const headers = cors(origin, env);
  if (headers === null) {
    return Response.json({ error: 'origin_not_allowed' }, { status: 403 });
  }
  return Response.json(payload, { status, headers });
}

function sanitizeMessages(raw) {
  if (!Array.isArray(raw)) return null;
  const messages = [];
  for (const item of raw.slice(-MAX_MESSAGES)) {
    if (!item || typeof item !== 'object') continue;
    const role = item.role === 'assistant' || item.role === 'user' ? item.role : null;
    const content = typeof item.content === 'string' ? item.content.trim() : '';
    if (!role || !content) continue;
    messages.push({ role, content: content.slice(0, 2000) });
  }
  if (!messages.length || messages[messages.length - 1].role !== 'user') return null;
  return messages;
}

export default {
  async fetch(request, env) {
    const origin = request.headers.get('Origin');
    const url = new URL(request.url);
    if (url.pathname !== '/api/llm/chat' && url.pathname !== '/') {
      return new Response('Not found', { status: 404 });
    }
    if (request.method === 'OPTIONS') {
      const headers = cors(origin, env);
      if (headers === null) return new Response(null, { status: 403 });
      return new Response(null, {
        status: 204,
        headers: {
          ...headers,
          'Access-Control-Allow-Methods': 'POST, OPTIONS',
          'Access-Control-Allow-Headers': 'Content-Type',
        },
      });
    }
    if (request.method !== 'POST') return new Response('Method not allowed', { status: 405 });
    if (cors(origin, env) === null) {
      return Response.json({ error: 'origin_not_allowed' }, { status: 403 });
    }
    if (!env.DEEPSEEK_API_KEY) {
      return sendJson({ error: 'llm_not_configured' }, 503, origin, env);
    }
    const text = await request.text();
    if (text.length > MAX_BODY) {
      return sendJson({ error: 'too_large' }, 413, origin, env);
    }
    let raw;
    try {
      raw = JSON.parse(text);
    } catch (_) {
      return sendJson({ error: 'bad_request' }, 400, origin, env);
    }
    const messages = sanitizeMessages(raw?.messages);
    if (messages === null) {
      return sendJson({ error: 'bad_messages' }, 400, origin, env);
    }
    const context = sanitizeContext(raw?.context);
    try {
      const upstream = await fetch(API, {
        method: 'POST',
        headers: {
          Authorization: `Bearer ${env.DEEPSEEK_API_KEY}`,
          'Content-Type': 'application/json',
        },
        body: JSON.stringify({
          model: env.DEEPSEEK_MODEL || 'deepseek-flash',
          messages: [
            { role: 'system', content: buildSystemPrompt(context) },
            ...messages,
          ],
          response_format: { type: 'json_object' },
          temperature: 0.5,
          max_tokens: 650,
          stream: false,
        }),
        signal: AbortSignal.timeout(25000),
      });
      if (!upstream.ok) {
        return sendJson({ error: 'upstream_failed' }, 502, origin, env);
      }
      const data = await upstream.json();
      const parsed = parseModelContent(data?.choices?.[0]?.message?.content);
      if (!parsed?.reply) return sendJson({ error: 'empty_reply' }, 502, origin, env);
      return sendJson(parsed, 200, origin, env);
    } catch (_) {
      return sendJson({ error: 'upstream_failed' }, 502, origin, env);
    }
  },
};

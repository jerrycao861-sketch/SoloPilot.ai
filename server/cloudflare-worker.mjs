// Cloudflare Worker: forwards free-form turns to DeepSeek with the P0 prompt and
// the current Store snapshot. Deploy: see README ("DeepSeek 代理").
import {
  buildSystemPrompt,
  filterForgottenHistory,
  parseModelContent,
  sanitizeContext,
} from './p0-prompt.mjs';
import { bochaMcpWebSearch } from './bocha-mcp.mjs';
import {
  buildMarketBenchmark,
  buildMarketQueries,
  parseBochaMcpText,
  sanitizeMarketRequest,
} from './market-quote.mjs';
import {
  cachedBochaSearch,
  normalizeExternalSources,
  planExternalSearch,
  renumberCitations,
} from './external-search.mjs';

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

async function handleMarketQuote(raw, env, origin) {
  const request = sanitizeMarketRequest(raw);
  if (!request) {
    return sendJson(
      { ok: false, error: 'bad_request', message: '缺少有效的报价信息' },
      400,
      origin,
      env,
    );
  }
  if (!env.BOCHA_API_KEY) {
    return sendJson(
      {
        ok: false,
        error: 'bocha_not_configured',
        message: '博查实时搜索尚未配置密钥',
      },
      200,
      origin,
      env,
    );
  }
  const attempts = [
    buildMarketQueries(request),
    buildMarketQueries(request, { fallback: true }),
  ];
  let lastFailure = null;
  for (let i = 0; i < attempts.length; i++) {
    const attempt = attempts[i];
    const search = await bochaMcpWebSearch(attempt.query, env, {
      freshness: attempt.freshness,
      count: 10,
    });
    if (!search.ok) {
      lastFailure = search;
      // Auth / quota errors won't improve by changing the wording.
      if (search.error !== 'bocha_unavailable' && search.error !== 'bocha_timeout') {
        break;
      }
      continue;
    }
    const results = parseBochaMcpText(search.text);
    if (results.length || i === attempts.length - 1) {
      return sendJson(
        {
          ok: true,
          quote: buildMarketBenchmark(results, {
            taskTitle: request.taskTitle,
            query: attempt.query,
            fetchedAt: new Date().toISOString(),
          }),
        },
        200,
        origin,
        env,
      );
    }
  }
  return sendJson(
    {
      ok: false,
      error: lastFailure?.error || 'bocha_unavailable',
      message: lastFailure?.message || '博查实时搜索暂时不可用，请稍后重试',
      upstreamStatus: lastFailure?.upstreamStatus ?? null,
    },
    200,
    origin,
    env,
  );
}

export default {
  async fetch(request, env) {
    const origin = request.headers.get('Origin');
    const url = new URL(request.url);
    const isLlm = url.pathname === '/api/llm/chat';
    const isMarket = url.pathname === '/api/market/quote';
    if (!isLlm && !isMarket && url.pathname !== '/') {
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
    if (isMarket) {
      return handleMarketQuote(raw, env, origin);
    }
    if (!env.DEEPSEEK_API_KEY) {
      return sendJson({ error: 'llm_not_configured' }, 503, origin, env);
    }
    const messages = sanitizeMessages(raw?.messages);
    if (messages === null) {
      return sendJson({ error: 'bad_messages' }, 400, origin, env);
    }
    const context = sanitizeContext(raw?.context);
    // Code-side gate: local schedule/ledger/arrears/preference questions never
    // reach Bocha; only the four outside-world categories do. A failed or slow
    // search degrades silently to an honest estimate-based answer.
    const latestUser =
      [...messages].reverse().find((item) => item.role === 'user')?.content || '';
    const plan = planExternalSearch(latestUser, context || {});
    let externalSearch = null;
    if (plan.search) {
      try {
        const found = await Promise.race([
          cachedBochaSearch(plan.query, env, {
            freshness: plan.freshness,
            count: 5,
            timeoutMs: 5000,
          }),
          new Promise((resolve) =>
            setTimeout(
              () => resolve({ ok: false, error: 'search_deadline' }),
              5000,
            ),
          ),
        ]);
        if (found.ok) {
          const sources = normalizeExternalSources(found.text, { max: 5 });
          if (sources.length) {
            externalSearch = {
              query: plan.query,
              category: plan.category,
              fetchedAt: found.fetchedAt || new Date().toISOString(),
              cached: Boolean(found.cached),
              sources,
            };
          }
        }
      } catch (_) {
        externalSearch = null;
      }
    }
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
            {
              role: 'system',
              content: buildSystemPrompt(context, {
                externalSearch,
                searchAttempted: plan.search,
              }),
            },
            ...filterForgottenHistory(messages, context?.forgottenMemories),
          ],
          response_format: { type: 'json_object' },
          temperature: 0.5,
          max_tokens: 700,
          stream: false,
          thinking: { type: 'disabled' },
        }),
        signal: AbortSignal.timeout(18000),
      });
      if (!upstream.ok) {
        return sendJson({ error: 'upstream_failed' }, 502, origin, env);
      }
      const data = await upstream.json();
      const rawContent = data?.choices?.[0]?.message?.content;
      if (data?.choices?.[0]?.finish_reason === 'length') {
        console.warn('[llm] finish_reason=length; response hit max_tokens, parser will salvage JSON');
      }
      const parsed = parseModelContent(rawContent);
      if (!parsed?.reply) {
        console.warn(
          '[llm] empty reply',
          JSON.stringify({
            finish: data?.choices?.[0]?.finish_reason,
            usage: data?.usage,
            rawLen: typeof rawContent === 'string' ? rawContent.length : -1,
            rawHead: typeof rawContent === 'string' ? rawContent.slice(0, 120) : '',
            hasOnboarding: Boolean(context?.onboarding),
          }),
        );
        return sendJson({ error: 'empty_reply' }, 502, origin, env);
      }
      const response = { ...parsed };
      const onboardingActive =
        context?.onboardingCompleted === false &&
        context?.onboarding &&
        typeof context.onboarding === 'object';
      if (onboardingActive) {
        response.onboardingPatch = parsed.onboardingPatch || null;
      } else {
        response.onboardingPatch = null;
      }
      if (externalSearch) {
        const cited = renumberCitations(parsed.reply, externalSearch.sources);
        response.reply = cited.reply;
        response.sources = cited.sources;
        response.search = {
          query: externalSearch.query,
          category: externalSearch.category,
          fetchedAt: externalSearch.fetchedAt,
          cached: externalSearch.cached,
        };
      }
      return sendJson(response, 200, origin, env);
    } catch (_) {
      return sendJson({ error: 'upstream_failed' }, 502, origin, env);
    }
  },
};

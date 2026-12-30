// Bocha Search through its Streamable HTTP MCP server.
//
// The supplied key is an MCP-scoped Bocha key: it authenticates against
// mcp.bochaai.com (initialize / tools/list succeed) while the plain REST
// endpoint answers 401. We therefore call the official `bocha_web_search`
// tool over MCP and never expose the key to the H5.

const DEFAULT_MCP_URL = 'https://mcp.bochaai.com/mcp';
const MAX_TOOL_TEXT = 300000;

function timeoutSignal(ms) {
  if (typeof AbortSignal?.timeout === 'function') return AbortSignal.timeout(ms);
  const controller = new AbortController();
  setTimeout(() => controller.abort(), ms);
  return controller.signal;
}

/** Parse either a JSON body or an SSE stream into JSON-RPC message objects. */
export function parseMcpPayload(text) {
  const raw = String(text || '');
  const out = [];
  for (const block of raw.split(/\r?\n\r?\n/)) {
    const data = block
      .split(/\r?\n/)
      .filter((line) => line.startsWith('data:'))
      .map((line) => line.slice(5).trimStart())
      .join('\n')
      .trim();
    if (!data) continue;
    try {
      out.push(JSON.parse(data));
    } catch (_) {
      // ignore non-JSON keepalive blocks
    }
  }
  if (!out.length) {
    try {
      out.push(JSON.parse(raw));
    } catch (_) {
      // not JSON
    }
  }
  return out;
}

function upstreamStatusFrom(text) {
  const match = /HTTP error occurred:\s*(\d{3})/i.exec(text || '');
  return match ? Number(match[1]) : null;
}

function classifyFailure(status, text) {
  const upstream = upstreamStatusFrom(text);
  const code = upstream || status;
  if (code === 401 || /invalid api key/i.test(text || '')) {
    return {
      ok: false,
      error: 'bocha_auth_failed',
      upstreamStatus: 401,
      message: '博查搜索鉴权失败（401）：该 Key 尚未开通 Web Search API 或已失效',
    };
  }
  if (code === 403 || /not have enough money/i.test(text || '')) {
    return {
      ok: false,
      error: 'bocha_quota_exceeded',
      upstreamStatus: 403,
      message: '博查搜索账户余额或权限不足（403）',
    };
  }
  if (code === 429 || /reach(ed)? the request limit/i.test(text || '')) {
    return {
      ok: false,
      error: 'bocha_rate_limited',
      upstreamStatus: 429,
      message: '博查搜索请求太频繁，请稍后重试',
    };
  }
  return {
    ok: false,
    error: 'bocha_unavailable',
    upstreamStatus: upstream || status || null,
    message: '博查实时搜索暂时不可用，请稍后重试',
  };
}

/**
 * Search Bocha via MCP `bocha_web_search`.
 * Returns either `{ok:true, text}` (the MCP text format: Title/URL/Description/…)
 * or `{ok:false, error, message, upstreamStatus?}`.
 */
export async function bochaMcpWebSearch(query, env, options = {}) {
  const token = String(env?.BOCHA_API_KEY || '').trim();
  if (!token) {
    return {
      ok: false,
      error: 'bocha_not_configured',
      message: '博查实时搜索尚未配置密钥',
    };
  }
  const endpoint = String(env?.BOCHA_MCP_URL || DEFAULT_MCP_URL).trim();
  const baseHeaders = {
    Authorization: `Bearer ${token}`,
    'Content-Type': 'application/json',
    Accept: 'application/json, text/event-stream',
  };
  const freshness = options.freshness || 'oneYear';
  const count = Math.max(1, Math.min(Number(options.count) || 10, 20));
  const budgetMs = Math.max(1500, Math.min(Number(options.timeoutMs) || 28000, 60000));
  const budgetSignal = timeoutSignal(budgetMs);

  try {
    const init = await fetch(endpoint, {
      method: 'POST',
      headers: baseHeaders,
      body: JSON.stringify({
        jsonrpc: '2.0',
        id: 1,
        method: 'initialize',
        params: {
          protocolVersion: '2025-03-26',
          capabilities: {},
          clientInfo: { name: 'solopilot-market-tool', version: '1.0' },
        },
      }),
      signal: budgetSignal,
    });
    const initText = await init.text();
    if (!init.ok) return classifyFailure(init.status, initText);
    const initMessages = parseMcpPayload(initText);
    if (initMessages.some((m) => m?.error)) {
      return classifyFailure(init.status, JSON.stringify(initMessages[0]?.error || ''));
    }
    const session = init.headers.get('mcp-session-id');
    const headers = session ? { ...baseHeaders, 'Mcp-Session-Id': session } : baseHeaders;

    const ack = await fetch(endpoint, {
      method: 'POST',
      headers,
      body: JSON.stringify({ jsonrpc: '2.0', method: 'notifications/initialized' }),
      signal: budgetSignal,
    });
    await ack.text();
    if (!ack.ok && ack.status !== 202) return classifyFailure(ack.status, '');

    const call = await fetch(endpoint, {
      method: 'POST',
      headers,
      body: JSON.stringify({
        jsonrpc: '2.0',
        id: 2,
        method: 'tools/call',
        params: {
          name: 'bocha_web_search',
          arguments: { query, freshness, count },
        },
      }),
      signal: budgetSignal,
    });
    const callText = await call.text();
    const messages = parseMcpPayload(callText);
    const rpc =
      messages.find((m) => m && m.id === 2) ||
      messages.find((m) => m && (m.result || m.error));
    if (!call.ok && !rpc) return classifyFailure(call.status, callText);
    if (!rpc) {
      return {
        ok: false,
        error: 'bocha_bad_response',
        message: '博查搜索返回了无法解析的结果',
      };
    }
    if (rpc.error) {
      return {
        ok: false,
        error: 'bocha_rpc_error',
        message: String(rpc.error?.message || '博查搜索调用失败').slice(0, 160),
      };
    }
    const result = rpc.result || {};
    const text = Array.isArray(result.content)
      ? result.content
          .filter((item) => item?.type === 'text')
          .map((item) => String(item.text || ''))
          .join('\n')
      : '';
    if (result.isError) return classifyFailure(call.status, text);
    return { ok: true, text: text.slice(0, MAX_TOOL_TEXT) };
  } catch (error) {
    const timedOut = error?.name === 'TimeoutError' || error?.name === 'AbortError';
    return {
      ok: false,
      error: timedOut ? 'bocha_timeout' : 'bocha_unreachable',
      message: timedOut ? '博查实时搜索超时，请稍后重试' : '博查实时搜索暂时连不上，请稍后重试',
    };
  }
}

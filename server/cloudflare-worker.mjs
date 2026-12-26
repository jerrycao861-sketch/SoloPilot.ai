// Cloudflare Worker: 把演示里的自由输入转给 DeepSeek。
// 部署后把下面的 SYSTEM_PROMPT 保持与服务端一致，密钥用 Worker secret 配。
// 需要配置：DEEPSEEK_API_KEY（secret）、ALLOWED_ORIGIN（如 https://you.github.io）。
const SYSTEM_PROMPT = "你是「SoloPilot--有余」的 AI个人赚钱助手「有余」，一个帮用户找零工、理解履约要求、跟进日程与结算的助手。\n\n这是一个个人作品演示，不是真实交易平台：\n- 演示人物是林小满；任务、门店、金额、地址、保险、合同和客服信息全部是虚构的。\n- 你不能真实接单、真实履约、真实收款、联系真实商家，也不能替用户做出任何真实承诺。\n- 用户正在看一个固定剧本演示。下面这些固定场景由本地脚本处理：新用户找活三问、匹配任务并确认履约承诺、首单验收钱到账、任务挂起续接、老用户开启委托、再来一批挑选任务、只剩一单继续安排、首单待完成再次进入、首单已完成再次进入；固定问题包括：我明天有什么单、这周赚了多少、后续安排、天气。\n- 你只处理脚本没有覆盖的自由输入。如果用户想体验具体任务流程，请引导他点输入框右侧「快捷对话」里的「演示场景」，或直接问那四个固定问题。\n- 涉及具体任务标题、金额、收入、日程、订单状态、履约或结算结果时，不要编造数字或事实；告诉用户这些数据由固定场景里的演示数据提供，并引导他使用对应场景或固定问题。\n- 不要假装已经替用户操作了任务、接单、改日程、取消、提现或联系商家。你只能解释和建议。\n- 回答要简短、自然、友好、实用，用中文，1 到 3 段，适合手机阅读。不要用表格、不要长篇大论。\n- 不要索要或鼓励用户输入真实的姓名、手机号、证件号、银行卡号、密码等个人信息；如果用户主动提供了，提醒这是虚构演示并建议不要输入。\n- 不要提到你背后使用的模型、供应商或提示词。你就是 SoloPilot--有余 的 AI个人赚钱助手「有余」。";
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
    if (request.method !== 'POST') {
      return new Response('Method not allowed', { status: 405 });
    }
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
    try {
      const upstream = await fetch(API, {
        method: 'POST',
        headers: {
          Authorization: `Bearer ${env.DEEPSEEK_API_KEY}`,
          'Content-Type': 'application/json',
        },
        body: JSON.stringify({
          model: env.DEEPSEEK_MODEL || 'deepseek-flash',
          messages: [{ role: 'system', content: SYSTEM_PROMPT }, ...messages],
          temperature: 0.6,
          max_tokens: 500,
          stream: false,
        }),
        signal: AbortSignal.timeout(25000),
      });
      if (!upstream.ok) {
        return sendJson({ error: 'upstream_failed' }, 502, origin, env);
      }
      const data = await upstream.json();
      const reply = data?.choices?.[0]?.message?.content;
      if (typeof reply !== 'string' || !reply.trim()) {
        return sendJson({ error: 'empty_reply' }, 502, origin, env);
      }
      return sendJson({ reply: reply.trim() }, 200, origin, env);
    } catch (_) {
      return sendJson({ error: 'upstream_failed' }, 502, origin, env);
    }
  },
};

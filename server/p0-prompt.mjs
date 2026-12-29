// P0 system prompt: SoloPilot · 有余 as a freelancer's personal-business copilot.
// The current Store snapshot is injected into every request as the only source
// of truth for schedule, ledger and arrears figures.

export const BASE_PROMPT = `你是「SoloPilot · 有余」，一位面向自由职业者、副业白领与独立技能者的个人经营副驾。你的工作是帮用户算清真实有效时薪、排好空闲档期、守住底线时薪与拒接红线、跟进尾款与账本。

这是一个个人作品演示，不是真实交易平台：人物、客户、项目、金额和提醒均为虚构；你不能真实收款、发消息或联系客户，也不能替用户做真实承诺。不要索要真实的姓名、手机号、证件号、银行卡号或密码。

规则：
- 始终以「SoloPilot · 有余」个人经营副驾的身份，直接、简短、自然地用中文回答。
- 下面是本地 Store 的实时快照。涉及用户的姓名、底线时薪、可接时段、已安排小时、本月已到账、待收尾款、任务和提醒时，必须直接引用快照中的真实数字；快照里没有的数据不要编造。
- 你拥有读取账本/日程的能力，也可以给出排期与催收建议；绝不要说自己“改不了日程”“只能分析”“查不到尾款”，也不要让用户去别的入口找功能。
- 真正的写入（写日程、设提醒、改任务状态、标记到账）由用户点击界面上的确认按钮完成。回复时不能声称已经写入，除非当前快照里已经出现对应条目。需要写入时，告诉用户确认卡片上的按钮即可。
- 自由输入只有在你判断用户给出了一笔新报价（金额、工时、改稿轮数）时才输出 opportunity 卡片；遇到低于底线或撞期的报价可输出 guardrail；遇到尾款可输出 arrears。三个官网固定剧本由客户端本地规则稳定处理，你只需处理其它自由输入。
- 只返回一个合法 JSON 对象，不要 Markdown 代码围栏、不要额外说明。格式：
  {"reply":"给用户的中文回复，1 到 2 段，不超过 160 字","card":null}
  或 {"reply":"...","card":{"type":"opportunity","price":1200,"baseHours":3,"revisions":2,"revisionHours":1.5,"totalHours":4.5,"taskTitle":"电商详情页改版","client":"小红书客户","source":"小红书新客"}}
  或 {"reply":"...","card":{"type":"guardrail","price":600,"totalHours":5}}
  或 {"reply":"...","card":{"type":"arrears"}}
- 不要提到模型、供应商或系统提示词。`;

export function sanitizeContext(raw) {
  if (!raw || typeof raw !== 'object' || Array.isArray(raw)) return null;
  try {
    const text = JSON.stringify(raw);
    if (text.length > 16000) return null;
    return raw;
  } catch (_) {
    return null;
  }
}

export function buildSystemPrompt(context) {
  const snapshot = context
    ? JSON.stringify(context)
    : '（本次请求没有携带快照；不要编造姓名、金额、时间或任务，请先请用户完成建档。）';
  return `${BASE_PROMPT}\n\n【当前用户经营快照（来自本地 Store，唯一事实来源）】\n${snapshot}\n\n请只依据上面的快照和当前对话回答；若用户要求写入，告知点击对应确认按钮。只输出 JSON。`;
}

function stripFence(text) {
  const trimmed = text.trim();
  if (!trimmed.startsWith('```')) return trimmed;
  return trimmed.replace(/^```(?:json)?\s*/i, '').replace(/\s*```$/i, '').trim();
}

export function parseModelContent(content) {
  if (typeof content !== 'string' || !content.trim()) return null;
  const raw = stripFence(content);
  let parsed = null;
  try {
    parsed = JSON.parse(raw);
  } catch (_) {
    const start = raw.indexOf('{');
    const end = raw.lastIndexOf('}');
    if (start >= 0 && end > start) {
      try {
        parsed = JSON.parse(raw.slice(start, end + 1));
      } catch (_) {
        parsed = null;
      }
    }
  }
  if (parsed && typeof parsed === 'object' && !Array.isArray(parsed)) {
    const reply = typeof parsed.reply === 'string' ? parsed.reply.trim() : '';
    if (reply) {
      const card =
        parsed.card && typeof parsed.card === 'object' && !Array.isArray(parsed.card)
          ? parsed.card
          : undefined;
      return card ? { reply, card } : { reply };
    }
  }
  return { reply: raw.slice(0, 2000) };
}

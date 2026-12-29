// Turn Bocha web-search results into a small, grounded market benchmark.
//
// Nothing here invents a price: every sample is a ¥/元 amount parsed from a
// returned Bocha page description, and every source is a real URL from the
// same result set. Prices are grouped by pricing unit (页 / 单 / 小时 / …),
// obvious outliers are excluded and the main group reports a trimmed mean.

const ALLOWED_UNITS = ['页', '单', '小时', '套', '屏', '天', '次', '项'];
const UNIT_PREFERENCE = new Map(ALLOWED_UNITS.map((unit, index) => [unit, index]));

const UNIT_ALIASES = new Map([
  ['页', '页'],
  ['张', '页'],
  ['单', '单'],
  ['套', '套'],
  ['屏', '屏'],
  ['小时', '小时'],
  ['h', '小时'],
  ['H', '小时'],
  ['天', '天'],
  ['次', '次'],
  ['项', '项'],
]);

const UNIT_HINTS = [
  [/时薪|每\s*小时|一\s*小时|\/\s*小时|每小时|小时费|按\s*小时|小时费率/gi, '小时'],
  [/每\s*页|一\s*页|单\s*页|\/\s*页|按\s*页|每页|一页/gi, '页'],
  [/每\s*张|一\s*张|\/\s*张|按\s*张/gi, '页'],
  [/每\s*屏|一\s*屏|\/\s*屏|按\s*屏/gi, '屏'],
  [/每\s*套|一\s*套|全\s*套|\/\s*套|按\s*套/gi, '套'],
  [/每\s*单|一\s*单|\/\s*单|按\s*单|按\s*项目|每个项目|整\s*单|单\s*笔|每单/gi, '单'],
  [/每\s*天|一\s*天|\/\s*天|按\s*天|日\s*薪/gi, '天'],
  [/每\s*次|\/\s*次|按\s*次/gi, '次'],
];

const NUMBER = String.raw`\d{1,7}(?:\.\d+)?`;
const MULT = String.raw`[万千]`;
const UNIT = String.raw`页|张|屏|单|套|次|小时|h|H|天`;

const RANGE_RE = new RegExp(
  String.raw`(?<sym1>[¥￥]\s*)?(?<low>${NUMBER})\s*(?<mul1>${MULT})?\s*(?:元|块)?\s*(?:[-–—~～至到])\s*(?<sym2>[¥￥]\s*)?(?<high>${NUMBER})\s*(?<mul2>${MULT})?\s*(?<cur>元|块)?\s*(?:起)?\s*(?:\/\s*(?<unit>${UNIT}))?`,
  'gi',
);

const SINGLE_RE = new RegExp(
  String.raw`(?:[¥￥]\s*(?<symLow>${NUMBER})\s*(?<symMul>${MULT})?\s*(?:元|块)?(?:起)?\s*(?:\/\s*(?<symUnit>${UNIT}))?|(?<wordLow>${NUMBER})\s*(?<wordMul>${MULT})?\s*(?:元|块)(?:起)?\s*(?:\/\s*(?<wordUnit>${UNIT}))?)`,
  'gi',
);

function toAmount(raw, multiplier) {
  let n = Number(raw);
  if (!Number.isFinite(n)) return null;
  if (multiplier === '万') n *= 10000;
  if (multiplier === '千') n *= 1000;
  return n;
}

function normalizeText(raw) {
  return String(raw || '')
    .replace(/<[^>]*>/g, ' ')
    .replace(/&nbsp;|&#32;/g, ' ')
    .replace(/&yen;|&#165;/g, '¥')
    .replace(/(\d),(\d{3})(?=\D|$)/g, '$1$2')
    .replace(/[ \t]+/g, ' ')
    .trim();
}

function normalizeUnit(raw) {
  if (!raw) return '';
  return UNIT_ALIASES.get(String(raw).trim()) || '';
}

function nearestUnitIn(window, start, end) {
  let best = null;
  for (const [pattern, unit] of UNIT_HINTS) {
    pattern.lastIndex = 0;
    let match;
    while ((match = pattern.exec(window))) {
      const absStart = match.index;
      const absEnd = absStart + match[0].length;
      const distance =
        absStart >= end ? absStart - end : start >= absEnd ? start - absEnd : 0;
      if (
        best === null ||
        distance < best.distance ||
        (distance === best.distance &&
          (UNIT_PREFERENCE.get(unit) ?? 99) <
            (UNIT_PREFERENCE.get(best.unit) ?? 99))
      ) {
        best = { unit, distance };
      }
      if (match[0].length === 0) pattern.lastIndex += 1;
    }
  }
  return best && best.distance <= 28 ? best.unit : '';
}

function clauseAround(text, start, end) {
  let from = start;
  let to = end;
  while (from > 0 && !/[，,。；;！？!?\n]/.test(text[from - 1])) from--;
  while (to < text.length && !/[，,。；;！？!?\n]/.test(text[to])) to++;
  return { text: text.slice(from, to), from };
}

/** Closest unit keyword, preferring the same comma-delimited clause. */
function inferUnit(text, start, end) {
  const clause = clauseAround(text, start, end);
  const inClause = nearestUnitIn(
    clause.text,
    start - clause.from,
    end - clause.from,
  );
  if (inClause) return inClause;
  const from = Math.max(0, start - 34);
  const to = Math.min(text.length, end + 30);
  return nearestUnitIn(text.slice(from, to), start - from, end - from);
}

function validRange(low, high) {
  if (!Number.isFinite(low) || !Number.isFinite(high)) return false;
  if (low <= 0 || high <= 0 || high < low) return false;
  if (low < 20 || high > 200000) return false;
  if (high / low > 30) return false;
  // A bare year (2020–2035) is not a price unless it was explicitly ¥…元.
  return true;
}

function excerptAround(text, start, end) {
  return text
    .slice(Math.max(0, start - 26), Math.min(text.length, end + 28))
    .replace(/\s+/g, ' ')
    .trim()
    .slice(0, 110);
}

/**
 * Extract ¥/元 price samples from one page's text.
 * Each sample: {low, high, unit, excerpt}. `unit` may be '' (unknown).
 */
export function extractPriceSamples(rawText) {
  const text = normalizeText(rawText);
  if (!text) return [];
  const samples = [];
  const masked = text.split('');
  const push = (low, high, unitRaw, start, end, hasMoney) => {
    if (!hasMoney || !validRange(low, high)) return;
    const unit = normalizeUnit(unitRaw) || inferUnit(text, start, end);
    const clause = clauseAround(text, start, end).text.trim();
    samples.push({
      low: Math.round(low * 100) / 100,
      high: Math.round(high * 100) / 100,
      unit,
      excerpt: excerptAround(text, start, end),
      before: text.slice(Math.max(0, start - 24), start),
      clause: clause.slice(0, 180),
    });
  };

  RANGE_RE.lastIndex = 0;
  let m;
  while ((m = RANGE_RE.exec(text))) {
    const start = m.index;
    const end = start + m[0].length;
    const before = text[start - 1] || '';
    const after = text[end] || '';
    if (/[\d年月日]/.test(before) || /[\d年月日]/.test(after)) continue;
    // Require a currency marker (¥/元/块) or a unit suffix — not dates/sizes.
    const unitRaw = m.groups?.unit || '';
    const hasMoney =
      /[¥￥]/.test(m[0]) || /元|块/.test(m[0]) || Boolean(unitRaw);
    if (!hasMoney) continue;
    const low = toAmount(m.groups?.low, m.groups?.mul1);
    const high = toAmount(m.groups?.high, m.groups?.mul2);
    if (low == null || high == null) continue;
    push(low, high, unitRaw, start, end, true);
    for (let i = start; i < end; i++) masked[i] = ' ';
  }
  const rest = masked.join('');
  SINGLE_RE.lastIndex = 0;
  while ((m = SINGLE_RE.exec(rest))) {
    const start = m.index;
    const end = start + m[0].length;
    const before = rest[start - 1] || '';
    const after = rest[end] || '';
    if (/[\d年月日]/.test(before) || /[\d年月日]/.test(after)) continue;
    const g = m.groups || {};
    const sym = g.symLow != null;
    const raw = sym ? g.symLow : g.wordLow;
    const mul = sym ? g.symMul : g.wordMul;
    const unitRaw = (sym ? g.symUnit : g.wordUnit) || '';
    const amount = toAmount(raw, mul);
    if (amount == null) continue;
    if (!sym && !unitRaw && amount >= 1990 && amount <= 2035) continue;
    push(amount, amount, unitRaw, start, end, true);
  }
  return samples;
}

/** Parse the plain text returned by Bocha MCP `bocha_web_search`. */
export function parseBochaMcpText(text) {
  const raw = String(text || '').replace(/\r\n/g, '\n').trim();
  if (!raw || /^no results found\.?$/i.test(raw)) return [];
  const fieldNames = {
    Title: 'title',
    URL: 'url',
    Description: 'description',
    'Published date': 'publishedAt',
    'Site name': 'siteName',
  };
  const rows = [];
  let current = null;
  let lastField = '';
  for (const line of raw.split('\n')) {
    const match = /^([A-Za-z ]+?):\s?(.*)$/.exec(line);
    const field = match ? fieldNames[match[1]] : null;
    if (field) {
      if (field === 'title') {
        if (current) rows.push(current);
        current = {
          title: '',
          url: '',
          description: '',
          publishedAt: '',
          siteName: '',
        };
        lastField = field;
      }
      if (!current) continue;
      current[field] = match[2].trim();
      lastField = field;
    } else if (current && lastField === 'description' && line.trim()) {
      current.description += `\n${line.trim()}`;
    }
  }
  if (current) rows.push(current);
  const seen = new Set();
  const out = [];
  for (const row of rows) {
    let url = '';
    try {
      const parsed = new URL(row.url);
      if (parsed.protocol === 'http:' || parsed.protocol === 'https:') url = parsed.toString();
    } catch (_) {
      // ignore malformed source URL
    }
    if (!url || seen.has(url)) continue;
    seen.add(url);
    out.push({
      title: row.title.slice(0, 160),
      url,
      description: row.description.slice(0, 2400),
      publishedAt: row.publishedAt.slice(0, 40),
      siteName: row.siteName.slice(0, 60),
    });
    if (out.length >= 20) break;
  }
  return out;
}

function summarizeGroup(samples) {
  const mids = samples
    .map((sample) => (sample.low + sample.high) / 2)
    .sort((a, b) => a - b);
  const trimmed = mids.length >= 4 ? mids.slice(1, -1) : mids;
  const mean = trimmed.reduce((sum, value) => sum + value, 0) / trimmed.length;
  return {
    average: Math.round(mean),
    low: Math.round(Math.min(...samples.map((sample) => sample.low))),
    high: Math.round(Math.max(...samples.map((sample) => sample.high))),
    count: samples.length,
  };
}

function unitLabel(unit) {
  if (unit === '页') return '按页';
  if (unit === '单') return '按项目';
  if (unit === '小时') return '按小时';
  if (unit === '套') return '按套';
  if (unit === '屏') return '按屏';
  if (unit === '天') return '按天';
  if (unit === '次') return '按次';
  return '按项';
}

const CATEGORY_ANTI = {
  detail: /主图|直通车|首页|海报|banner|头像|背景|抠图|精修|改图|logo|标志|商标|画册|包装|短视频|剪辑/gi,
  logo: /详情页|主图|首页|海报|banner|头像|独立站|官网|落地页|网页|网站|UI/gi,
  site: /详情页|主图|首页|海报|banner|头像|logo|标志|商标/gi,
};
const CATEGORY_RELEVANT = {
  detail: /详情|商品页|宝贝页|内页|电商|美工/gi,
  logo: /logo|标志|商标|品牌/gi,
  site: /独立站|官网|落地页|网页|网站|UI|前端/gi,
};

function categoryFor(title) {
  if (/详情页/.test(title)) return 'detail';
  if (/logo|标志|商标/i.test(title)) return 'logo';
  if (/独立站|官网|落地页|网站|网页/.test(title)) return 'site';
  return '';
}

/**
 * Build the quote payload from parsed Bocha results.
 * @param {Array<{title,url,description,publishedAt,siteName}>} results
 */
export function buildMarketBenchmark(results, meta = {}) {
  const rows = Array.isArray(results) ? results : [];
  const byUnit = new Map();
  const unknown = [];
  const category = categoryFor(`${meta.taskTitle || ''} ${meta.query || ''}`);
  const anti = category ? CATEGORY_ANTI[category] : null;
  const relevant = category ? CATEGORY_RELEVANT[category] : null;
  let totalSamples = 0;
  for (let index = 0; index < rows.length; index++) {
    const row = rows[index];
    const samples = extractPriceSamples(`${row.title}\n${row.description}`);
    totalSamples += samples.length;
    for (const sample of samples) {
      // Drop quotes whose nearest preceding category word belongs to another
      // design type (e.g. 主图 / 首页 prices inside a 详情页 result).
      if (anti) {
        const lastIndex = (pattern, value) => {
          let last = -1;
          pattern.lastIndex = 0;
          let match;
          while ((match = pattern.exec(value))) last = match.index;
          return last;
        };
        const before = sample.before || '';
        if (lastIndex(anti, before) > lastIndex(relevant, before)) continue;
      }
      const item = { ...sample, sourceIndex: index };
      if (sample.unit) {
        if (!byUnit.has(sample.unit)) byUnit.set(sample.unit, []);
        byUnit.get(sample.unit).push(item);
      } else {
        unknown.push(item);
      }
    }
  }
  // Prefer samples with an explicit / inferable unit; only if nothing else is
  // available, surface unlabelled samples as a generic "项".
  if (!byUnit.size && unknown.length) byUnit.set('项', unknown);
  const groups = [...byUnit.entries()]
    .map(([unit, samples]) => ({ unit, samples, ...summarizeGroup(samples) }))
    .sort((a, b) => {
      if (b.count !== a.count) return b.count - a.count;
      return (
        (UNIT_PREFERENCE.get(a.unit) ?? 99) - (UNIT_PREFERENCE.get(b.unit) ?? 99)
      );
    });
  const main = groups[0] || null;
  const sourceIndexes = new Set();
  if (main) {
    for (const sample of main.samples) sourceIndexes.add(sample.sourceIndex);
  }
  // Fallback to the top web results even when no price sample was extracted.
  for (let index = 0; index < rows.length && sourceIndexes.size < 3; index++) {
    sourceIndexes.add(index);
  }
  const sources = [...sourceIndexes]
    .slice(0, 3)
    .map((index) => rows[index])
    .filter(Boolean)
    .map((row) => ({
      title: row.title.slice(0, 110),
      url: row.url,
      site: row.siteName || '',
      date: (row.publishedAt || '').slice(0, 10),
    }));

  const fetchedAt = meta.fetchedAt || new Date().toISOString();
  const base = {
    provider: '博查搜索',
    tool: 'bocha_web_search',
    query: meta.query || '',
    fetchedAt,
    resultCount: rows.length,
    totalSampleCount: totalSamples,
    sources,
  };
  if (!rows.length) {
    return {
      ...base,
      status: 'no_results',
      average: null,
      low: null,
      high: null,
      unit: null,
      sampleCount: 0,
      groups: [],
      summary: '博查实时搜索这次没有返回网页结果，请稍后重试。',
    };
  }
  if (!main) {
    return {
      ...base,
      status: 'no_samples',
      average: null,
      low: null,
      high: null,
      unit: null,
      sampleCount: 0,
      groups: [],
      summary: `博查已返回 ${rows.length} 条近期网页，但暂未提取到可比的公开报价样本。`,
    };
  }
  const label = unitLabel(main.unit);
  const suffix = main.unit === '小时' ? '/h' : `/${main.unit}`;
  const summary =
    `近期 ${main.count} 条公开报价样本显示，${label}行情约 ` +
    `¥${main.low}–¥${main.high}${suffix}，市场参考均价约 ¥${main.average}${suffix}。`;
  return {
    ...base,
    status: 'ok',
    average: main.average,
    low: main.low,
    high: main.high,
    unit: main.unit,
    sampleCount: main.count,
    groups: groups.slice(0, 3).map((group) => ({
      unit: group.unit,
      average: group.average,
      low: group.low,
      high: group.high,
      count: group.count,
    })),
    summary,
    note: '公开网页报价样本，仅供议价参考；不同复杂度与交付范围会有差异。',
  };
}

const clean = (value, max = 80) =>
  String(value ?? '')
    .replace(/[\u0000-\u001f]/g, ' ')
    .replace(/\s+/g, ' ')
    .trim()
    .slice(0, max);

/** Normalize an opportunity request coming from the H5. */
export function sanitizeMarketRequest(raw) {
  if (!raw || typeof raw !== 'object') return null;
  const taskTitle = clean(raw.taskTitle, 40);
  if (!taskTitle) return null;
  const number = (value, min, max) => {
    const n = Number(value);
    return Number.isFinite(n) && n >= min && n <= max ? n : 0;
  };
  return {
    taskTitle,
    price: number(raw.price, 0, 1000000),
    baseHours: number(raw.baseHours, 0, 1000),
    revisions: Math.round(number(raw.revisions, 0, 100)),
    totalHours: number(raw.totalHours, 0, 1000),
    hourlyRate: number(raw.hourlyRate, 0, 100000),
    minRate: number(raw.minRate, 0, 100000),
  };
}

/** Search queries for the two supported benchmark categories. */
export function buildMarketQueries(request, { fallback = false } = {}) {
  const title = clean(request?.taskTitle, 40);
  const isDetail = /详情页/.test(title);
  const isLogo = /logo|标志/i.test(title);
  const isSite = /独立站|官网|落地页/.test(title);
  if (fallback) {
    if (isDetail) return { query: '电商详情页设计 报价 多少钱', freshness: 'noLimit' };
    if (isLogo) return { query: '品牌Logo设计 报价 多少钱', freshness: 'noLimit' };
    if (isSite) return { query: '独立站UI设计 报价 多少钱', freshness: 'noLimit' };
    return { query: `${title} 设计 报价 多少钱`, freshness: 'noLimit' };
  }
  if (isDetail) {
    return { query: '电商详情页设计 改版 报价 多少钱一页 2026', freshness: 'oneYear' };
  }
  if (isLogo) {
    return { query: '品牌Logo设计 报价 多少钱 一套 2026', freshness: 'oneYear' };
  }
  if (isSite) {
    return { query: '独立站UI设计 报价 多少钱 2026', freshness: 'oneYear' };
  }
  return { query: `${title} 设计 报价 多少钱 2026`, freshness: 'oneYear' };
}

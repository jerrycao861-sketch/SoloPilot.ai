import assert from 'node:assert/strict';
import test from 'node:test';

import { parseMcpPayload } from '../server/bocha-mcp.mjs';
import {
  buildMarketBenchmark,
  buildMarketQueries,
  extractPriceSamples,
  parseBochaMcpText,
  sanitizeMarketRequest,
} from '../server/market-quote.mjs';

const FIXTURE = `Title: 电商设计师私单收费标准与设计效果
URL: https://gz.zx.zbj.com/baike/38900.html
Description: 电商设计私单收费没有统一标准。小时费率可能在100-300元，或按项目收费（如详情页800-3000元，首页2000-8000元）。
Published date: 2026-08-12
Site name: 猪八戒网

Title: 给淘宝做美工设计怎么收费
URL: https://tj.zx.zbj.com/baike/20688.html
Description: 常见的收费模式中，按时间收费：设计师按小时或按工作日收费。时薪范围:50元/小时，约300-500元/天。
Published date: 2026-07-02
Site name: 猪八戒网

Title: 详情主图制作，6年老设计！
URL: https://www.xiaohongshu.com/discovery/item/69fff8100000000008024331
Description: 主图、直通车 ￥25起/张 详情页设计 ￥180起/张 抠图、换背景 ￥5起/张 改图 ￥10起/张
Published date: 2026-12-18
Site name: 小红书

Title: AI 电商详情页：七模块 SOP 与报价表
URL: https://www.cpengx.cn/productivity/m-ecommerce.html
Description: 基础版详情页｜7 模块，AI 出图 + 文案，750px 宽 99-199 元，1-2 天。精修版详情页 基础版 + 人工 PS 精修 + 3 版备选 299-398 元，3-5 天。
Published date: 2026-11-20
Site name: cpengx.cn

Title: 专业制作详情页的费用预算
URL: https://gz.zx.zbj.com/baike/44978.html
Description: 入门级/低预算 500-1000元/页；专业级/主流市场 2000-5000元/页。页面复杂度与内容量也会影响价格。
Published date: 2026-06-18
Site name: 猪八戒网

Title: 一套详情页设计外包花费解析
URL: https://gd.zx.zbj.com/baike/38757.html
Description: 标准详情页通常 6-10 屏。整体预算约 1500-4000元/套，建议先确认交付范围。
Published date: 2026-05-11
Site name: 猪八戒网

Title: 自由设计师2026报价单
URL: https://www.xiaohongshu.com/discovery/item/6a26d0430000000007026e16
Description: 详情页设计 300-800元/页；主图 80-150元/张；首页设计 1500-4000元。
Published date: 2026-12-15
Site name: 小红书

Title: 设计行业观察
URL: https://example.com/design
Description: 今年设计师普遍更关注效率和交付质量，没有提到具体报价。
Published date: 2026-10-01
Site name: Example`;

test('parses the plain-text Bocha MCP web search payload', () => {
  const rows = parseBochaMcpText(FIXTURE);
  assert.equal(rows.length, 8);
  assert.equal(rows[0].title, '电商设计师私单收费标准与设计效果');
  assert.equal(rows[0].url, 'https://gz.zx.zbj.com/baike/38900.html');
  assert.equal(rows[0].siteName, '猪八戒网');
  assert.equal(rows[0].publishedAt, '2026-08-12');
  assert.match(rows[0].description, /100-300元/);
  assert.deepEqual(parseBochaMcpText('No results found.'), []);
});

test('extracts grounded unit-tagged price samples without unrelated categories', () => {
  const rows = parseBochaMcpText(FIXTURE);
  const result = buildMarketBenchmark(rows, {
    taskTitle: '电商详情页改版',
    query: '电商详情页设计 改版 报价 多少钱一页 2026',
    fetchedAt: '2026-12-30T07:00:00.000Z',
  });
  assert.equal(result.status, 'ok');
  assert.equal(result.unit, '页');
  assert.equal(result.average, 650);
  assert.equal(result.low, 180);
  assert.equal(result.high, 5000);
  assert.equal(result.sampleCount, 4);
  assert.equal(result.groups[0].unit, '页');
  assert.equal(result.groups.find((g) => g.unit === '小时').count, 2);
  assert.equal(result.groups.find((g) => g.unit === '小时').average, 125);
  assert.equal(result.provider, '博查搜索');
  assert.equal(result.tool, 'bocha_web_search');
  assert.equal(result.fetchedAt, '2026-12-30T07:00:00.000Z');
  assert.match(result.summary, /市场参考均价约 ¥650\/页/);
  assert.equal(result.sources.length, 3);
  assert.ok(result.sources.every((s) => s.url.startsWith('https://')));
  assert.ok(result.sources.some((s) => s.site === '猪八戒网'));
  // The 25 元主图 sample and 首页/主图 samples must not contaminate 页 prices.
  assert.equal(result.low, 180);
  assert.ok(!result.sources.some((s) => /示例/.test(s.title)));
});

test('extracts the hourly ladder from a mixed pricing sentence', () => {
  const samples = extractPriceSamples(
    '小时费率可能在100-300元，或按项目收费（如详情页800-3000元，首页2000-8000元）。',
  );
  assert.equal(samples[0].unit, '小时');
  assert.deepEqual([samples[0].low, samples[0].high], [100, 300]);
  assert.equal(samples[1].unit, '单');
  assert.deepEqual([samples[1].low, samples[1].high], [800, 3000]);
});

test('handles empty results, missing price samples and malformed source rows', () => {
  const empty = buildMarketBenchmark([], { query: 'x' });
  assert.equal(empty.status, 'no_results');
  assert.equal(empty.average, null);
  assert.deepEqual(empty.sources, []);

  const noSample = buildMarketBenchmark(
    [
      {
        title: '设计观察',
        url: 'https://example.com/a',
        description: '没有数字报价，只是行业趋势。',
        publishedAt: '2026-12-01',
        siteName: 'Example',
      },
    ],
    { taskTitle: '电商详情页改版', query: 'x' },
  );
  assert.equal(noSample.status, 'no_samples');
  assert.equal(noSample.average, null);
  assert.equal(noSample.sources.length, 1);
  assert.match(noSample.summary, /暂未提取到/);

  const rows = parseBochaMcpText(`Title: bad
URL: javascript:alert(1)
Description: test 100元/页
Site name: bad`);
  assert.deepEqual(rows, []);
});

test('builds a detail-page query that returns comparable quotes, with a simple fallback', () => {
  const first = buildMarketQueries({ taskTitle: '电商详情页改版' });
  assert.equal(first.freshness, 'noLimit');
  assert.equal(first.query, '电商详情页设计 一页 价格 参考');
  const fallback = buildMarketQueries({ taskTitle: '电商详情页改版' }, { fallback: true });
  assert.equal(fallback.freshness, 'noLimit');
  assert.equal(fallback.query, '详情页设计多少钱一页');
  assert.equal(buildMarketQueries({ taskTitle: '品牌 Logo 设计' }).query, 'logo设计 报价 多少钱 一套 2026');
  assert.equal(buildMarketQueries({ taskTitle: '独立站 UI 设计' }).query, '独立站 UI设计 多少钱 页面');

  assert.deepEqual(
    sanitizeMarketRequest({
      taskTitle: '  电商详情页改版  ',
      price: 1200,
      baseHours: 3,
      revisions: 2,
      totalHours: 4.5,
      hourlyRate: 267,
      minRate: 200,
    }),
    {
      taskTitle: '电商详情页改版',
      price: 1200,
      baseHours: 3,
      revisions: 2,
      totalHours: 4.5,
      hourlyRate: 267,
      minRate: 200,
    },
  );
  assert.equal(sanitizeMarketRequest({ taskTitle: '   ' }), null);
});

test('parses MCP SSE JSON-RPC payloads and token errors', () => {
  const sse = [
    'event: message',
    'data: {"jsonrpc":"2.0","id":1,"result":{"protocolVersion":"2025-03-26"}}',
    '',
    'event: message',
    'data: {"jsonrpc":"2.0","id":2,"result":{"isError":true,"content":[{"type":"text","text":"Invalid API KEY"}]}}',
    '',
  ].join('\n');
  const messages = parseMcpPayload(sse);
  assert.equal(messages.length, 2);
  assert.equal(messages[1].result.isError, true);
});

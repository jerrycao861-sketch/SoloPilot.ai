# SoloPilot--有余

<p align="center">
  <img src="docs/brand/wordmark.png" width="720" alt="SoloPilot--有余">
</p>

**一个会帮你找活、讲清履约要求、提醒到场、跟到结算的 AI个人赚钱助手。**

个人作品演示 · Flutter H5 · AG-UI + A2UI · 脚本场景 + DeepSeek 自由问答

底部是常驻五栏导航（有余 / 日程 / 任务 / 钱包 / 我的）；顶部消息提醒可下拉展开「工作台」，查看正在处理的委托、系统消息和全部消息。

> **在线体验：** [jerrycao861-sketch.github.io/SoloPilot.ai](https://jerrycao861-sketch.github.io/SoloPilot.ai/)
>
> 演示里的人物、任务、门店、金额、地址和联系方式都是虚构的。固定场景、卡片和固定问答由本地脚本回放；脚本没有覆盖的自由输入会经服务端代理调用 DeepSeek。任务、日程和履约数据都在浏览器本地；只有自由问答文本会发送给模型服务用于生成回复，请不要输入真实个人信息。

根地址是一站式双端入口：**桌面端**展示 PC 产品官网（含右侧同源 iPhone 在线体验台），**手机端**（宽度 < 768px 或 Mobile UA）自动进入 `./app/` 的移动 H5。**网页端默认免登**：官网真机框、二维码、手机裸链与主屏 `start_url` 都直接进入体验账号的对话页，不再经过「开启有余」欢迎开屏；想查看欢迎开屏 → 登录流程，显式加 `?guest=0`。官网真机框支持三个推荐剧本一键复制 + `postMessage` 自动发送。

强制入口：`?view=landing` 强制看 PC 官网（手机也生效）；`?embed=1` 强制看移动 App；`?guest=0` 保留开屏/登录流程。

![SoloPilot 有余 PC 产品官网](docs/screenshots/landing-desktop.png)

### 对话流色系 v2.1

主对话流改为纯白画廊画布（深色 `#141519`）、AI 回复无气泡直出、用户气泡无色相浅暖灰 `#F4F2EE`（深色 `#252831`）；顶部领航员头像为无框纯白圆像 + 轻弥散阴影；顶部胶囊与底部语音条使用 1px 暖灰细边 + 柔和浮影。

PC 官网的真机框按真实手机屏幕 **390 × 844**（约 `0.462`）比例由高度反推宽度（`--phone-ratio`）：1440×900 / 1440×768 / 1280×800 实测比例均为 `0.462`，不再随矮屏被压扁；≤980px 改用 `aspect-ratio: 390 / 844`。深色可跟随系统，也可用 `?theme=dark` 查看（`?theme=light` 强制浅色）。按补充要求，本轮 A2UI 决策卡/快捷建议卡保持原样。 同一轮还移除了主对话流首页的「演示场景」模块：演示账户现在直接从「新用户首次委托」开场，并串联到确认履约、完单提交与首单到账。

| 浅色主对话流 | 深色主对话流 |
| --- | --- |
| <img src="docs/screenshots/conversation-v21-light.png" width="300" alt="v2.1 浅色主对话流"> | <img src="docs/screenshots/conversation-v21-dark.png" width="300" alt="v2.1 深色主对话流"> |

手机端首次进入后仍是方案 A 极致留白品牌开屏：只保留 mascot、`SoloPilot · 有余`、Slogan「时间归自己，收入更有余」与 **开启有余** 按钮，点击后进入登录页；自动闪屏只显示品牌与进度条，默认 1.6 秒。

---

## 为什么做这个

找兼职赚钱/利用空闲时间增收，难的不是“找一个活”，而是从表达意愿到拿到钱之间的一长串不确定：说自己会什么、在哪里、什么时候有空；看懂这单到底要做什么；确认“现在能去”；到场、交付、等验收；最后确认钱有没有到。

我把这些环节放进了一段对话：

- **对话是入口。** 用户不必先学一套复杂的任务广场，像跟一个靠谱的朋友说话一样，就能表达条件、追问、改条件、挑活。
- **卡片是决策单元。** 匹配结果、履约承诺、任务安排、到账回执都以卡片呈现；每张卡只回答一个当下要决定的问题。
- **Agent 负责跟进。** 找活条件会被记住，履约节点和结算状态会回到对话里；用户不需要自己盯着多个页面。
- **把承诺显性化。** 接单前必须先读履约承诺并确认；这不是装饰，而是后续日程、倒计时和任务开放逻辑的起点。

## 可以体验什么

进入登录页后，可以输入手机号和验证码登录，也可以点击 **演示账号一键登录**，不需要注册，也不需要短信验证码。首次进入会先显示「处理中」，随后逐字出现新用户开场白和找活三问卡片。

**演示账户默认直接走「新用户首次委托」全流程，不再展示旧版「演示场景」目录：**

> 演示链路不设置时间窗/定位距离校验：提前点「确认出发」、到店后「确认到场」、结束提交均直接生效；「距任务开始还有 30 分钟」等只是提示文案，不拦截操作。

1. **找活三问**：选择或说出擅长技能、常用出发地、可接单时间，最后核对找活条件。
2. **匹配任务 · 确认履约**：找到并锁定 3 单，查看第 1 单履约承诺并确认。
3. **履约进行中**：出发准备 → 到达现场 → 提交完单凭证。
4. **首单到账**：验收通过，¥120 足额到账，同时获得信用分并开放后续任务。

旧版分场景脚本仍保留在 `assets/demo/scenes/` 作为数据资产，但主界面已不再提供场景目录或「切换场景」入口。页面底部的“快捷对话”保留固定问答：**我明天有什么单 / 这周赚了多少 / 后续安排 / 天气**，也可以直接打字追问；输入「重新开始」可重走新用户委托。

脚本没有覆盖的自由输入会交给 DeepSeek 生成回复（例如「你能帮我做什么？」「履约规则怎么理解？」）；涉及具体任务、金额、收入、日程或订单状态的问题，仍由固定问答提供精确答案。PC 官网的三条推荐话术使用较长文本，会走自由问答，不会误推进正在进行的技能填写步骤。

## 产品设计

这个演示虽然用了虚构数据，但尽量保留了真实产品的关键状态：

- **找活条件**：技能、常用出发地、可用时间；条件确认前后有不同的下一步。
- **锁定与确认**：匹配到任务后会进入承诺确认；承诺有倒计时，确认后任务才真正开始。
- **履约状态机**：待开始 → 待出发 → 待到场 → 待交付 → 已结算，每一步都有对应的任务卡和详情页。
- **任务运营**：锁定、开放、完成、挂起、再次进入都有单独的场景，覆盖用户从新手到回头客的路径。
- **信任与规则**：履约承诺、履约规则、托管协议、隐私与用户协议都有可查看的入口。
- **演示数据也是产品的一部分**：日程、账单、钱包、合同、信用分、评价、保单等数据共同支撑“这个任务真的发生过”的感觉。

## 工程实现

- **Flutter H5**：`lib/main_web.dart` 是 H5 入口；同一套业务代码保留了移动端的结构，但这个仓库以 H5 为交付形态。
- **AG-UI 事件流**：会话按 `RUN_STARTED`、`TEXT_MESSAGE_*`、`CUSTOM pa.*`、`STATE_SNAPSHOT`、`RUN_FINISHED` 回放与渲染，保留“正在执行/正在打字”的过程感。
- **A2UI 卡片协议**：`assets/a2ui/zhuanle-catalog-v1.json` 定义任务匹配、履约、报价、到账等卡片；服务端下发事实，客户端只负责按协议渲染。
- **脚本 + 本地演示后端**：`lib/data/demo/demo_backend.dart` 在客户端内响应 `/api/auth/*`、`/api/biz/*`、`/agent/*`，固定场景、卡片、QA 和业务页面不依赖网络；`http.Client` 由 `MockClient` 提供。
- **LLM 自由问答**：`lib/data/demo/llm_client.dart` 把脚本未覆盖的自由输入 POST 到 `/api/llm/chat`；代理追加系统提示词、限制长度与频率后调用 `deepseek-flash`（可换 `deepseek-v4-pro`）。API key 只在 `server/` 的 `.env` 或托管平台 secret 里，不进入 H5。
- **可部署代理**：`server/llm-proxy.mjs` 同时托管 H5 和本地代理；`server/cloudflare-worker.mjs` 可作为 GitHub Pages 的跨域后端。
- **日期与倒计时刷新**：录制数据的“今天”是 2026-12-02；加载时会把日期、时间、周几和毫秒时间戳平移到访问当天，履约承诺截止时间会刷新为进入时刻后 10 分钟。
- **缺失详情生成**：录制的卡片能打开的任务比录制的订单详情多；`lib/data/demo/demo_orders.dart` 会从任务行和订单摘要生成缺失的详情，避免点进任务后出现 404。
- **更新与加载策略（v2.3）**：构建启用 `--web-content-hash`（main/assets 带内容 hash，`flutter_bootstrap.js` 也由 `generate_pwa` 做内容 hash）；`node tool/generate_pwa.mjs` 每次生成 `version.json` 与 `solopilot-version` meta，`version-check.js` 在切回前台时请求 `./version.json?t=时间戳`，发现新版本顶部显示“发现新版本，点此立即生效”。**静态资源缓存 SW** 只缓存带 hash 的 main/assets、CanvasKit 和字体；**导航 HTML 与 version.json 永远网络优先（no-store）**，不会把旧页面锁住。旧 `zhuanqiandazi-*` 缓存会在激活时清掉；二维码/主屏入口不带 `?v`（`manifest.start_url: "."` -> `/app/`，默认免登）。
- **移动首屏瘦身**：`web/fonts/NotoSansCJKsc-Regular.otf` 从“GB2312 全 6763 字（1.59 MB）”缩到“项目用字 + GB2312 一级常用字 + ASCII（约 0.82 MB，3894 字）”，脚本 `tool/subset_web_font.py` 可复现；重复打开时 main/CanvasKit/字体由静态资源 SW 直接命中缓存。

代码里的内部模块还沿用原型阶段的命名（例如 `zhuanle/v1` 卡片目录和 `zhuanle_*` 文件），公开品牌统一为 **SoloPilot--有余**。

## 品牌形象

`lib/ui/core/solo_pilot_mascot.dart` 的 `SoloPilotMascot` 是 SoloPilot · 有余的品牌形象组件：圆润暖金奶霜团子、复古飞行员护目镜、珊瑚红领巾，支持六种 Agent 状态和 `mascot` / `icon` / `lockup` 三种形态。

![SoloPilot · 有余品牌形象预览](docs/brand/solopilot-brand-preview.png)

```dart
// 顶部品牌横向 Lockup（light / dark）
SoloPilotMascot(
  variant: MascotVariant.lockup,
  size: 44,
  theme: MascotTheme.light,
  interactive: false,
)

// 对话气泡里的实时状态头像
SoloPilotMascot(
  variant: MascotVariant.icon,
  mood: MascotMood.thinking,
  size: 36,
)

// 欢迎页 / 空状态大形象：点击 Q 弹
SoloPilotMascot(
  variant: MascotVariant.mascot,
  mood: MascotMood.proposing,
  size: 140,
)
```

浏览器与 PWA 图标、启动页、登录页、关于页、会话头像和空状态均已切换为新形象。开屏由 `lib/ui/features/session/views/splash_screen.dart` 的 `SplashScreen` 实现：`SplashMode.welcome` 用于首次进入，`SplashMode.launch` 配合 `durationMs` 自动结束。

## 目录

```text
assets/
  a2ui/                 卡片协议目录
  demo/                 虚构的页面数据、Agent 记录与场景脚本
  onboarding/           品牌图与登录页插画
lib/
  data/demo/            演示数据、演示后端、日期刷新、任务详情生成
  data/repositories/    业务仓储与演示账号
  services/             网关、语音等基础服务
  ui/features/          会话、登录、履约、业务页面与卡片渲染
  routing/              页面清单与路由
landing/                PC 产品官网（纯静态 HTML/CSS/JS + 动态二维码 + 同源真机 iframe）
  assets/               领航员品牌图、随包二维码库
  sw.js                 旧根路径 PWA 的退场开关（避免旧缓存拦截官网）
server/                 本地代理、Cloudflare Worker、系统提示词
test/                   数据与交互测试
tool/                   PWA 生成、站点组装、字体子集脚本
web/                    H5 外壳、PWA 资源、静态素材
docs/                   品牌图与 README 截图
.env.example            本地代理配置示例（真实 key 只放 .env，不提交）
```

## 本地运行

需要 Flutter 3.50.1 和 Node.js 20+。

```sh
flutter pub get
flutter analyze --no-pub
flutter test --no-pub

# 构建移动 H5（放在 GitHub Pages 子路径 /SoloPilot.ai/app/ 下）
# --web-content-hash：入口与静态资源带内容 hash，入口链接无需 ?v
flutter build web --target lib/main_web.dart --no-web-resources-cdn \
  --web-content-hash \
  --base-href "/SoloPilot.ai/app/" \
  --dart-define=LLM_PROXY_URL=https://zhuanqiandazi-llm.jerrycao861.workers.dev/api/llm/chat
# 写 version.json / 版本 meta；写入静态资源缓存 sw.js（HTML/version 始终网络）
# CI 会自动用 GITHUB_RUN_NUMBER 生成 20261229-01 式版本，本地默认 date-HHmm。
node tool/generate_pwa.mjs

# 组装站点：build/site = landing/（PC 官网）+ build/site/app/（原移动 H5）
# 会把同一版本写入官网 meta 与根 version.json
node tool/assemble_site.mjs

# 本地按 GitHub Pages 真实子路径预览：
# 建一个临时目录，把 build/site 软链为 SoloPilot.ai/ 后静态托管即可
# （不要用 127.0.0.1:8781/ 根路径访问，否则 /SoloPilot.ai/app/ 的 base 会 404）

# 本地 LLM 代理：.env 已被 .gitignore 忽略
cp .env.example .env
# 在 .env 里填 DEEPSEEK_API_KEY；可选 DEEPSEEK_MODEL=deepseek-flash / deepseek-v4-pro
node server/llm-proxy.mjs
```

打开 `http://127.0.0.1:8766/`。不启动代理时，固定场景、固定问答和业务页面仍然可用；自由输入会回到固定提示。

只调试 Flutter 时，可以另开一个代理进程，把 `LLM_PROXY_URL` 指向它：

```sh
node server/llm-proxy.mjs
flutter run -d chrome --target lib/main_web.dart --dart-define=LLM_PROXY_URL=http://127.0.0.1:8766/api/llm/chat
```

如果 `flutter run` 的地址不在 `.env` 的 `ALLOWED_ORIGIN` 里，把启动后的本地地址加进去再重启代理。


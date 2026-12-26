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

---

## 截图

| 登录页 | 演示目录 |
| --- | --- |
| <img src="docs/screenshots/login.png" width="300" alt="登录页"> | <img src="docs/screenshots/home.png" width="300" alt="演示目录"> |
| **消息提醒工作台** | **调整建议** |
| <img src="docs/screenshots/workbench.png" width="300" alt="消息提醒工作台"> | <img src="docs/screenshots/delegated-reply.png" width="300" alt="调整建议"> |
| **履约承诺** | **任务详情** |
| <img src="docs/screenshots/promise.png" width="300" alt="履约承诺"> | <img src="docs/screenshots/task-detail.png" width="300" alt="任务详情"> |
| **固定问答（脚本）** | **自由问答（DeepSeek）** |
| <img src="docs/screenshots/fixed-qa.png" width="300" alt="固定问答"> | <img src="docs/screenshots/llm.png" width="300" alt="自由问答"> |
| **进入时思考** | **欢迎语逐字出现** |
| <img src="docs/screenshots/entry-thinking.png" width="300" alt="思考中"> | <img src="docs/screenshots/entry-typing.png" width="300" alt="欢迎语逐字出现"> |

<p align="center">
  <img src="docs/screenshots/about.png" width="720" alt="关于这个作品">
</p>

## 为什么做这个

零工任务里，难的不是“找一个活”，而是从表达意愿到拿到钱之间的一长串不确定：说自己会什么、在哪里、什么时候有空；看懂这单到底要做什么；确认“现在能去”；到场、交付、等验收；最后确认钱有没有到。

我把这些环节放进了一段对话：

- **对话是入口。** 用户不必先学一套复杂的任务广场，像跟一个靠谱的朋友说话一样，就能表达条件、追问、改条件、挑活。
- **卡片是决策单元。** 匹配结果、履约承诺、任务安排、到账回执都以卡片呈现；每张卡只回答一个当下要决定的问题。
- **Agent 负责跟进。** 找活条件会被记住，履约节点和结算状态会回到对话里；用户不需要自己盯着多个页面。
- **把承诺显性化。** 接单前必须先读履约承诺并确认；这不是装饰，而是后续日程、倒计时和任务开放逻辑的起点。

## 可以体验什么

进入登录页后点击 **直接体验** 即可，不需要注册，也不需要短信验证码。首次进入会先显示「思考中」，欢迎语逐字出现后再展开演示目录。

演示目录里有 13 个场景：

1. **新用户 · 找活三问**：从“你会什么、在哪一带、哪些时间能交给我”开始，走完找活委托。
2. **匹配任务 · 确认履约**：确认履约承诺 → 出发 → 到场 → 交付 → 结算。
3. **首单验收 · 钱到账**：信用分、任务详情、到账反馈。
4. **任务挂起 · 续接**：条件变化后如何接着安排。
5. **老用户 · 开启委托**：基于历史任务快速确认。
6. **再来一批 · 挑选任务**：在已有任务之外继续挑活。
7. **只剩一单 · 继续安排**：上一批完成后如何补上下一批。
8. **首单待完成 · 再次进入**：再次打开时的任务状态。
9. **首单已完成 · 再次进入**：完成后的沉淀与下一次安排。
10–13. **直接问有余**：明天有什么单、这周赚了多少、后续安排、天气。

页面底部的“快捷对话”里始终可以输入 **“演示场景”** 回到目录；也可以直接打字追问。

脚本没有覆盖的自由输入会交给 DeepSeek 生成回复（例如「你能帮我做什么？」「履约规则怎么理解？」）；涉及具体任务、金额、收入、日程或订单状态的问题，仍由对应的固定场景和 4 个固定问题提供精确答案。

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
- **PWA**：`web/` 带 manifest、图标和 `tool/generate_pwa.mjs` 生成的服务 worker；首屏可离线，发版后按版本换缓存。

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

浏览器与 PWA 图标、启动页、登录页、关于页、会话头像和空状态均已切换为新形象。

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
server/                 本地代理、Cloudflare Worker、系统提示词
test/                   数据与交互测试
tool/                   PWA 生成脚本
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

# 构建 H5
flutter build web --target lib/main_web.dart --no-web-resources-cdn
node tool/generate_pwa.mjs

# 本地 LLM 代理：.env 已被 .gitignore 忽略
cp .env.example .env
# 在 .env 里填 DEEPSEEK_API_KEY；可选 DEEPSEEK_MODEL=deepseek-flash / deepseek-v4-pro

# 同一个进程提供 H5 和 /api/llm/chat
node server/llm-proxy.mjs
```

打开 `http://127.0.0.1:8766/`。不启动代理时，固定场景、固定问答和业务页面仍然可用；自由输入会回到固定提示。

只调试 Flutter 时，可以另开一个代理进程，把 `LLM_PROXY_URL` 指向它：

```sh
node server/llm-proxy.mjs
flutter run -d chrome --target lib/main_web.dart --dart-define=LLM_PROXY_URL=http://127.0.0.1:8766/api/llm/chat
```

如果 `flutter run` 的地址不在 `.env` 的 `ALLOWED_ORIGIN` 里，把启动后的本地地址加进去再重启代理。

## 部署

### 1. 部署 LLM 代理（Cloudflare Worker）

GitHub Pages 只能托管静态文件，所以自由问答需要一个服务端代理。仓库里的 `server/cloudflare-worker.mjs` 是自包含的 Worker 代码（内含系统提示词）：

1. 在 Cloudflare 控制台创建一个 Worker，把 `server/cloudflare-worker.mjs` 的内容粘进去。
2. 在 Worker 的 Settings → Variables and Secrets 中添加：
   - `DEEPSEEK_API_KEY`：你的 DeepSeek key（选 Secret）。
   - `ALLOWED_ORIGIN`：你的 GitHub Pages 站点源，例如 `https://<你的用户名>.github.io`；用自定义域名就填自定义域名。
   - 可选 `DEEPSEEK_MODEL`：`deepseek-flash`（默认）或 `deepseek-v4-pro`。
3. 部署 Worker，记下 URL，例如 `https://zhuanqiandazi-llm.<子域>.workers.dev`。

### 2. 部署 H5（GitHub Pages）

仓库自带 [GitHub Pages 工作流](.github/workflows/pages.yml)：

1. 在 GitHub 新建一个名为 `zhuanqiandazi` 的公开仓库（也可以改名为你想要的项目名）。
2. 把本仓库推送到 `main`。
3. 在仓库 **Settings → Secrets and variables → Actions → Variables** 新建变量 `LLM_PROXY_URL`，值为 Worker URL + `/api/llm/chat`，例如 `https://zhuanqiandazi-llm.<子域>.workers.dev/api/llm/chat`。
4. 打开仓库 **Settings → Pages → Build and deployment**，把 Source 选为 **GitHub Actions**。
5. 等待 Actions 跑完，访问 `https://<你的用户名>.github.io/<仓库名>/`。

工作流会安装 Flutter、运行测试、构建 H5、生成 service worker，并用 `--base-href "/<仓库名>/"` 处理 GitHub Pages 的项目路径，同时把 `LLM_PROXY_URL` 通过 `--dart-define` 编进 H5。如果仓库名就是 `<用户名>.github.io`，把工作流里的 base href 改为 `/`。

没有配置 `LLM_PROXY_URL` 时，H5 仍然能打开，固定场景、固定问答和业务页面正常；自由输入只会得到固定提示。

也可以把 `server/llm-proxy.mjs` 部署到 Render / Railway 等 Node 托管，并把 H5 与代理同源托管（`--base-href /`）。GitHub Pages + Worker 不需要改动 Flutter 构建流程。

不要把 key 写进 H5、`build/web`、README 或提交记录；如果 key 曾在聊天或日志里出现过，建议在 DeepSeek 后台轮换，再更新 `.env` 或 Worker secret。

## 测试

```sh
flutter test --no-pub
```

当前包含 56 项测试，覆盖：

- 演示数据加载、任务详情生成、缺失订单补全；
- 首屏入场（思考、逐字欢迎语、演示目录出现顺序）；
- 日期平移、履约承诺倒计时、时间戳和时间段；
- LLM 客户端、代理响应解析、自由输入与固定问答分流；
- 网关事件解析、相机取景、语音代理；
- 面板转场、日程、提示浮层、时间选择等界面单元。

## 我的工作

- **产品设计**：用户路径、场景脚本、任务与履约状态、承诺/规则/结算的产品结构。
- **交互与演示数据**：虚构人物、任务、门店、地址、日期与金额；13 个演示场景；数据刷新逻辑。
- **工程推进**：Flutter H5 版本的整体实现由我主导，前端和 LLM 代理部分借助 AI 编程工具完成。

这是一个个人作品演示，不接入真实业务系统。浏览器版聚焦 AI个人赚钱助手的核心流程；真实地图选点、活体人脸核身等依赖原生能力的功能没有在浏览器里启用。

## 说明

- 所有人物、任务、门店、金额、地址、保险和客服信息均为虚构，仅用于作品展示。
- 固定场景、固定问答和业务页面是本地脚本/本地数据；自由输入会经代理发送给 DeepSeek 生成回复，可能不准确，也不代表真实平台的服务或承诺。
- 自由输入请不要写真实姓名、手机号、证件号、银行卡号等个人信息；代理本身不保存输入内容，模型服务按其条款处理请求。
- 演示不会创建真实账号、发送真实短信或发起真实支付；登录凭据只保存在本地。
- 第三方字体、图标与依赖遵循各自许可；用于真实业务前请替换为你自己的协议、隐私政策和服务条款。

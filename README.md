# 打招呼助手

> 从岗位截图到“值得 HR 点开”的第一句话。

[中文](README.md) · [English](README.en.md)

![Flutter](https://img.shields.io/badge/Flutter-3.44%2B-02569B?logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-3.12%2B-0175C2?logo=dart&logoColor=white)
![License](https://img.shields.io/badge/license-MIT-22c55e)

打招呼助手是一套面向求职沟通的本地优先工具：用户把招聘岗位截图交给它，端侧 OCR 识别岗位信息，再结合自己的简历、表达风格和系统提示词，调用任意 OpenAI 兼容模型生成两版个性化开场白。最后由用户检查、复制并发送。

它不是自动投递机器人，也不会登录招聘账号、点击“立即沟通”或批量发送消息。它只把最费脑的“读 JD、找匹配点、组织第一句话”压缩成一个可控的本地工作流。

## 产品入口

| 版本 | 当前状态 | 最适合的使用方式 | 目录 |
| --- | --- | --- | --- |
| Android | `2.0.2+4` | 分享截图、悬浮球截屏、长截屏、端侧 OCR | [`apps/android`](apps/android/) |
| iPhone | `2.0.0+2` | 相册多选截图、系统分享扩展、Vision OCR | [`apps/ios`](apps/ios/) |
| Chrome 扩展 | `0.1.0` | 直接读取当前招聘网页，用 Side Panel 生成文案 | [`extensions/chrome`](extensions/chrome/) |

## 它解决什么问题

招聘沟通的难点通常不在“能不能写一句话”，而在于：

1. 岗位信息散落在长截图或网页正文里，需要先提炼真正重要的要求；
2. 简历里的经历很多，但开场白只能选择最有说服力的 1–2 个证据；
3. 前 20 个字往往决定 HR 会不会点开会话，却最容易被客套话浪费掉。

打招呼助手把这三步连起来：

```mermaid
flowchart LR
    A[岗位截图或招聘网页] --> B[端侧 OCR / 页面读取]
    B --> C[用户检查并修正岗位内容]
    C --> D[选择简历与提示词]
    D --> E[调用用户自己的 OpenAI 兼容接口]
    E --> F[生成两个不同角度的版本]
    F --> G[人工检查 · 复制 · 发送]
```

## 核心能力

### Android：把“截屏—识别—生成”做成一条链

- 从招聘 App 通过系统分享导入一张或多张截图；也可以直接从相册选择。
- 使用 Google ML Kit 在设备侧进行中文 OCR，识别结果可手动修正。
- 悬浮球支持当前屏幕截屏和长截屏；长截屏由用户手动滚动、点击完成，最多采样 20 屏。
- 自动去除相邻截图的重复文本，减少长 JD 被重复送入模型。
- 多份简历管理，支持 TXT、Markdown 和文本型 PDF 导入；扫描版 PDF 可手动粘贴。
- 生成两个角度明显不同的版本，支持分别复制、重新生成和“更短一点 / 更正式一点 / 更热情一点”等微调。
- 历史记录、风格模板、系统提示词和最近使用的简历均在本地保存。

### iPhone：遵循 iOS 的系统能力边界

- 从照片选择一张或最多十张连续岗位截图。
- 使用 Apple Vision 在设备侧进行中英文 OCR，并合并多张截图的重复行。
- 提供 Share Extension：在招聘 App 截图后直接从系统分享面板发送给打招呼助手。
- 使用 iOS 风格界面、深色模式、本地简历与模板管理。
- iOS 没有 Android 式跨 App 悬浮球，采用“系统分享 + 照片选择器”完成同一目标。

### Chrome：网页旁边的 Side Panel

- 只在用户点击“读取当前页面”后读取当前标签页的标题、URL 和正文。
- 简历支持 TXT、Markdown、DOCX 和文本型 PDF 的本地提取。
- 管理系统提示词、生成历史和接口配置。
- 生成结果可复制、重试；不自动填表、不自动投递、不自动发送。

## 截图预览

<p align="center">
  <img src="docs/screenshots/test_artifacts/v3_builtin_key/07_real_generation_success.png" alt="Android 生成结果" width="260">
  <img src="apps/ios/previews/ios_generate.png" alt="iPhone 生成首页" width="260">
  <img src="docs/screenshots/test_artifacts/v2_ui_redesign/07_templates.png" alt="Android 模板管理" width="260">
</p>

更多验收截图和交互证据见 [`docs/screenshots`](docs/screenshots/)。截图中的岗位、公司和简历均为测试数据；公开仓库不应包含真实简历、岗位截图或聊天记录。

## 技术架构

```text
打招呼助手/
├── apps/
│   ├── android/                 # Android Flutter 工程 + Kotlin 悬浮球/截屏服务
│   └── ios/                     # 独立 iOS Flutter 工程 + Vision OCR + Share Extension
├── extensions/
│   └── chrome/                  # Chrome Manifest V3 Side Panel，无 npm 依赖
├── docs/
│   ├── architecture/            # 产品与技术方案
│   ├── development/             # 开发交接与历史指令
│   ├── release-notes/           # 版本说明
│   └── screenshots/             # 测试与界面证据
├── scripts/
│   └── check-public-repo.sh     # 公开前的敏感信息检查
├── .env.example                 # 安全的本地配置模板
├── build_apk.sh                 # Android 本地/公开构建入口
├── SECURITY.md                  # 凭据与公开构建规则
└── LICENSE
```

三端共享的设计原则：

- **本地优先**：简历、历史、模板和接口配置默认只存当前设备或浏览器。
- **BYOK**：用户自行选择模型服务商并提供 API Key，本项目不提供中间服务器。
- **OpenAI 兼容**：默认示例使用 DeepSeek，但只要服务商提供 `POST /chat/completions`，通常都可以使用。
- **人工确认**：OCR 结果和模型结果都可编辑，最终发送动作始终由用户完成。
- **最小权限**：Android 的跨 App 截屏、iOS 的系统分享和 Chrome 的页面读取都由对应平台权限控制。

## 安全与凭据管理

本地开发配置存放在仓库根目录 `.env`，该文件由 `.gitignore` 排除。配置模板如下：

```bash
cp .env.example .env
# 在本地填写 LLM_API_KEY / LLM_BASE_URL / LLM_MODEL，不要提交 .env
```

本地构建脚本读取 `.env`，通过 `--dart-define` 注入编译期配置：

```bash
./build_apk.sh
```

编译期注入不等于密钥保险箱：Key 会进入生成的二进制，理论上可被提取。公开源码或 GitHub Release 应使用不带 Key 的构建：

```bash
PUBLIC_BUILD=1 ./build_apk.sh --release
cd apps/ios && PUBLIC_BUILD=1 ./build_ios.sh
```

公开包要求使用者在设置页填写 Key。Chrome 扩展始终要求在本地设置页填写 Key。完整规则见 [`SECURITY.md`](SECURITY.md)。

提交前运行：

```bash
./scripts/check-public-repo.sh
git status --short
git diff --cached --check
```

如果一个 Key 曾经进入 Git 提交、截图、日志或已分发安装包，应在服务商后台撤销并重新生成；仅删除当前文件不能让旧版本失效。

## 快速开始

### 环境准备

- Flutter stable，Dart `3.12+`
- Android：Android Studio、Android SDK、JDK 17；悬浮球链路需要 Android 真机或模拟器
- iOS：macOS、完整 Xcode、Apple Developer Team（真机安装或导出 IPA 时需要签名）
- Chrome 扩展：Chrome 侧开启开发者模式

### Android

```bash
cd apps/android
flutter pub get
flutter run
```

或从仓库根目录构建 APK：

```bash
./build_apk.sh                         # 本地配置构建
PUBLIC_BUILD=1 ./build_apk.sh --release # 不带 Key 的公开构建
```

### iPhone

```bash
cd apps/ios
flutter pub get
dart analyze
flutter test
./build_ios.sh
```

真机或 IPA 需要在 Xcode 中打开 `ios/Runner.xcworkspace`，选择自己的 Team 并完成签名。

### Chrome 扩展

打开 `chrome://extensions` → 开启“开发者模式” → “加载已解压的扩展程序” → 选择 `extensions/chrome/`。

首次使用时，在扩展设置页填写 Base URL、API Key 和模型；然后打开招聘岗位页面，点击“读取当前页面”。

## 假如你是 Agent：推荐工作方式

Agent 可以把本项目当作一个“岗位理解与沟通草稿工具”，但不应把它当作自动投递机器人。推荐遵循以下流程：

1. 读取岗位截图或网页内容，先确认岗位名称、核心职责、硬性要求和加分项。
2. 检查 OCR 或页面读取结果；发现缺字、错字、顺序异常时，先请求人工修正。
3. 从简历中寻找明确存在的匹配证据，只使用真实的年限、技术、行业经历和量化成果。
4. 生成两个角度不同的版本：一个突出最强硬匹配，一个突出相关成果或业务理解。
5. 优先优化会话列表前 20 个字，避免用“您好”“对岗位很感兴趣”等低信息内容占据开头。
6. 输出前检查是否虚构经历、夸大能力、泄露隐私或包含不必要的解释。
7. 将结果交给人类确认；Agent 不自动登录招聘平台、不自动提交、不自动发送。

Agent 的关键原则是：先提取证据，再组织表达；宁可承认匹配不足，也不编造匹配。

## 假如你是人类：推荐工作方式

1. 准备一份经过脱敏的简历，删除身份证号、住址等与岗位匹配无关的敏感信息。
2. 在设置页填写个人选择的 OpenAI 兼容服务商配置，并确认服务商的数据处理政策。
3. 从招聘 App 分享截图、使用相册导入，或在 Chrome 扩展中读取当前岗位页面。
4. 检查并修正 OCR 结果，尤其是岗位名称、技术栈、数字和公司名称。
5. 选择合适的简历、风格和系统提示词，生成两个候选版本。
6. 对照原始 JD 和简历核验每个事实，删除不准确、夸张或不自然的表述。
7. 复制最终版本，回到招聘平台人工发送；发送前再次确认收件人、岗位和文案内容。

人类负责事实判断、隐私判断和最终发送；模型负责整理信息与提供表达候选。

## 模型与数据流

应用不会把请求先发到本项目服务器。请求从客户端直接发送到用户配置的接口，典型消息包含：

- 用户确认后的岗位 JD；
- 用户选择的简历；
- 选中的系统提示词和风格；
- 可选的临时补充要求。

这意味着：

1. 使用者需要承担所选模型服务商的费用并遵守其数据处理政策；
2. 简历中不应包含身份证号、电话、住址等不必要的个人信息；
3. 使用前应确认服务商是否适合处理求职材料；
4. 本地保存不代表“发送给模型后不会离开设备”，模型请求的边界由所选 Provider 决定。

## 已知限制

- Android 的 MediaProjection 授权由系统控制；应用进程重启后可能需要再次确认。
- 如果招聘 App 使用 `FLAG_SECURE`，系统可能禁止截屏，应用无法绕过。
- OCR 可能出现错别字，岗位 JD 输入框始终保留手动修正入口。
- 图片型/扫描版 PDF 没有统一的跨端 OCR 导入能力，建议直接截图或粘贴文本。
- iOS 的 Share Extension 依赖系统扩展和 App Group 配置；真机签名时需要使用自己的 Team。
- Chrome 受保护页面不允许扩展读取正文；跨域读取需要用户授予可选权限。

## 开发与测试

Android：

```bash
cd apps/android
dart analyze
flutter test
```

iOS：

```bash
cd apps/ios
dart analyze
flutter test
```

Chrome：

```bash
cd extensions/chrome
node --check service_worker.js
node --check sidepanel.js
python3 -m json.tool manifest.json >/dev/null
```

版本记录见 [`docs/release-notes`](docs/release-notes/)，产品和扩展方案见 [`docs/architecture`](docs/architecture/) 与 [`extensions/chrome/PLAN.md`](extensions/chrome/PLAN.md)。

## 发布建议

源码仓库只放可复现的源码、配置模板、文档和必要的界面证据。APK、IPA、模拟器 `.app.zip` 和源码压缩包不应直接提交到 Git 历史：

1. 使用 `PUBLIC_BUILD=1` 构建不带私人 Key 的公开包；
2. 在本地检查包名、版本号和启动流程；
3. 将安装包作为 GitHub Release asset 上传，而不是放进仓库；
4. 在 Release 说明中明确平台、版本、签名状态和使用方式。

本地临时产物已统一放在 `release-assets/`，该目录被 `.gitignore` 忽略。

## 贡献

欢迎提交 Issue 或 Pull Request。建议新功能同时补充：

- 使用场景和权限影响；
- Android / iOS / Chrome 的平台差异；
- 是否会把简历、岗位内容或 Key 写入日志；
- 可复现的测试步骤和截图（必须脱敏）。

不得提交真实简历、真实岗位聊天截图、API Key、签名证书、Provisioning Profile 或任何生产数据。

## 许可证

本项目使用 [MIT License](LICENSE)。第三方依赖仍受其各自许可证约束。

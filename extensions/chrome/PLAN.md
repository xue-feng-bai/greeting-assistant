# Chrome 扩展方案：打招呼助手

> 版本：MVP 方案 v0.1
> 日期：2026-07-22

## 1. 参考项目解构

本项目参考 `wadekarg/JobMatchAI`（GitHub：<https://github.com/wadekarg/JobMatchAI>）。截至本方案编写时，该项目页面显示为 2026 年持续更新的开源 MV3 扩展，17 stars、10 forks、138 commits，和我们的目标场景最接近。

它的核心结构是：

```text
当前招聘网页
  └─ content.js：读取 JD、识别表单、展示侧边入口
       └─ chrome.runtime.sendMessage
            └─ background.js：统一消息路由、读取本地状态、调用 AI、写缓存
                 ├─ aiService.js：多家 OpenAI 兼容/原生 Provider 抽象
                 ├─ deterministicMatcher.js：常见下拉项先规则匹配
                 └─ chrome.storage.local：简历、设置、问答、历史
```

值得借鉴的具体做法：

1. 使用 Manifest V3 service worker 作为唯一的后台协调层，避免让页面脚本直接持有 API 配置。
2. 简历先解析成结构化档案，后续分析、生成和填表都复用同一份 profile。
3. AI Provider 抽象统一为 `messages -> text`，用户自己提供 API Key，数据直连用户选择的服务商。
4. 规则能确定的字段不消耗 AI 请求，AI 只处理规则无法判断的部分。
5. 任何自动填充都先进入 Review 状态，用户确认后才写回页面；不自动提交。
6. 分析结果按 URL 缓存，并把历史记录保存在本地，减少重复请求。

本项目不直接复制其代码，也不在第一阶段引入自动投递/自动填表：手机 App 的核心价值是“识别岗位内容 + 结合简历和提示词生成两版可发送文案”，扩展先把这个闭环做好。

## 2. 产品范围

### MVP（本次实现）

- Chrome MV3 Side Panel，点击工具栏图标即可打开。
- 从当前网页读取标题、URL 和正文文本，并显示预览；不依赖招聘网站专用选择器。
- 上传多份简历，支持 TXT、Markdown、DOCX 和文本型 PDF；简历内容保存在 `chrome.storage.local`，可手动修正。
- 管理系统提示词/生成模板：内置“前 20 字高匹配（推荐）”，支持新建、编辑、删除自定义提示词。
- OpenAI 兼容接口配置：Base URL、API Key、模型；默认值与手机 App 对齐为 DeepSeek。
- 根据“当前页面 + 当前简历 + 当前提示词 + 本次补充要求”生成两版打招呼语。
- 结果可分别复制，自动保存最近 30 条生成历史。
- 生成前明确展示采集到的页面文本和使用的简历/提示词，生成后支持重试。

### 暂不做

- 自动点击、自动发送、自动投递。
- 招聘网站账号登录、后台服务、云端简历存储。
- 站点专用 ATS 适配和复杂表单自动填充。

### 后续版本

- 页面侧浮动按钮和选中文本生成。
- 结构化提取岗位名称、公司、地点、薪资。
- 可选的“只生成岗位相关要点”与简历片段检索。
- 在明确用户确认后，提供非提交式的输入框辅助填充。
- 支持更多 Provider 和流式输出。

## 3. 技术方案

### 目录

```text
extensions/chrome/
├── manifest.json
├── service_worker.js       # 存储、页面采集、LLM 调用、消息路由
├── sidepanel.html          # Side Panel 页面
├── sidepanel.js            # UI 状态、文件解析、交互
├── styles.css
├── README.md
└── PLAN.md
```

第一阶段不引入 npm 依赖，直接使用浏览器原生 API，便于在 Chrome 中 Load unpacked 和审计源码。PDF/DOCX 采用轻量本地文本提取；如果遇到扫描版 PDF，界面提供手动粘贴兜底。

### 消息协议

| 消息 | 方向 | 用途 |
|---|---|---|
| `GET_STATE` | Side Panel → Service Worker | 读取所有本地状态 |
| `SAVE_RESUME` / `DELETE_RESUME` | Side Panel → Service Worker | 简历 CRUD |
| `SAVE_PROMPT` / `DELETE_PROMPT` | Side Panel → Service Worker | 提示词 CRUD |
| `SAVE_SETTINGS` / `TEST_CONNECTION` | Side Panel → Service Worker | 配置与连通性 |
| `CAPTURE_PAGE` | Side Panel → Service Worker | 注入脚本采集当前标签页 |
| `GENERATE_GREETING` | Side Panel → Service Worker | 组装 prompt 并请求模型 |
| `GET_HISTORY` / `DELETE_HISTORY` | Side Panel → Service Worker | 历史记录 |

### 隐私与权限

- `storage`：只在本地保存简历、提示词、配置和历史。
- `activeTab` + `scripting`：用户点击“读取当前页面”时才读取当前标签页，避免常驻读取所有网页。
- `sidePanel`：使用 Chrome 原生侧边栏承载完整交互。
- AI 请求由扩展直接发往配置的 Base URL；不经过本项目服务器，不记录 API Key。
- 页面内容只在用户点击“生成”时随请求发送给用户配置的 AI 服务商。

## 4. 验收标准

1. 在 `chrome://extensions` 开启开发者模式后，选择 `chrome_extension` 可成功加载。
2. Side Panel 能新增/编辑/删除简历和自定义提示词，刷新扩展后数据仍在。
3. 打开任意普通网页，点击“读取当前页面”能看到标题、URL 和正文预览。
4. 配置 OpenAI 兼容接口后，点击生成能返回两版文案；无配置时提示清晰，不崩溃。
5. 文案复制成功，刷新/重启扩展后历史仍可查看。
6. `node --check` 检查 service worker 与 sidepanel 脚本通过，manifest JSON 可解析。

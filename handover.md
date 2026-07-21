# 交接文档（Handover）— 打招呼助手

> 更新时间：2026-07-22 01:18
> 本文档记录项目当前状态、已完成工作、遗留问题和下一步操作，供随时接续开发使用。

---

## 一、项目是什么

「打招呼助手」Android App（Flutter）：在招聘软件（BOSS直聘等）看到岗位后，截图/悬浮球截屏 → 端侧 OCR 识别岗位 JD → 结合本地简历和风格模板调用 LLM 生成个性化打招呼语 → 一键复制。无自建后端，LLM 由 App 直连（OpenAI 兼容接口）。

- 代码位置：`/Users/feng/Desktop/项目开发/安卓手机-招聘软件打招呼/app/`
- 包名：`dev.feng.greeting.greeting_assistant`
- 需求文档：`goal模式指令.md`；方案文档：`方案规划.md`
- 构建产物：`app/build/app/outputs/flutter-apk/app-debug.apk`

## 二、开发环境（已装好）

| 组件 | 位置 |
|---|---|
| Flutter 3.44.7 / Dart 3.12.2 | `~/development/flutter/bin/flutter` |
| JDK 17（Temurin） | `/Users/feng/development/java/jdk-17.0.19+10/Contents/Home`（已 `flutter config --jdk-dir`） |
| Android SDK | `~/Library/Android/sdk`（API 36，licenses 已接受） |
| 手机模拟器 AVD | `Pixel_Test_API35`（Android 15 / API 35，测试用，自建） |

**网络受限**（重要）：本机访问 maven.google.com / github.com 超时。已配置：
- pub：`PUB_HOSTED_URL=https://pub.flutter-io.cn`、`FLUTTER_STORAGE_BASE_URL=https://storage.flutter-io.cn`
- gradle：阿里云镜像已写进项目 settings/build.gradle.kts；wrapper 用腾讯镜像
- **注意**：`flutter analyze` 在中文路径下因 LSP bug 会崩溃，用 `dart analyze` 验证
- **注意**：file_picker 锁定 10.3.10（AGP9/KGP 兼容问题，不要升级）

## 三、已完成并提交的功能（git 已提交）

| 版本 | 内容 | 验证 |
|---|---|---|
| v1 | 设置页（API 配置+测试连接）、多简历管理（粘贴/导入 txt+pdf、最近使用默认）、4 内置风格+自定义模板、OCR（ML Kit 中文）、系统分享接收、生成/重新生成/微调/复制、历史记录、首启引导、深色模式 | `dart analyze` 0 问题；单元测试通过；APK 构建成功 |
| v2 | 悬浮球一键截屏（Kotlin 前台服务 + MediaProjection，可拖动吸边、防自拍、Android 14+ 适配） | 模拟器全链路实测通过（授权→点球→截屏→OCR 填入） |
| 修复 | OCR 崩溃（ML Kit 中文库宿主显式依赖）、下拉框文本溢出、编辑页红屏（Cupertino 内 TextField 需 Material 祖先） | 模拟器实测 |
| UI | 苹果风重设计：iOS 17 设计系统（`lib/ui/ios.dart`），大标题/inset grouped 卡片/Cupertino 控件/深浅双色 | 14 张截图逐张目检，`test_artifacts/v2_ui_redesign/` |
| 截屏授权 | API 34+ 用 `createScreenCaptureIntent(MediaProjectionConfig.createConfigForDefaultDisplay())`，授权弹窗默认「整个屏幕」，用户只需点一次确认（确认步系统强制，无法省略） | 模拟器截图验证 |

**测试证据截图**：`test_artifacts/`（已随 git 提交）

## 四、2.0 版本（`codex/v2.0`）

- 悬浮球点击后展开「截当前屏 / 长截屏」；长截屏时用户正常滑动页面，点红色「完成」后自动回到 App。
- 长截屏不使用无障碍服务，避免敏感权限和招聘平台风控；最多采样 20 屏，由用户明确点击完成。
- Flutter 侧逐屏 OCR，自动去除相邻屏重叠文本后填入 JD；悬浮球回到本 App 后自动隐藏。
- 模板页拆分为「表达风格 / 系统提示词」；内置「智能匹配（推荐）」提示词，支持新建、编辑、删除自定义提示词，选中后持久记忆。
- 生成改为真实的 `system + user` 消息，一次返回两个差异版本，可分别复制，并支持重新生成两版和快捷微调。
- 数据库升级至 v2，新增 `system_prompts` 表；App 版本号升级为 `2.0.0+2`。
- 验证：`dart analyze` 0 问题；20 项 Flutter 测试全部通过；Android 15 模拟器完成长截屏 → 多屏 OCR → 自动回到生成页闭环；MiniMax 真实生成返回两个版本；debug APK 构建成功。
- 验收截图：`test_artifacts/v2_0/`；交互审视原始截图：`test_artifacts/v2_audit_current/`。

## 五、编译期内置 MiniMax 配置

- `build_apk.sh` 从根目录 `.env` 读取 `LLM_API_KEY` / `LLM_BASE_URL` / `LLM_MODEL`，检查三项均非空后通过 `--dart-define` 注入；构建日志只显示非敏感的 URL 和模型。
- 用户手动配置优先，否则回落到内置 MiniMax 配置；设置页 Key 仅显示「已内置」，不回显明文。
- 修复设置页在 Provider 异步加载前误显示 DeepSeek 默认值的时序问题。
- 修复 MiniMax 不接受「仅 system 消息」的 HTTP 400：初次 Prompt 改为非空 user 消息。
- 兼容 MiniMax-M3 的 `<think>...</think>` 返回，App 只展示、复制和写入历史的最终正文。
- 模拟器已验证：全新状态显示 MiniMax 配置 → 测试连接成功 → mock JD + 测试简历真实生成 122 字打招呼语 → 历史自动写入。
- 验证截图：`test_artifacts/v3_builtin_key/05` 至 `08`；`dart analyze` 无问题，15 项 Flutter 测试全部通过，debug APK 构建成功。
- `.env` 已被根目录和 `app/` 两层 `.gitignore` 忽略，未被 Git 跟踪；Key 未写入源码或测试报告。

## 六、常用命令

```bash
# 构建（带内置配置）
cd "/Users/feng/Desktop/项目开发/安卓手机-招聘软件打招呼" && bash build_apk.sh

# 验证
cd app && ~/development/flutter/bin/dart analyze && ~/development/flutter/bin/flutter test

# 模拟器（用完必须 kill！）
export JAVA_HOME=/Users/feng/development/java/jdk-17.0.19+10/Contents/Home
~/Library/Android/sdk/emulator/emulator -avd Pixel_Test_API35 -no-snapshot-save &
~/Library/Android/sdk/platform-tools/adb wait-for-device
# ...测完：
~/Library/Android/sdk/platform-tools/adb -s emulator-5556 emu kill
```

## 七、当前环境状态（交接时点）

- 项目模拟器 `emulator-5556` 已在验证完成后关闭。
- `emulator-5554` 是环境预存的车机模拟器，与本项目无关，勿动。
- 最新 APK：`app/build/app/outputs/flutter-apk/app-debug.apk`（00:28 构建，MiniMax 注入及真实生成已验证）。

## 八、已知限制 / 未覆盖项

1. MediaProjection 授权每次 App 进程重启需重新点一次确认（系统限制）。
2. 招聘 App 页面若设 FLAG_SECURE 则截图黑屏（系统行为）。
3. OCR 偶发错别字（ML Kit 正常精度，JD 框可编辑兜底）。
4. 悬浮球授权成功后会自动截屏一次（v2 既有行为，用户可决定是否改为仅点球时截屏）。
5. iOS 版未开发（方案见 `方案规划.md`：Vision OCR + 分享扩展，无悬浮球）。

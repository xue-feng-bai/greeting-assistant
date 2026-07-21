# 交接文档（Handover）— 打招呼助手

> 更新时间：2026-07-21 23:42
> 本文档记录项目当前状态、已完成工作、遗留问题和下一步操作，供随时接续开发使用。

---

## 一、项目是什么

「打招呼助手」Android App（Flutter）：在招聘软件（BOSS直聘等）看到岗位后，截图/悬浮球截屏 → 端侧 OCR 识别岗位 JD → 结合本地简历和风格模板调用 LLM 生成个性化打招呼语 → 一键复制。无自建后端，LLM 由 App 直连（OpenAI 兼容接口）。

- 代码位置：`/Users/feng/Desktop/项目开发/安卓手机-招聘软件打招呼/app/`
- 包名：`dev.feng.greeting`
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

## 四、进行中的任务：内置 LLM 配置到 APK（⚠️ 未完成，未提交）

**目标**：把 `.env`（工作区根目录）里的 MiniMax 配置编译期内置进 APK，App 开箱即用，不用手动填 Key。

**.env 关键事实**：
- `LLM_API_KEY` = MiniMax 的 Key；`LLM_BASE_URL` = MiniMax 接口地址（非 DeepSeek！）；`LLM_MODEL` = `MiniMax-M3`
- 其余 JUDGE_*、HTTP_AGENT_TOKEN 与 App 无关，不内置
- **安全红线**：Key 不许打印进日志/报告/git；不许硬编码进源码；`.env` 已加进 .gitignore，提交前必须确认未被跟踪

**未提交改动（在工作区，保留）**：
- `app/lib/services/settings_service.dart`：`String.fromEnvironment` 读取内置值，用户手动配置优先、内置值兜底
- `app/lib/pages/settings_page.dart`：显示「已内置」状态
- `.gitignore` / `app/.gitignore`：忽略 .env
- `build_apk.sh`：从 .env 读值并带 `--dart-define` 构建的脚本
- `app/test/builtin_config_test.dart`：新单元测试
- `test_artifacts/v3_builtin_key/`：验证截图（01、02 为最新 23:32；03、04 是旧 DeepSeek 配置时的）

**当前卡点（下一步要修的 Bug）**：
> 23:24 用新构建的 APK 验证，23:32 截图显示设置页 Base URL **仍显示 DeepSeek 默认值**、模型仍是 deepseek-chat——MiniMax 的 URL 和 MODEL 没有生效。
>
> 排查方向：① `build_apk.sh` 解析 .env 时引号/空格没处理干净，导致 `--dart-define` 只传成功了 LLM_API_KEY；② 或 `settings_service.dart` 中 BASE_URL/MODEL 的兜底优先级逻辑没走到内置值。先 `bash -x build_apk.sh`（或手动 echo BASE_URL/MODEL，**绝不 echo KEY**）确认注入值。
>
> 历史背景：之前一次 401 就是拿 MiniMax Key 打 DeepSeek 地址导致的——配置指向必须是 MiniMax。

**该任务剩余步骤**：
1. 修好注入，确认设置页显示 MiniMax 地址、首页无「未配置 Key」提示
2. 模拟器验证：测试连接成功 → 选 mock JD 截图 → OCR → 选简历 → **真实生成**打招呼语 → 历史记录写入（截图存 `test_artifacts/v3_builtin_key/`）
3. `dart analyze` 无 error、`flutter test` 全过
4. git 提交（feat: 编译期内置 LLM 默认配置），确认 .env 未被提交

## 五、常用命令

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

## 六、当前环境状态（交接时点）

- **模拟器 emulator-5556 仍在后台运行**（Pixel_Test_API35，装着 23:24 的 APK），接续时可直接用或先 kill
- emulator-5554 是环境预存的车机模拟器，与本项目无关，勿动
- 最新 APK：`app/build/app/outputs/flutter-apk/app-debug.apk`（23:24 构建，MiniMax 注入未生效，需重打）

## 七、已知限制 / 未覆盖项

1. LLM 真实生成链路未验证过（就是当前卡点的任务）
2. MediaProjection 授权每次 App 进程重启需重新点一次确认（系统限制）
3. 招聘 App 页面若设 FLAG_SECURE 则截图黑屏（系统行为）
4. OCR 偶发错别字（ML Kit 正常精度，JD 框可编辑兜底）
5. 悬浮球授权成功后会自动截屏一次（v2 既有行为，用户可决定是否改为仅点球时截屏）
6. iOS 版未开发（方案见 `方案规划.md`：Vision OCR + 分享扩展，无悬浮球）

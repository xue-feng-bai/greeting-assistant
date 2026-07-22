# 打招呼助手 · Android

这是「打招呼助手」的 Android Flutter 工程，当前版本 `2.0.2+4`。

## Android 特有能力

- 从招聘 App 分享截图，或从相册选择截图
- Android 端 ML Kit 中文 OCR，识别结果可编辑
- 悬浮球快速截屏
- 长截屏：用户手动浏览岗位页面，点击完成后合并多屏 OCR，并去除相邻截图的重复文字
- 多份简历、文本型 PDF / TXT / Markdown 导入
- 两个不同角度的打招呼语候选结果，可复制、重生成和快捷微调

## 本地运行

```bash
cd apps/android
flutter pub get
flutter run
```

如果要让本地构建使用编译期默认 LLM 配置，请在仓库根目录准备 `.env`，然后从仓库根目录执行：

```bash
./build_apk.sh
```

`.env` 不会被 Git 跟踪。公开构建请使用：

```bash
PUBLIC_BUILD=1 ./build_apk.sh --release
```

公开构建不注入 API Key，使用者需要在 App 设置页填写自己的 Key。详见根目录 [安全说明](../../SECURITY.md)。

## 验证

```bash
cd apps/android
dart analyze
flutter test
```

Android 原生悬浮球链路需要真机或 Android 模拟器，并且首次使用时需要用户授予悬浮窗和屏幕捕获权限。

# 打招呼助手 · iOS

这是独立的 iPhone Flutter 工程，当前版本 `2.0.0+2`。它与 [Android 工程](../android/) 分开维护，但共享相同的“岗位内容 + 简历 + 提示词 → 个性化文案”产品思路。

## iOS 特有能力

- 从照片选择一张或最多十张连续岗位截图
- 使用 Apple Vision 在设备上进行中英文 OCR，并自动去除多屏之间的重复文字
- iOS Share Extension：从招聘 App 的系统分享面板直接导入截图
- 多份简历、TXT / Markdown / 文本型 PDF 导入
- iOS 风格界面、深色模式、历史记录和本地模板管理

iOS 不允许第三方 App 在其他 App 上方显示 Android 式悬浮球，因此 iPhone 版使用系统分享扩展和照片选择器完成等价流程。

## 界面预览

- [`previews/ios_generate.png`](previews/ios_generate.png)：生成首页
- [`previews/ios_templates.png`](previews/ios_templates.png)：风格与系统提示词管理

## 工程信息

- 主 App Bundle ID：`dev.feng.greeting.greetingAssistantIos`
- 分享扩展 Bundle ID：`dev.feng.greeting.greetingAssistantIos.ShareExtension`
- App Group：`group.dev.feng.greeting.greetingAssistantIos`
- 最低系统：iOS 15.5
- Xcode 工作区：`ios/Runner.xcworkspace`

## 构建

在仓库根目录复制 `.env.example` 为 `.env` 并填写本地配置后：

```bash
cd apps/ios
./build_ios.sh
```

脚本会生成未签名的 Release `.app`。安装真机或导出 IPA 需要在 Xcode 中配置自己的 Team 并完成签名。

公开构建不注入 Key：

```bash
PUBLIC_BUILD=1 ./build_ios.sh
```

业务层验证：

```bash
cd apps/ios
flutter pub get
dart analyze
flutter test
```

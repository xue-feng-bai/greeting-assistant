# 打招呼助手 Chrome 扩展

这是手机 App「打招呼助手」的 Chrome 端 MVP：在招聘网页打开 Side Panel，上传简历、选择提示词，读取当前页面后生成两版个性化打招呼语。

## 本地安装

1. 打开 Chrome，访问 `chrome://extensions`。
2. 开启右上角“开发者模式”。
3. 点击“加载已解压的扩展程序”，选择当前目录 `chrome_extension/`。
4. 固定“打招呼助手”，打开一个招聘岗位页面，点击工具栏图标。

## 首次使用

1. 在“简历”页导入 TXT、Markdown、DOCX 或文本型 PDF，并检查解析结果。
2. 在“设置”页填写 OpenAI 兼容接口的 Base URL、API Key 和模型。
3. 回到“生成”页，点击“读取当前页面”。
4. 选择简历和提示词，填写可选的补充要求，点击“生成两版文案”。

API Key、简历、提示词与历史记录只保存于本地 Chrome 扩展存储；请求直接发送到你配置的 AI 服务商。请在生成前检查页面内容和生成结果，不会自动提交或发送。

## 当前限制

- 扫描图片型 PDF 没有 OCR，需要手动粘贴文字；文本型 PDF、DOCX 有本地提取支持。
- 部分受 Chrome 保护的页面（例如 `chrome://`、Chrome Web Store）不允许读取正文。
- Base URL 需要提供 OpenAI 兼容的 `/chat/completions` 接口。

## 参考

- [JobMatchAI](https://github.com/wadekarg/JobMatchAI)：2026 年持续更新的开源 MV3 求职辅助扩展，本项目参考其 service worker、Side Panel、本地存储和 BYOK 设计。
- 详细拆解与路线见 [PLAN.md](./PLAN.md)。

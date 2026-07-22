# 打招呼助手 · Chrome 扩展

这是手机 App 的 Chrome MV3 Side Panel 版本（`0.1.0`）：在招聘网页读取岗位内容，结合本地简历和提示词，生成两版可直接编辑、复制的打招呼语。

## 本地安装

1. 打开 Chrome，访问 `chrome://extensions`。
2. 开启右上角“开发者模式”。
3. 点击“加载已解压的扩展程序”，选择本目录 `extensions/chrome/`。
4. 固定“打招呼助手”，打开一个普通招聘岗位页面，点击工具栏图标。

## 首次使用

1. 在“简历”页导入 TXT、Markdown、DOCX 或文本型 PDF，并检查解析结果。
2. 在“设置”页填写 OpenAI 兼容接口的 Base URL、API Key 和模型。
3. 回到“生成”页，点击“读取当前页面”。
4. 选择简历和提示词，填写可选补充要求，点击“生成两版文案”。

API Key、简历、提示词与历史记录只保存在当前浏览器的扩展本地存储；请求直接发送到用户配置的 AI 服务商。本扩展不会自动点击、自动投递或自动发送，生成前后都请人工检查页面内容和结果。

## 权限边界

- `activeTab` + `scripting`：只有用户点击“读取当前页面”后，扩展才读取当前标签页。
- `storage`：保存本地配置、简历、提示词和历史记录。
- `sidePanel`：承载扩展主界面。
- `optional_host_permissions`：用户确认后才允许读取需要额外权限的网站。

## 当前限制

- 扫描图片型 PDF 没有 OCR，需要手动粘贴文字；文本型 PDF、DOCX 有本地提取支持。
- `chrome://`、Chrome Web Store 等受保护页面不允许读取正文。
- Base URL 需要提供 OpenAI 兼容的 `/chat/completions` 接口。

详细拆解与后续路线见 [PLAN.md](./PLAN.md)。

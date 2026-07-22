# 安全说明

## API Key 的存放方式

本项目不在 Git 追踪的源码中保存真实 API Key。

- 本地构建：复制 `.env.example` 为 `.env`，把 Key 写入本机 `.env`。该文件已被 `.gitignore` 忽略。
- Android / iOS：构建脚本通过 Flutter `--dart-define` 把本次本地构建所需配置传入应用；用户也可以在应用设置页手动填写，Key 会写入设备安全存储。
- Chrome 扩展：Key 由用户在扩展设置页填写，保存在浏览器本地存储，请勿把包含配置的浏览器目录或导出文件上传到仓库。

## 重要边界

`--dart-define` 不是服务端密钥管理。只要 Key 被编译进 APK、IPA 或其他可分发二进制，就存在被逆向提取的可能。因此：

1. 公开源码、公开构建和 GitHub Release 默认不应携带个人 API Key。
2. 公开构建请使用 `PUBLIC_BUILD=1`，让用户在应用内自行配置 Key。
3. 如果一个 Key 曾经进入 Git 提交、截图、日志或公开安装包，应立即在服务商后台撤销并重新生成；只删除文件不能让旧提交或旧二进制失效。

## 提交前检查

```bash
./scripts/check-public-repo.sh
git status --short
git diff --cached --check
```

发现疑似凭据时，请先停止提交、撤销凭据，再处理 Git 历史和已分发文件。

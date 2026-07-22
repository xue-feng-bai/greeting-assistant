#!/usr/bin/env bash
# 检查工作区是否适合公开到 GitHub；只输出文件路径，不输出可疑行内容。
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT_DIR"

status=0

for path in .env .env.local .env.production; do
  if [ -e "$path" ] && ! git check-ignore -q "$path"; then
    echo "未被忽略的敏感文件：$path" >&2
    status=1
  fi
done

matches="$(rg -l --hidden -I \
  -g '!.git/**' \
  -g '!**/build/**' \
  -g '!**/.dart_tool/**' \
  -g '!release-assets/**' \
  -g '!docs/screenshots/**' \
  -g '!scripts/check-public-repo.sh' \
  -e 'sk-[A-Za-z0-9]{20,}' \
  -e 'AIza[0-9A-Za-z_-]{20,}' \
  -e 'AKIA[0-9A-Z]{16}' \
  -e '-----BEGIN (RSA|OPENSSH|EC|DSA|PRIVATE) KEY-----' \
  . 2>/dev/null || true)"

if [ -n "$matches" ]; then
  echo "发现疑似凭据的文件：" >&2
  echo "$matches" >&2
  status=1
fi

if ! git diff --check; then
  echo "发现空格或换行格式问题，请先修复。" >&2
  status=1
fi

if [ "$status" -eq 0 ]; then
  echo "公开仓库检查通过：未发现常见凭据模式。"
fi

exit "$status"

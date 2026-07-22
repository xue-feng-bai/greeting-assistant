#!/bin/bash
# 构建「打招呼助手」APK。
# 本地开发默认从工作区 .env 读取 LLM 配置，通过 --dart-define 注入；
# 公开构建使用 PUBLIC_BUILD=1，不把任何 Key 编译进 APK。
#
# 用法：
#   ./build_apk.sh                         # 本地 debug 包（默认）
#   ./build_apk.sh --release                # 本地 release 包
#   PUBLIC_BUILD=1 ./build_apk.sh --release # 不带 Key 的公开包
set -euo pipefail

cd "$(dirname "$0")"

MODE="${1:---debug}"
PUBLIC_BUILD="${PUBLIC_BUILD:-0}"

FLUTTER_BIN="${FLUTTER_BIN:-$(command -v flutter || true)}"
if [ -z "$FLUTTER_BIN" ] || [ ! -x "$FLUTTER_BIN" ]; then
  echo "错误：找不到 Flutter，请将 flutter 加入 PATH，或设置 FLUTTER_BIN。" >&2
  exit 1
fi

BUILD_ARGS=("$FLUTTER_BIN" build apk "$MODE")

# 解析 .env 单个键（支持值带单/双引号，不含空格拆分问题）
read_env() {
  local key="$1"
  grep -E "^${key}=" .env | head -1 | cut -d= -f2- \
    | sed -e 's/^"//' -e 's/"$//' -e "s/^'//" -e "s/'$//"
}

if [ "$PUBLIC_BUILD" = "1" ]; then
  echo "公开构建：不注入 API Key，用户需在 App 设置页填写。"
else
  if [ ! -f .env ]; then
    echo "错误：工作区根目录未找到 .env 文件；或使用 PUBLIC_BUILD=1 构建公开包。" >&2
    exit 1
  fi

  LLM_API_KEY="$(read_env LLM_API_KEY)"
  LLM_BASE_URL="$(read_env LLM_BASE_URL)"
  LLM_MODEL="$(read_env LLM_MODEL)"

  for required_key in LLM_API_KEY LLM_BASE_URL LLM_MODEL; do
    if [ -z "${!required_key}" ]; then
      echo "错误：.env 中 ${required_key} 为空或缺失" >&2
      exit 1
    fi
  done

  # 只输出非敏感配置，便于确认本次 APK 的注入目标。
  echo "LLM Base URL: $LLM_BASE_URL"
  echo "LLM Model: $LLM_MODEL"

  BUILD_ARGS+=(
    "--dart-define=LLM_API_KEY=$LLM_API_KEY"
    "--dart-define=LLM_BASE_URL=$LLM_BASE_URL"
    "--dart-define=LLM_MODEL=$LLM_MODEL"
  )
fi

cd apps/android
"${BUILD_ARGS[@]}"

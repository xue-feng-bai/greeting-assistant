#!/bin/bash
# 构建「打招呼助手」APK：自动从工作区 .env 读取 LLM 配置，
# 通过 --dart-define 注入编译期变量（Key 不进入任何源码/日志）。
#
# 用法：
#   ./build_apk.sh            # debug 包（默认）
#   ./build_apk.sh --release  # release 包
set -euo pipefail

cd "$(dirname "$0")"

if [ ! -f .env ]; then
  echo "错误：工作区根目录未找到 .env 文件" >&2
  exit 1
fi

# 解析 .env 单个键（支持值带单/双引号，不含空格拆分问题）
read_env() {
  local key="$1"
  grep -E "^${key}=" .env | head -1 | cut -d= -f2- \
    | sed -e 's/^"//' -e 's/"$//' -e "s/^'//" -e "s/'$//"
}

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
# API Key 不输出、不写入任何中间文件。
echo "LLM Base URL: $LLM_BASE_URL"
echo "LLM Model: $LLM_MODEL"

MODE="${1:---debug}"
export PATH="$HOME/development/flutter/bin:$PATH"

cd app
flutter build apk "$MODE" \
  --dart-define=LLM_API_KEY="$LLM_API_KEY" \
  --dart-define=LLM_BASE_URL="$LLM_BASE_URL" \
  --dart-define=LLM_MODEL="$LLM_MODEL"

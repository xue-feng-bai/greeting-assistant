#!/bin/bash
# 构建独立 iOS Release App；从仓库根目录 .env 注入默认 LLM 配置。
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "$0")" && pwd)"
WORKSPACE_DIR="$(cd "$PROJECT_DIR/../.." && pwd)"
ENV_FILE="$WORKSPACE_DIR/.env"
FLUTTER_BIN="${FLUTTER_BIN:-$(command -v flutter || true)}"
PUBLIC_BUILD="${PUBLIC_BUILD:-0}"

if ! xcodebuild -version >/dev/null 2>&1; then
  echo "错误：未检测到完整 Xcode。iOS 原生编译需要 Xcode（仅 Command Line Tools 不足）。" >&2
  exit 1
fi

if [ -z "$FLUTTER_BIN" ] || [ ! -x "$FLUTTER_BIN" ]; then
  echo "错误：找不到 Flutter，请将 flutter 加入 PATH，或设置 FLUTTER_BIN。" >&2
  exit 1
fi

read_env() {
  local key="$1"
  grep -E "^${key}=" "$ENV_FILE" | head -1 | cut -d= -f2- \
    | sed -e 's/^"//' -e 's/"$//' -e "s/^'//" -e "s/'$//"
}

BUILD_ARGS=(--release --no-codesign)
if [ "$PUBLIC_BUILD" = "1" ]; then
  echo "公开构建：不注入 API Key，用户需在 App 设置页填写。"
elif [ -f "$ENV_FILE" ]; then
  LLM_API_KEY_VALUE="$(read_env LLM_API_KEY)"
  LLM_BASE_URL_VALUE="$(read_env LLM_BASE_URL)"
  LLM_MODEL_VALUE="$(read_env LLM_MODEL)"
  if [ -n "$LLM_API_KEY_VALUE" ] && [ -n "$LLM_BASE_URL_VALUE" ] && [ -n "$LLM_MODEL_VALUE" ]; then
    BUILD_ARGS+=(
      "--dart-define=LLM_API_KEY=$LLM_API_KEY_VALUE"
      "--dart-define=LLM_BASE_URL=$LLM_BASE_URL_VALUE"
      "--dart-define=LLM_MODEL=$LLM_MODEL_VALUE"
    )
    echo "将注入内置 LLM：$LLM_BASE_URL_VALUE / $LLM_MODEL_VALUE"
  fi
fi

cd "$PROJECT_DIR"
"$FLUTTER_BIN" pub get
"$FLUTTER_BIN" build ios "${BUILD_ARGS[@]}"
echo "构建完成：$PROJECT_DIR/build/ios/iphoneos/Runner.app"

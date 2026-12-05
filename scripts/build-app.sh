#!/usr/bin/env bash
# 把 SPM 编译产物组装成可双击运行的 .app Bundle，并做 ad-hoc 签名。
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_NAME="MenuBarInputHUD"
CONFIGURATION="${CONFIGURATION:-release}"
BUILD_DIR="$ROOT_DIR/build"
APP_BUNDLE="$BUILD_DIR/${APP_NAME}.app"

echo "==> 编译（${CONFIGURATION}）"
swift build -c "${CONFIGURATION}" --package-path "$ROOT_DIR"

BIN_DIR="$(swift build -c "${CONFIGURATION}" --package-path "$ROOT_DIR" --show-bin-path)"
EXECUTABLE="${BIN_DIR}/${APP_NAME}"

if [[ ! -f "$EXECUTABLE" ]]; then
  echo "编译产物不存在：$EXECUTABLE" >&2
  exit 1
fi

echo "==> 组装 App Bundle"
rm -rf "$APP_BUNDLE"
mkdir -p "$APP_BUNDLE/Contents/MacOS" "$APP_BUNDLE/Contents/Resources"
cp "$EXECUTABLE" "$APP_BUNDLE/Contents/MacOS/$APP_NAME"
cp "$ROOT_DIR/Resources/Info.plist" "$APP_BUNDLE/Contents/Info.plist"
printf 'APPL????' > "$APP_BUNDLE/Contents/PkgInfo"

xattr -cr "$APP_BUNDLE" 2>/dev/null || true

echo "==> Ad-hoc 签名（辅助功能权限依赖签名稳定性）"
codesign --force --deep --sign - "$APP_BUNDLE"

echo "✅ 完成：$APP_BUNDLE"
echo "   运行：open \"$APP_BUNDLE\""
echo "   首次运行请在「系统设置 → 隐私与安全性 → 辅助功能」中勾选本应用。"

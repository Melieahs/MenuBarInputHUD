#!/usr/bin/env bash
# 重新编译后如果系统仍认为「已授权但实际无效」，用它清掉 TCC 记录再重新授权。
set -euo pipefail
BUNDLE_ID="${1:-com.example.MenuBarInputHUD}"
tccutil reset Accessibility "$BUNDLE_ID" || true
echo "已重置 $BUNDLE_ID 的辅助功能权限记录，请重新启动应用并授权。"

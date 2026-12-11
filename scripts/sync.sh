#!/bin/zsh
# 把 SDK 文件复制到目标仓库，文件头写明来源和版本，方便以后统一升级。
# 用法：scripts/sync.sh <目标目录> [js|swift]     （默认 js）
#   js    → <目标目录>/p2a-feedback.js
#   swift → <目标目录>/P2AFeedback.swift
set -e
cd "$(dirname "$0")/.."

DEST="$1"
KIND="${2:-js}"
if [[ -z "$DEST" || ! -d "$DEST" ]]; then
  echo "用法：$0 <目标目录> [js|swift]" >&2
  exit 1
fi

VERSION=$(tr -d '[:space:]' < VERSION)
case "$KIND" in
  js)    SRC="js/p2a-feedback.js";  OUT="$DEST/p2a-feedback.js";  PREFIX="//" ;;
  swift) SRC="swift/P2AFeedback.swift"; OUT="$DEST/P2AFeedback.swift"; PREFIX="//" ;;
  *) echo "未知类型：$KIND（只能是 js 或 swift）" >&2; exit 1 ;;
esac

{
  echo "$PREFIX 来自 prompt2app/feedback-sdk，请勿直接修改，版本号 $VERSION"
  echo "$PREFIX 同步脚本：scripts/sync.sh。改动请到 feedback-sdk 仓库做，再重新同步。"
  cat "$SRC"
} > "$OUT"

echo "已同步 $SRC → $OUT（版本 $VERSION）"

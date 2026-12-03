#!/bin/bash
# 私人电台 Mac 原生版 · 一键编译
# 在 Mac 上执行：bash build.sh
set -e

cd "$(dirname "$0")"
echo "==> 私人电台 Mac 版编译开始"

# 1. 检查 Xcode 命令行工具
if ! xcode-select -p >/dev/null 2>&1; then
    echo "缺少 Xcode 命令行工具，请先执行：xcode-select --install"
    exit 1
fi
echo "==> Swift 版本：$(swift --version 2>&1 | head -1)"

# 2. 编译
swift build -c release
BIN=".build/release/PrivateRadio"
if [ ! -f "$BIN" ]; then
    echo "编译产物不存在：$BIN"
    exit 1
fi

# 3. 组装 .app bundle
APP="私人电台.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/PrivateRadio"
cp Info.plist "$APP/Contents/Info.plist"

# 4. PNG → icns（macOS 自带 sips + iconutil）
ICONSET="AppIcon.iconset"
rm -rf "$ICONSET"
mkdir -p "$ICONSET"
for s in 16 32 64 128 256 512; do
    sips -z $s $s Resources/AppIcon.png --out "$ICONSET/icon_${s}x${s}.png" >/dev/null
done
iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/AppIcon.icns"
rm -rf "$ICONSET"

# 5. ad-hoc 签名（本机运行够用，不需要开发者账号）
codesign --force --deep --sign - "$APP" 2>/dev/null || true

echo "==> 完成：$APP"
echo "==> 双击打开即可。首次若被拦截：右键 → 打开"
ls -lh "$APP"

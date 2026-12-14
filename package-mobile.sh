#!/bin/zsh
# 打包移动端离线分发与使用指南包 PetPal-v0.2.0-Mobile-iOS-Android.zip
set -e
cd "$(dirname "$0")"

VERSION="${1:-0.2.0}"
STAGE_ROOT="build/mobile-stage"
FOLDER="PetPal-v${VERSION}-Mobile-iOS-Android"
STAGE="$STAGE_ROOT/$FOLDER"
OUT="PetPal-v${VERSION}-Mobile-iOS-Android.zip"

rm -rf "$STAGE_ROOT" "$OUT"
mkdir -p "$STAGE/web-app" "$STAGE/capacitor-native"
cp -R docs/* "$STAGE/web-app/"
cp mobile/package.json mobile/capacitor.config.json mobile/github-action-android-apk.yml "$STAGE/capacitor-native/"

cat > "$STAGE/README-Mobile-Install.txt" <<'EOF'
🐾 PetPal 手机版（iPhone iOS & Android 安卓）安装使用说明
=========================================================

【最推荐 · 3 秒免签直装到手机桌面（iPhone & 安卓通用）】
无需 App Store 付费签名、无需担心证书 7 天过期，100% 全屏独立图标 + 断网离线运行：

👉 手机浏览器直接打开在线安装地址：
   https://yfcs2jf46r-sketch.github.io/PetPal/app.html
   （电脑浏览器也可打开官网 https://yfcs2jf46r-sketch.github.io/PetPal/ 直接扫码）

1. iPhone / iPad（请用系统自带 Safari 打开上方链接）：
   点击底部中间「分享」按钮 -> 选择「添加到主屏幕」 -> 点击右上角「添加」。
   桌面上即刻出现暖金猫爪图标 PetPal，点开即为全屏原生 App 界面！

2. Android 安卓手机（用 Chrome / Edge / 系统浏览器打开上方链接）：
   点击页面顶部橙色安装条，或点击右上角菜单「⋮」 -> 选择「安装应用 / 添加到主屏幕」，
   即可生成独立桌面 App！

【开发者编译原生 Android .apk / iOS Xcode 工程】
- Android APK：将 capacitor-native/github-action-android-apk.yml 放入仓库 .github/workflows/ 即可在 GitHub Actions 云端自动编译生成 PetPal-v0.2.0-Android.apk；或在安装 Android Studio 后进入 mobile/ 运行 npm install && npm run init:android。
- iOS Xcode：在安装了 Xcode.app 的 Mac 上进入 mobile/ 运行 npm install && npm run init:ios && npm run open:ios 即可真机签名或上架 App Store。
EOF

xattr -cr "$STAGE" 2>/dev/null || true
(cd "$STAGE_ROOT" && ditto -c -k --keepParent --norsrc --noextattr "$FOLDER" "../../$OUT")
rm -rf "$STAGE_ROOT"
echo "📱 已生成移动端发行包: $(pwd)/$OUT"

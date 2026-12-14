#!/bin/zsh
# 在 macOS 上直接打包免安装即开即用的 Windows 10/11 (x64) 发行压缩包
set -e
cd "$(dirname "$0")"

VERSION="${1:-0.2.0}"
ELECTRON_VER="33.2.1"
CACHE_DIR="build/electron-cache"
ELEC_ZIP="$CACHE_DIR/electron-v${ELECTRON_VER}-win32-x64.zip"
STAGE_ROOT="build/win-stage"
APP_FOLDER="PetPal-v${VERSION}-Windows-x64"
STAGE="$STAGE_ROOT/$APP_FOLDER"
OUT="PetPal-v${VERSION}-Windows-x64.zip"

mkdir -p "$CACHE_DIR"

if [ ! -f "$ELEC_ZIP" ]; then
  echo "⬇️ 正在下载官方 Windows x64 运行时 (Electron v${ELECTRON_VER})..."
  curl -L --fail -o "$ELEC_ZIP.part" \
    "https://npmmirror.com/mirrors/electron/v${ELECTRON_VER}/electron-v${ELECTRON_VER}-win32-x64.zip" \
    || curl -L --fail -o "$ELEC_ZIP.part" \
    "https://github.com/electron/electron/releases/download/v${ELECTRON_VER}/electron-v${ELECTRON_VER}-win32-x64.zip"
  mv "$ELEC_ZIP.part" "$ELEC_ZIP"
fi

echo "📦 正在组装 $APP_FOLDER ..."
rm -rf "$STAGE_ROOT" "$OUT"
mkdir -p "$STAGE"
unzip -q "$ELEC_ZIP" -d "$STAGE"

# 替换默认入口为 PetPal
mv "$STAGE/electron.exe" "$STAGE/PetPal.exe"
rm -f "$STAGE/resources/default_app.asar"
mkdir -p "$STAGE/resources/app"

cp windows/package.json windows/main.js windows/preload.js windows/i18n-main.json "$STAGE/resources/app/"
cp -R windows/assets "$STAGE/resources/app/assets"
cp -R windows/renderer "$STAGE/resources/app/renderer"

# 生成一键创建桌面快捷方式（带专属猫爪图标）并启动的 Windows 脚本
cat > "$STAGE/Create-Desktop-Shortcut.bat" <<'EOF'
@echo off
chcp 65001 >nul
set "APP_DIR=%~dp0"
set "EXE_PATH=%APP_DIR%PetPal.exe"
set "ICO_PATH=%APP_DIR%resources\app\assets\icon.ico"

powershell -NoProfile -ExecutionPolicy Bypass -Command ^
  "$ws = New-Object -ComObject WScript.Shell; ^
   $desk = [Environment]::GetFolderPath('Desktop'); ^
   $sc = $ws.CreateShortcut((Join-Path $desk 'PetPal.lnk')); ^
   $sc.TargetPath = '%EXE_PATH%'; ^
   $sc.WorkingDirectory = '%APP_DIR%'; ^
   $sc.IconLocation = '%ICO_PATH%'; ^
   $sc.Description = 'PetPal Desktop Pet & Personal Planner'; ^
   $sc.Save()"

start "" "%EXE_PATH%"
EOF

cat > "$STAGE/README-Windows.txt" <<'EOF'
🐾 PetPal 桌面萌宠与个人计划助手 — Windows 10 / 11 使用说明
============================================================

系统要求：Windows 10 / Windows 11（64 位）

【如何启动】
1. 请先将整个压缩包【完整解压】到任意文件夹（不要直接在压缩软件预览窗口内双击运行）。
2. 双击文件夹内的「PetPal.exe」即可直接启动！
   - 也可以双击「Create-Desktop-Shortcut.bat」，会自动在你的 Windows 桌面上生成带猫爪图标的 PetPal 快捷方式并启动。
3. 若首次启动弹出 Windows SmartScreen 蓝色提示框：
   点击「更多信息 (More info)」 -> 点击「仍要运行 (Run anyway)」即可。

【使用方法】
- 启动后桌面右下角会出现你的专属桌面宠物（支持拖拽移动、抚摸互动、双击打开今日计划、右键一键秒切 7 款打字手速特效！）；
- Windows 右下角任务栏托盘区会出现猫爪图标，点击即可打开全部 11 大功能模块；
- 按下全局快捷键「Alt + Space」可在任意软件中随时呼出「随手记」悬浮框；
- 所有待办、项目 DDL、长期目标与设置均 100% 保存在你本机（%APPDATA%\petpal-windows\），绿色纯净。
EOF

xattr -cr "$STAGE" 2>/dev/null || true
(cd "$STAGE_ROOT" && ditto -c -k --keepParent --norsrc --noextattr "$APP_FOLDER" "../../$OUT")
echo "✅ 已生成 Windows 免安装直开压缩包: $(pwd)/$OUT"

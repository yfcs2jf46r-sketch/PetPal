#!/bin/zsh
# 构建并打包为可直接发给他人下载安装或上传到 GitHub Releases 的 zip
set -e
cd "$(dirname "$0")"
VERSION="${1:-0.2.0}"
./build.sh

ARCH="$(uname -m)"
STAGE="build/PetPal-v${VERSION}-macOS"
OUT="PetPal-v${VERSION}-macOS-${ARCH}.zip"

rm -rf "$STAGE" "$OUT"
mkdir -p "$STAGE"
cp -R build/PetPal.app "$STAGE/PetPal.app"
ln -s /Applications "$STAGE/Applications"

cat > "$STAGE/1-Click-Install.command" <<'EOF'
#!/bin/zsh
set -e
cd "$(dirname "$0")"
echo "🐾 正在将 PetPal 安装到「应用程序」(/Applications)..."
rm -rf /Applications/PetPal.app
cp -R "PetPal.app" /Applications/PetPal.app
xattr -cr /Applications/PetPal.app 2>/dev/null || true
echo "✅ 安装完成！正在启动 PetPal..."
open /Applications/PetPal.app
EOF
chmod +x "$STAGE/1-Click-Install.command"

cat > "$STAGE/README-Install.txt" <<'EOF'
🐾 PetPal 桌面萌宠与个人计划助手 — macOS 安装说明
==================================================

系统要求：macOS 14.0 (Sonoma) 及以上（Apple Silicon M1/M2/M3/M4 系列芯片）

【方式一：最省心一键安装】
1. 右键点击本文件夹内的「1-Click-Install.command」 -> 选择「打开」（若弹出确认框，再点一次「打开」）。
2. 脚本会自动将 PetPal 放入「应用程序」并清除浏览器/微信下载产生的隔离标记，随后自动启动！

【方式二：手动拖入安装】
1. 将「PetPal.app」拖入旁边的「Applications」（应用程序）文件夹。
2. 由于独立开源软件未购买苹果企业公证，首次从网络下载打开时：
   - 请在「应用程序」中【右键点击 PetPal.app -> 打开】；
   - 若 macOS 提示“无法验证开发者”或“已损坏”，请前往「系统设置 -> 隐私与安全性」拉到底部点击「仍要打开」，
     或打开「终端 (Terminal)」粘贴运行下面这一行命令即可永久放行：
     xattr -cr /Applications/PetPal.app

启动后：
- 桌面上会出现你的专属小宠物（双击打开今日计划，右键可秒切打字特效 / 换形象 / 唤出随手记）；
- 屏幕顶部菜单栏会出现 🐾 图标；
- 所有日程、目标与设置均 100% 存储在你自己的电脑本地，不含任何他人数据。
EOF

xattr -cr "$STAGE" 2>/dev/null || true
ditto -c -k --keepParent --norsrc --noextattr "$STAGE" "$OUT"
echo "📦 已生成可直接分享的安装包: $(pwd)/$OUT"

# 🐾 PetPal

一只住在 macOS 桌面上的小宠物，同时也是你的个人计划助手。
A native macOS desktop pet that doubles as your personal planner.

> 纯 SwiftUI + AppKit 编写，零第三方依赖，只需 Command Line Tools 即可编译。

## ✨ 功能 Features

**🐱 桌面宠物**
- 悬浮在桌面上的宠物：摸头、闲聊、走动、睡觉等程序化动画
- 自定义外观：上传照片自动抠图（Apple Vision）+ 橡皮擦，或用 AI 文生图（智谱 CogView / 硅基流动 Kolors / OpenAI / Gemini / Apple Image Playground）
- 全屏看视频时自动隐藏，但日程提醒仍会置顶弹出

**📅 个人计划**
- 今日计划：24 小时时间轴（拖拽调整、自动并排）、钟表视图、今日随心办、周期性待办、待办池
- 本周计划：5 天 / 7 天视图，拖拽跨日调整
- 长期目标：里程碑、打卡热力图、年度时间轴、月历、5 种周期规则
- 6 色紧急程度标签、备忘录、历史记录与 Markdown 导出
- 每日复盘随笔 + 心情打卡

**⚡ 效率工具**
- 全局快捷键「随手记」（默认 `⌥ Space`，无需辅助功能权限）
- 只读同步 macOS 系统日历，会议前 5 分钟宠物提醒
- AI 目标助手：连接大模型帮你制定并拆解长期目标，一键导入里程碑、周期习惯和待办
- 屏幕使用时长统计 + 久坐提醒

**🌏 多语言**：English / 简体中文 / 繁體中文 / 日本語

## 📦 安装 Install

1. 前往 [Releases](https://github.com/yfcs2jf46r-sketch/PetPal/releases) 下载最新的 `PetPal-vX.Y.Z-macOS-arm64.zip` 并解压，把 `PetPal.app` 拖进「应用程序」。
2. 由于应用未经 Apple 公证，首次打开时请 **右键 → 打开**；若提示「已损坏」，在终端执行：
   ```bash
   xattr -dr com.apple.quarantine /Applications/PetPal.app
   ```
3. 启动后菜单栏会出现 🐾 图标。

系统要求：macOS 14 Sonoma 及以上，Apple Silicon。

## 🛠 从源码编译 Build from source

```bash
xcode-select --install        # 只需 Command Line Tools，无需 Xcode
git clone https://github.com/yfcs2jf46r-sketch/PetPal.git
cd PetPal
./build.sh                    # 输出 build/PetPal.app
open build/PetPal.app
```

打包发布用 zip：`./package.sh 0.1.0`

## 🔐 隐私 Privacy

- 所有数据只保存在本地 `~/Library/Application Support/PetPal/`，不上传任何服务器。
- AI 功能使用你自己填写的 API Key（保存在本地 `keys.json`，权限 `600`），仅在你主动使用 AI 功能时直连对应服务商。
- 系统日历为只读访问，不会修改任何日程。

## 📄 License

[MIT](LICENSE)

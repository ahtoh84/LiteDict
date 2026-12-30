# LiteDict

基于 [tisfeng/Easydict](https://github.com/tisfeng/Easydict) 二次开发的轻量、现代 macOS 词典与翻译工具，适配 **macOS 27 Liquid Glass（液态玻璃）** 设计语言，并原生集成 **OpenCode Go**。

---

## 版权与开源协议（Copyright & License）

- **上游项目**：本项目基于开源软件 **[Easydict](https://github.com/tisfeng/Easydict)** 进行修改和二次开发。
- **原作者版权**：`Copyright © 2023-2026 tisfeng / izual. All rights reserved.`
- **本分支修改**：`Modified by ahtoh84 (2026).`
- **开源许可**：遵循原项目的 **GNU General Public License v3.0 (GPLv3)** 协议开源，完整许可证文本保留在根目录 [LICENSE](./LICENSE) 中，并按 GPLv3 要求保留全部原始版权声明与修改说明。

> This project is a derivative work based on [tisfeng/Easydict](https://github.com/tisfeng/Easydict), licensed under the **GNU General Public License v3.0 (GPLv3)**. Original copyright belongs to **tisfeng / izual** (`Copyright © 2023-2026`). Modifications by **ahtoh84** (2026) are distributed under the same GPLv3 license.

---

## 相对原版的主要改动

### 1. 原生集成 OpenCode Go
- 新增独立的 `OpenCodeGoService`（`Easydict/Service/Providers/OpenCodeGo/OpenCodeGoService.swift`），使用官方 OpenCode 图标。
- 默认端点：`https://opencode.ai/inference/go/openai/v1/chat/completions`
- 默认模型：`deepseek-v4.1-flash`（可选 `deepseek-v4.1-flash-fast`）
- 自动生成并持久化稳定的 `x-opencode-session` 请求头，不发送多余的 Azure `api-key` 请求头，支持流式/非流式切换。
- 「翻译并替换 / 润色并替换」及本地 AI 工具回退默认走 `OpenCodeGoService`。

### 2. 精简服务、去遥测与去上游更新
- **移除内置额度服务**：删除 `BuiltInAI`、`Polishing`、`Summary`、`Explain`、`NiuTrans`、`Caiyun` 以及未使用的 `MDict`、`Bing`、`Youdao` 注册。
- **默认启用 6 个清爽服务**：`AppleDictionary`、`Apple`、`Google`、`DeepL`、`Ollama`、`OpenCodeGo`，同时保留全部第三方 BYOK API 与本机 CLI Agent 按需在设置中添加。
- **彻底剥离遥测依赖**：从 `project.pbxproj` 与 `Package.resolved` 移除 `firebase-ios-sdk`、`sentry-cocoa`、`GoogleService-Info.plist` 及对应十余个传递依赖，`AnalyticsService` 改为零依赖空实现。
- **移除上游更新与多余入口**：禁用 Sparkle 自动检查更新与上游 `SUFeedURL`，移除菜单栏/设置页原项目跳转链接、隐私遥测假开关、应用集成与 Anki Connect 入口。

### 3. macOS 27 Liquid Glass（液态玻璃）界面与全局透明度
- **查词浮窗**：接入原生 `NSGlassEffectView`（`.regular` / `.clear`），标题栏图钉与快捷按钮独立置顶不遮挡；半透明卡片配合极细描边与展开分割线，无障碍「降低透明度」开启时自动回退高对比实底；修正宽屏下初始窗口过窄问题。
- **划词悬浮球**：升级为 `26×26` 胶囊 `NSGlassEffectView`，在 macOS 27 上启用 `effectIsInteractive = true`。
- **设置面板**：从 `960 × 720` 收窄至紧凑的 `700 × 580`，同步接入原生液态玻璃底板与连续曲率圆角卡片。
- **全局背景不透明度滑块**：在「通用设置」中支持 `20% ~ 100%` 实时调节，查词窗、设置窗与服务列表同步响应，文字始终保持 100% 清晰锐利。

---

## 本地构建

环境要求：Apple Silicon Mac + **Xcode 27+**（纯 Swift + Swift Package Manager，无需 CocoaPods）。

1. 克隆仓库并在 Xcode → Settings → Accounts 登录个人 Apple ID。
2. 配置本地调试签名：
   ```bash
   ./BuildTools/setup-team.sh
   ```
3. 在 Xcode 中打开 `Easydict.xcodeproj`，选择 `Easydict` scheme 按 `⌘ + R` 运行；或使用命令行编译 Release 版本：
   ```bash
   xcodebuild build \
     -project Easydict.xcodeproj \
     -scheme Easydict \
     -configuration Release \
     PRODUCT_NAME=LiteDict \
     PRODUCT_BUNDLE_IDENTIFIER=com.yourname.LiteDict \
     DEVELOPMENT_TEAM=<YOUR_TEAM_ID> \
     CODE_SIGN_STYLE=Automatic \
     CODE_SIGN_IDENTITY="Apple Development" \
     -allowProvisioningUpdates
   ```

> **macOS 27.3+ 划词权限提示**：首次运行后，请前往 **系统设置 → 隐私与安全性 → 系统与 App 保护覆盖**（原「辅助功能」）中为 **LiteDict** 授权。

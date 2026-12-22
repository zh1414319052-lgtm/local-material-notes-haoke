# 质感本地笔记 · 浩科社区版 (Material Notes — Haoke Community Edition)

[![License: AGPL-3.0-or-later](https://img.shields.io/badge/License-AGPL--3.0--or--later-blue.svg)](LICENSE)
[![Version](https://img.shields.io/badge/Version-v2.3.0--haoke.3-1A3353.svg)](https://www.haoke.org/software/dcb8f16d3df318f5)
[![Platform](https://img.shields.io/badge/Platform-Android%207.0%2B%20(API%2024%2B)-2D6A56.svg)](https://www.haoke.org/software/dcb8f16d3df318f5)

> **正式版下载与详情入口 / Official Download Page**: [浩科工具站 · 质感本地笔记](https://www.haoke.org/software/dcb8f16d3df318f5)
>
> 本仓库为开源项目 [maelchiotti/LocalMaterialNotes](https://github.com/maelchiotti/LocalMaterialNotes)（上游基线 `v2.3.0` / commit `791e5af`，原作者 Maël Chiotti）的 **浩科社区优化版对应源码（AGPL-3.0-or-later）**。保留完整上游提交历史与许可证声明。

## 当前正式版亮点 (`v2.3.0-haoke.3`, `versionCode 420`)

### 1. 京都文库 · 宣纸肌理与书卷手札风（Kyoto Monograph UI）
- **全套浅色宣纸 / 暗色墨韵 / 纯黑 OLED 主题**：彻底去除默认 Material 3 淡紫底色，统一适配主界面、编辑器、侧边栏、菜单弹窗、对话框、搜索视图、设置页与锁屏页。
- **刊头与阅读秩序重塑**：主页顶部改为书卷刊头（`笔记 [本]` 朱印徽记、离线篇数统计与当日日期），搭配横向筛选下划线标签、暖砂「置顶索引」区块、无边框细线阅读列表与暖纸网格视图。
- **同风格自适应图标与微件**：蓝染靛青书卷手札图标（符合 43% 安全区，实测圆形/圆角矩形/方圆形/单色主题零裁切），同步配套浅/暗双色启动屏与桌面小组件。

### 2. 实用功能增强（共 10 项核心特性 + 桌面微件）
- 首页一键快捷筛选（全部 / 已置顶 / 笔记类型 / 彩色标签）与内联核对清单复选框预览。
- 编辑器新增 **Markdown 快捷工具栏**、**页内查找与替换（EditorFindBar）**、实时中英文字数与阅读时长统计。
- 支持一键**创建笔记副本**、**笔记类型互转**、**纯文本 TXT 打包导出**、**按标签导出（JSON / Markdown / TXT）** 与**立即触发自动备份**。
- 原生 Android 桌面微件：**快速新建笔记微件（`QuickNoteWidgetProvider`）** 与 **最近笔记列表微件（`RecentNotesWidgetProvider`）**。
- 修复加密备份 PBKDF2-HMAC-SHA256 后台隔离执行与中文界面细节文案（如 `编辑日期` 等）。

### 3. 内置浩科 Ed25519 签名更新客户端（v2）与隐私边界
- 所有笔记、标签、加密备份均 **100% 存储于本机**，绝不上传用户笔记内容、不采集设备标识或统计遥测。
- 仅在声明 `android.permission.INTERNET` 后，用于通过 HTTPS 无重定向访问 `https://haoke.org/api/client-updates/v2/Android/com.maelchiotti.localmaterialnotes/stable`，使用硬编码受信公钥（`haoke-updates-000ef7a45a5a58d5`）离线验证 Ed25519 签名、应用包名/签名证书哈希、有效期及单调版本号防回滚；支持「关于 → 检查浩科版更新」手动检查与前台静默提示，用户点击后跳转至官方页面查看说明，绝不自动下载或静默安装。

## 正式安装包核验信息 / Verified Formal Release Artifact

| 项目 | 数值 |
|---|---|
| 应用包名 (`applicationId`) | `com.maelchiotti.localmaterialnotes` |
| 版本号 (`versionName` / `versionCode`) | `2.3.0-haoke.3` / `420`（通用全架构包） |
| 支持架构 / 系统要求 | `arm64-v8a`, `armeabi-v7a`, `x86_64` · Android 7.0+ (`minSdk 24`, `targetSdk 36`) |
| APK 大小 | `52,945,732 bytes` (`50.49 MiB`) |
| APK SHA-256 | `0fc820ac5efc41ff108f5e5ee4d40a362ba7b0f992748533f7bcde2acdff0027` |
| 发布签名证书 SHA-256 | `2634cbd6f8e2b791b666fef1cde457f95662387ea292320c69f9a56dfc33dc01` (`CN=Haoke Tools Android Release`) |
| 开源许可证 | GNU Affero General Public License v3.0 or later (`AGPL-3.0-or-later`) |

## 构建与验证 / Build & Verification

```bash
# 环境要求：Flutter 3.47.8 (Dart 3.x), JDK 21, Android SDK 36 (NDK 28.x)
flutter pub get
dart run build_runner build --delete-conflicting-outputs
flutter gen-l10n
dart analyze --fatal-infos
cd android && ./gradlew :app:testDebugUnitTest --tests "com.maelchiotti.localmaterialnotes.updates.HaokeUpdateClientTest"
cd .. && flutter build apk --release
```

- **静态分析**：`dart analyze --fatal-infos` 0 告警 / 0 错误。
- **安全单元测试**：`HaokeUpdateClientTest` 4/4 通过（覆盖 RFC 8032 Ed25519 向量、`server-v2.json` Android `none`/`published`/`withdrawn` 签名信封、跨平台/篡改/过期/回滚/SDK/ABI 拒绝及小时级续签业务摘要不变性）。
- **真机验收**：已在一加 PKG110（Android 17 / API 37，`1080×2376 @ 480 dpi`）安装正式签名包实测冷启动（352–562 ms）、桌面图标零裁切、浅色宣纸与暗色墨韵双主题、侧边栏/排序菜单/展开 FAB/网格视图、Markdown 编辑器与页内查找、JSON 备份导入及手动更新检查，并完成与设计基线的三联图视觉核查；全程零崩溃、应用进程零 Choreographer 掉帧告警。

---

## Upstream README (`maelchiotti/LocalMaterialNotes`)

<div align="center">

![Platforms](https://img.shields.io/badge/Platforms-Android-green)
[![Style](https://img.shields.io/badge/Style-lint-blue)](https://pub.dev/packages/lint)
[![Conventional Commits](https://img.shields.io/badge/Conventional%20Commits-1.0.0-%23FE5196)](https://conventionalcommits.org)

[![License](https://img.shields.io/github/license/maelchiotti/LocalMaterialNotes)](https://github.com/maelchiotti/LocalMaterialNotes/blob/main/LICENSE)
[![Releases](https://img.shields.io/github/v/release/maelchiotti/LocalMaterialNotes)](https://github.com/maelchiotti/LocalMaterialNotes/releases)
[![Issues](https://img.shields.io/github/issues/maelchiotti/LocalMaterialNotes)](https://github.com/maelchiotti/LocalMaterialNotes/issues)

[<img alt="Get it on Google Play" src="docs/badges/google_play.png" width="200px">](https://play.google.com/store/apps/details?id=com.maelchiotti.localmaterialnotes)
[<img alt="Get it on IzzyOnDroid" src="docs/badges/izzyondroid.png" width="200px">](https://apt.izzysoft.de/packages/com.maelchiotti.localmaterialnotes)
[<img alt="Get it on F-Droid" src="docs/badges/fdroid.png" width="200px">](https://f-droid.org/fr/packages/com.maelchiotti.localmaterialnotes)
<br />
[<img alt="Get it on Obtainium" src="docs/badges/obtainium.png" width="200px">](https://apps.obtainium.imranr.dev/redirect?r=obtainium://add/https://github.com/maelchiotti/LocalMaterialNotes)
[<img alt="Get it on GitHub" src="docs/badges/github.png" width="200px">](https://github.com/maelchiotti/LocalMaterialNotes/releases/latest)

</div>

# Local Material Notes

Simple, local, material design notes.

<div align="center">
  <img alt="Screenshot of the notes list" src="fastlane/metadata/android/en-US/images/phoneScreenshots/1_en-US.png" width="24%">
  <img alt="Screenshots of the note editor" src="fastlane/metadata/android/en-US/images/phoneScreenshots/2_en-US.png" width="24%">
  <img alt="Screenshot of the bin" src="fastlane/metadata/android/en-US/images/phoneScreenshots/3_en-US.png" width="24%">
  <img alt="Screenshot of the settings" src="fastlane/metadata/android/en-US/images/phoneScreenshots/4_en-US.png" width="24%">
</div>

<div align="center">
  <img alt="Screenshot of the notes list in selection mode" src="fastlane/metadata/android/en-US/images/phoneScreenshots/5_en-US.png" width="24%">
  <img alt="Screenshots of the search feature" src="fastlane/metadata/android/en-US/images/phoneScreenshots/6_en-US.png" width="24%">
  <img alt="Screenshot of the notes list in the dark mode with dynamic theming" src="fastlane/metadata/android/en-US/images/phoneScreenshots/7_en-US.png" width="24%">
  <img alt="Screenshot of the notes list in the light mode with dynamic theming" src="fastlane/metadata/android/en-US/images/phoneScreenshots/8_en-US.png" width="24%">
</div>

## Status

> [!IMPORTANT]
> This project is now in **maintenance mode**.
>
> It is considered feature complete. Only 1 to 2 updates a year should be expected, containing bug
> fixes and maybe very small improvements.
>
> Thank you very much to anyone who used my first ever app!

## Features

### Take notes

- Write text notes (title and content)
- Choose between plain text, markdown, rich text or checklist notes
- Use the quick action from your home screen to quickly add a note

### Organize

- Search though your notes
- Sort your notes by date or title, in ascending or descending order
- Display your notes in a list or a grid view
- Pin and archive your notes
- Recover your deleted notes from the bin

### Categorize

- Categorize your notes with tags
- Distinguish your tags with their color
- Pin and hide your tags

### Share & backup

- Share text from other applications to add it directly to a note
- Share your notes as text
- Export your notes as JSON, manually or automatically, and import them back
- Export your notes as Markdown

### Protect

- Never worry about how your data is handled: it cannot leave your device as the application doesn't have any internet permissions
- Lock the application, a specific notes, or all notes with a specific tag
- Encrypt your JSON exports

### Customize

- Choose your language (see the [supported ones](#supported-languages))
- Choose your theme (light, dark or black)
- Choose if you want your theme to be dynamic (use colors from your background)
- Choose which notes types you want enabled

## Supported languages

All the supported languages are listed here alphabetically. You can see more details on the [Crowdin project](https://crowdin.com/project/localmaterialnotes). To improve a language or add support for a new one, please see [CONTRIBUTING.md](CONTRIBUTING.md#localization).

- Chinese Simplified
- Chinese Traditional
- Czech
- English
- French
- German
- Hindi
- Italian
- Polish
- Portuguese
- Russian
- Spanish
- Turkish
- Ukrainian

## External imports

> [!NOTE]
> The conversion scripts are not part of the application at the moment, they must be run on a
> computer.

The JSON import feature only supports JSON files created by the application. Scripts to convert exports from other applications to the format used by Material Notes are available in the [external_imports](docs/external_imports) directory. Please read [EXTERNAL_IMPORTS.md](docs/external_imports/EXTERNAL_IMPORTS.md) for more details.

## Pre-releases

> [!CAUTION]
> Pre-release versions can be buggy. Some features may not work. You might even loose all your data.
> That's why they are only meant to be installed manually, after making a backup from the settings.

Pre-release versions of the application are available on [GitHub releases](https://github.com/maelchiotti/LocalMaterialNotes/releases?q=prerelease:true). You can filter by pre-releases only by typing `prerelease:true` in the search box.

When using a pre-release version, please report any issue you encounter in the discussion linked to that pre-release.

## Contributing

Please see [CONTRIBUTING.md](CONTRIBUTING.md).

## Donate

You can support the project by making a donation using these platforms:

- [PayPal](https://www.paypal.me/maelchiotti)
- [Ko-fi](https://ko-fi.com/maelchiotti)

## Credits

### Inspiration

- [Material Files](https://github.com/zhanghai/MaterialFiles) for the general design inspiration, and especially the logo and its color.
- [Simplenote](https://simplenote.com) for the general layout of the app and its basic features.
- [Another notes app](https://github.com/maltaisn/another-notes-app/) for how to handle tags.

### Localization

- All of the [Crowdin project members](https://crowdin.com/project/localmaterialnotes/reports/top-members).
- [newmanls](https://github.com/newmanls) for the spanish localization.
- [xe1st](https://github.com/xe1st) for the turkish localization.

### External imports

- [1ycx](https://github.com/1ycx) for the original version of the Samsung Notes script.

### Assets

- [Material Design Icons](https://github.com/google/material-design-icons) for the [notes](https://fonts.google.com/icons?selected=Material+Symbols+Outlined:notes) icon used for the logo.

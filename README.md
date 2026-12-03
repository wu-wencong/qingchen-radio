# 私人电台 Mac 原生版 · 安装说明

## 这是什么

Mac 桌面 App，三台直播（清晨音乐台 / 891 / 犀牛 FM99.9），用系统 AVPlayer 原生解码 HLS/AAC，
音质链路跟 iPhone 一样，比 Mac 上的 Edge 网页版好。支持系统媒体键、开机自播、音量记忆、上次电台记忆。

## 要求

- macOS 13 或更新（Ventura / Sonoma / Sequoia）
- Apple Silicon（M1/M2/M3/M4）或 Intel Mac 都行
- 需要 Xcode 命令行工具（一条命令装，约 1GB）

## 安装步骤（全程约 5 分钟）

### 第 1 步：装命令行工具

打开「终端」（应用程序 → 实用工具 → 终端），粘贴这行回车：

```
xcode-select --install
```

弹窗点「安装」，等它装完（10~20 分钟，看网速）。装过的跳过这步。

### 第 2 步：编译

把 `私人电台-Mac原生版` 整个文件夹放到桌面，终端里执行（把路径拖进终端就行）：

```
cd ~/Desktop/私人电台-Mac原生版 && bash build.sh
```

看到 `==> 完成：私人电台.app` 就成功了。

### 第 3 步：打开

双击 `私人电台.app`。如果 macOS 提示"无法打开，因为来自身份不明的开发者"：

- 右键点 App → 打开 → 弹窗里再点「打开」
- 或者系统设置 → 隐私与安全性 → 仍要打开

以后就能正常双击了。

## 拖到应用程序文件夹（可选）

把 `私人电台.app` 拖进「应用程序」，以后在启动台里能找到，开机自播也更稳。

## 功能

- 三个电台按钮，点哪个播哪个
- 播放/暂停大按钮，音量滑块（自动记忆）
- 系统媒体键：播放/暂停、上一台、下一台（触控栏和键盘 F8-F9 都支持）
- 开机自动播放开关：登录后自动启动并播放上次电台
- 记忆上次选的台、上次音量
- 睡眠唤醒后自动重连
- 断线自动重连（最多 5 次，指数退避）

## 技术细节

- 音源（2026-12-03 实测可用）：
  - 清晨：`https://ls.qingting.fm/live/4915.m3u8`（AAC-LC 64k/24kHz）
  - 891：`https://live.fm891.net/192k.aac`（AAC-LC 132k/48kHz，文件名虚标）
  - 犀牛：`https://live.xmcdn.com/live/2572/64.m3u8`（AAC 64k/22kHz）
- 原生 AVPlayer 播 HLS/AAC，走系统解码器，不走浏览器
- Info.plist 里 `NSAllowsArbitraryLoads=true` 放行犀牛的 http 分片
- ad-hoc 签名（本机运行够用，不需要开发者账号、不需要公证）

## 打包文件清单

```
私人电台-Mac原生版/
├── Package.swift              SwiftPM 工程配置
├── Info.plist                 App 配置（图标、http 放行）
├── build.sh                   一键编译脚本
├── Sources/PrivateRadio/
│   ├── PrivateRadioApp.swift  界面
│   └── RadioEngine.swift      播放引擎、媒体键、开机自播
├── Resources/AppIcon.png      红粉 FM 图标
└── 安装说明.md                本文件
```

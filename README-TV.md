# PiliPlus TV / 遥控器模式

基于上游 **PiliPlus 2.2.1**（commit `217fb54`，GPL-3.0）的 TV 适配 fork：

- 分支：`tv-remote`
- 仓库：<https://github.com/linnin233/PiliPlus-TV/tree/tv-remote>

只在 Android TV / 遥控器环境生效；手机端（`TvMode.enabled == false`）完全走原来的触屏逻辑。
本次交付的 APK 编译时加了 `--dart-define=TV_MODE=1`，因此**强制开启 TV 模式**，
不依赖电视厂商是否正确上报 `UI_MODE_TYPE_TELEVISION`（实测这台小米电视三项检测都命中）。

已在 **小米电视 MiTV-MTSU0 / Android 14 / 1920x1080** 上实机验证。

> 注：上述实机验证来自上一版 TV 适配；2026-12 精简版目前只在 Android TV 模拟器（API 36 / x86_64）自测，尚未在真机电视复测。

---

## 2026-12 TV 精简版（当前分支）

在上一版 TV 适配基础上按电视场景做了精简（手机模式完全不变，所有新逻辑由 `TvMode.enabled` 门控）：

- 首页固定 5 个 Tab：推荐 / 热门 / 番剧 / 影视 / 直播，去掉“分区”，推荐在首位。
- 左侧栏新增“搜索 / 设置”入口，隐藏动态未读数字角标。
- 视频卡片去掉“更多（⋮）”按钮，方向键不再停在卡片角落。
- 推荐页顶部新增“继续播放”横向行（复用观看历史接口，回车带进度续播）。
- 番剧 / 影视页顶部新增可聚焦大横幅（复用 PGC 首页数据，回车播放）。
- 视频详情默认“相关视频”；TV 下隐藏评论 Tab、发弹幕、缓存、转发和“更多”菜单。
- “我的”页改为账号卡 + 观看历史 / 我的追番 / 我的追剧 / 稍后再看 / 我的收藏五个大入口。
- 播放器 OSD 改为 TV 大按钮，隐藏截图、锁屏等手机入口。
- 控制条可见时方向键只移动 OSD 焦点，播放中也不会被左右快进抢占；暂停/播完时控制条常驻；上下键唤出控制条，Space 打开播放设置；控制条隐藏时左右键才快进/快退。
- 键盘映射不变：方向键 / 回车 OK / 退格返回 / 空格设置键。

> 下方第 2 节的键位说明仍适用；第 4 节的验证截图与结果来自上一版 TV 适配，精简版的验证见最新提交说明。

---

## 1. 安装包

当前 Release：<https://github.com/linnin233/PiliPlus-TV/releases/tag/tv-slim-2.2.1>

| 文件 | 包名 | 用途 |
| --- | --- | --- |
| `PiliPlus-TV-slim-2.2.1-arm64-v8a.apk` | `com.example.piliplus` | 正式包。**签名与原版不同，安装前必须先卸载原版**（会丢失原 App 的登录/设置）。 |
| `PiliPlus-TV-slim-2.2.1-dev-arm64-v8a.apk` | `com.example.piliplus.dev` | 与原版共存，电视桌面显示 **PiliPlus dev**；建议先用它测试。 |
| `PiliPlus-TV-slim-2.2.1-x86_64-emulator.apk` | `com.example.piliplus` | 仅用于 x86_64 Android TV 模拟器。 |

三个包都是 **Android Debug 签名**，且编译时强制 `TV_MODE=1`。

安装（电视已授权 ADB 时）：

```powershell
adb connect <电视IP>:5555
adb install -r .\PiliPlus-TV-slim-2.2.1-dev-arm64-v8a.apk

# 正式版（会覆盖原版，需要先卸载）
adb uninstall com.example.piliplus
adb install .\PiliPlus-TV-slim-2.2.1-arm64-v8a.apk
```

也可以把 APK 拷到 U 盘，在电视上用“电视管家 / 文件管理”安装。

---

## 2. 遥控器键位（实测）

### 首页 / 我的 / 列表页

| 按键 | 行为 |
| --- | --- |
| 方向键 | 在可聚焦控件之间移动；列表/网格自动滚动到当前焦点 |
| OK（DPAD_CENTER） | 打开当前高亮的视频 / 进入当前菜单项 / 切换顶部 Tab |
| 返回 | 返回上一页；在视频全屏时先收起控制条、再退出全屏；在首页根页面退出 App |
| 左（从内容区） | 进入左侧主菜单；上下切换 **首页 / 动态 / 我的**，OK 进入 |
| 下（从顶部 Tab） | 进入当前 Tab 下的视频网格 |

首次进入页面时如果还没有焦点，**第一次按方向键或 OK 会先把焦点环放到第一个可操作项**；
首页默认落在顶部 Tab（“推荐”），左键进侧栏（含搜索/设置），下键进内容。

### 播放页（打开视频后自动全屏）

| 按键 | 行为 |
| --- | --- |
| OK | 暂停 / 继续播放（同时显示控制条） |
| 左 / 右 | 后退 / 前进 10 秒；长按连续快退/快进 |
| 上 / 下 | 音量 + / - |
| 返回 | 第一次收起控制条；再按退出全屏；再按返回视频详情页；详情页再按回首页 |
| 媒体键 PLAY_PAUSE | 暂停 / 继续 |

打开视频后默认自动播放并自动进入全屏（TV 模式下写入了 `autoPlayEnable=true`、
`enableAutoEnter=true`；同时关闭了自动检查更新，避免启动时弹“发现新版本”挡住界面）。

---

## 3. 实现方式（代码层面）

新增 `lib/tv/`：

- `tv_mode.dart`：TV 检测。Android 原生 `piliplus/tv` 通道返回
  `UI_MODE_TYPE_TELEVISION` / `FEATURE_LEANBACK` / `无触摸屏 + DPAD` 三者之一；
  也支持 `--dart-define=TV_MODE=1` 强制开启。TV 模式下写入
  `autoPlayEnable`、`enableAutoEnter`、`keyboardControl`、`horizontalScreen=true`、
  `autoUpdate=false`、文字缩放 1.2。
- `tv_focus.dart`：
  - `TvFocusController`：页面第一次按键时把焦点放到当前路由第一个可用控件；
    路由切换后自动重新找焦点。优先级：底部导航 → TabBar → 其他。
  - `TvFocusRing`：在 App 最上层画一个跟随 `primaryFocus` 的描边，
    所有现有 `InkWell` / `IconButton` 不用逐个改就有明显的高亮框。
  - `TvFocusable`：把原来纯 `GestureDetector` 的卡片（我的页的收藏/历史/稍后/订阅、
    用户信息）包成可聚焦、可按 OK 触发。
- `tv_app_shell.dart`：在 `MaterialApp.builder` 注入
  `navigationMode: directional`、媒体键处理、焦点环和首次按键处理器。

主界面：

- `lib/pages/main/view.dart` 新增 TV 专用左侧栏。原生 `NavigationRail` 只让当前选中项可聚焦，
  实测方向键无法到达“动态/我的”，所以 TV 模式换成一组可聚焦的 `InkWell`（首页/动态/我的）。

播放器：

- `PlayerFocus` 增加 `select`（Android 的 DPAD_CENTER 在 Flutter 里是
  `LogicalKeyboardKey.select`，不是 `enter`）→ `onDoubleTapCenter()` 暂停/继续。
- TV 非全屏时不再吞掉方向键，方向键用于在详情页按钮/相关视频之间移动；
  全屏时才用左右 seek、上下音量。
- `onPopInvokedWithResult` 在 TV 下先关控制条，再退全屏。

Android：

- `MainActivity.kt` 增加 `piliplus/tv` MethodChannel，用
  `UiModeManager`、`FEATURE_LEANBACK`、`FEATURE_TOUCHSCREEN` + `navigation == DPAD` 判断电视。
- 小米电视的遥控器返回键不走 `Activity.onBackPressed`（实测 Flutter 完全收不到 popRoute），
  改为在 `dispatchKeyEvent` 拦截 `KEYCODE_BACK`，通过 MethodChannel 调 Dart 的 `_onBack()`。
  这样全屏、详情页、首页根页面的返回都能正确工作。

---

## 4. 验证结果（本机实测）

| 项目 | 结果 |
| --- | --- |
| 安装 / 启动 | ✅ `com.example.piliplus.dev` 与原版共存 |
| 首页焦点 | ✅ 初始焦点在“直播”Tab，蓝色焦点框可见 |
| 方向键 / OK | ✅ 卡片高亮移动，OK 打开视频 |
| 自动全屏 | ✅ 打开视频直接全屏播放，弹幕正常 |
| OK 暂停 | ✅ 暂停后视频区域两帧逐像素一致（`diff = 0.0`） |
| OK 继续 | ✅ 恢复播放，两帧画面不同 |
| 左右 seek | ✅ 画面跳转，长按连续快进 |
| 返回 | ✅ 全屏 → 详情页 → 首页 → 退出到电视桌面 |
| 我的页 | ✅ 侧栏“我的”可聚焦，进入后账号卡与 观看历史/我的追番/我的追剧/稍后再看/我的收藏 可高亮 |
| 视频库 | ✅ 1080P、弹幕、相关视频、UP 主信息正常显示 |

截图在 `screenshots/`：

- `01-home-focus.png` 首页初始焦点（顶部 Tab）
- `02-fullscreen.png` 自动全屏播放
- `03-paused-osd.png` 暂停 + 控制条
- `04-detail-focus.png` 详情页相关视频焦点
- `05-nav-mine.png` 侧栏“我的”焦点
- `06-mine.png` 我的页

---

## 5. 已知限制 / 下一步

- **搜索框输入**：电视遥控器没有完整键盘，搜索页仍需要外接键盘或手机输入法；
  本次没有做 TV 软键盘。
- **部分二级页面**（动态、设置里的小众选项、WebView 登录页）仍是触屏优先，
  没有逐个改造；首页、我的、视频详情、播放器、收藏/历史/稍后列表已经可用。
- 二维码登录页可以正常显示，用手机扫码即可；登录后“我的”页数据会自动刷新。
- 部分电视的系统 USB 调试授权弹窗会忽略网络注入的按键，必须用实体遥控器点一次“允许”。

---

## 6. 重新编译

环境：Windows、Flutter **3.47.9**（`.fvmrc`）、JDK 17、Android SDK Platform 36、
NDK `28.2.13676358`。

上游仓库依赖对 Flutter 框架和 `material_ui` 包打了 patch，必须先执行：

```powershell
$env:FLUTTER_ROOT = "D:\tvdev\flutter"
$env:GITHUB_WORKSPACE = "C:\Users\linnin\PiliPlus"
powershell -ExecutionPolicy Bypass -File lib\scripts\patch.ps1 android
```

然后：

```powershell
flutter pub get
flutter build apk --release --target-platform android-arm64 --split-per-abi `
  --dart-define=TV_MODE=1
```

产物：`build\app\outputs\flutter-apk\app-arm64-v8a-release.apk`。

如果只想给手机编译原版行为，去掉 `--dart-define=TV_MODE=1` 即可（电视靠原生检测，
检测不到时不会进入 TV 模式）。

本机构建额外做了这些环境适配（不属于功能提交）：

- `compileSdk/targetSdk 37 → 36`：本机只装了 `platforms;android-37.0`，AGP 9.1 只认 `android-37`。
- Google Maven 走 `dl.google.com` / 阿里云镜像（本机无法访问 `maven.google.com`）。
- `pubspec_overrides.yaml` 把 git 依赖指到本地浅克隆（本机 GitHub clone 不稳定）。
- `kotlin.incremental=false` + `kotlin.compiler.execution.strategy=in-process`（Windows 下 Kotlin 增量缓存会锁文件）。

---

## 7. 改动文件

- `lib/main.dart`
- `lib/tv/tv_mode.dart`（新增）
- `lib/tv/tv_focus.dart`（新增）
- `lib/tv/tv_app_shell.dart`（新增）
- `lib/pages/main/view.dart`
- `lib/pages/video/widgets/player_focus.dart`
- `lib/plugin/pl_player/controller.dart`
- `lib/pages/mine/view.dart`
- `lib/pages/mine/widgets/{fav_item,history_item,later_item,sub_item}.dart`
- `android/app/src/main/kotlin/com/example/piliplus/MainActivity.kt`

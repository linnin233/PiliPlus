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

### 2.2.6 更新

- 4K 播放强制 `mediacodec` 零拷贝，避免回落到 `mediacodec-copy`；HDR 改用 `clip` tone mapping 并关闭峰值统计，缩放与色度采样降为 `bilinear`。
- 播放菜单顶部新增诊断行：实际分辨率、`hwdec-current`、视频输出；4K 回落到拷贝或软解时提示。
- 修复暗黑模式不持久：设置页快捷按钮原先写入 `ThemeMode` 的索引，与 `ThemeType` 枚举顺序不一致，导致浅色下切深色实际存成“跟随系统”，重启后变白。
- 电视首次安装默认深色。

在上一版 TV 适配基础上按电视场景做了精简（手机模式完全不变，所有新逻辑由 `TvMode.enabled` 门控）：

- 首页固定 5 个 Tab：推荐 / 热门 / 番剧 / 影视 / 直播，去掉“分区”，推荐在首位。
- 侧栏新增“连播”：推荐 / 热门双片源，上下键切换视频，播完自动下一个；空格或菜单键打开蒙版，可切换片源、列表跳转、清晰度、倍速、弹幕、自动连播、画面比例。
- 搜索页新增 TV 字母键盘：方向键选键、OK 输入、退格 / 清空 / 搜索 / 关闭，返回键收起。
- 设置页 TV 精简：只保留隐私、音视频、播放器、外观、其它、关于；标题栏加回深 / 浅色快捷切换。
- 封面图按控件实际宽度向 CDN 请求缩略图，减少电视大屏多封面场景的下载和解码压力。
- 左侧栏新增“搜索 / 设置”入口，隐藏动态未读数字角标。
- 视频卡片去掉“更多（⋮）”按钮，方向键不再停在卡片角落。
- 推荐页顶部新增“继续播放”横向行（复用观看历史接口，回车带进度续播）。
- 番剧 / 影视页顶部新增可聚焦大横幅（复用 PGC 首页数据，回车播放）。
- 视频详情页改为纯播放页：画面铺满屏幕，不再自动进入全屏，也不再渲染顶部标题栏、简介 Tab、评论和固定相关推荐。
- “我的”页改为账号卡 + 观看历史 / 我的追番 / 我的追剧 / 稍后再看 / 我的收藏五个大入口。
- 播放页所有信息收在悬浮蒙版里：标题、UP 主/播放数据、简介、相关推荐、进度条，以及后退 / 播放 / 前进 / 清晰度 / 倍速 / 弹幕 / 上下集 / 更多设置按钮。
- 蒙版默认隐藏，按空格（或遥控器菜单键）唤起，再按空格或返回键收起；蒙版打开时方向键只走焦点，不会被快进抢走。
- 蒙版关闭时左右键才快进/快退，OK 暂停/继续，上下键也可以唤出蒙版。
- 键盘映射不变：方向键 / 回车 OK / 退格返回 / 空格设置键。

> 下方第 2 节的键位说明仍适用；第 4 节的验证截图与结果来自上一版 TV 适配，精简版的验证见最新提交说明。

---

## 1. 安装包

当前 Release：<https://github.com/linnin233/PiliPlus-TV/releases/tag/tv-slim-2.2.6>

| 文件 | 包名 | 用途 |
| --- | --- | --- |
| `PiliPlus-TV-slim-2.2.6-arm64-v8a.apk` | `com.example.piliplus` | 正式包。**签名与原版不同，安装前必须先卸载原版**（会丢失原 App 的登录/设置）。 |
| `PiliPlus-TV-slim-2.2.6-dev-arm64-v8a.apk` | `com.example.piliplus.dev` | 与原版共存，电视桌面显示 **PiliPlus dev**；建议先用它测试。 |
| `PiliPlus-TV-slim-2.2.6-x86_64-emulator.apk` | `com.example.piliplus` | 仅用于 x86_64 Android TV 模拟器。 |

三个包都是 **Android Debug 签名**，且编译时强制 `TV_MODE=1`。

安装（电视已授权 ADB 时）：

```powershell
adb connect <电视IP>:5555
adb install -r .\PiliPlus-TV-slim-2.2.6-dev-arm64-v8a.apk

# 正式版（会覆盖原版，需要先卸载）
adb uninstall com.example.piliplus
adb install .\PiliPlus-TV-slim-2.2.6-arm64-v8a.apk
```

也可以把 APK 拷到 U 盘，在电视上用“电视管家 / 文件管理”安装。

---

## 2. 遥控器键位（实测）

### 首页 / 我的 / 列表页

| 按键 | 行为 |
| --- | --- |
| 方向键 | 在可聚焦控件之间移动；列表/网格自动滚动到当前焦点 |
| OK（DPAD_CENTER） | 打开当前高亮的视频 / 进入当前菜单项 / 切换顶部 Tab |
| 返回 | 返回上一页；播放页有对话框或蒙版时先关闭它们；在首页根页面退出 App |
| 左（从内容区） | 进入左侧主菜单；上下切换 **首页 / 动态 / 我的**，OK 进入 |
| 下（从顶部 Tab） | 进入当前 Tab 下的视频网格 |

首次进入页面时如果还没有焦点，**第一次按方向键或 OK 会先把焦点环放到第一个可操作项**；
首页默认落在顶部 Tab（“推荐”），左键进侧栏（含搜索/设置），下键进内容。

### 播放页（画面铺满，不再自动全屏）

| 按键 | 行为 |
| --- | --- |
| 空格 / 遥控器菜单键 | 打开 / 收起悬浮蒙版 |
| 方向键（蒙版打开） | 在蒙版按钮、相关推荐卡片之间移动焦点 |
| OK（蒙版打开） | 执行当前焦点按钮 |
| OK（蒙版关闭） | 暂停 / 继续播放 |
| 左 / 右（蒙版关闭） | 后退 / 前进 10 秒；长按连续快退/快进 |
| 上 / 下（蒙版关闭） | 打开悬浮蒙版 |
| 返回 | 优先关闭对话框 / 蒙版；都没有时才退出播放页 |
| 媒体键 PLAY_PAUSE | 暂停 / 继续 |

打开视频后默认自动播放，但 TV 模式不再写入 `enableAutoEnter`，也不会在进入详情页时
调用全屏；画面由播放页自己铺满，避免出现“自动全屏 + 顶部标题栏 + 方向键被快进抢走”的叠加状态。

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
- TV 播放页走 `tvPlayerPage` 分支：蒙版关闭时左右键 seek、上下键唤出蒙版；
  蒙版打开时不抢方向键和 OK，交给蒙版自己走焦点。
- `lib/pages/video/tv_player_overlay.dart`（新增）：悬浮蒙版。标题、简介、
  相关推荐、进度条和播放按钮都在这里，按空格 / 遥控器菜单键切换。
- `PLVideoPlayer` 增加 `tvCompact` 开关：TV 模式下不渲染手机版顶部/底部 OSD
  和独立进度条，避免与蒙版叠加。
- TV 模式不再自动全屏：`queryVideoUrl` / `playerInit` 的 `autoFullScreenFlag`
  在 TV 下强制为 false，`applyPrefs` 也不再写入 `enableAutoEnter`。

Android：

- `MainActivity.kt` 增加 `piliplus/tv` MethodChannel，用
  `UiModeManager`、`FEATURE_LEANBACK`、`FEATURE_TOUCHSCREEN` + `navigation == DPAD` 判断电视。
- 小米电视的遥控器返回键不走 `Activity.onBackPressed`（实测 Flutter 完全收不到 popRoute），
  改为在 `dispatchKeyEvent` 拦截 `KEYCODE_BACK`，通过 MethodChannel 调 Dart 的 `_onBack()`。
  这样全屏、详情页、首页根页面的返回都能正确工作。

---

## 4. 验证结果（本机实测）

### 上一版 TV 适配（真机小米电视，自动全屏时代）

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

### 2026-12 播放页重写（Android TV 模拟器 API 36 / x86_64）

| 项目 | 结果 |
| --- | --- |
| 进入详情页 | ✅ 画面铺满，无自动全屏、无旧标题栏、无底部空白焦点框 |
| 空格 / 菜单键 | ✅ 弹出悬浮蒙版，标题、简介、相关推荐、进度条和按钮齐全 |
| 蒙版焦点 | ✅ 方向键在按钮和推荐卡片之间移动，焦点框可见 |
| OK 执行 | ✅ 前进 10 秒、暂停/继续、更多设置均正常；暂停后按钮变为「播放」 |
| 返回键 | ✅ 对话框打开时先关对话框；蒙版打开时只收蒙版；都没有时才退出播放页 |
| 蒙版关闭 | ✅ 左右键 seek，画面出现 ±10 秒提示；OK 暂停/继续 |
| 相关推荐 | ✅ 点开新视频后自动收起蒙版，返回上一页正常 |
| 更多设置 | ✅ 打开播放设置列表，方向键和 OK 可用 |

以下截图来自上一版自动全屏适配，播放页重写后的截图待补：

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
- `lib/pages/video/view.dart`
- `lib/pages/video/tv_player_overlay.dart`（新增）
- `lib/pages/video/widgets/player_focus.dart`
- `lib/pages/video/related/view.dart`
- `lib/plugin/pl_player/view/view.dart`
- `lib/plugin/pl_player/controller.dart`
- `lib/pages/mine/view.dart`
- `lib/pages/mine/widgets/{fav_item,history_item,later_item,sub_item}.dart`
- `android/app/src/main/kotlin/com/example/piliplus/MainActivity.kt`

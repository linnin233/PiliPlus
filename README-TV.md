# PiliPlus TV / 遥控器模式

基于上游 **PiliPlus 2.2.1**（commit `217fb54`，GPL-3.0）的 TV 适配 fork。
只在 `MediaQuery.navigationMode == directional` / Android TV 检测为真时生效；
手机端（`TvMode.enabled == false`）完全走原来的触屏逻辑。

本次交付的 APK 在编译时加了 `--dart-define=TV_MODE=1`，因此**强制开启 TV 模式**，
不依赖电视厂商是否正确上报 `UI_MODE_TYPE_TELEVISION`。

---

## 1. 两个 APK 的区别

| 文件 | 包名 | 用途 |
| --- | --- | --- |
| `PiliPlus-TV-2.2.1-arm64-v8a.apk` | `com.example.piliplus` | 正式替换原 PiliPlus。**签名与原版不同，安装前必须先卸载原版**（会丢失原 App 的登录/设置）。 |
| `PiliPlus-TV-2.2.1-dev-arm64-v8a.apk` | `com.example.piliplus.dev` | 与原版共存，专门用来在电视上先验证。电视桌面显示为 **PiliPlus dev**。 |

安装（电视已授权 ADB 时）：

```powershell
adb connect 192.168.31.193:5555
adb install -r .\PiliPlus-TV-2.2.1-dev-arm64-v8a.apk
# 正式版（会覆盖原版，需要先卸载）
adb uninstall com.example.piliplus
adb install .\PiliPlus-TV-2.2.1-arm64-v8a.apk
```

也可以把 APK 拷到 U 盘，在电视上用“电视管家 / 文件管理”安装。

---

## 2. 遥控器键位

### 首页 / 我的 / 列表页

| 按键 | 行为 |
| --- | --- |
| 方向键 | 在可聚焦控件之间移动；列表/网格会自动滚动到当前焦点 |
| OK（DPAD_CENTER） | 打开当前高亮的视频 / 进入当前菜单项 |
| 返回 | 返回上一页；在首页再按一次退出（沿用原 App 逻辑） |

首次进入页面时如果还没有焦点，**第一次按方向键或 OK 会先把焦点环放到第一个可操作项**，
不会出现“按了没反应”的情况。

### 播放页（自动进入全屏）

| 按键 | 行为 |
| --- | --- |
| OK | 暂停 / 继续播放（同时显示控制条） |
| 左 / 右 | 后退 / 前进 10 秒；长按连续快退/快进 |
| 上 / 下 | 音量 + / - |
| 返回 | 第一次收起控制条；再按退出全屏；再按返回视频详情页 |
| 媒体键 PLAY_PAUSE | 暂停 / 继续（部分遥控器有） |

打开视频后默认自动播放并自动进入全屏（TV 模式下写入了 `autoPlayEnable=true`、
`enableAutoEnter=true` 两个默认设置；之后可以在设置里改回来）。

---

## 3. 实现方式（代码层面）

新增 `lib/tv/`：

- `tv_mode.dart`：TV 检测。Android 原生 `piliplus/tv` 通道返回
  `UI_MODE_TYPE_TELEVISION` / `FEATURE_LEANBACK` / `无触摸屏 + DPAD` 三者之一；
  也支持 `--dart-define=TV_MODE=1` 强制开启。
- `tv_focus.dart`：
  - `TvFocusController`：页面第一次按键时把焦点放到当前路由第一个可用控件；
    路由切换后自动重新找焦点。优先级：底部导航 → TabBar → 其他。
  - `TvFocusRing`：在 App 最上层画一个跟随 `primaryFocus` 的描边，
    这样所有现有 `InkWell` / `IconButton` 不用逐个改就有明显的高亮框。
  - `TvFocusable`：把原来纯 `GestureDetector` 的卡片（我的页的收藏/历史/稍后/订阅）
    包成可聚焦、可按 OK 触发。
- `tv_app_shell.dart`：在 `MaterialApp.builder` 注入
  `navigationMode: directional`、媒体键处理、焦点环和首次按键处理器。

播放器：

- `PlayerFocus` 增加 `select`（Android 的 DPAD_CENTER 在 Flutter 里是
  `LogicalKeyboardKey.select`，不是 `enter`）→ `onDoubleTapCenter()` 暂停/继续。
- TV 非全屏时不再吞掉方向键，方向键用于在详情页按钮之间移动；
  全屏时才用左右 seek、上下音量。
- `onPopInvokedWithResult` 在 TV 下先关控制条，再退全屏。

Android：

- `MainActivity.kt` 增加 `piliplus/tv` MethodChannel，用
  `UiModeManager`、`FEATURE_LEANBACK`、`FEATURE_TOUCHSCREEN` + `navigation == DPAD`
  判断电视。

---

## 4. 验证方法（ADB）

```powershell
$adb = "D:\tvdev\android-sdk\platform-tools\adb.exe"
& $adb connect 192.168.31.193:5555
& $adb shell am start -n com.example.piliplus.dev/com.example.piliplus.MainActivity
# 等 5 秒
& $adb exec-out screencap -p > shot1.png

# 按一次 DOWN，再截图；两张 MD5 不同说明焦点动了
& $adb shell input keyevent 20
& $adb exec-out screencap -p > shot2.png
Get-FileHash shot1.png,shot2.png -Algorithm MD5
```

播放页判断暂停：间隔 2 秒截两张图，MD5 相同 = 画面静止 = 暂停成功。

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

环境：Windows、Flutter **3.47.9**（`.fvmrc`）、JDK 17、Android SDK Platform 36/37、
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

---

## 7. 改动文件

- `lib/main.dart`
- `lib/tv/tv_mode.dart`（新增）
- `lib/tv/tv_focus.dart`（新增）
- `lib/tv/tv_app_shell.dart`（新增）
- `lib/pages/video/widgets/player_focus.dart`
- `lib/plugin/pl_player/controller.dart`
- `lib/pages/mine/view.dart`
- `lib/pages/mine/widgets/{fav_item,history_item,later_item,sub_item}.dart`
- `android/app/src/main/kotlin/com/example/piliplus/MainActivity.kt`

构建环境的本地适配（不进入功能提交）：

- `android/app/build.gradle.kts`：`compileSdk/targetSdk 37 → 36`（本机只装了
  `platforms;android-37.0`，AGP 9.1 只认 `android-37`；36 与 PiliPlus 其余插件兼容）。
- `android/settings.gradle.kts`、`android/build.gradle.kts`：Google Maven 走
  `dl.google.com` / 阿里云镜像（本机无法访问 `maven.google.com`）。
- `pubspec_overrides.yaml`：把 git 依赖指到本地浅克隆（本机 GitHub clone 不稳定）。

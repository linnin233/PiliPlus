import 'dart:io';

import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Global switch for the TV / remote-control experience.
///
/// The whole TV layer is gated behind [enabled]. On phones this stays false
/// (nothing in the UI or the player changes), while an Android TV / projector
/// sets it to true during startup.
abstract final class TvMode {
  static bool enabled = false;

  /// 页面级返回拦截。播放页的悬浮蒙版打开时，返回键先收起蒙版，
  /// 而不是直接退出播放页。
  static bool Function()? backHandler;

  static bool _prefsApplied = false;

  /// Ask the Android side whether this device is a TV. Android TV, MIUI TV
  /// and most boxes either report [Configuration.UI_MODE_TYPE_TELEVISION],
  /// expose the leanback feature, or simply have no touchscreen and use a
  /// D-pad as their navigation device.
  static Future<void> detect() async {
    if (!Platform.isAndroid) {
      enabled = false;
      return;
    }

    var isTv = false;
    try {
      isTv =
          await const MethodChannel('piliplus/tv').invokeMethod<bool>('isTv') ??
          false;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[TvMode] native detect failed: $e');
      }
    }

    // Escape hatch for testing / unusual firmwares:
    //   flutter build apk --dart-define=TV_MODE=1
    const forced = String.fromEnvironment('TV_MODE');
    if (forced == '1') {
      isTv = true;
    } else if (forced == '0') {
      isTv = false;
    }

    enabled = isTv;
    if (kDebugMode) {
      debugPrint('[TvMode] enabled=$enabled');
    }
  }

  /// TV friendly defaults. Written once so that later user changes in the
  /// settings page are respected.
  static void applyPrefs() {
    if (!enabled || _prefsApplied) {
      return;
    }
    _prefsApplied = true;
    try {
      final setting = GStorage.setting;
      // 默认缓存 500MB；设置页「其它设置 → 最大缓存大小」仍然保留。
      if (setting.get('tvCacheApplied') != true) {
        setting
          ..put('tvCacheApplied', true)
          ..put(SettingBoxKey.maxCacheSize, 500 * 1024 * 1024);
      }
      if (setting.get('tvPrefsApplied') == true) {
        return;
      }
      setting
        ..put('tvPrefsApplied', true)
        ..put(SettingBoxKey.autoPlayEnable, true)
        ..put(SettingBoxKey.keyboardControl, true)
        ..put(SettingBoxKey.horizontalScreen, true)
        ..put(SettingBoxKey.autoUpdate, false)
        ..put(SettingBoxKey.defaultTextScale, 1.2);
      if (kDebugMode) {
        debugPrint('[TvMode] applied TV prefs');
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[TvMode] applyPrefs failed: $e');
      }
    }
  }
}

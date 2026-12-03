import 'dart:io';

import 'package:PiliPlus/models/common/theme/theme_type.dart';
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
      // TV 4K 播放优化：优先 HEVC、增大缓冲、默认关闭超分。
      // 只在用户没有手动设置过这些项时写入，不覆盖自定义配置。
      if (setting.get('tvPerfApplied') != true) {
        setting.put('tvPerfApplied', true);
        if (setting.get(SettingBoxKey.preferCodecs) == null) {
          setting.put(
            SettingBoxKey.preferCodecs,
            const ['HEVC', 'AVC', 'AV1'],
          );
        }
        if (setting.get(SettingBoxKey.bufferSize) == null) {
          setting.put(SettingBoxKey.bufferSize, 64.0);
        }
        if (setting.get(SettingBoxKey.bufferSec) == null) {
          setting.put(SettingBoxKey.bufferSec, 30.0);
        }
        if (setting.get(SettingBoxKey.superResolutionType) == null) {
          setting.put(SettingBoxKey.superResolutionType, 0);
        }
      }
      // 电视桌面默认深色，用户切换后按选择持久化。
      if (setting.get(SettingBoxKey.themeMode) == null) {
        setting.put(SettingBoxKey.themeMode, ThemeType.dark.index);
      }
      // 缓冲大小是 mpv 的前后各一份内存缓冲，500MB 这种值在 4K 下会把
      // 电视内存吃满，反而更容易卡顿；TV 上限制到 64MB。
      final currentBuffer = setting.get(SettingBoxKey.bufferSize);
      if (currentBuffer is num && currentBuffer > 128) {
        setting.put(SettingBoxKey.bufferSize, 64.0);
      }
      // 电视不支持 8K / 杜比视界 / HDR Vivid 时会报无法加载解码器，
      // 默认画质自动回退到 4K。
      final currentQa = setting.get(SettingBoxKey.defaultVideoQa);
      if (currentQa == 126 || currentQa == 127 || currentQa == 129) {
        setting.put(SettingBoxKey.defaultVideoQa, 120);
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

import 'dart:io';

import 'package:PiliPlus/tv/tv_mode.dart';

/// 电视端播放参数。
///
/// 只在 TV 模式且 Android 上生效，手机端与平板端保持原行为。
/// 这里的取值都围绕 4K60 硬件解码与 HDR 直出：
/// - `mediacodec` 是零拷贝解码，帧直接交给 GPU；
///   `mediacodec-copy` 会把每帧拷回内存，4K 10bit 下 CPU 与内存带宽都扛不住。
/// - `tone-mapping=clip` + `hdr-compute-peak=no` 关掉逐帧峰值统计，
///   避免 Mali-G52 在 4K HDR 上做昂贵的软件 tone mapping。
/// - 缩放和色度采样统一 bilinear，4K 下 GPU 采样成本最低。
abstract final class TvPlaybackProfile {
  static bool get active => TvMode.enabled && Platform.isAndroid;

  /// 电视端强制零拷贝。用户显式选择软解时保留 `no`。
  static String? resolveHwdec(String? userValue) {
    if (!active || userValue == null) {
      return userValue;
    }
    if (userValue == 'no') {
      return 'no';
    }
    // 零拷贝初始化失败时 mpv 会自动回落到软解，不会黑屏。
    return 'mediacodec';
  }

  static const Map<String, String> mpvOptions = {
    'tone-mapping': 'clip',
    'hdr-compute-peak': 'no',
    'scale': 'bilinear',
    'dscale': 'bilinear',
    'cscale': 'bilinear',
    'deband': 'no',
    'dither-depth': 'no',
    'interpolation': 'no',
  };

  /// 播放开始后回读 `hwdec-current`。如果仍然落到 copy 或软解，
  /// 说明零拷贝在这台电视上不可用，需要明确告诉用户。
  static String? fallbackHint(String hwdecCurrent) {
    if (!active || hwdecCurrent.isEmpty) {
      return null;
    }
    if (hwdecCurrent.contains('-copy')) {
      return '4K 零拷贝解码失败，当前为 $hwdecCurrent，播放可能卡顿';
    }
    if (hwdecCurrent == 'no') {
      return '硬件解码不可用，已回落到软件解码，4K 播放会卡顿';
    }
    return null;
  }
}

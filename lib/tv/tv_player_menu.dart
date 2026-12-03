import 'dart:async';

import 'package:PiliPlus/models/common/video/base_quality.dart';
import 'package:PiliPlus/pages/common/common_intro_controller.dart';
import 'package:PiliPlus/pages/video/controller.dart';
import 'package:PiliPlus/plugin/pl_player/controller.dart';
import 'package:PiliPlus/tv/tv_mode.dart';
import 'package:PiliPlus/plugin/pl_player/models/video_fit_type.dart';
import 'package:PiliPlus/utils/duration_utils.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';

bool _tvPlayerMenuOpen = false;

/// TV friendly player menu. The regular OSD is built from GestureDetectors
/// and its bottom row is hard to reach with a D-pad, so the TV remote opens
/// this dialog instead: every row is a normal focusable [ListTile].
Future<void> showTvPlayerMenu(
  BuildContext context,
  PlPlayerController player,
  VideoDetailController detail, {
  CommonIntroController? intro,
}) {
  if (_tvPlayerMenuOpen) {
    return Future<void>.value();
  }
  _tvPlayerMenuOpen = true;
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => Dialog(
      backgroundColor: const Color(0xF21C1C1E),
      insetPadding: const EdgeInsets.symmetric(horizontal: 220, vertical: 60),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(22, 10, 22, 6),
                child: Text(
                  '播放设置',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Obx(() {
                final size = player.tvVideoSize.value;
                final hwdec = player.tvHwdec.value;
                final vo = player.tvVo.value;
                if (size.isEmpty && hwdec.isEmpty) {
                  return const SizedBox.shrink();
                }
                return Padding(
                  padding: const EdgeInsets.fromLTRB(22, 0, 22, 8),
                  child: Text(
                    [
                      if (size.isNotEmpty) size,
                      if (hwdec.isNotEmpty) '解码 $hwdec',
                      if (vo.isNotEmpty) vo,
                    ].join(' · '),
                    style: const TextStyle(
                      color: Color(0xFF8A8A8E),
                      fontSize: 12,
                    ),
                  ),
                );
              }),
              ListTile(
                leading: Icon(
                  player.playerStatus.isPlaying
                      ? Icons.pause_circle_outline
                      : Icons.play_circle_outline,
                  color: Colors.white,
                ),
                title: Text(
                  player.playerStatus.isPlaying ? '暂停' : '继续播放',
                  style: const TextStyle(color: Colors.white),
                ),
                onTap: () {
                  Navigator.pop(dialogContext);
                  unawaited(player.onDoubleTapCenter());
                },
              ),
              ListTile(
                leading: const Icon(Icons.timeline, color: Colors.white),
                title: const Text(
                  '进度条',
                  style: TextStyle(color: Colors.white),
                ),
                trailing: Text(
                  '${_fmt(player.position.value)} / ${_fmt(player.duration.value)}',
                  style: const TextStyle(color: Color(0xFF8AB4F8)),
                ),
                onTap: () {
                  Navigator.pop(dialogContext);
                  unawaited(_showSeek(context, player));
                },
              ),
              ListTile(
                leading: const Icon(Icons.replay_10, color: Colors.white),
                title: const Text(
                  '后退 10 秒',
                  style: TextStyle(color: Colors.white),
                ),
                onTap: () {
                  Navigator.pop(dialogContext);
                  player.onBackward(const Duration(seconds: 10));
                },
              ),
              ListTile(
                leading: const Icon(Icons.forward_10, color: Colors.white),
                title: const Text(
                  '前进 10 秒',
                  style: TextStyle(color: Colors.white),
                ),
                onTap: () {
                  Navigator.pop(dialogContext);
                  player.onForward(const Duration(seconds: 10));
                },
              ),
              ListTile(
                leading: const Icon(
                  Icons.high_quality_outlined,
                  color: Colors.white,
                ),
                title: const Text(
                  '清晰度',
                  style: TextStyle(color: Colors.white),
                ),
                trailing: Text(
                  detail.currentVideoQa.value?.shortDesc ?? '',
                  style: const TextStyle(color: Color(0xFF8AB4F8)),
                ),
                onTap: () {
                  Navigator.pop(dialogContext);
                  unawaited(showTvPlayerQuality(context, player, detail));
                },
              ),
              ListTile(
                leading: const Icon(Icons.speed, color: Colors.white),
                title: const Text(
                  '倍速',
                  style: TextStyle(color: Colors.white),
                ),
                trailing: Text(
                  '${player.playbackSpeed}x',
                  style: const TextStyle(color: Color(0xFF8AB4F8)),
                ),
                onTap: () {
                  Navigator.pop(dialogContext);
                  unawaited(showTvPlayerSpeed(context, player));
                },
              ),
              Obx(
                () => ListTile(
                  leading: Icon(
                    player.enableShowDanmaku.value
                        ? Icons.subtitles
                        : Icons.subtitles_off,
                    color: Colors.white,
                  ),
                  title: const Text(
                    '弹幕',
                    style: TextStyle(color: Colors.white),
                  ),
                  trailing: Text(
                    player.enableShowDanmaku.value ? '开' : '关',
                    style: const TextStyle(color: Color(0xFF8AB4F8)),
                  ),
                  onTap: () {
                    player.enableShowDanmaku.toggle();
                    Navigator.pop(dialogContext);
                  },
                ),
              ),
              ListTile(
                leading: const Icon(Icons.aspect_ratio, color: Colors.white),
                title: const Text(
                  '画面比例',
                  style: TextStyle(color: Colors.white),
                ),
                trailing: Text(
                  player.videoFit.value.desc,
                  style: const TextStyle(color: Color(0xFF8AB4F8)),
                ),
                onTap: () {
                  final values = VideoFitType.values;
                  final next =
                      values[(values.indexOf(player.videoFit.value) + 1) %
                          values.length];
                  player.toggleVideoFit(next);
                  Navigator.pop(dialogContext);
                },
              ),
              if (intro != null) ...[
                ListTile(
                  leading: const Icon(Icons.skip_previous, color: Colors.white),
                  title: const Text(
                    '上一集',
                    style: TextStyle(color: Colors.white),
                  ),
                  onTap: () {
                    Navigator.pop(dialogContext);
                    intro.prevPlay();
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.skip_next, color: Colors.white),
                  title: const Text(
                    '下一集',
                    style: TextStyle(color: Colors.white),
                  ),
                  onTap: () {
                    Navigator.pop(dialogContext);
                    intro.nextPlay();
                  },
                ),
              ],
              ListTile(
                leading: const Icon(Icons.fullscreen_exit, color: Colors.white),
                title: const Text(
                  '退出全屏',
                  style: TextStyle(color: Colors.white),
                ),
                onTap: () {
                  Navigator.pop(dialogContext);
                  player.triggerFullScreen(status: false);
                },
              ),
            ],
          ),
        ),
      ),
    ),
  ).whenComplete(() => _tvPlayerMenuOpen = false);
}

Future<void> showTvPlayerQuality(
  BuildContext context,
  PlPlayerController player,
  VideoDetailController detail,
) {
  final info = detail.data;
  // TV 上过滤 8K / 杜比视界 / HDR Vivid：很多电视没有对应解码器，
  // 选中后会直接提示无法加载解码器。
  final formats = (info.supportFormats ?? const [])
      .where(
        (e) =>
            !TvMode.enabled ||
            (e.quality != 126 && e.quality != 127 && e.quality != 129),
      )
      .toList();
  final available = info.dash?.video?.map((item) => item.id).toSet() ?? <int>{};
  final current = detail.currentVideoQa.value?.code;
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => Dialog(
      backgroundColor: const Color(0xF21C1C1E),
      insetPadding: const EdgeInsets.symmetric(horizontal: 300, vertical: 40),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(22, 10, 22, 6),
                child: Text(
                  '清晰度',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              for (final item in formats)
                ListTile(
                  enabled: available.contains(item.quality),
                  title: Text(
                    item.newDesc ?? '${item.quality}',
                    style: const TextStyle(color: Colors.white),
                  ),
                  trailing: item.quality == current
                      ? const Icon(Icons.check, color: Color(0xFF8AB4F8))
                      : null,
                  onTap: () {
                    Navigator.pop(dialogContext);
                    final quality = item.quality;
                    if (quality == null) {
                      return;
                    }
                    final newQa = VideoQuality.fromCode(quality);
                    detail
                      ..plPlayerController.cacheVideoQa = newQa.code
                      ..currentVideoQa.value = newQa
                      ..updatePlayer();
                  },
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

Future<void> showTvPlayerSpeed(
  BuildContext context,
  PlPlayerController player,
) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => Dialog(
      backgroundColor: const Color(0xF21C1C1E),
      insetPadding: const EdgeInsets.symmetric(horizontal: 300, vertical: 40),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(22, 10, 22, 6),
                child: Text(
                  '播放倍速',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              for (final speed in player.speedList)
                ListTile(
                  title: Text(
                    '${speed}x',
                    style: const TextStyle(color: Colors.white),
                  ),
                  trailing: speed == player.playbackSpeed
                      ? const Icon(Icons.check, color: Color(0xFF8AB4F8))
                      : null,
                  onTap: () {
                    Navigator.pop(dialogContext);
                    player.setPlaybackSpeed(speed);
                  },
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

String _fmt(num? seconds) => DurationUtils.formatDuration(seconds);

Future<void> _showSeek(
  BuildContext context,
  PlPlayerController player,
) {
  final duration = player.duration.value;
  var value = player.position.value.toDouble();
  if (duration <= 0) {
    return Future<void>.value();
  }
  value = value.clamp(0, duration.toDouble());
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (context, setState) => Dialog(
        backgroundColor: const Color(0xF21C1C1E),
        insetPadding: const EdgeInsets.symmetric(
          horizontal: 220,
          vertical: 120,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 18, 24, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  '播放进度',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 12),
                CallbackShortcuts(
                  bindings: {
                    const SingleActivator(LogicalKeyboardKey.select): () =>
                        Navigator.pop(dialogContext),
                    const SingleActivator(LogicalKeyboardKey.enter): () =>
                        Navigator.pop(dialogContext),
                  },
                  child: Slider(
                    min: 0,
                    max: duration.toDouble(),
                    value: value,
                    autofocus: true,
                    onChanged: (v) => setState(() => value = v),
                    onChangeEnd: (v) {
                      player.seekTo(Duration(seconds: v.round()));
                    },
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.only(top: 2),
                  child: Text(
                    '左右键调整进度，OK 关闭；已按每次调整自动跳转',
                    style: TextStyle(color: Colors.white60, fontSize: 12),
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      _fmt(value.round()),
                      style: const TextStyle(color: Colors.white),
                    ),
                    Text(
                      _fmt(duration),
                      style: const TextStyle(color: Colors.white70),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () {
                      player.seekTo(Duration(seconds: value.round()));
                      Navigator.pop(dialogContext);
                    },
                    child: const Text('跳到此处'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

import 'dart:async';

import 'package:PiliPlus/common/widgets/progress_bar/audio_video_progress_bar.dart';
import 'package:PiliPlus/common/widgets/video_card/video_card_h.dart'
    show pushVideoH;
import 'package:PiliPlus/models/model_hot_video_item.dart';
import 'package:PiliPlus/pages/common/common_intro_controller.dart';
import 'package:PiliPlus/pages/video/controller.dart';
import 'package:PiliPlus/pages/video/introduction/ugc/controller.dart';
import 'package:PiliPlus/pages/video/related/view.dart';
import 'package:PiliPlus/plugin/pl_player/controller.dart';
import 'package:PiliPlus/tv/tv_focus.dart';
import 'package:PiliPlus/tv/tv_player_menu.dart';
import 'package:PiliPlus/utils/duration_utils.dart';
import 'package:PiliPlus/utils/num_utils.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:flutter/services.dart' show KeyDownEvent, LogicalKeyboardKey;
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';

/// TV 播放页的悬浮蒙版：标题、简介、相关推荐和所有播放按钮都收在这里，
/// 只有按遥控器菜单键（空格）时才出现。
class TvPlayerOverlay extends StatefulWidget {
  const TvPlayerOverlay({
    super.key,
    required this.player,
    required this.detail,
    required this.intro,
    required this.heroTag,
    required this.firstFocusNode,
    required this.onClose,
    required this.onStartPlay,
    this.showRelated = true,
  });

  final PlPlayerController player;
  final VideoDetailController detail;
  final CommonIntroController intro;
  final String heroTag;
  final FocusNode firstFocusNode;
  final VoidCallback onClose;

  /// 播放器还没初始化时（进入详情先停在封面），按播放按钮走这里。
  final VoidCallback onStartPlay;
  final bool showRelated;

  @override
  State<TvPlayerOverlay> createState() => _TvPlayerOverlayState();
}

class _TvPlayerOverlayState extends State<TvPlayerOverlay> {
  StreamSubscription<bool>? _playingSub;
  bool _playing = false;

  /// 底部按钮行的焦点节点。左右键在按钮之间按顺序移动，
  /// 不再交给 Flutter 的几何遍历，否则右侧推荐卡片会把焦点抢走。
  late final List<FocusNode> _buttonNodes = List.generate(
    9,
    (i) => i == 2
        ? widget.firstFocusNode
        : FocusNode(debugLabel: 'tv-overlay-btn-$i'),
  );

  void _moveButtonFocus(int delta) {
    final current = _buttonNodes.indexWhere((node) => node.hasFocus);
    if (current < 0) {
      return;
    }
    var next = current + delta;
    while (next >= 0 && next < _buttonNodes.length) {
      if (_buttonNodes[next].context != null) {
        _buttonNodes[next].requestFocus();
        return;
      }
      next += delta;
    }
  }

  KeyEventResult _onActionsKey(FocusNode node, KeyEvent event) {
    if (event is KeyDownEvent &&
        (event.logicalKey == LogicalKeyboardKey.arrowLeft ||
            event.logicalKey == LogicalKeyboardKey.arrowRight) &&
        _buttonNodes.any((node) => node.hasFocus)) {
      _moveButtonFocus(
        event.logicalKey == LogicalKeyboardKey.arrowLeft ? -1 : 1,
      );
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  PlPlayerController get player => widget.player;

  @override
  void initState() {
    super.initState();
    _playing = player.playerStatus.isPlaying;
    final nativePlayer = player.videoPlayerController;
    if (nativePlayer != null) {
      _playingSub = nativePlayer.stream.playing.listen((playing) {
        if (mounted) {
          setState(() => _playing = playing);
        }
      });
    }
  }

  @override
  void dispose() {
    _playingSub?.cancel();
    for (var i = 0; i < _buttonNodes.length; i++) {
      // 索引 2 是页面传入的播放/暂停焦点节点，由页面负责释放。
      if (i != 2) {
        _buttonNodes[i].dispose();
      }
    }
    super.dispose();
  }

  void _toggleDanmaku() {
    final newVal = !player.enableShowDanmaku.value;
    player.enableShowDanmaku.value = newVal;
    if (!player.tempPlayerConf) {
      GStorage.setting.put(SettingBoxKey.enableShowDanmaku, newVal);
    }
  }

  void _onRelatedTap(HotVideoItemModel item) {
    widget.onClose();
    pushVideoH(item);
  }

  bool get _hasPlayer => player.videoPlayerController != null;

  void _togglePlay() {
    if (!_hasPlayer) {
      // 收起蒙版，让详情页初始化播放器并开始播放。
      widget.onClose();
      widget.onStartPlay();
      return;
    }
    unawaited(player.onDoubleTapCenter());
  }

  void _seek({required bool forward}) {
    if (!_hasPlayer) {
      SmartDialog.showToast('视频还在加载');
      return;
    }
    const step = Duration(seconds: 10);
    if (forward) {
      player.onForward(step);
    } else {
      player.onBackward(step);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    final intro = widget.intro;

    return Focus(
      canRequestFocus: false,
      debugLabel: 'tv-player-overlay',
      onKeyEvent: (node, event) {
        if (event is KeyDownEvent &&
            (event.logicalKey == LogicalKeyboardKey.space ||
                event.logicalKey == LogicalKeyboardKey.contextMenu ||
                event.logicalKey == LogicalKeyboardKey.escape)) {
          widget.onClose();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: Container(
        color: const Color(0xF0000000),
        padding: const EdgeInsets.fromLTRB(36, 22, 36, 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildHeader(intro),
            const SizedBox(height: 16),
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 5, child: _buildIntro(intro)),
                  const SizedBox(width: 34),
                  Expanded(flex: 6, child: _buildRelated()),
                ],
              ),
            ),
            const SizedBox(height: 12),
            _buildProgress(primary),
            const SizedBox(height: 12),
            _buildActions(intro),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(CommonIntroController intro) {
    return Row(
      children: [
        _TvOverlayButton(
          icon: Icons.keyboard_arrow_down_rounded,
          label: '收起',
          onTap: widget.onClose,
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Obx(() {
            final title = intro.videoDetail.value.title ?? '';
            return Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.w600,
              ),
            );
          }),
        ),
        const SizedBox(width: 16),
        const Text(
          '空格 / 返回键 收起',
          style: TextStyle(color: Colors.white54, fontSize: 12),
        ),
      ],
    );
  }

  Widget _buildIntro(CommonIntroController intro) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionTitle('详情'),
        const SizedBox(height: 8),
        Obx(() {
          final video = intro.videoDetail.value;
          final parts = <String>[
            if (video.owner?.name case final name? when name.isNotEmpty) name,
            if (video.stat?.view case final view?)
              '${NumUtils.numFormat(view)}播放',
            if (video.stat?.danmaku case final danmaku?)
              '${NumUtils.numFormat(danmaku)}弹幕',
          ];
          return Text(
            parts.join('  ·  '),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white70, fontSize: 13),
          );
        }),
        const SizedBox(height: 10),
        Expanded(
          child: Obx(() {
            final desc = intro.videoDetail.value.desc ?? '';
            if (desc.isEmpty) {
              return const Text(
                '暂无简介',
                style: TextStyle(color: Colors.white38, fontSize: 13),
              );
            }
            return SingleChildScrollView(
              child: Text(
                desc,
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 14,
                  height: 1.6,
                ),
              ),
            );
          }),
        ),
      ],
    );
  }

  Widget _buildRelated() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionTitle('相关推荐'),
        const SizedBox(height: 4),
        Expanded(
          // 列表底部留出一段空白，别让推荐卡片贴着按钮行：
          // 否则从 1080P 向右的焦点会被卡片抢走，卡片和焦点框也会压到按钮上。
          child: Padding(
            padding: const EdgeInsets.only(bottom: 64),
            child: widget.showRelated
                ? CustomScrollView(
                    clipBehavior: Clip.hardEdge,
                    slivers: [
                      RelatedVideoPanel(
                        heroTag: widget.heroTag,
                        onVideoTap: _onRelatedTap,
                      ),
                    ],
                  )
                : const Center(
                    child: Text(
                      '当前为番剧/影视，可在「更多设置」里切换集数',
                      style: TextStyle(color: Colors.white38, fontSize: 13),
                    ),
                  ),
          ),
        ),
      ],
    );
  }

  Widget _buildProgress(Color primary) {
    return Row(
      children: [
        Obx(
          () => Text(
            DurationUtils.formatDuration(player.position.value),
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Obx(
            () => ProgressBar(
              progress: player.progress,
              total: player.duration.value,
              buffered: player.buffered.value,
              barHeight: 4,
              baseBarColor: const Color(0x33FFFFFF),
              progressBarColor: primary,
              bufferedBarColor: primary.withValues(alpha: 0.4),
              thumbColor: primary,
              thumbGlowColor: primary.withAlpha(80),
              thumbRadius: 5,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Obx(
          () => Text(
            DurationUtils.formatDuration(player.duration.value),
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
        ),
      ],
    );
  }

  Widget _buildActions(CommonIntroController intro) {
    final detail = widget.detail;
    final showEpisodeSkip = _showEpisodeSkip(intro);

    return Focus(
      canRequestFocus: false,
      debugLabel: 'tv-overlay-actions',
      onKeyEvent: _onActionsKey,
      child: Wrap(
        spacing: 10,
        runSpacing: 10,
        alignment: WrapAlignment.center,
        children: [
          // 「更多设置」放在最左侧：右侧推荐卡片会抢走从按钮行向右的焦点，
          // 放左边能保证遥控器始终可以走到这个入口。
          _TvOverlayButton(
            focusNode: _buttonNodes[0],
            icon: Icons.tune,
            label: '更多设置',
            onTap: () => unawaited(
              showTvPlayerMenu(
                context,
                player,
                detail,
                intro: intro,
              ),
            ),
          ),
          _TvOverlayButton(
            focusNode: _buttonNodes[1],
            icon: Icons.replay_10,
            label: '后退 10 秒',
            onTap: () => _seek(forward: false),
          ),
          _TvOverlayButton(
            focusNode: _buttonNodes[2],
            icon: _playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
            label: _playing ? '暂停' : '播放',
            onTap: _togglePlay,
          ),
          _TvOverlayButton(
            focusNode: _buttonNodes[3],
            icon: Icons.forward_10,
            label: '前进 10 秒',
            onTap: () => _seek(forward: true),
          ),
          Obx(
            () => _TvOverlayButton(
              focusNode: _buttonNodes[4],
              icon: Icons.high_quality_outlined,
              label: detail.currentVideoQa.value?.shortDesc ?? '清晰度',
              onTap: () =>
                  unawaited(showTvPlayerQuality(context, player, detail)),
            ),
          ),
          _TvOverlayButton(
            focusNode: _buttonNodes[5],
            icon: Icons.speed,
            label: '${player.playbackSpeed}x',
            onTap: () => unawaited(showTvPlayerSpeed(context, player)),
          ),
          Obx(
            () => _TvOverlayButton(
              focusNode: _buttonNodes[6],
              icon: player.enableShowDanmaku.value
                  ? Icons.subtitles
                  : Icons.subtitles_off,
              label: player.enableShowDanmaku.value ? '弹幕开' : '弹幕关',
              onTap: _toggleDanmaku,
            ),
          ),
          if (showEpisodeSkip) ...[
            _TvOverlayButton(
              focusNode: _buttonNodes[7],
              icon: Icons.skip_previous,
              label: '上一集',
              onTap: () {
                if (!intro.prevPlay()) {
                  SmartDialog.showToast('已经是第一集了');
                }
              },
            ),
            _TvOverlayButton(
              focusNode: _buttonNodes[8],
              icon: Icons.skip_next,
              label: '下一集',
              onTap: () {
                if (!intro.nextPlay()) {
                  SmartDialog.showToast('已经是最后一集了');
                }
              },
            ),
          ],
        ],
      ),
    );
  }

  bool _showEpisodeSkip(CommonIntroController intro) {
    final videos = intro.videoDetail.value.videos;
    return videos != null && videos > 1 ||
        intro.videoDetail.value.ugcSeason != null ||
        intro is! UgcIntroController;
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        color: Colors.white54,
        fontSize: 12,
        letterSpacing: 1.2,
      ),
    );
  }
}

class _TvOverlayButton extends StatelessWidget {
  const _TvOverlayButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.focusNode,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    return TvFocusable(
      focusNode: focusNode,
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 13),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: Colors.white, size: 21),
            const SizedBox(width: 7),
            Text(
              label,
              style: const TextStyle(color: Colors.white, fontSize: 14),
            ),
          ],
        ),
      ),
    );
  }
}

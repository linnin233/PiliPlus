import 'dart:async';

import 'package:PiliPlus/common/widgets/progress_bar/audio_video_progress_bar.dart';
import 'package:PiliPlus/http/search.dart';
import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/http/video.dart';
import 'package:PiliPlus/models/common/video/video_type.dart';
import 'package:PiliPlus/pages/danmaku/view.dart';
import 'package:PiliPlus/pages/tv_series/activation.dart';
import 'package:PiliPlus/pages/tv_series/controller.dart';
import 'package:PiliPlus/plugin/pl_player/controller.dart';
import 'package:PiliPlus/plugin/pl_player/models/data_source.dart';
import 'package:PiliPlus/plugin/pl_player/models/play_status.dart';
import 'package:PiliPlus/plugin/pl_player/models/video_fit_type.dart';
import 'package:PiliPlus/plugin/pl_player/view/view.dart';
import 'package:PiliPlus/tv/tv_focus.dart';
import 'package:PiliPlus/tv/tv_mode.dart';
import 'package:PiliPlus/utils/duration_utils.dart';
import 'package:PiliPlus/utils/num_utils.dart';
import 'package:PiliPlus/utils/video_utils.dart';
import 'package:collection/collection.dart';
import 'package:flutter/services.dart' show KeyDownEvent, LogicalKeyboardKey;
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';

class TvSeriesPage extends StatefulWidget {
  const TvSeriesPage({super.key});

  @override
  State<TvSeriesPage> createState() => _TvSeriesPageState();
}

class _TvSeriesPageState extends State<TvSeriesPage> {
  late final TvSeriesController controller = Get.put(TvSeriesController());
  late final PlPlayerController player = PlPlayerController.getInstance();

  final FocusNode _pageFocus = FocusNode(debugLabel: 'tv-series-page');
  final FocusNode _menuFocus = FocusNode(debugLabel: 'tv-series-menu');

  // 蒙版底部按钮行：左右键按索引移动，避免几何遍历跑到推荐列表。
  late final List<FocusNode> _menuButtons = List.generate(
    10,
    (i) => i == 1 ? _menuFocus : FocusNode(debugLabel: 'tv-series-menu-$i'),
  );

  KeyEventResult _onMenuActionsKey(FocusNode node, KeyEvent event) {
    if (event is KeyDownEvent &&
        (event.logicalKey == LogicalKeyboardKey.arrowLeft ||
            event.logicalKey == LogicalKeyboardKey.arrowRight) &&
        _menuButtons.any((node) => node.hasFocus)) {
      final current = _menuButtons.indexWhere((node) => node.hasFocus);
      final delta = event.logicalKey == LogicalKeyboardKey.arrowLeft ? -1 : 1;
      var next = current + delta;
      while (next >= 0 && next < _menuButtons.length) {
        if (_menuButtons[next].context != null) {
          _menuButtons[next].requestFocus();
          return KeyEventResult.handled;
        }
        next += delta;
      }
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  Worker? _navWorker;
  bool _active = false;
  bool _menuOpen = false;
  bool _switching = false;
  int _currentIndex = 0;
  int _cid = 0;
  int _quality = 80;
  bool _autoNext = true;
  int _playToken = 0;

  @override
  void initState() {
    super.initState();
    player.addStatusLister(_onStatus);
    _navWorker = ever<bool>(TvSeriesActivation.active, _onNavChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _onNavChanged(TvSeriesActivation.active.value);
      }
    });
  }

  void _onNavChanged(bool active) {
    if (active == _active) {
      return;
    }
    _active = active;
    if (active) {
      _activate();
    } else {
      _deactivate();
    }
  }

  Future<void> _activate() async {
    if (!_active) {
      return;
    }
    TvMode.backHandler = _handleBack;
    // 点击侧栏后焦点还在侧栏，等这一帧结束再抢回播放页。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _active) {
        _pageFocus.requestFocus();
      }
    });
    if (controller.items.isEmpty) {
      await controller.load();
      if (mounted && _active && controller.items.isNotEmpty) {
        await _play(0);
      }
    } else if (player.videoController == null) {
      await _play(_currentIndex);
    }
  }

  void _deactivate() {
    if (TvMode.backHandler == _handleBack) {
      TvMode.backHandler = null;
    }
    if (player.playerStatus.isPlaying) {
      unawaited(player.pause());
    }
  }

  void _onStatus(PlayerStatus status) {
    if (status.isCompleted &&
        _autoNext &&
        _active &&
        !_menuOpen &&
        !_switching) {
      _next();
    }
  }

  Future<void> _play(
    int index, {
    int? quality,
    bool resume = false,
  }) async {
    if (index < 0 || index >= controller.items.length) {
      return;
    }
    final token = ++_playToken;
    final resumePos = resume
        ? Duration(milliseconds: player.positionInMilliseconds)
        : null;
    _currentIndex = index;
    final item = controller.items[index];
    int? cid = item.cid;
    if (cid == null) {
      final res = await SearchHttp.ab2cWithDimension(
        aid: item.aid,
        bvid: item.bvid,
      );
      cid = res?.cid;
    }
    if (token != _playToken || cid == null) {
      return;
    }
    final res = await VideoHttp.videoUrl(
      cid: cid,
      bvid: item.bvid,
      qn: quality ?? _quality,
      tryLook: player.tryLook,
      videoType: VideoType.ugc,
    );
    if (token != _playToken || !mounted) {
      return;
    }
    if (res case Success(:final response)) {
      final dash = response.dash;
      final videos = dash?.video;
      final audios = dash?.audio;
      if (videos == null || videos.isEmpty) {
        SmartDialog.showToast('没有可播放的视频流');
        return;
      }
      // 优先选 H.264（codecid 7），电视盒子/模拟器兼容性最好；
      // API 返回的第一条可能是 AV1/HEVC，部分设备只能听到声音看不到画面。
      final video =
          videos.firstWhereOrNull((e) => e.codecid == 7) ?? videos.first;
      final audio = audios?.firstOrNull;
      final videoSource = VideoUtils.getCdnUrl(video.playUrls);
      if (videoSource.isEmpty) {
        SmartDialog.showToast('播放地址为空');
        return;
      }
      _cid = cid;
      setState(() {});
      await player.setDataSource(
        NetworkSource(
          videoSource: videoSource,
          audioSource: audio == null
              ? null
              : VideoUtils.getCdnUrl(audio.playUrls, isAudio: true),
        ),
        autoplay: true,
        seekTo: resumePos,
        width: video.width,
        height: video.height,
        duration: item.duration > 0 ? Duration(seconds: item.duration) : null,
        aid: item.aid,
        bvid: item.bvid,
        cid: cid,
        isVertical: (video.width ?? 0) < (video.height ?? 0),
        onInit: () {
          if (mounted && token == _playToken) {
            setState(() {});
            if (player.videoController != null &&
                !player.playerStatus.isPlaying) {
              unawaited(player.play());
            }
          }
        },
      );
    } else if (res case Error(:final errMsg)) {
      SmartDialog.showToast('获取播放地址失败：$errMsg');
    }
  }

  Future<void> _next() async {
    if (_switching) {
      return;
    }
    _switching = true;
    try {
      if (_currentIndex + 1 >= controller.items.length) {
        await controller.load();
      }
      final next = _currentIndex + 1;
      if (next < controller.items.length) {
        await _play(next);
      } else {
        SmartDialog.showToast('后面没有了');
      }
    } finally {
      _switching = false;
    }
  }

  Future<void> _prev() async {
    if (_switching || _currentIndex <= 0) {
      return;
    }
    _switching = true;
    try {
      await _play(_currentIndex - 1);
    } finally {
      _switching = false;
    }
  }

  bool _resumeAfterMenu = false;

  void _openMenu() {
    if (_menuOpen) {
      return;
    }
    // 打开蒙版时暂停，关闭后恢复原播放状态。
    _resumeAfterMenu = player.playerStatus.isPlaying;
    if (_resumeAfterMenu) {
      unawaited(player.pause());
    }
    setState(() => _menuOpen = true);
    TvMode.backHandler = _handleBack;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _menuOpen) {
        _menuFocus.requestFocus();
      }
    });
  }

  void _closeMenu() {
    if (!_menuOpen) {
      return;
    }
    setState(() => _menuOpen = false);
    // 蒙版关闭后仍然由连播页接管返回键：返回首页，而不是退出 App。
    TvMode.backHandler = _handleBack;
    if (_resumeAfterMenu) {
      _resumeAfterMenu = false;
      unawaited(player.play());
    }
    _pageFocus.requestFocus();
  }

  bool _handleBack() {
    if (!_active) {
      return false;
    }
    if (_menuOpen) {
      // 清晰度/倍速等对话框打开时，返回键先交给对话框。
      if (mounted && ModalRoute.of(context)?.isCurrent != true) {
        return false;
      }
      _closeMenu();
      return true;
    }
    // 蒙版关闭时，返回键回首页，而不是退出 App。
    TvSeriesActivation.exitRequested.value = true;
    return true;
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (_menuOpen || !_active) {
      return KeyEventResult.ignored;
    }
    if (event is! KeyDownEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.arrowUp) {
      unawaited(_prev());
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowDown) {
      unawaited(_next());
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowLeft) {
      if (player.videoController != null) {
        player.onBackward(const Duration(seconds: 10));
      }
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowRight) {
      if (player.videoController != null) {
        player.onForward(const Duration(seconds: 10));
      }
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.select ||
        key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      if (player.videoController != null) {
        unawaited(player.onDoubleTapCenter());
      }
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.space ||
        key == LogicalKeyboardKey.contextMenu) {
      _openMenu();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  void dispose() {
    _navWorker?.dispose();
    player.removeStatusLister(_onStatus);
    if (TvMode.backHandler == _handleBack) {
      TvMode.backHandler = null;
    }
    _pageFocus.dispose();
    for (var i = 0; i < _menuButtons.length; i++) {
      if (i != 1) {
        _menuButtons[i].dispose();
      }
    }
    _menuFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      focusNode: _pageFocus,
      autofocus: false,
      onKeyEvent: _onKey,
      child: Material(
        color: Colors.black,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final height = constraints.maxHeight;
            // 16:9 播放区域居中，避免把视频输出塞进竖高区域后只剩灰屏。
            var playerWidth = width;
            var playerHeight = playerWidth * 9 / 16;
            if (playerHeight > height) {
              playerHeight = height;
              playerWidth = playerHeight * 16 / 9;
            }
            return Stack(
              fit: StackFit.expand,
              children: [
                if (_active)
                  player.videoController == null
                      ? const Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              CircularProgressIndicator(),
                              SizedBox(height: 14),
                              Text(
                                '正在加载连播...',
                                style: TextStyle(color: Colors.white54),
                              ),
                            ],
                          ),
                        )
                      : Center(
                          child: SizedBox(
                            width: playerWidth,
                            height: playerHeight,
                            child: PLVideoPlayer(
                              // 切换视频会创建新的 VideoController，
                              // 用 key 强制重建播放器，避免 SimpleVideo 绑在旧控制器上。
                              key: ValueKey(player.videoController),
                              maxWidth: playerWidth,
                              maxHeight: playerHeight,
                              plPlayerController: player,
                              tvCompact: true,
                              headerControl: const SizedBox.shrink(),
                              danmuWidget: _cid == 0
                                  ? null
                                  : PlDanmaku(
                                      key: ValueKey(_cid),
                                      cid: _cid,
                                      playerController: player,
                                      isFullScreen: true,
                                      isFileSource: false,
                                      size: Size(playerWidth, playerHeight),
                                    ),
                            ),
                          ),
                        )
                else
                  const Center(
                    child: Text(
                      '按 OK 开始连播',
                      style: TextStyle(color: Colors.white54),
                    ),
                  ),
                if (_menuOpen) _buildMenu(width, height),
              ],
            );
          },
        ),
      ),
    );
  }

  String get _qualityLabel => switch (_quality) {
    120 => '4K',
    80 => '1080P',
    64 => '720P',
    32 => '480P',
    _ => '${_quality}P',
  };

  Future<T?> _showOptionsDialog<T>({
    required String title,
    required List<(T, String)> options,
    required T current,
  }) {
    return showDialog<T>(
      context: context,
      builder: (dialogContext) => Dialog(
        backgroundColor: const Color(0xF21C1C1E),
        insetPadding: const EdgeInsets.symmetric(
          horizontal: 360,
          vertical: 80,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 14, 22, 6),
                child: Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final (value, label) in options)
                      ListTile(
                        autofocus: value == current,
                        title: Text(
                          label,
                          style: const TextStyle(color: Colors.white),
                        ),
                        trailing: value == current
                            ? const Icon(
                                Icons.check,
                                color: Color(0xFF8AB4F8),
                              )
                            : null,
                        onTap: () => Navigator.pop(dialogContext, value),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showQuality() async {
    final selected = await _showOptionsDialog<int>(
      title: '清晰度',
      current: _quality,
      options: const [
        (120, '4K'),
        (80, '1080P'),
        (64, '720P'),
        (32, '480P'),
      ],
    );
    if (selected != null && selected != _quality) {
      _quality = selected;
      _closeMenu();
      await _play(_currentIndex, quality: selected, resume: true);
    }
  }

  Future<void> _showSpeed() async {
    final selected = await _showOptionsDialog<double>(
      title: '播放倍速',
      current: player.playbackSpeed,
      options: [
        for (final speed in player.speedList) (speed, '${speed}x'),
      ],
    );
    if (selected != null) {
      player.setPlaybackSpeed(selected);
    }
  }

  void _cycleFit() {
    const values = VideoFitType.values;
    final next =
        values[(values.indexOf(player.videoFit.value) + 1) % values.length];
    player.toggleVideoFit(next);
  }

  Widget _buildMenu(double width, double height) {
    return Focus(
      canRequestFocus: false,
      debugLabel: 'tv-series-menu',
      onKeyEvent: (node, event) {
        if (event is KeyDownEvent &&
            (event.logicalKey == LogicalKeyboardKey.space ||
                event.logicalKey == LogicalKeyboardKey.contextMenu ||
                event.logicalKey == LogicalKeyboardKey.escape)) {
          _closeMenu();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: Container(
        color: const Color(0xF0000000),
        padding: const EdgeInsets.fromLTRB(32, 20, 32, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Text(
                  '连播',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 20),
                Obx(
                  () => _sourceButton(
                    '推荐',
                    TvSeriesSource.recommend,
                    controller.source.value,
                  ),
                ),
                const SizedBox(width: 8),
                Obx(
                  () => _sourceButton(
                    '热门',
                    TvSeriesSource.hot,
                    controller.source.value,
                  ),
                ),
                const Spacer(),
                const Text(
                  '空格 / 返回键 收起',
                  style: TextStyle(color: Colors.white54, fontSize: 12),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 7, child: _buildList()),
                  const SizedBox(width: 28),
                  Expanded(flex: 4, child: _buildInfo()),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Row(
                children: [
                  Obx(
                    () => Text(
                      DurationUtils.formatDuration(player.position.value),
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Obx(
                      () => ProgressBar(
                        progress: player.progress,
                        total: player.duration.value,
                        buffered: player.buffered.value,
                        barHeight: 4,
                        baseBarColor: const Color(0x33FFFFFF),
                        progressBarColor: Theme.of(context).colorScheme.primary,
                        bufferedBarColor: Theme.of(
                          context,
                        ).colorScheme.primary.withValues(alpha: 0.4),
                        thumbColor: Theme.of(context).colorScheme.primary,
                        thumbGlowColor: Theme.of(
                          context,
                        ).colorScheme.primary.withAlpha(80),
                        thumbRadius: 5,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Obx(
                    () => Text(
                      DurationUtils.formatDuration(player.duration.value),
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Focus(
              canRequestFocus: false,
              debugLabel: 'tv-series-actions',
              onKeyEvent: _onMenuActionsKey,
              child: Wrap(
                spacing: 10,
                runSpacing: 10,
                alignment: WrapAlignment.center,
                children: [
                  _button(
                    focusNode: _menuButtons[0],
                    icon: Icons.arrow_upward,
                    label: '上一个',
                    onTap: () => unawaited(_prev()),
                  ),
                  Obx(
                    () {
                      // 订阅进度，让播放/暂停按钮跟着状态刷新。
                      player.position.value;
                      final playing = player.playerStatus.isPlaying;
                      return _button(
                        focusNode: _menuButtons[1],
                        icon: playing
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                        label: playing ? '暂停' : '播放',
                        onTap: () {
                          if (player.videoController != null) {
                            unawaited(player.onDoubleTapCenter());
                          }
                        },
                      );
                    },
                  ),
                  _button(
                    focusNode: _menuButtons[2],
                    icon: Icons.arrow_downward,
                    label: '下一个',
                    onTap: () => unawaited(_next()),
                  ),
                  _button(
                    focusNode: _menuButtons[3],
                    icon: Icons.high_quality_outlined,
                    label: _qualityLabel,
                    onTap: () => unawaited(_showQuality()),
                  ),
                  Obx(
                    () {
                      player.position.value;
                      return _button(
                        focusNode: _menuButtons[4],
                        icon: Icons.speed,
                        label: '${player.playbackSpeed}x',
                        onTap: () => unawaited(_showSpeed()),
                      );
                    },
                  ),
                  Obx(
                    () => _button(
                      focusNode: _menuButtons[5],
                      icon: player.enableShowDanmaku.value
                          ? Icons.subtitles
                          : Icons.subtitles_off,
                      label: player.enableShowDanmaku.value ? '弹幕开' : '弹幕关',
                      onTap: () {
                        player.enableShowDanmaku.toggle();
                      },
                    ),
                  ),
                  _button(
                    focusNode: _menuButtons[6],
                    icon: _autoNext ? Icons.repeat_on : Icons.repeat,
                    label: _autoNext ? '自动连播' : '手动连播',
                    onTap: () => setState(() => _autoNext = !_autoNext),
                  ),
                  Obx(
                    () => _button(
                      focusNode: _menuButtons[7],
                      icon: Icons.aspect_ratio,
                      label: player.videoFit.value.desc,
                      onTap: _cycleFit,
                    ),
                  ),
                  _button(
                    focusNode: _menuButtons[8],
                    icon: Icons.refresh,
                    label: '换一批',
                    onTap: () async {
                      controller.items.clear();
                      await controller.load();
                      if (controller.items.isNotEmpty) {
                        await _play(0);
                      }
                    },
                  ),
                  _button(
                    focusNode: _menuButtons[9],
                    icon: Icons.close,
                    label: '收起',
                    onTap: _closeMenu,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sourceButton(
    String label,
    TvSeriesSource value,
    TvSeriesSource current,
  ) {
    final selected = value == current;
    return TvFocusable(
      onTap: () async {
        if (!selected) {
          await controller.switchSource(value);
          if (controller.items.isNotEmpty) {
            await _play(0);
          }
        }
      },
      borderRadius: BorderRadius.circular(8),
      child: Container(
        height: 38,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: selected
              ? Theme.of(context).colorScheme.primary
              : Colors.white.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(8),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.black : Colors.white,
            fontSize: 14,
            fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
          ),
        ),
      ),
    );
  }

  Widget _buildList() {
    return Obx(() {
      if (controller.loading.value && controller.items.isEmpty) {
        return const Center(
          child: CircularProgressIndicator(),
        );
      }
      if (controller.items.isEmpty) {
        return Center(
          child: Text(
            controller.error.value ?? '暂无视频',
            style: const TextStyle(color: Colors.white54),
          ),
        );
      }
      return ListView.builder(
        itemCount: controller.items.length,
        itemBuilder: (context, index) {
          final item = controller.items[index];
          final selected = index == _currentIndex;
          return Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: TvFocusable(
              onTap: () {
                unawaited(_play(index));
                _closeMenu();
              },
              borderRadius: BorderRadius.circular(8),
              child: Container(
                height: 46,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: selected
                      ? Theme.of(
                          context,
                        ).colorScheme.primary.withValues(alpha: 0.22)
                      : Colors.white.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    SizedBox(
                      width: 28,
                      child: Text(
                        '${index + 1}',
                        style: const TextStyle(
                          color: Colors.white38,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        item.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: selected ? Colors.white : Colors.white70,
                          fontSize: 14,
                          fontWeight: selected
                              ? FontWeight.w600
                              : FontWeight.normal,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      DurationUtils.formatDuration(item.duration),
                      style: const TextStyle(
                        color: Colors.white54,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );
    });
  }

  Widget _buildInfo() {
    return Obx(() {
      if (controller.items.isEmpty) {
        return const SizedBox.shrink();
      }
      final item =
          controller.items[_currentIndex.clamp(
            0,
            controller.items.length - 1,
          )];
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '当前播放',
            style: TextStyle(color: Colors.white54, fontSize: 12),
          ),
          const SizedBox(height: 8),
          Text(
            item.title,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w600,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            item.owner,
            style: const TextStyle(color: Colors.white70, fontSize: 13),
          ),
          if (item.view != null) ...[
            const SizedBox(height: 4),
            Text(
              '${NumUtils.numFormat(item.view)}播放',
              style: const TextStyle(color: Colors.white54, fontSize: 12),
            ),
          ],
          const Spacer(),
          Text(
            '上下键切换视频\n左右键快进快退\nOK 暂停 / 继续',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.35),
              fontSize: 12,
              height: 1.8,
            ),
          ),
        ],
      );
    });
  }

  Widget _button({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    FocusNode? focusNode,
  }) {
    return TvFocusable(
      focusNode: focusNode,
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.1),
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

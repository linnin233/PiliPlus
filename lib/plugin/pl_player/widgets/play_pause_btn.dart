import 'dart:async';

import 'package:PiliPlus/plugin/pl_player/controller.dart';
import 'package:PiliPlus/tv/tv_focus.dart';
import 'package:PiliPlus/tv/tv_mode.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';
import 'package:media_kit/media_kit.dart';

class PlayOrPauseButton extends StatefulWidget {
  final PlPlayerController plPlayerController;

  const PlayOrPauseButton({
    super.key,
    required this.plPlayerController,
  });

  @override
  PlayOrPauseButtonState createState() => PlayOrPauseButtonState();
}

class PlayOrPauseButtonState extends State<PlayOrPauseButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController controller;
  late final StreamSubscription<bool> subscription;
  late Player player;
  final FocusNode _tvFocusNode = FocusNode(debugLabel: 'tv-osd-play');
  Worker? _tvControlsWorker;

  @override
  void initState() {
    super.initState();
    player = widget.plPlayerController.videoPlayerController!;
    controller = AnimationController(
      vsync: this,
      value: player.state.playing ? 1 : 0,
      duration: const Duration(milliseconds: 200),
    );
    subscription = player.stream.playing.listen((playing) {
      if (playing) {
        controller.forward();
      } else {
        controller.reverse();
        _focusOsdWhenVisible();
      }
    });
    if (TvMode.enabled) {
      _tvControlsWorker = ever(
        widget.plPlayerController.showControls,
        (bool visible) {
          if (visible) {
            _focusOsdWhenVisible();
          }
        },
      );
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _focusOsdWhenVisible();
      });
    }
  }

  /// TV 控制条可见时把焦点放到 OSD 的第一个按钮上，方向键才能走进
  /// 控制条；否则左右键会落到播放器的快退/快进逻辑里。
  void _focusOsdWhenVisible() {
    final ctr = widget.plPlayerController;
    if (!TvMode.enabled ||
        !ctr.showControls.value ||
        !ctr.isFullScreen.value ||
        ctr.controlsLock.value) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !widget.plPlayerController.showControls.value) {
        return;
      }
      _tvFocusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _tvControlsWorker?.dispose();
    _tvFocusNode.dispose();
    subscription.cancel();
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final child = SizedBox(
      width: TvMode.enabled ? 64 : 42,
      height: TvMode.enabled ? 56 : 34,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.plPlayerController.onDoubleTapCenter,
        child: Center(
          child: AnimatedIcon(
            semanticLabel: player.state.playing ? '暂停' : '播放',
            progress: controller,
            icon: AnimatedIcons.play_pause,
            color: Colors.white,
            size: TvMode.enabled ? 36 : 20,
          ),
        ),
      ),
    );
    if (!TvMode.enabled) {
      return child;
    }
    return TvFocusable(
      onTap: widget.plPlayerController.onDoubleTapCenter,
      focusNode: _tvFocusNode,
      borderRadius: BorderRadius.circular(12),
      child: child,
    );
  }
}

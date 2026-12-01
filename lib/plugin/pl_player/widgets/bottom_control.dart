import 'package:PiliPlus/common/widgets/progress_bar/audio_video_progress_bar.dart';
import 'package:PiliPlus/common/widgets/progress_bar/segment_progress_bar.dart';
import 'package:PiliPlus/pages/video/controller.dart';
import 'package:PiliPlus/plugin/pl_player/controller.dart';
import 'package:PiliPlus/plugin/pl_player/view/view.dart';
import 'package:PiliPlus/tv/tv_mode.dart';
import 'package:PiliPlus/utils/extension/theme_ext.dart';
import 'package:PiliPlus/utils/feed_back.dart';
import 'package:PiliPlus/utils/platform_utils.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';

class BottomControl extends StatelessWidget {
  const BottomControl({
    super.key,
    required this.maxWidth,
    required this.isFullScreen,
    required this.animCtr,
    required this.controller,
    required this.buildBottomControl,
    required this.videoDetailController,
  });

  final double maxWidth;
  final bool isFullScreen;
  final AnimationController animCtr;
  final PlPlayerController controller;
  final ValueGetter<Widget> buildBottomControl;
  final VideoDetailController videoDetailController;

  void onDragStart(ThumbDragDetails duration) {
    feedBack();
    controller.onSeekStart(duration.seconds);
  }

  void onDragUpdate(ThumbDragDetails duration) {
    if (!controller.isFileSource && controller.showSeekPreview) {
      controller.updatePreviewIndex(duration.seconds);
      if (controller.hoverDx != null) {
        controller.hoverDx = duration.localPosition.dx;
      }
    }
    controller.seekPosition.value = duration.seconds;
  }

  void onSeek(int milliseconds) {
    controller
      ..hoverDx = null
      ..position.value = milliseconds ~/ 1000
      ..onSeekEnd()
      ..seekTo(Duration(milliseconds: milliseconds));
  }

  void _onHover(double dx, int seconds) {
    if (animCtr.isAnimating) return;
    if (controller.isSeeking.rawValue) return;
    controller
      ..hoverDx = dx
      ..seekPosition.value = seconds
      ..updatePreviewIndex(seconds);
  }

  void _onExit() {
    if (controller.isSeeking.rawValue || controller.hoverDx == null) {
      return;
    }
    controller
      ..hidePreview()
      ..hideTaskControls();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = ColorScheme.of(context);
    final bool isTv = TvMode.enabled;
    final primary = colorScheme.isLight
        ? colorScheme.inversePrimary
        : colorScheme.primary;
    final thumbGlowColor = primary.withAlpha(80);
    final bufferedBarColor = primary.withValues(alpha: 0.4);

    final enableHover =
        PlatformUtils.isDesktop &&
        controller.showSeekPreview &&
        !controller.isFileSource;

    void tvBrowse(TraversalDirection direction) {
      // 重置自动隐藏计时，避免用遥控器浏览 OSD 时控制条中途消失。
      controller.controls = true;
      FocusManager.instance.primaryFocus?.focusInDirection(direction);
    }

    Widget wrapTvNavigation(Widget child) {
      if (!isTv) {
        return child;
      }
      // 全屏时页面级 PlayerFocus 会先吞掉方向键，这里把方向键映射为焦点遍历，
      // 让 OSD 内部可以用方向键在按钮间移动、OK/回车触发；非全屏保持默认遍历，
      // 避免把焦点困在底部控制条里。
      return CallbackShortcuts(
        bindings: isFullScreen
            ? <ShortcutActivator, VoidCallback>{
                const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
                    tvBrowse(TraversalDirection.left),
                const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
                    tvBrowse(TraversalDirection.right),
                const SingleActivator(LogicalKeyboardKey.arrowUp): () =>
                    tvBrowse(TraversalDirection.up),
                const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
                    tvBrowse(TraversalDirection.down),
              }
            : const <ShortcutActivator, VoidCallback>{},
        child: child,
      );
    }

    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: isTv ? 36 : 10,
        vertical: isTv ? 20 : 12,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: isTv
                ? const EdgeInsets.fromLTRB(28, 0, 28, 14)
                : const EdgeInsets.fromLTRB(10, 0, 10, 7),
            child: Obx(
              () => Offstage(
                offstage: !controller.showControls.value,
                child: Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.bottomCenter,
                  children: [
                    Obx(
                      () => ProgressBar(
                        progress: controller.progress,
                        buffered: controller.buffered.value,
                        total: controller.duration.value,
                        progressBarColor: primary,
                        baseBarColor: const Color(0x33FFFFFF),
                        bufferedBarColor: bufferedBarColor,
                        thumbColor: primary,
                        thumbGlowColor: thumbGlowColor,
                        barHeight: isTv ? 6.0 : 3.5,
                        thumbRadius: isTv ? 10.0 : 7.0,
                        thumbGlowRadius: isTv ? 30.0 : 25.0,
                        onDragStart: onDragStart,
                        onDragUpdate: onDragUpdate,
                        onSeek: onSeek,
                        onHover: enableHover ? _onHover : null,
                        onExit: enableHover ? _onExit : null,
                      ),
                    ),
                    if (controller.enableBlock &&
                        videoDetailController.segmentProgressList.isNotEmpty)
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: isTv ? 7.5 : 5.25,
                        child: SegmentProgressBar(
                          segments: videoDetailController.segmentProgressList,
                        ),
                      ),
                    if (controller.showViewPoints &&
                        videoDetailController.viewPointList.isNotEmpty &&
                        videoDetailController.showVP.value)
                      Padding(
                        padding: EdgeInsets.only(bottom: isTv ? 11.0 : 8.75),
                        child: ViewPointSegmentProgressBar(
                          segments: videoDetailController.viewPointList,
                          onSeek: PlatformUtils.isDesktop
                              ? controller.seekTo
                              : null,
                        ),
                      ),
                    if (videoDetailController.showDmTrendChart.value)
                      if (videoDetailController.dmTrend.value?.dataOrNull
                          case final list?)
                        buildDmChart(
                          primary,
                          list,
                          videoDetailController,
                          isTv ? 6.5 : 4.5,
                        ),
                  ],
                ),
              ),
            ),
          ),
          Obx(
            () => ExcludeFocus(
              // 非全屏的预览播放器不接收遥控器焦点，避免详情页底部出现
              // 一个看不见、方向键又出不去的 OSD 焦点区。
              excluding:
                  !controller.showControls.value ||
                  (isTv && !isFullScreen),
              child: wrapTvNavigation(buildBottomControl()),
            ),
          ),
        ],
      ),
    );
  }
}

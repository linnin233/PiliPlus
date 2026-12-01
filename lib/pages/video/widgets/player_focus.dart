import 'dart:async';
import 'dart:io' show exit, Platform;
import 'dart:math' as math;

import 'package:PiliPlus/pages/common/common_intro_controller.dart';
import 'package:PiliPlus/pages/video/controller.dart';
import 'package:PiliPlus/pages/video/introduction/ugc/controller.dart';
import 'package:PiliPlus/plugin/pl_player/controller.dart';
import 'package:PiliPlus/tv/tv_focus.dart';
import 'package:PiliPlus/tv/tv_mode.dart';
import 'package:PiliPlus/tv/tv_player_menu.dart';
import 'package:PiliPlus/utils/platform_utils.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:collection/collection.dart';
import 'package:flutter/services.dart'
    show KeyDownEvent, KeyUpEvent, LogicalKeyboardKey, HardwareKeyboard;
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:material_ui/material_ui.dart';

class PlayerFocus extends StatelessWidget {
  const PlayerFocus({
    super.key,
    required this.child,
    required this.plPlayerController,
    this.introController,
    required this.onSendDanmaku,
    this.canPlay,
    this.onSkipSegment,
    this.onRefresh,
    this.videoDetailController,
    this.tvPlayerPage = false,
    this.focusNode,
    this.tvMenuOpen,
    this.onToggleTvMenu,
    this.ignoreSelectUntil,
  });

  final Widget child;
  final PlPlayerController plPlayerController;
  final CommonIntroController? introController;
  final VideoDetailController? videoDetailController;
  final VoidCallback onSendDanmaku;
  final ValueGetter<bool>? canPlay;
  final ValueGetter<bool>? onSkipSegment;
  final VoidCallback? onRefresh;

  /// TV 播放页：画面铺满但不进入全屏状态，控制全部交给悬浮蒙版。
  final bool tvPlayerPage;
  final FocusNode? focusNode;
  final ValueGetter<bool>? tvMenuOpen;
  final VoidCallback? onToggleTvMenu;

  /// 进入播放页时把打开页面的那次 OK 吞掉，避免一进详情就被暂停。
  final DateTime? ignoreSelectUntil;

  static bool _shouldHandle(LogicalKeyboardKey logicalKey) {
    return logicalKey == LogicalKeyboardKey.tab ||
        logicalKey == LogicalKeyboardKey.arrowLeft ||
        logicalKey == LogicalKeyboardKey.arrowRight ||
        logicalKey == LogicalKeyboardKey.arrowUp ||
        logicalKey == LogicalKeyboardKey.arrowDown;
  }

  @override
  Widget build(BuildContext context) {
    return _TvActionFocusReturn(
      fullScreen: isFullScreen,
      child: Focus(
        autofocus: true,
        focusNode: focusNode,
        onKeyEvent: (node, event) {
          final handled = _handleKey(context, event, node);
          if (handled) {
            return KeyEventResult.handled;
          }
          // On TV, DOWN opens the control bar and then moves the focus into
          // it, so the quality / speed / fullscreen buttons can be used.
          if (TvMode.enabled &&
              isFullScreen &&
              event.logicalKey == LogicalKeyboardKey.arrowDown) {
            return KeyEventResult.ignored;
          }
          // On TV the non-fullscreen player must not eat the arrow keys: the
          // focus ring needs them to move between the page controls.
          if (_shouldHandle(event.logicalKey) &&
              !(TvMode.enabled && !isFullScreen)) {
            return KeyEventResult.handled;
          }
          return KeyEventResult.ignored;
        },
        child: child,
      ),
    );
  }

  bool get isFullScreen => plPlayerController.isFullScreen.value;
  bool get hasPlayer => plPlayerController.videoPlayerController != null;

  void _setVolume({required bool isIncrease}) {
    final volume = isIncrease
        ? math.min(
            plPlayerController.maxVolume,
            plPlayerController.volume.value + 0.1,
          )
        : math.max(0.0, plPlayerController.volume.value - 0.1);
    plPlayerController.setVolume(volume);
  }

  void _stepPlaybackSpeed({required bool isIncrease}) {
    final speed = plPlayerController.playbackSpeed;
    final speedList = plPlayerController.speedList;
    final newSpeed = isIncrease
        ? speedList.where((e) => e > speed).minOrNull
        : speedList.where((e) => e < speed).maxOrNull;
    if (newSpeed != null) {
      plPlayerController.setPlaybackSpeed(newSpeed);
    }
    SmartDialog.showToast('${newSpeed ?? speed}x播放');
  }

  void _updateVolume(KeyEvent event, {required bool isIncrease}) {
    if (event is KeyDownEvent) {
      if (hasPlayer) {
        _setVolume(isIncrease: isIncrease);
        plPlayerController
          ..longPressTimer?.cancel()
          ..longPressTimer = Timer.periodic(
            const Duration(milliseconds: 150),
            (_) => _setVolume(isIncrease: isIncrease),
          );
      }
    } else if (event is KeyUpEvent) {
      plPlayerController.cancelLongPressTimer();
    }
  }

  bool _handleKey(BuildContext context, KeyEvent event, FocusNode node) {
    final key = event.logicalKey;

    if (TvMode.enabled) {
      // 蒙版打开时，方向键、OK 和空格都归蒙版自己处理，这里不能再抢。
      if (tvMenuOpen?.call() ?? false) {
        return false;
      }
      // OK / center button on a TV remote. It has to be handled here because
      // Flutter reports KEYCODE_DPAD_CENTER as `select`, not `enter`.
      final isSelect =
          key == LogicalKeyboardKey.select ||
          key == LogicalKeyboardKey.gameButtonA ||
          key == LogicalKeyboardKey.enter ||
          key == LogicalKeyboardKey.numpadEnter;
      final isMediaToggle = key == LogicalKeyboardKey.mediaPlayPause;
      if ((isSelect || isMediaToggle) && event is KeyDownEvent) {
        if (isSelect &&
            ignoreSelectUntil != null &&
            DateTime.now().isBefore(ignoreSelectUntil!)) {
          return true;
        }
        if (node == FocusManager.instance.primaryFocus) {
          if (hasPlayer) {
            unawaited(plPlayerController.onDoubleTapCenter());
            plPlayerController.controls = true;
          } else {
            canPlay?.call();
            plPlayerController.controls = true;
          }
          return true;
        }
      }
      // Space is the TV remote's MENU key: open the player overlay. 部分电视
      // 遥控器会把三横键发成 KEYCODE_MENU，这里一并接住。
      if ((key == LogicalKeyboardKey.space ||
              key == LogicalKeyboardKey.contextMenu) &&
          event is KeyDownEvent) {
        if (onToggleTvMenu != null) {
          onToggleTvMenu!();
          return true;
        }
        final detail = videoDetailController;
        if (detail != null) {
          unawaited(
            showTvPlayerMenu(
              context,
              plPlayerController,
              detail,
              intro: introController,
            ),
          );
          return true;
        }
        return false;
      }
      // 全屏且控制条可见时，方向键只用于在 OSD 按钮之间移动焦点。
      // 不能让左右键同时触发快进/快退，否则用户没法稳定地选择按钮。
      final isArrow =
          key == LogicalKeyboardKey.arrowUp ||
          key == LogicalKeyboardKey.arrowDown ||
          key == LogicalKeyboardKey.arrowLeft ||
          key == LogicalKeyboardKey.arrowRight;
      if (isFullScreen && isArrow && plPlayerController.showControls.value) {
        if (event is KeyDownEvent) {
          plPlayerController.controls = true; // 重置自动隐藏计时
          FocusManager.instance.primaryFocus?.focusInDirection(
            switch (key) {
              LogicalKeyboardKey.arrowUp => TraversalDirection.up,
              LogicalKeyboardKey.arrowDown => TraversalDirection.down,
              LogicalKeyboardKey.arrowLeft => TraversalDirection.left,
              _ => TraversalDirection.right,
            },
          );
        } else if (event is KeyUpEvent) {
          // 控制条是在按下时被唤出的，松键必须在这里收尾：
          // 左侧连退要停，右侧长按倍速要恢复；短按则补一次 ±10 秒 seek。
          final hadTimer = plPlayerController.longPressTimer != null;
          plPlayerController.cancelLongPressTimer();
          if (key == LogicalKeyboardKey.arrowLeft) {
            if (hadTimer || plPlayerController.isSeeking.value) {
              plPlayerController.multiBackwardEnd();
            }
          } else if (key == LogicalKeyboardKey.arrowRight) {
            if (plPlayerController.longPressStatus.value) {
              plPlayerController.setLongPressStatus(false);
            } else if (hadTimer) {
              plPlayerController.onForward(
                plPlayerController.fastForBackwardDuration,
              );
            }
          }
        }
        return true;
      }
      if (tvPlayerPage) {
        // 画面铺满但未进入全屏：上下键唤出蒙版，左右键留给下面的 seek 逻辑。
        if (event is KeyDownEvent &&
            (key == LogicalKeyboardKey.arrowUp ||
                key == LogicalKeyboardKey.arrowDown)) {
          onToggleTvMenu?.call();
          return true;
        }
      } else {
        // Outside fullscreen the D-pad belongs to the page (buttons, tabs,
        // related videos). Only the fullscreen player consumes the arrows.
        if (!isFullScreen &&
            (key == LogicalKeyboardKey.arrowUp ||
                key == LogicalKeyboardKey.arrowDown ||
                key == LogicalKeyboardKey.arrowLeft ||
                key == LogicalKeyboardKey.arrowRight)) {
          return false;
        }
        if (TvMode.enabled &&
            !isFullScreen &&
            event is KeyDownEvent &&
            key == LogicalKeyboardKey.arrowDown &&
            videoDetailController != null) {
          // On TV the detail page's related-video grid wins the normal
          // directional traversal, so put the focus directly on the action
          // row (coin). Arrows then walk like / coin / fav / share.
          TvFocusTargets.videoAction.requestFocus();
          return true;
        }
        if (TvMode.enabled &&
            isFullScreen &&
            event is KeyDownEvent &&
            (key == LogicalKeyboardKey.arrowDown ||
                key == LogicalKeyboardKey.arrowUp)) {
          // 全屏时用上/下键唤出控制条；播放设置菜单走 Space。
          plPlayerController.controls = true;
          return true;
        }
        if (isFullScreen && key == LogicalKeyboardKey.arrowDown) {
          final wasVisible = plPlayerController.showControls.value;
          plPlayerController.controls = true;
          if (event is KeyDownEvent && !wasVisible) {
            // Wait for the OSD to be rebuilt as focusable, then walk into it.
            Future.delayed(const Duration(milliseconds: 150), () {
              if (!context.mounted) {
                return;
              }
              FocusManager.instance.primaryFocus?.focusInDirection(
                TraversalDirection.down,
              );
            });
          }
          return false;
        }
        if (isFullScreen && event is KeyDownEvent) {
          plPlayerController.controls = true;
        }
      }
    }

    final isKeyQ = key == LogicalKeyboardKey.keyQ;
    if (isKeyQ || key == LogicalKeyboardKey.keyR) {
      if (HardwareKeyboard.instance.isMetaPressed) {
        if (isKeyQ && Platform.isMacOS) {
          exit(0);
        }
        return true;
      }
      if (event is KeyDownEvent) {
        if (plPlayerController.isLive) {
          onRefresh?.call();
        } else {
          introController!.onStartTriple();
        }
      } else if (event is KeyUpEvent && !plPlayerController.isLive) {
        introController!.onCancelTriple(isKeyQ);
      }
      return true;
    } else if (event is KeyDownEvent) {
      if (introController?.isTripling ?? false) {
        introController!.onCancelTriple();
      }
    }

    final isArrowUp = key == LogicalKeyboardKey.arrowUp;
    if (isArrowUp || key == LogicalKeyboardKey.arrowDown) {
      if (TvMode.enabled) {
        // TV remote volume is handled by the TV itself / player menu.
        return true;
      }
      _updateVolume(event, isIncrease: isArrowUp);
      return true;
    }

    if (key == .arrowLeft) {
      if (!plPlayerController.isLive) {
        if (event is KeyDownEvent) {
          if (hasPlayer) {
            plPlayerController
              ..hidePreviewIfNeeded()
              ..seekPosition.value = plPlayerController.position.value
              ..longPressTimer?.cancel()
              ..longPressTimer = Timer.periodic(
                const Duration(milliseconds: 500),
                plPlayerController.multiBackwardStart,
              );
          }
        } else if (event is KeyUpEvent) {
          plPlayerController.cancelLongPressTimer();
          if (hasPlayer) {
            plPlayerController.multiBackwardEnd();
          }
        }
      }
      return true;
    }

    if (key == LogicalKeyboardKey.arrowRight) {
      if (!plPlayerController.isLive) {
        if (event is KeyDownEvent) {
          if (hasPlayer && !plPlayerController.longPressStatus.value) {
            plPlayerController
              ..longPressTimer?.cancel()
              ..longPressTimer = Timer(
                const Duration(milliseconds: 500),
                () => plPlayerController
                  ..cancelLongPressTimer()
                  ..setLongPressStatus(true),
              );
          }
        } else if (event is KeyUpEvent) {
          plPlayerController.cancelLongPressTimer();
          if (hasPlayer) {
            if (plPlayerController.longPressStatus.value) {
              plPlayerController.setLongPressStatus(false);
            } else {
              plPlayerController.onForward(
                plPlayerController.fastForBackwardDuration,
              );
            }
          }
        }
      }
      return true;
    }

    if (event is KeyDownEvent) {
      switch (key) {
        case LogicalKeyboardKey.space:
          // TV mode maps Space to the MENU key (player settings), handled
          // above in this method.
          if (TvMode.enabled) {
            return false;
          }
          if (plPlayerController.isLive || canPlay!()) {
            if (hasPlayer) {
              plPlayerController.onDoubleTapCenter();
            }
          }
          return true;

        case LogicalKeyboardKey.keyF:
          final isFullScreen = this.isFullScreen;
          if (isFullScreen && plPlayerController.controlsLock.value) {
            plPlayerController
              ..controlsLock.value = false
              ..showControls.value = false;
          }
          plPlayerController.triggerFullScreen(
            status: !isFullScreen,
            inAppFullScreen: HardwareKeyboard.instance.isShiftPressed,
          );
          return true;

        case LogicalKeyboardKey.keyD:
          final newVal = !plPlayerController.enableShowDanmakuAdaptive.value;
          plPlayerController.enableShowDanmakuAdaptive.value = newVal;
          if (!plPlayerController.tempPlayerConf) {
            GStorage.setting.put(
              plPlayerController.isLive
                  ? SettingBoxKey.enableShowLiveDanmaku
                  : SettingBoxKey.enableShowDanmaku,
              newVal,
            );
          }
          return true;

        case LogicalKeyboardKey.keyP:
          if (PlatformUtils.isDesktop && hasPlayer && !isFullScreen) {
            plPlayerController
              ..toggleDesktopPip()
              ..controlsLock.value = false
              ..showControls.value = false;
          }
          return true;

        case LogicalKeyboardKey.keyM:
          if (hasPlayer) {
            final isMuted = !plPlayerController.isMuted;
            plPlayerController.setVolumeCapped(
              plPlayerController.videoPlayerController,
              isMuted ? 0 : plPlayerController.volume.value,
            );
            plPlayerController.isMuted = isMuted;
            SmartDialog.showToast('${isMuted ? '' : '取消'}静音');
          }
          return true;

        case LogicalKeyboardKey.keyS:
          if (hasPlayer && isFullScreen) {
            plPlayerController.takeScreenshot();
          }
          return true;

        case LogicalKeyboardKey.keyL:
          if (isFullScreen || plPlayerController.isDesktopPip) {
            plPlayerController.onLockControl(
              !plPlayerController.controlsLock.value,
            );
          }
          return true;

        case LogicalKeyboardKey.enter:
          // In TV mode Enter is OK: the player node pauses/plays above, and
          // focused OSD buttons should receive the normal ActivateIntent.
          if (TvMode.enabled) {
            return false;
          }
          if (onSkipSegment?.call() ?? false) {
            return true;
          }
          onSendDanmaku();
          return true;
      }

      if (!plPlayerController.isLive) {
        final isDigit1 = key == LogicalKeyboardKey.digit1;
        if (isDigit1 || key == LogicalKeyboardKey.digit2) {
          if (HardwareKeyboard.instance.isShiftPressed && hasPlayer) {
            final speed = isDigit1 ? 1.0 : 2.0;
            if (speed != plPlayerController.playbackSpeed) {
              plPlayerController.setPlaybackSpeed(speed);
            }
            SmartDialog.showToast('${speed}x播放');
          }
          return true;
        }

        switch (key) {
          case LogicalKeyboardKey.keyW:
            if (HardwareKeyboard.instance.isMetaPressed) {
              return true;
            }
            introController?.actionCoinVideo();
            return true;

          case LogicalKeyboardKey.keyE:
            introController?.actionFavVideo(isQuick: true);
            return true;

          case LogicalKeyboardKey.keyT || LogicalKeyboardKey.keyV:
            introController?.viewLater();
            return true;

          case LogicalKeyboardKey.keyG:
            if (introController case final UgcIntroController ugcCtr) {
              ugcCtr.actionRelationMod(context);
            }
            return true;

          case LogicalKeyboardKey.bracketLeft:
            if (introController case final introController?) {
              if (!introController.prevPlay()) {
                SmartDialog.showToast('已经是第一集了');
              }
            }
            return true;

          case LogicalKeyboardKey.bracketRight:
            if (introController case final introController?) {
              if (!introController.nextPlay()) {
                SmartDialog.showToast('已经是最后一集了');
              }
            }
            return true;

          case LogicalKeyboardKey.comma || LogicalKeyboardKey.period:
            if (hasPlayer && !plPlayerController.longPressStatus.value) {
              _stepPlaybackSpeed(isIncrease: key == LogicalKeyboardKey.period);
            }
            return true;
        }
      }
    }

    return false;
  }
}

class _TvActionFocusReturn extends StatefulWidget {
  const _TvActionFocusReturn({
    required this.fullScreen,
    required this.child,
  });

  final bool fullScreen;
  final Widget child;

  @override
  State<_TvActionFocusReturn> createState() => _TvActionFocusReturnState();
}

class _TvActionFocusReturnState extends State<_TvActionFocusReturn> {
  late bool _wasFullScreen = widget.fullScreen;

  @override
  void didUpdateWidget(covariant _TvActionFocusReturn oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_wasFullScreen && !widget.fullScreen) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          TvFocusTargets.videoAction.requestFocus();
        }
      });
    }
    _wasFullScreen = widget.fullScreen;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

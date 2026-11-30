import 'dart:async';

import 'package:PiliPlus/plugin/pl_player/controller.dart';
import 'package:PiliPlus/tv/tv_focus.dart';
import 'package:PiliPlus/tv/tv_mode.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Wraps the whole app on TV:
///  * forces directional navigation mode,
///  * maps media keys to the current player,
///  * draws the focus ring,
///  * installs the "first key focuses the first item" handler.
class TvAppShell extends StatefulWidget {
  const TvAppShell({super.key, required this.child});

  final Widget child;

  @override
  State<TvAppShell> createState() => _TvAppShellState();
}

class _TvAppShellState extends State<TvAppShell> {
  KeyEventResult _handleMediaKey(KeyEvent event) {
    if (event is! KeyDownEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    final isPlay = key == LogicalKeyboardKey.mediaPlay;
    final isPause = key == LogicalKeyboardKey.mediaPause;
    final isToggle = key == LogicalKeyboardKey.mediaPlayPause;
    if (!isPlay && !isPause && !isToggle) {
      return KeyEventResult.ignored;
    }
    if (isPlay) {
      unawaited(PlPlayerController.playIfExists() ?? Future<void>.value());
    } else if (isPause) {
      unawaited(PlPlayerController.pauseIfExists() ?? Future<void>.value());
    } else {
      final controller = PlPlayerController.instance;
      if (controller != null) {
        unawaited(controller.onDoubleTapCenter());
      } else {
        unawaited(PlPlayerController.playIfExists() ?? Future<void>.value());
      }
    }
    return KeyEventResult.handled;
  }

  @override
  void initState() {
    super.initState();
    if (TvMode.enabled) {
      FocusManager.instance.addEarlyKeyEventHandler(
        TvFocusController.handleEarlyKey,
      );
      TvFocusController.scheduleEnsure();
    }
  }

  @override
  void dispose() {
    if (TvMode.enabled) {
      FocusManager.instance.removeEarlyKeyEventHandler(
        TvFocusController.handleEarlyKey,
      );
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!TvMode.enabled) {
      return widget.child;
    }
    final mediaQuery = MediaQuery.of(context);
    return MediaQuery(
      data: mediaQuery.copyWith(navigationMode: NavigationMode.directional),
      child: Focus(
        canRequestFocus: false,
        skipTraversal: true,
        onKeyEvent: (node, event) => _handleMediaKey(event),
        child: TvFocusRing(child: widget.child),
      ),
    );
  }
}

import 'dart:async';

import 'package:PiliPlus/tv/tv_mode.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Finds the first sensible focus target of the current route and moves the
/// remote focus there. Flutter's own traversal takes over as soon as one
/// widget is focused, but a touch-first app starts with no focus at all - so
/// the first D-pad press would otherwise be swallowed.
abstract final class TvFocusController {
  static Timer? _timer;

  static bool get _hasFocusableLeaf {
    final focus = FocusManager.instance.primaryFocus;
    if (focus == null || focus is FocusScopeNode) {
      return false;
    }
    return _isUsable(focus);
  }

  static Size get _screenSize {
    final view = WidgetsBinding.instance.platformDispatcher.views.first;
    return view.physicalSize / view.devicePixelRatio;
  }

  static bool _isUsable(FocusNode node) {
    final context = node.context;
    if (context == null || !context.mounted || !node.canRequestFocus) {
      return false;
    }
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) {
      return false;
    }
    final renderObject = context.findRenderObject();
    if (renderObject is! RenderBox ||
        !renderObject.attached ||
        !renderObject.hasSize) {
      return false;
    }
    final rect = renderObject.localToGlobal(Offset.zero) & renderObject.size;
    if (rect.width < 2 || rect.height < 2) {
      return false;
    }
    if (!rect.overlaps(Offset.zero & _screenSize)) {
      return false;
    }
    return true;
  }

  /// 0 = main navigation, 1 = tab bar, 2 = everything else. Stable within
  /// each bucket (traversal order is kept).
  static int _priority(FocusNode node) {
    final context = node.context;
    if (context == null) {
      return 3;
    }
    if (context.findAncestorWidgetOfExactType<NavigationBar>() != null ||
        context.findAncestorWidgetOfExactType<BottomNavigationBar>() != null) {
      return 0;
    }
    if (context.findAncestorWidgetOfExactType<Tab>() != null ||
        context.findAncestorWidgetOfExactType<TabBar>() != null) {
      return 1;
    }
    return 2;
  }

  static List<FocusNode> _candidates() {
    final buckets = <int, List<FocusNode>>{};
    for (final node in FocusManager.instance.rootScope.traversalDescendants) {
      if (node is FocusScopeNode || !_isUsable(node)) {
        continue;
      }
      buckets.putIfAbsent(_priority(node), () => <FocusNode>[]).add(node);
    }
    for (var i = 0; i < 4; i++) {
      final bucket = buckets[i];
      if (bucket != null && bucket.isNotEmpty) {
        return bucket;
      }
    }
    return const [];
  }

  /// Moves focus to the first candidate. Returns true when focus changed.
  static bool ensureFocus({bool force = false}) {
    if (!TvMode.enabled) {
      return false;
    }
    if (!force && _hasFocusableLeaf) {
      return false;
    }
    final candidates = _candidates();
    if (candidates.isEmpty) {
      return false;
    }
    final node = candidates.first;
    final context = node.context;
    if (context == null) {
      return false;
    }
    node.requestFocus();
    if (node.hasFocus) {
      unawaited(
        Scrollable.ensureVisible(
          context,
          alignment: 0.5,
          duration: const Duration(milliseconds: 120),
          curve: Curves.easeOut,
        ),
      );
      return true;
    }
    return false;
  }

  /// Called after a route change / first frame. Keeps retrying while the page
  /// is still showing a skeleton or waiting for the network.
  static void scheduleEnsure({int attempts = 8}) {
    if (!TvMode.enabled) {
      return;
    }
    _timer?.cancel();
    var tryCount = 0;
    void tick() {
      if (!TvMode.enabled || tryCount >= attempts) {
        return;
      }
      tryCount++;
      if (ensureFocus()) {
        return;
      }
      if (_hasFocusableLeaf) {
        return;
      }
      _timer = Timer(const Duration(milliseconds: 350), tick);
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _timer = Timer(const Duration(milliseconds: 80), tick);
    });
  }

  /// The first key press on a fresh page only moves the focus ring; the same
  /// key is not applied twice.
  static KeyEventResult handleEarlyKey(KeyEvent event) {
    if (!TvMode.enabled || event is! KeyDownEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    final isNavKey =
        key == LogicalKeyboardKey.select ||
        key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter ||
        key == LogicalKeyboardKey.arrowUp ||
        key == LogicalKeyboardKey.arrowDown ||
        key == LogicalKeyboardKey.arrowLeft ||
        key == LogicalKeyboardKey.arrowRight;
    if (!isNavKey) {
      return KeyEventResult.ignored;
    }
    if (_hasFocusableLeaf) {
      return KeyEventResult.ignored;
    }
    return ensureFocus() ? KeyEventResult.handled : KeyEventResult.ignored;
  }
}

/// Re-focuses the new page after the navigator settles.
class TvRouteObserver extends NavigatorObserver {
  TvRouteObserver();

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPush(route, previousRoute);
    TvFocusController.scheduleEnsure();
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPop(route, previousRoute);
    TvFocusController.scheduleEnsure();
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    super.didReplace(newRoute: newRoute, oldRoute: oldRoute);
    TvFocusController.scheduleEnsure();
  }
}

/// Draws the focus ring around whatever widget currently owns the focus.
/// This gives every existing [InkWell]/[IconButton] a TV style highlight
/// without touching each of them.
class TvFocusRing extends StatefulWidget {
  const TvFocusRing({super.key, required this.child});

  final Widget child;

  @override
  State<TvFocusRing> createState() => _TvFocusRingState();
}

class _TvFocusRingState extends State<TvFocusRing>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final ValueNotifier<int> _tick = ValueNotifier(0);

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((_) => _tick.value++);
    if (TvMode.enabled) {
      _ticker.start();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _tick.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(child: widget.child),
        if (TvMode.enabled)
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: _TvFocusPainter(
                  repaint: _tick,
                  color: ColorScheme.of(context).primary,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _TvFocusPainter extends CustomPainter {
  _TvFocusPainter({required Listenable repaint, required this.color})
    : super(repaint: repaint);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final focus = FocusManager.instance.primaryFocus;
    final context = focus?.context;
    if (focus == null || context == null || !context.mounted) {
      return;
    }
    if (focus.debugLabel?.startsWith('tv-noring') ?? false) {
      return;
    }
    final renderObject = context.findRenderObject();
    if (renderObject is! RenderBox ||
        !renderObject.attached ||
        !renderObject.hasSize) {
      return;
    }
    final rect = renderObject.localToGlobal(Offset.zero) & renderObject.size;
    if (rect.width < 2 || rect.height < 2) {
      return;
    }
    final screen = Offset.zero & size;
    final visible = rect.intersect(screen);
    if (visible.width < 2 || visible.height < 2) {
      return;
    }
    // The player / page level focus node covers the whole screen - a ring
    // would look like a broken border.
    if (rect.width > size.width * 0.85 && rect.height > size.height * 0.85) {
      return;
    }
    final ringRect = rect.inflate(3).intersect(screen.deflate(2));
    if (ringRect.width <= 0 || ringRect.height <= 0) {
      return;
    }
    final rrect = RRect.fromRectAndRadius(
      ringRect,
      const Radius.circular(12),
    );
    canvas
      ..drawRRect(
        rrect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6
          ..color = Colors.black.withValues(alpha: 0.45),
      )
      ..drawRRect(
        rrect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = color,
      );
  }

  @override
  bool shouldRepaint(covariant _TvFocusPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Wraps a touch-only widget (mostly raw [GestureDetector]s) so it can take
/// part in the focus tree on TV. On phones it is a no-op.
class TvFocusTargets {
  static final FocusNode videoAction = FocusNode(
    debugLabel: 'tv-video-action',
  );
}

class TvFocusable extends StatefulWidget {
  const TvFocusable({
    super.key,
    required this.child,
    this.onTap,
    this.focusNode,
    this.autofocus = false,
    this.borderRadius,
  });

  final Widget child;
  final VoidCallback? onTap;
  final FocusNode? focusNode;
  final bool autofocus;
  final BorderRadius? borderRadius;

  @override
  State<TvFocusable> createState() => _TvFocusableState();
}

class _TvFocusableState extends State<TvFocusable> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    if (!TvMode.enabled) {
      return widget.child;
    }
    final radius = widget.borderRadius ?? BorderRadius.circular(8);
    return FocusableActionDetector(
      focusNode: widget.focusNode,
      autofocus: widget.autofocus,
      onShowFocusHighlight: (value) {
        if (_focused != value) {
          setState(() => _focused = value);
        }
      },
      actions: {
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (_) {
            widget.onTap?.call();
            return null;
          },
        ),
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        decoration: BoxDecoration(
          borderRadius: radius,
          border: Border.all(
            color: _focused
                ? ColorScheme.of(context).primary
                : Colors.transparent,
            width: 2,
          ),
        ),
        child: widget.child,
      ),
    );
  }
}

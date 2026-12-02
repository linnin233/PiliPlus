import 'package:PiliPlus/tv/tv_focus.dart';
import 'package:flutter/services.dart' show KeyDownEvent, LogicalKeyboardKey;
import 'package:material_ui/material_ui.dart';

/// newBV 风格的 TV 软键盘：6×6 字母数字网格 + 清除 / 删除 / 搜索。
/// 键盘嵌在搜索页左列，不覆盖热词和历史。
class TvKeyboard extends StatefulWidget {
  const TvKeyboard({
    super.key,
    required this.controller,
    required this.onSubmit,
    this.onChanged,
  });

  final TextEditingController controller;
  final VoidCallback onSubmit;
  final ValueChanged<String>? onChanged;

  @override
  State<TvKeyboard> createState() => _TvKeyboardState();
}

class _TvKeyboardState extends State<TvKeyboard> {
  static const _keys = [
    ['A', 'B', 'C', 'D', 'E', 'F'],
    ['G', 'H', 'I', 'J', 'K', 'L'],
    ['M', 'N', 'O', 'P', 'Q', 'R'],
    ['S', 'T', 'U', 'V', 'W', 'X'],
    ['Y', 'Z', '1', '2', '3', '4'],
    ['5', '6', '7', '8', '9', '0'],
  ];

  final List<FocusNode> _nodes = List.generate(
    39,
    (i) => FocusNode(debugLabel: 'tv-keyboard-$i'),
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _nodes[0].requestFocus();
      }
    });
  }

  @override
  void dispose() {
    for (final node in _nodes) {
      node.dispose();
    }
    super.dispose();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    // 只处理方向键；OK/回车必须继续冒泡给 TvFocusable 的 ActivateIntent。
    if (key != LogicalKeyboardKey.arrowLeft &&
        key != LogicalKeyboardKey.arrowRight &&
        key != LogicalKeyboardKey.arrowUp &&
        key != LogicalKeyboardKey.arrowDown) {
      return KeyEventResult.ignored;
    }
    final current = _nodes.indexWhere((node) => node.hasFocus);
    if (current < 0) {
      return KeyEventResult.ignored;
    }
    int? next;
    if (key == LogicalKeyboardKey.arrowRight) {
      if (current < 36) {
        if (current % 6 < 5) next = current + 1;
      } else if (current < 38) {
        next = current + 1;
      }
    } else if (key == LogicalKeyboardKey.arrowLeft) {
      if (current < 36) {
        if (current % 6 > 0) next = current - 1;
      } else if (current > 36) {
        next = current - 1;
      }
    } else if (key == LogicalKeyboardKey.arrowDown) {
      if (current < 30) {
        next = current + 6;
      } else if (current < 36) {
        next = 36;
      }
    } else if (key == LogicalKeyboardKey.arrowUp) {
      if (current >= 36) {
        next = 30;
      } else if (current >= 6) {
        next = current - 6;
      }
    }
    if (next != null) {
      _nodes[next].requestFocus();
      return KeyEventResult.handled;
    }
    // 向右/向上离开键盘，进入右侧热词或顶部搜索框。
    if (key == LogicalKeyboardKey.arrowRight ||
        key == LogicalKeyboardKey.arrowUp) {
      return KeyEventResult.ignored;
    }
    // 左边和下边到底就停住，避免焦点跳走。
    return KeyEventResult.handled;
  }

  void _insert(String char) {
    final text = widget.controller.text;
    widget.controller
      ..text = text + char
      ..selection = TextSelection.collapsed(
        offset: text.length + char.length,
      );
    widget.onChanged?.call(widget.controller.text);
  }

  void _backspace() {
    final text = widget.controller.text;
    if (text.isEmpty) {
      return;
    }
    widget.controller
      ..text = text.substring(0, text.length - 1)
      ..selection = TextSelection.collapsed(offset: text.length - 1);
    widget.onChanged?.call(widget.controller.text);
  }

  void _onTap(int index) {
    if (index == 36) {
      widget.controller.clear();
      widget.onChanged?.call('');
    } else if (index == 37) {
      _backspace();
    } else if (index == 38) {
      widget.onSubmit();
    } else {
      final key = _keys[index ~/ 6][index % 6];
      _insert(RegExp(r'[A-Z]').hasMatch(key) ? key.toLowerCase() : key);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      canRequestFocus: false,
      onKeyEvent: _onKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var row = 0; row < 6; row++) ...[
            if (row > 0) const SizedBox(height: 6),
            Row(
              children: [
                for (var column = 0; column < 6; column++) ...[
                  if (column > 0) const SizedBox(width: 6),
                  _keyWidget(_keys[row][column], row * 6 + column),
                ],
              ],
            ),
          ],
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(child: _actionWidget('清除', 36)),
              const SizedBox(width: 6),
              Expanded(child: _actionWidget('删除', 37)),
              const SizedBox(width: 6),
              Expanded(child: _actionWidget('搜索', 38, primary: true)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _keyWidget(String label, int index) {
    return TvFocusable(
      focusNode: _nodes[index],
      onTap: () => _onTap(index),
      borderRadius: BorderRadius.circular(6),
      child: Container(
        width: 38,
        height: 38,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          label,
          style: const TextStyle(color: Colors.white, fontSize: 16),
        ),
      ),
    );
  }

  Widget _actionWidget(String label, int index, {bool primary = false}) {
    return TvFocusable(
      focusNode: _nodes[index],
      onTap: () => _onTap(index),
      borderRadius: BorderRadius.circular(6),
      child: Container(
        height: 38,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: primary
              ? Theme.of(context).colorScheme.primary
              : Colors.white.withValues(alpha: 0.09),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: primary ? Colors.black : Colors.white,
            fontSize: 14,
            fontWeight: primary ? FontWeight.w600 : FontWeight.normal,
          ),
        ),
      ),
    );
  }
}

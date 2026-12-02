import 'package:PiliPlus/tv/tv_focus.dart';
import 'package:PiliPlus/tv/tv_mode.dart';
import 'package:flutter/services.dart' show KeyDownEvent, LogicalKeyboardKey;
import 'package:material_ui/material_ui.dart';

/// TV 遥控器字母键盘。方向键移动焦点，OK 输入，退格/返回关闭。
class TvKeyboard extends StatefulWidget {
  const TvKeyboard({
    super.key,
    required this.controller,
    required this.onSubmit,
    required this.onClose,
    this.hintText = '输入内容',
  });

  final TextEditingController controller;
  final VoidCallback onSubmit;
  final VoidCallback onClose;
  final String hintText;

  @override
  State<TvKeyboard> createState() => _TvKeyboardState();
}

class _TvKeyboardState extends State<TvKeyboard> {
  final List<FocusNode> _letterNodes = List.generate(
    36,
    (i) => FocusNode(debugLabel: 'tv-keyboard-key-$i'),
  );
  final List<FocusNode> _actionKeys = List.generate(
    5,
    (i) => FocusNode(debugLabel: 'tv-keyboard-action-$i'),
  );

  KeyEventResult _onKeyboardKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.arrowDown &&
        _letterNodes.sublist(29).any((node) => node.hasFocus)) {
      _actionKeys.first.requestFocus();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowUp &&
        _actionKeys.any((node) => node.hasFocus)) {
      _letterNodes[29].requestFocus();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  KeyEventResult _onActionKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent ||
        (event.logicalKey != LogicalKeyboardKey.arrowLeft &&
            event.logicalKey != LogicalKeyboardKey.arrowRight) ||
        !_actionKeys.any((node) => node.hasFocus)) {
      return KeyEventResult.ignored;
    }
    final current = _actionKeys.indexWhere((node) => node.hasFocus);
    final delta = event.logicalKey == LogicalKeyboardKey.arrowLeft ? -1 : 1;
    final next = current + delta;
    if (next >= 0 && next < _actionKeys.length) {
      _actionKeys[next].requestFocus();
    }
    return KeyEventResult.handled;
  }

  @override
  void initState() {
    super.initState();
    TvMode.backHandler = _handleBack;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _letterNodes[10].requestFocus();
      }
    });
  }

  @override
  void dispose() {
    if (TvMode.backHandler == _handleBack) {
      TvMode.backHandler = null;
    }
    for (final node in _letterNodes) {
      node.dispose();
    }
    for (final node in _actionKeys) {
      node.dispose();
    }
    super.dispose();
  }

  bool _handleBack() {
    widget.onClose();
    return true;
  }

  void _insert(String char) {
    final text = widget.controller.text;
    widget.controller
      ..text = text + char
      ..selection = TextSelection.collapsed(
        offset: text.length + char.length,
      );
    setState(() {});
  }

  void _backspace() {
    final text = widget.controller.text;
    if (text.isEmpty) {
      return;
    }
    final selection = widget.controller.selection;
    final start = selection.isValid ? selection.start : text.length;
    final end = selection.isValid ? selection.end : text.length;
    final next = start < end
        ? text.replaceRange(start, end, '')
        : text.substring(0, text.length - 1);
    widget.controller
      ..text = next
      ..selection = TextSelection.collapsed(
        offset: start < end ? start : next.length,
      );
    setState(() {});
  }

  void _clear() {
    widget.controller.clear();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      canRequestFocus: false,
      debugLabel: 'tv-keyboard',
      onKeyEvent: _onKeyboardKey,
      child: Container(
        color: const Color(0xF5000000),
        padding: const EdgeInsets.fromLTRB(36, 22, 36, 20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Container(
              height: 54,
              padding: const EdgeInsets.symmetric(horizontal: 18),
              alignment: Alignment.centerLeft,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                widget.controller.text.isEmpty
                    ? widget.hintText
                    : widget.controller.text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: widget.controller.text.isEmpty
                      ? Colors.white38
                      : Colors.white,
                  fontSize: 20,
                ),
              ),
            ),
            const SizedBox(height: 12),
            _row('1234567890'.split(''), startIndex: 0),
            _row('qwertyuiop'.split(''), startIndex: 10),
            _row('asdfghjkl'.split(''), startIndex: 20),
            _row('zxcvbnm'.split(''), startIndex: 29),
            _row(['空格', '退格', '清空', '搜索', '关闭'], action: true),
            const SizedBox(height: 4),
            Text(
              '方向键选择 · OK 输入 · 返回键关闭',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.3),
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(
    List<String> keys, {
    bool action = false,
    int startIndex = 0,
  }) {
    final row = Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < keys.length; i++) ...[
          if (i > 0) const SizedBox(width: 6),
          _key(
            keys[i],
            action: action,
            focusNode: action ? _actionKeys[i] : _letterNodes[startIndex + i],
          ),
        ],
      ],
    );
    return Padding(
      padding: const EdgeInsets.only(top: 7),
      child: action
          ? Focus(
              canRequestFocus: false,
              onKeyEvent: _onActionKey,
              child: row,
            )
          : row,
    );
  }

  Widget _key(String label, {bool action = false, FocusNode? focusNode}) {
    final isLetter = label.length == 1 && RegExp(r'[a-zA-Z]').hasMatch(label);
    final text = label;
    final width = switch (label) {
      '空格' => 220.0,
      '搜索' => 130.0,
      '关闭' => 110.0,
      _ => 58.0,
    };
    final isPrimary = label == '搜索';
    return TvFocusable(
      focusNode: focusNode,
      onTap: () {
        switch (label) {
          case '空格':
            _insert(' ');
          case '退格':
            _backspace();
          case '清空':
            _clear();
          case '搜索':
            widget.onSubmit();
          case '关闭':
            widget.onClose();
          default:
            _insert(text);
        }
      },
      borderRadius: BorderRadius.circular(9),
      child: Container(
        width: width,
        height: 50,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isPrimary
              ? Theme.of(context).colorScheme.primary
              : Colors.white.withValues(alpha: action ? 0.09 : 0.12),
          borderRadius: BorderRadius.circular(9),
        ),
        child: Text(
          text,
          style: TextStyle(
            color: isPrimary ? Colors.black : Colors.white,
            fontSize: isLetter ? 20 : 15,
            fontWeight: isPrimary ? FontWeight.w600 : FontWeight.normal,
          ),
        ),
      ),
    );
  }
}

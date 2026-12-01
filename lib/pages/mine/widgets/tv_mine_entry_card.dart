import 'package:PiliPlus/tv/tv_focus.dart';
import 'package:material_ui/material_ui.dart';

/// 我的页 TV 模式的大入口卡片。
///
/// 外层 [TvFocusable] 负责遥控器焦点与 OK/回车激活，内层只用
/// [GestureDetector] 响应触摸，避免出现第二个焦点节点。
class TvMineEntryCard extends StatelessWidget {
  const TvMineEntryCard({
    super.key,
    required this.title,
    required this.icon,
    required this.onTap,
  });

  final String title;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return TvFocusable(
      onTap: onTap,
      borderRadius: const BorderRadius.all(Radius.circular(18)),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 18),
          decoration: BoxDecoration(
            color: colorScheme.surfaceContainerHigh,
            borderRadius: const BorderRadius.all(Radius.circular(18)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: colorScheme.secondaryContainer,
                ),
                child: Icon(
                  icon,
                  size: 30,
                  color: colorScheme.onSecondaryContainer,
                ),
              ),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

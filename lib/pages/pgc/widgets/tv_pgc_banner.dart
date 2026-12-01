import 'package:PiliPlus/common/style.dart';
import 'package:PiliPlus/common/widgets/image/network_img_layer.dart';
import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/models_new/pgc/pgc_index_result/list.dart';
import 'package:PiliPlus/pages/pgc/controller.dart';
import 'package:PiliPlus/utils/page_utils.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';

/// TV 番剧 / 影视页顶部的大横幅。
///
/// 直接复用 [PgcController] 已有的首屏推荐数据（`loadingState` 的第一项），
/// 不额外请求接口；点击横幅走现有的 [PageUtils.viewPgc] 播放入口。
/// 加载中显示同尺寸占位，出错或没有数据时不占位，原列表逻辑不变。
class TvPgcBanner extends StatelessWidget {
  const TvPgcBanner({super.key, required this.controller});

  final PgcController controller;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final state = controller.loadingState.value;
      final list = state.dataOrNull;
      if (list == null || list.isEmpty) {
        return state is Loading
            ? _buildSkeleton(context)
            : const SizedBox.shrink();
      }
      return _buildBanner(context, list.first);
    });
  }

  double _heightOf(BuildContext context, double width) {
    final preferred = width * 0.32;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.4;
    return preferred
        .clamp(160.0, maxHeight < 160.0 ? 160.0 : maxHeight)
        .toDouble();
  }

  Widget _buildBanner(BuildContext context, PgcIndexItem item) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth - 2 * Style.safeSpace;
        final height = _heightOf(context, width);
        return Padding(
          padding: const EdgeInsets.fromLTRB(
            Style.safeSpace,
            10,
            Style.safeSpace,
            4,
          ),
          child: SizedBox(
            height: height,
            width: width,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  NetworkImgLayer(
                    src: item.cover,
                    width: width,
                    height: height,
                    borderRadius: BorderRadius.zero,
                  ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Colors.transparent, Colors.black87],
                        stops: [0.3, 1],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 28,
                    right: 28,
                    bottom: 20,
                    child: _buildContent(theme, colorScheme, item),
                  ),
                  Positioned.fill(
                    child: Material(
                      type: MaterialType.transparency,
                      child: InkWell(
                        onTap: () => PageUtils.viewPgc(seasonId: item.seasonId),
                        child: const SizedBox.expand(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildContent(
    ThemeData theme,
    ColorScheme colorScheme,
    PgcIndexItem item,
  ) {
    final badge = item.badge;
    final subtitle = item.indexShow;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (badge != null && badge.isNotEmpty)
          DecoratedBox(
            decoration: BoxDecoration(
              color: colorScheme.primary,
              borderRadius: BorderRadius.circular(4),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              child: Text(
                badge,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colorScheme.onPrimary,
                ),
              ),
            ),
          ),
        if (badge != null && badge.isNotEmpty) const SizedBox(height: 8),
        Text(
          item.title ?? '',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.headlineSmall?.copyWith(
            color: Colors.white,
            fontWeight: FontWeight.w600,
            shadows: const [Shadow(color: Colors.black54, blurRadius: 8)],
          ),
        ),
        if (subtitle != null && subtitle.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: Colors.white70,
            ),
          ),
        ],
        const SizedBox(height: 14),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: colorScheme.primary,
                borderRadius: BorderRadius.circular(22),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 8,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.play_arrow_rounded,
                      size: 22,
                      color: colorScheme.onPrimary,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '播放',
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: colorScheme.onPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            Text(
              '按确认键播放',
              style: theme.textTheme.labelMedium?.copyWith(
                color: Colors.white70,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildSkeleton(BuildContext context) {
    final color = ColorScheme.of(context).surfaceContainerHighest;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth - 2 * Style.safeSpace;
        final height = _heightOf(context, width);
        return Padding(
          padding: const EdgeInsets.fromLTRB(
            Style.safeSpace,
            10,
            Style.safeSpace,
            4,
          ),
          child: SizedBox(
            height: height,
            width: width,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ),
        );
      },
    );
  }
}

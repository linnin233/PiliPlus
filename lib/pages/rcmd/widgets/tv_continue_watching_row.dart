import 'package:PiliPlus/common/style.dart';
import 'package:PiliPlus/common/widgets/image/network_img_layer.dart';
import 'package:PiliPlus/common/widgets/progress_bar/video_progress_indicator.dart';
import 'package:PiliPlus/common/widgets/route_aware_mixin.dart';
import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/models_new/history/list.dart';
import 'package:PiliPlus/pages/history/widgets/item.dart' show onPushHistory;
import 'package:PiliPlus/pages/rcmd/tv_continue_watching_controller.dart';
import 'package:PiliPlus/utils/duration_utils.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';

/// TV 推荐页顶部的“继续播放”横向行。
///
/// 只在 TvMode.enabled 时由推荐页插入，卡片是普通的 [InkWell]，
/// 焦点移动与回车激活沿用 Flutter 默认的无障碍焦点机制
/// （TV 外壳已把 navigationMode 切到 directional 并绘制焦点环）。
class TvContinueWatchingRow extends StatefulWidget {
  const TvContinueWatchingRow({super.key});

  @override
  State<TvContinueWatchingRow> createState() => _TvContinueWatchingRowState();
}

class _TvContinueWatchingRowState extends State<TvContinueWatchingRow>
    with RouteAware, RouteAwareMixin {
  late final TvContinueWatchingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = Get.put(TvContinueWatchingController());
  }

  @override
  void dispose() {
    Get.delete<TvContinueWatchingController>();
    super.dispose();
  }

  /// 从播放页返回后刷新进度。
  @override
  void didPopNext() {
    _controller.load();
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final state = _controller.state.value;
      final items = state.dataOrNull;
      if (items == null) {
        return state is Loading
            ? _buildSkeleton(context)
            : const SizedBox.shrink();
      }
      if (items.isEmpty) {
        return const SizedBox.shrink();
      }
      return _buildRow(context, items);
    });
  }

  double _cardWidthOf(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return ((width - 2 * Style.safeSpace) / 5.2).clamp(150.0, 300.0).toDouble();
  }

  double _cardHeightOf(BuildContext context, double cardWidth) {
    final textHeight = MediaQuery.textScalerOf(context).scale(72);
    return cardWidth / Style.aspectRatio + textHeight;
  }

  Widget _buildHeader(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 10, 4, 8),
      child: Row(
        children: [
          Text('继续播放', style: theme.textTheme.titleMedium),
          const SizedBox(width: 8),
          Text(
            '最近观看',
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.outline,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRow(BuildContext context, List<HistoryItemModel> items) {
    final cardWidth = _cardWidthOf(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildHeader(context),
        SizedBox(
          height: _cardHeightOf(context, cardWidth),
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.zero,
            itemCount: items.length,
            separatorBuilder: (context, index) =>
                const SizedBox(width: Style.cardSpace),
            itemBuilder: (context, index) => SizedBox(
              width: cardWidth,
              child: _ContinueWatchingCard(
                item: items[index],
                onTap: () => _open(items[index]),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSkeleton(BuildContext context) {
    final cardWidth = _cardWidthOf(context);
    final color = ColorScheme.of(context).surfaceContainerHighest;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildHeader(context),
        SizedBox(
          height: _cardHeightOf(context, cardWidth),
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.zero,
            itemCount: TvContinueWatchingController.maxItems,
            separatorBuilder: (context, index) =>
                const SizedBox(width: Style.cardSpace),
            itemBuilder: (context, index) => DecoratedBox(
              decoration: BoxDecoration(
                color: color,
                borderRadius: Style.mdRadius,
              ),
              child: SizedBox(width: cardWidth),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _open(HistoryItemModel item) async {
    try {
      await onPushHistory(item);
    } catch (_) {
      SmartDialog.showToast('无法打开该视频');
    }
  }
}

class _ContinueWatchingCard extends StatelessWidget {
  const _ContinueWatchingCard({required this.item, required this.onTap});

  final HistoryItemModel item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final progress = item.progress;
    final duration = item.duration;
    final double progressFraction =
        progress != null && progress > 0 && duration != null && duration > 0
        ? (progress / duration).clamp(0.0, 1.0).toDouble()
        : 0;
    final cover = item.cover?.isNotEmpty == true
        ? item.cover
        : (item.covers?.isNotEmpty == true ? item.covers!.first : null);

    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: const RoundedRectangleBorder(borderRadius: Style.mdRadius),
      child: InkWell(
        borderRadius: Style.mdRadius,
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: Style.aspectRatio,
              child: LayoutBuilder(
                builder: (context, constraints) => Stack(
                  fit: StackFit.expand,
                  children: [
                    NetworkImgLayer(
                      src: cover,
                      width: constraints.maxWidth,
                      height: constraints.maxHeight,
                    ),
                    if (progressFraction > 0)
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        child: VideoProgressIndicator(
                          color: colorScheme.primary,
                          backgroundColor: colorScheme.secondaryContainer,
                          progress: progressFraction,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 5, 8, 5),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title ?? '',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _progressText(progress, duration),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colorScheme.outline,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      item.authorName ?? '',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colorScheme.outline,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _progressText(int? progress, int? duration) {
    if (progress == null) {
      return '未观看';
    }
    if (progress == -1) {
      return '已看完';
    }
    if (duration != null && duration > 0) {
      return '${DurationUtils.formatDuration(progress)} / ${DurationUtils.formatDuration(duration)}';
    }
    return DurationUtils.formatDuration(progress);
  }
}

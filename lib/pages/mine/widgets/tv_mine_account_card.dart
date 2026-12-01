import 'package:PiliPlus/common/assets.dart';
import 'package:PiliPlus/common/widgets/image/network_img_layer.dart';
import 'package:PiliPlus/models/common/image_type.dart';
import 'package:PiliPlus/models/user/info.dart';
import 'package:PiliPlus/models/user/stat.dart';
import 'package:PiliPlus/tv/tv_focus.dart';
import 'package:PiliPlus/utils/bili_utils.dart';
import 'package:PiliPlus/utils/extension/num_ext.dart';
import 'package:PiliPlus/utils/extension/theme_ext.dart';
import 'package:flutter_svg/svg.dart';
import 'package:material_ui/material_ui.dart';

/// 我的页 TV 模式的账号卡：头像、昵称、等级、硬币/经验与大会员角标。
///
/// 整卡聚焦，回车进入个人空间；未登录时进入登录页（由 `onTap` 决定）。
class TvMineAccountCard extends StatelessWidget {
  const TvMineAccountCard({
    super.key,
    required this.userInfo,
    required this.userStat,
    required this.onTap,
    required this.onLongPress,
  });

  final UserInfoData userInfo;
  final UserStat userStat;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final levelInfo = userInfo.levelInfo;
    final hasLevel = levelInfo != null;
    final isVip = (userInfo.vipStatus ?? 0) > 0;
    final isLogin = userInfo.mid != null;
    final labelStyle = theme.textTheme.labelMedium?.copyWith(
      color: colorScheme.outline,
    );
    final valueStyle = theme.textTheme.labelLarge?.copyWith(
      fontWeight: FontWeight.bold,
      color: colorScheme.secondary,
    );
    return TvFocusable(
      onTap: onTap,
      borderRadius: const BorderRadius.all(Radius.circular(20)),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        onLongPress: () {
          Feedback.forLongPress(context);
          onLongPress();
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 22),
          decoration: BoxDecoration(
            borderRadius: const BorderRadius.all(Radius.circular(20)),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                colorScheme.secondaryContainer.withValues(alpha: 0.55),
                colorScheme.secondaryContainer.withValues(alpha: 0.15),
              ],
            ),
          ),
          child: Row(
            children: [
              _buildAvatar(context, isVip),
              const SizedBox(width: 24),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            userInfo.uname ?? '点击登录',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.headlineSmall?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: isVip && userInfo.vipType == 2
                                  ? colorScheme.vipColor
                                  : null,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        BiliUtils.levelPicture(
                          levelInfo?.currentLevel ?? 0,
                          isSeniorMember: userInfo.isSeniorMember == 1,
                          height: 14,
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text.rich(
                      TextSpan(
                        children: [
                          if (isLogin) ...[
                            TextSpan(text: '动态 ', style: labelStyle),
                            TextSpan(
                              text: userStat.dynamicCount?.toString() ?? '-',
                              style: valueStyle,
                            ),
                            TextSpan(text: '    关注 ', style: labelStyle),
                            TextSpan(
                              text: userStat.following?.toString() ?? '-',
                              style: valueStyle,
                            ),
                            TextSpan(text: '    粉丝 ', style: labelStyle),
                            TextSpan(
                              text: userStat.follower?.toString() ?? '-',
                              style: valueStyle,
                            ),
                            TextSpan(text: '    ', style: labelStyle),
                          ],
                          TextSpan(text: '硬币 ', style: labelStyle),
                          TextSpan(
                            text: userInfo.money?.toString() ?? '-',
                            style: valueStyle,
                          ),
                          TextSpan(text: '    经验 ', style: labelStyle),
                          TextSpan(
                            text: levelInfo?.currentExp?.toString() ?? '-',
                            style: valueStyle,
                          ),
                          TextSpan(
                            text: '/${levelInfo?.nextExp ?? '-'}',
                            style: labelStyle,
                          ),
                        ],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 12),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 420),
                      child: LinearProgressIndicator(
                        minHeight: 3,
                        value: hasLevel
                            ? levelInfo.currentExp! / levelInfo.nextExp!
                            : 0,
                        backgroundColor: colorScheme.outline.withValues(
                          alpha: 0.4,
                        ),
                        valueColor: AlwaysStoppedAnimation<Color>(
                          colorScheme.secondary,
                        ),
                        stopIndicatorColor: Colors.transparent,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Icon(
                Icons.chevron_right_rounded,
                size: 36,
                color: colorScheme.outline,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAvatar(BuildContext context, bool isVip) {
    const size = 96.0;
    final face = userInfo.face;
    if (face == null || face.isEmpty) {
      return ClipOval(
        child: Image.asset(
          Assets.avatarPlaceHolder,
          width: size,
          height: size,
          cacheHeight: size.cacheSize(context),
          semanticLabel: '默认头像',
        ),
      );
    }
    return Stack(
      clipBehavior: Clip.none,
      children: [
        NetworkImgLayer(
          src: face,
          type: ImageType.avatar,
          width: size,
          height: size,
        ),
        if (isVip)
          Positioned(
            right: -2,
            bottom: -3,
            child: SvgPicture.asset(
              Assets.vipIcon,
              height: 26,
              semanticsLabel: '大会员',
            ),
          ),
      ],
    );
  }
}

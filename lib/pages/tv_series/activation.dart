import 'package:get/get.dart';

/// 连播页是否处于选中状态。放在独立文件里，避免导航枚举和页面互相 import。
abstract final class TvSeriesActivation {
  static final RxBool active = false.obs;
  static final RxBool exitRequested = false.obs;
}

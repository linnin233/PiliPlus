import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/http/user.dart';
import 'package:PiliPlus/models_new/history/data.dart';
import 'package:PiliPlus/models_new/history/list.dart';
import 'package:PiliPlus/utils/accounts.dart';
import 'package:get/get.dart';

/// TV 推荐页“继续播放”行的数据源。
///
/// 复用观看历史接口 [UserHttp.historyList]，取最近的 [fetchSize] 条记录，
/// 过滤掉直播、专栏和已看完的视频后最多保留 [maxItems] 条。
class TvContinueWatchingController extends GetxController {
  static const int maxItems = 5;
  static const int fetchSize = 20;

  final Rx<LoadingState<List<HistoryItemModel>>> state =
      LoadingState<List<HistoryItemModel>>.loading().obs;

  bool _loading = false;

  @override
  void onInit() {
    super.onInit();
    load();
  }

  /// 重新拉取历史记录。
  ///
  /// 失败时保留上一次成功的结果；首次就失败则整行隐藏，不影响推荐列表。
  Future<void> load() async {
    if (_loading) {
      return;
    }
    _loading = true;
    try {
      if (!Accounts.history.isLogin) {
        state.value = Success(const <HistoryItemModel>[]);
        return;
      }
      final res = await UserHttp.historyList(type: 'all', ps: fetchSize);
      if (res case Success(:final response)) {
        state.value = Success(_pick(response));
      } else if (state.value is Loading) {
        state.value = res is Error ? res : const Error('观看历史加载失败');
      }
    } catch (_) {
      if (state.value is Loading) {
        state.value = const Error('观看历史加载失败');
      }
    } finally {
      _loading = false;
    }
  }

  List<HistoryItemModel> _pick(HistoryData data) {
    final list = data.list;
    if (list == null || list.isEmpty) {
      return const <HistoryItemModel>[];
    }
    final result = <HistoryItemModel>[];
    for (final item in list) {
      if (!_canResume(item)) {
        continue;
      }
      result.add(item);
      if (result.length == maxItems) {
        break;
      }
    }
    return result;
  }

  bool _canResume(HistoryItemModel item) {
    final history = item.history;
    final business = history.business;
    // 直播、专栏不是“继续播放”的对象
    if (business == 'live' || business?.contains('article') == true) {
      return false;
    }
    // 已看完（progress == -1）的记录没有可续播的进度
    if (item.progress == -1) {
      return false;
    }
    if (business == 'pgc') {
      return history.epid != null;
    }
    if (business == 'cheese') {
      return history.oid != null && item.uri?.isNotEmpty == true;
    }
    return history.oid != null;
  }
}

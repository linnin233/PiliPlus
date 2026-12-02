import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/http/video.dart';
import 'package:PiliPlus/models/model_hot_video_item.dart';
import 'package:PiliPlus/models/model_rec_video_item.dart';
import 'package:get/get.dart';

enum TvSeriesSource {
  recommend('推荐'),
  hot('热门');

  const TvSeriesSource(this.label);

  final String label;
}

class TvSeriesItem {
  const TvSeriesItem({
    required this.bvid,
    required this.title,
    required this.owner,
    this.aid,
    this.cid,
    this.cover,
    this.duration = 0,
    this.view,
    this.desc,
  });

  final String bvid;
  final String title;
  final String owner;
  final int? aid;
  final int? cid;
  final String? cover;
  final int duration;
  final int? view;
  final String? desc;

  factory TvSeriesItem.fromRcmd(RcmdVideoItemModel item) {
    return TvSeriesItem(
      bvid: item.bvid ?? '',
      aid: item.aid,
      cid: item.cid,
      title: item.title,
      owner: item.owner.name ?? '',
      cover: item.cover,
      duration: item.duration,
      view: item.stat.view,
      desc: item.desc,
    );
  }

  factory TvSeriesItem.fromHot(HotVideoItemModel item) {
    return TvSeriesItem(
      bvid: item.bvid ?? '',
      aid: item.aid,
      cid: item.cid,
      title: item.title,
      owner: item.owner.name ?? '',
      cover: item.cover,
      duration: item.duration,
      view: item.stat.view,
      desc: item.desc,
    );
  }
}

class TvSeriesController extends GetxController {
  static const pageSize = 20;

  final source = TvSeriesSource.recommend.obs;
  final items = <TvSeriesItem>[].obs;
  final loading = false.obs;
  final error = RxnString();

  int _page = 0;
  bool _exhausted = false;

  Future<void> switchSource(TvSeriesSource value) async {
    if (source.value == value) {
      return;
    }
    source.value = value;
    items.clear();
    _page = 0;
    _exhausted = false;
    error.value = null;
    await load();
  }

  Future<void> load({bool reset = false}) async {
    if (loading.value || (!reset && _exhausted)) {
      return;
    }
    loading.value = true;
    error.value = null;
    try {
      if (source.value == TvSeriesSource.recommend) {
        final res = await VideoHttp.rcmdVideoList(
          ps: pageSize,
          freshIdx: _page,
          desktop: true,
        );
        if (res case Success(:final response)) {
          items.addAll(response.map(TvSeriesItem.fromRcmd));
          _page++;
          _exhausted = response.isEmpty;
        } else if (res case Error(:final errMsg)) {
          error.value = errMsg;
        }
      } else {
        final res = await VideoHttp.hotVideoList(
          pn: _page + 1,
          ps: pageSize,
        );
        if (res case Success(:final response)) {
          items.addAll(response.map(TvSeriesItem.fromHot));
          _page++;
          _exhausted = response.isEmpty;
        } else if (res case Error(:final errMsg)) {
          error.value = errMsg;
        }
      }
    } finally {
      loading.value = false;
    }
  }
}

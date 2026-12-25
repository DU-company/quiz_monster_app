import 'package:flutter/widgets.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:quiz_monster/ui/ad/banner_ad_view_model.dart';

class FakeBannerSdk {
  FakeBannerSdk({this.sizeFor});

  final Future<AdSize?> Function(int)? sizeFor;
  final ads = <FakeBanner>[];
  final largeRequests = <bool>[];

  BannerAdSdk get sdk => (
    sizeFor: (width, {required large}) async {
      largeRequests.add(large);
      if (sizeFor != null) return sizeFor!(width);
      return AdSize(width: width, height: width >= 600 ? 90 : 50);
    },
    create: (size, listener) {
      final ad = FakeBanner(size, listener);
      ads.add(ad);
      return ad;
    },
  );

  Widget widget(BannerAd ad) => SizedBox(key: ObjectKey(ad));
}

class _LoadError extends LoadAdError {
  _LoadError() : super(3, 'test', 'private', null);
}

class FakeBanner extends BannerAd {
  FakeBanner(AdSize size, BannerAdListener listener)
    : super(
        size: size,
        listener: listener,
        adUnitId: 'test',
        request: const AdRequest(),
      );

  int loads = 0;
  int disposals = 0;
  @override
  Future<void> load() async {
    loads++;
  }

  @override
  Future<void> dispose() async {
    disposals++;
  }

  void loaded() => listener.onAdLoaded!(this);
  void fail() => listener.onAdFailedToLoad!(this, _LoadError());
  void impression() => listener.onAdImpression!(this);
  void paid() => listener.onPaidEvent!(
    this,
    42.5,
    PrecisionType.estimated,
    'USD',
  );
}

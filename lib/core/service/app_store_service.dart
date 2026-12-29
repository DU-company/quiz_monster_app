import 'dart:ui';

import 'package:clock/clock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:in_app_review/in_app_review.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

final appStoreServiceProvider = Provider((ref) => AppStoreService());

class AppStoreService {
  AppStoreService({InAppReview? review})
    : _review = review ?? InAppReview.instance;

  final InAppReview _review;

  static const downloadUrl =
      'https://quiz-monster-admin.vercel.app/download';
  static const _minimumRounds = 5;
  static const _cooldown = Duration(days: 120);
  static const _roundsKey = 'review.completedRounds';
  static const _versionKey = 'review.lastVersion';
  static const _timeKey = 'review.lastRequestMs';

  Future<void> share(Rect origin) async {
    await SharePlus.instance.share(
      ShareParams(
        uri: Uri.parse(downloadUrl),
        sharePositionOrigin: origin,
      ),
    );
  }

  Future<void> openListing() =>
      _review.openStoreListing(appStoreId: '6741863450');

  // 결과를 즉시 닫아도 완료 횟수는 유지한다. 조건을 만족한 뒤에는 더 쓰지 않는다.
  Future<bool> recordResult() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final count = prefs.getInt(_roundsKey) ?? 0;
      if (count >= _minimumRounds) return true;
      final saved = await prefs.setInt(_roundsKey, count + 1);
      return saved && count + 1 >= _minimumRounds;
    } catch (_) {
      return false;
    }
  }

  Future<void> requestIfEligible(
    bool Function() stillOnResult,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if ((prefs.getInt(_roundsKey) ?? 0) < _minimumRounds) return;
      final last = prefs.getInt(_timeKey);
      final now = clock.now().millisecondsSinceEpoch;
      if (last != null && now - last < _cooldown.inMilliseconds) {
        return;
      }
      final version = (await PackageInfo.fromPlatform()).version;
      if (version.isEmpty ||
          prefs.getString(_versionKey) == version) {
        return;
      }
      if (!stillOnResult() ||
          !await _review.isAvailable() ||
          !stillOnResult()) {
        return;
      }

      // OS는 실제 노출 및 작성 여부를 알려주지 않으므로 요청 자체를 기록한다.
      final request = _review.requestReview();
      await Future.wait([
        request,
        prefs.setString(_versionKey, version),
        prefs.setInt(_timeKey, now),
      ]);
    } catch (_) {
      // 스토어가 없는 기기에서도 퀴즈 진행은 그대로 유지한다.
    }
  }
}

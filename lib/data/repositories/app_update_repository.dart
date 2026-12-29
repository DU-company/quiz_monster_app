import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:quiz_monster/core/exception/custom_exception.dart';
import 'package:quiz_monster/data/data_sources/app_version_data_source.dart';
import 'package:quiz_monster/data/models/app_update.dart';

final appUpdateRepositoryProvider = Provider(
  (ref) =>
      AppUpdateRepository(ref.read(appVersionDataSourceProvider)),
);

class AppUpdateRepository {
  final AppVersionDataSource _source;

  AppUpdateRepository(this._source);

  Future<AppUpdate?> check(AppMarket market) async {
    try {
      final info = await PackageInfo.fromPlatform();
      final policy = await _source.fetch(market.name);
      return policy == null
          ? null
          : AppUpdate.evaluate(info.version, policy);
    } catch (_) {
      throw CustomException('업데이트 정보를 확인하지 못했어요.');
    }
  }
}

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/core/service/supabase_provider.dart';
import 'package:quiz_monster/data/entities/app_version_entity.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final appVersionDataSourceProvider = Provider(
  (ref) => AppVersionDataSource(ref.read(supabaseProvider)),
);

class AppVersionDataSource {
  final SupabaseClient _client;

  AppVersionDataSource(this._client);

  Future<AppVersionEntity?> fetch(String platform) async {
    final row = await _client
        .from('app_version')
        .select(
          'min_version,latest_version,required_title,'
          'required_message,optional_title,optional_message',
        )
        .eq('platform', platform)
        .maybeSingle();
    return row == null ? null : AppVersionEntity.fromJson(row);
  }
}

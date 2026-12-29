import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

const privacyPolicyUrl =
    'https://quiz-monster-admin.vercel.app/privacy';

final openPrivacyPolicyProvider = Provider(
  (ref) =>
      (Uri uri) =>
          launchUrl(uri, mode: LaunchMode.externalApplication),
);

const developerEmail = 'du0788754@gmail.com';

final appVersionProvider = FutureProvider.autoDispose<String>((
  ref,
) async {
  final info = await PackageInfo.fromPlatform();
  return info.version;
});

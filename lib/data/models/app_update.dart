import 'package:pub_semver/pub_semver.dart';
import 'package:quiz_monster/data/entities/app_version_entity.dart';

enum AppMarket {
  android(
    'https://play.google.com/store/apps/details?id=com.du.quiz_monster',
  ),
  ios('https://apps.apple.com/app/id6741863450');

  const AppMarket(this.url);
  final String url;
}

class AppUpdate {
  final String latest;
  final bool mandatory;
  final String title;
  final String message;

  const AppUpdate._({
    required this.latest,
    required this.mandatory,
    required this.title,
    required this.message,
  });

  static AppUpdate? evaluate(
    String current,
    AppVersionEntity policy,
  ) {
    final installed = Version.parse(current);
    final minimum = Version.parse(policy.minimum);
    final latest = Version.parse(policy.latest);
    if (minimum > latest) {
      throw const FormatException('최소 지원 버전이 최신 버전보다 높습니다.');
    }
    if (installed >= latest) return null;

    final mandatory = installed < minimum;
    final title =
        (mandatory ? policy.requiredTitle : policy.optionalTitle)
            ?.trim();
    final message =
        (mandatory ? policy.requiredMessage : policy.optionalMessage)
            ?.trim();
    return AppUpdate._(
      latest: policy.latest,
      mandatory: mandatory,
      title: title != null && title.isNotEmpty
          ? title
          : mandatory
          ? '업데이트가 필요해요!'
          : '새로운 퀴즈가 추가됐어요!',
      message: message != null && message.isNotEmpty
          ? message
          : '업데이트 얼마 안 걸려요.\n한 30초? 아마도요.',
    );
  }
}

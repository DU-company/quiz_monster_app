class AppVersionEntity {
  final String minimum;
  final String latest;
  final String? requiredTitle;
  final String? requiredMessage;
  final String? optionalTitle;
  final String? optionalMessage;

  AppVersionEntity.fromJson(Map<String, dynamic> json)
    : minimum = json['min_version'] as String,
      latest = json['latest_version'] as String,
      requiredTitle = json['required_title'] as String?,
      requiredMessage = json['required_message'] as String?,
      optionalTitle = json['optional_title'] as String?,
      optionalMessage = json['optional_message'] as String?;
}

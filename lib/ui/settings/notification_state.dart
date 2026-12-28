import 'package:firebase_messaging/firebase_messaging.dart';

enum NotificationSync {
  idle,
  pending,
  synced,
  unavailable,
  failed,
  authFailed,
  conflict,
  tokenConflict,
}

class NotificationState {
  final bool ready;
  final bool enabled;
  final bool busy;
  final AuthorizationStatus permission;
  final NotificationSync sync;
  final RemoteMessage? foregroundMessage;

  const NotificationState({
    this.ready = false,
    this.enabled = false,
    this.busy = false,
    this.permission = AuthorizationStatus.notDetermined,
    this.sync = NotificationSync.idle,
    this.foregroundMessage,
  });

  bool get permitted =>
      permission == AuthorizationStatus.authorized ||
      permission == AuthorizationStatus.provisional;

  bool get switchValue => enabled && permitted;

  // 다른 설치와 토큰이 겹치면 사용자가 스위치를 다시 켤 때만 재등록한다.
  bool get needsRegistration =>
      switchValue && sync == NotificationSync.tokenConflict;

  String? get changeError => switch (sync) {
    NotificationSync.idle || NotificationSync.synced => null,
    NotificationSync.authFailed => '알림 등록 정보를 확인하지 못했습니다.',
    NotificationSync.tokenConflict => '알림 등록에 실패했습니다. 다시 켜 주세요.',
    NotificationSync.conflict => '다른 설정이 먼저 반영됐습니다. 다시 선택해 주세요.',
    NotificationSync.failed ||
    NotificationSync.unavailable ||
    NotificationSync.pending => '알림 설정 동기화에 실패했습니다. 연결을 확인해 주세요.',
  };

  NotificationState copyWith({
    bool? ready,
    bool? enabled,
    bool? busy,
    AuthorizationStatus? permission,
    NotificationSync? sync,
    RemoteMessage? foregroundMessage,
  }) {
    return NotificationState(
      ready: ready ?? this.ready,
      enabled: enabled ?? this.enabled,
      busy: busy ?? this.busy,
      permission: permission ?? this.permission,
      sync: sync ?? this.sync,
      foregroundMessage: foregroundMessage ?? this.foregroundMessage,
    );
  }
}

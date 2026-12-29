import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:permission_handler/permission_handler.dart'
    as permissions;
import 'package:quiz_monster/core/service/app_store_service.dart';
import 'package:quiz_monster/core/theme/responsive/layout.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';
import 'package:quiz_monster/core/utils/data_utils.dart';
import 'package:quiz_monster/ui/common/layout/default_layout.dart';
import 'package:quiz_monster/ui/common/widgets/dialog/base_confirm_dialog.dart';
import 'package:quiz_monster/ui/common/widgets/section_app_bar.dart';
import 'package:quiz_monster/ui/settings/notification_state.dart';
import 'package:quiz_monster/ui/settings/notification_view_model.dart';
import 'package:quiz_monster/ui/settings/settings_view_model.dart';

class SettingsScreen extends ConsumerWidget {
  static const routeName = 'settings';

  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeServiceProvider);
    final version = ref.watch(appVersionProvider);
    final notifications = ref.watch(notificationViewModelProvider);

    final canChange =
        notifications.switchValue ||
        (!notifications.busy &&
            (notifications.ready ||
                notifications.sync != NotificationSync.idle));
    final divider = Divider(height: 1, color: theme.color.divider);

    final settings = ListTileTheme.merge(
      minTileHeight: theme.layout.settingsRowHeight,
      minLeadingWidth: 24,
      horizontalTitleGap: 15,
      contentPadding: EdgeInsets.zero,
      iconColor: theme.color.ink,
      textColor: theme.color.ink,
      titleTextStyle: theme.typo.quizTitle.copyWith(fontSize: 17),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MergeSemantics(
            child: ListTile(
              leading: const Icon(Icons.notifications_none_rounded),
              title: const Text('알림 허용'),
              trailing: Switch.adaptive(
                activeTrackColor: theme.color.primary,
                value:
                    notifications.switchValue &&
                    !notifications.needsRegistration,
                onChanged: canChange
                    ? (enabled) =>
                          _setNotifications(context, ref, enabled)
                    : null,
              ),
            ),
          ),
          divider,
          Builder(
            builder: (tileContext) => ListTile(
              leading: const Icon(Icons.share_outlined),
              title: const Text('친구에게 공유하기'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => _share(tileContext, ref),
            ),
          ),
          divider,
          ListTile(
            leading: const Icon(Icons.star_outline_rounded),
            title: const Text('리뷰 작성하기'),
            trailing: const Icon(Icons.open_in_new_rounded, size: 20),
            onTap: () => _openListing(context, ref),
          ),
          divider,
          Semantics(
            onTapHint: '문의 이메일 주소 복사',
            child: ListTile(
              leading: const Icon(Icons.mail_outline_rounded),
              title: const Text('문의사항'),
              subtitle: Text(
                developerEmail,
                style: theme.typo.quizSubtitle,
              ),
              onTap: () => _copyEmail(context),
            ),
          ),
          divider,
          ListTile(
            leading: const Icon(Icons.privacy_tip_outlined),
            title: const Text('개인정보 처리방침'),
            trailing: const Icon(Icons.open_in_new_rounded, size: 20),
            onTap: () async {
              try {
                if (await ref.read(openPrivacyPolicyProvider)(
                  Uri.parse(privacyPolicyUrl),
                )) {
                  return;
                }
              } on Exception {
                // 브라우저 실행 실패와 예외는 같은 메시지로 안내한다.
              }
              if (context.mounted) {
                DataUtils.showToast(msg: '개인정보 처리방침을 열지 못했어요.');
              }
            },
          ),
          divider,
          ListTile(
            leading: const Icon(Icons.info_outline_rounded),
            title: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: theme.layout.gap,
              children: [
                const Text('앱 버전'),
                Text(
                  version.when(
                    data: (value) => value,
                    loading: () => '확인 중...',
                    error: (_, _) => '버전 정보를 불러오지 못했어요.',
                  ),
                  style: theme.typo.quizSubtitle,
                ),
              ],
            ),
            trailing: version.hasError
                ? IconButton(
                    tooltip: '버전 다시 확인',
                    icon: const Icon(Icons.refresh),
                    onPressed: () =>
                        ref.invalidate(appVersionProvider),
                  )
                : null,
          ),
          divider,
        ],
      ),
    );

    return DefaultLayout(
      backgroundColor: theme.color.canvas,
      needPadding: false,
      appBar: sectionAppBar(context, theme, '환경설정'),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: context.isTabletLandscape
                ? 660
                : double.infinity,
          ),
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: theme.layout.pagePadding,
                    vertical: 8,
                  ),
                  child: settings,
                ),
              ),
              SliverFillRemaining(
                hasScrollBody: false,
                child: Align(
                  alignment: const Alignment(0, 0.5),
                  child: Padding(
                    padding: EdgeInsets.all(theme.layout.pagePadding),
                    child: ExcludeSemantics(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SvgPicture.asset(
                            'assets/img/eyes2.svg',
                            width: 60,
                          ),
                          const SizedBox(height: 7),
                          Text(
                            'QUIZ MONSTER',
                            textAlign: TextAlign.center,
                            style: theme.typo.number.copyWith(
                              fontSize: 14,
                              letterSpacing: -0.6,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _setNotifications(
    BuildContext context,
    WidgetRef ref,
    bool enabled,
  ) async {
    final notifier = ref.read(notificationViewModelProvider.notifier);
    var current = ref.read(notificationViewModelProvider);
    if (!current.ready) {
      await notifier.refresh();
      if (!context.mounted) return;
      current = ref.read(notificationViewModelProvider);
      if (!current.ready || current.switchValue == enabled) {
        _showChangeError(context, current);
        return;
      }
    }
    if (enabled && current.needsRegistration) {
      await notifier.renewToken();
      if (context.mounted) {
        _showChangeError(
          context,
          ref.read(notificationViewModelProvider),
        );
      }
      return;
    }
    if (!enabled ||
        current.permission != AuthorizationStatus.denied) {
      await notifier.setEnabled(enabled);
      if (!context.mounted) return;
      current = ref.read(notificationViewModelProvider);
      if (current.enabled != enabled || current.busy) return;
      if (!enabled ||
          current.permission != AuthorizationStatus.denied) {
        _showChangeError(context, current);
        return;
      }
    }

    if (ModalRoute.isCurrentOf(context) != true) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => BaseConfirmDialog(
        title: '알림 권한이 필요해요',
        content: '기기 설정에서 퀴즈몬스터의 알림을 허용해 주세요.\n앱 설정으로 이동할까요?',
        confirmLabel: '설정 열기',
        onTapConfirm: () => Navigator.of(dialogContext).pop(true),
        cancelLabel: '취소',
        onTapCancel: () => Navigator.of(dialogContext).pop(false),
      ),
    );
    if (confirmed != true || !context.mounted) return;
    // 복귀 시 권한을 다시 확인할 수 있도록 앱의 알림 수신 선택도 저장한다.
    await notifier.setEnabled(true);
    if (!context.mounted) return;
    try {
      final opened = await permissions.openAppSettings();
      if (!opened && context.mounted) {
        DataUtils.showToast(
          msg: '앱 설정을 열지 못했어요. 기기 설정에서 직접 변경해 주세요.',
        );
      }
    } catch (_) {
      if (context.mounted) {
        DataUtils.showToast(
          msg: '앱 설정을 열지 못했어요. 기기 설정에서 직접 변경해 주세요.',
        );
      }
    }
  }

  // 앱 시작이나 백그라운드 복귀 시의 자동 동기화는 조용히 처리한다.
  void _showChangeError(
    BuildContext context,
    NotificationState state,
  ) {
    final message = state.changeError;
    if (message != null &&
        !state.busy &&
        ModalRoute.isCurrentOf(context) == true) {
      DataUtils.showToast(msg: message);
    }
  }

  Future<void> _share(BuildContext context, WidgetRef ref) async {
    // iPad 공유 팝오버가 메뉴 행에서 열리도록 화면 좌표를 전달한다.
    final box = context.findRenderObject() as RenderBox;
    try {
      await ref
          .read(appStoreServiceProvider)
          .share(box.localToGlobal(Offset.zero) & box.size);
    } catch (_) {
      if (!context.mounted) return;
      try {
        await Clipboard.setData(
          const ClipboardData(text: AppStoreService.downloadUrl),
        );
        if (context.mounted) {
          DataUtils.showToast(msg: '공유창을 열지 못해 링크를 복사했어요.');
        }
      } catch (_) {
        if (context.mounted) {
          DataUtils.showToast(msg: '공유할 수 없어요. 다시 시도해 주세요.');
        }
      }
    }
  }

  Future<void> _openListing(
    BuildContext context,
    WidgetRef ref,
  ) async {
    try {
      await ref.read(appStoreServiceProvider).openListing();
    } catch (_) {
      if (context.mounted) {
        DataUtils.showToast(msg: '스토어를 열지 못했어요. 다시 시도해 주세요.');
      }
    }
  }

  Future<void> _copyEmail(BuildContext context) async {
    try {
      await Clipboard.setData(
        const ClipboardData(text: developerEmail),
      );
      if (!context.mounted) return;
      DataUtils.showToast(msg: '이메일을 복사했어요.');
    } catch (_) {
      if (!context.mounted) return;
      DataUtils.showToast(msg: '이메일을 복사하지 못했어요. 다시 시도해 주세요.');
    }
  }
}

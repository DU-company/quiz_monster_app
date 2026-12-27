import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:permission_handler/permission_handler.dart'
    as permissions;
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

    ref.listen(notificationViewModelProvider, (previous, next) {
      // 처리 완료 후 문제가 생긴 경우에만 안내해 중간 상태 토스트를 막는다.
      if (next.busy ||
          !(ModalRoute.of(context)?.isCurrent ?? false)) {
        return;
      }
      final needsNotice =
          next.sync != NotificationSync.idle &&
          next.sync != NotificationSync.synced;
      if (needsNotice &&
          (previous?.busy == true ||
              previous?.sync != next.sync ||
              previous?.permission != next.permission)) {
        DataUtils.showToast(msg: next.description);
      }
    });

    final canChange =
        notifications.ready &&
        (!notifications.busy || notifications.switchValue);
    final retryStyle = TextButton.styleFrom(
      foregroundColor: theme.color.primary,
    );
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
                value: notifications.switchValue,
                onChanged: canChange
                    ? (enabled) =>
                          _setNotifications(context, ref, enabled)
                    : null,
              ),
            ),
          ),
          if (!notifications.busy &&
              (notifications.sync == NotificationSync.failed ||
                  notifications.sync == NotificationSync.pending))
            TextButton(
              style: retryStyle,
              onPressed: () => ref
                  .read(notificationViewModelProvider.notifier)
                  .refresh(),
              child: const Text('알림 설정 다시 확인'),
            ),
          if (!notifications.busy &&
              notifications.sync == NotificationSync.tokenConflict)
            TextButton(
              style: retryStyle,
              onPressed: () => ref
                  .read(notificationViewModelProvider.notifier)
                  .renewToken(),
              child: const Text('알림 등록 다시 시도'),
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
    final permission = ref
        .read(notificationViewModelProvider)
        .permission;
    if (!enabled || permission != AuthorizationStatus.denied) {
      await notifier.setEnabled(enabled);
      if (!context.mounted ||
          !enabled ||
          ref.read(notificationViewModelProvider).permission !=
              AuthorizationStatus.denied) {
        return;
      }
    }

    if (!context.mounted) return;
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

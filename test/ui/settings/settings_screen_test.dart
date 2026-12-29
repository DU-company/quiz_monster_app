import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:quiz_monster/ui/settings/notification_state.dart';
import 'package:quiz_monster/ui/settings/notification_view_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_review/in_app_review.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:quiz_monster/core/service/app_store_service.dart';
import 'package:go_router/go_router.dart';
import 'package:quiz_monster/ui/quiz/base/widgets/quiz_app_bar.dart';
import 'package:quiz_monster/ui/settings/settings_screen.dart';
import 'package:quiz_monster/ui/wishlist/wishlist_screen.dart';
import 'package:quiz_monster/core/router/router_provider.dart';
import 'package:quiz_monster/ui/settings/settings_view_model.dart';

class _Review extends Fake implements InAppReview {
  String? listing;

  @override
  Future<void> openStoreListing({
    String? appStoreId,
    String? microsoftStoreId,
  }) async {
    listing = appStoreId;
  }
}

class _TestNotifications extends NotificationViewModel {
  _TestNotifications({
    this.initial = const NotificationState(
      ready: true,
      permission: AuthorizationStatus.denied,
    ),
  });

  final NotificationState initial;
  final selections = <bool>[];

  @override
  NotificationState build() => initial;

  @override
  Future<void> setEnabled(bool enabled) async {
    selections.add(enabled);
    state = state.copyWith(enabled: enabled);
  }

  void backgroundSync(NotificationSync sync) {
    state = state.copyWith(sync: sync);
  }

  @override
  Future<void> refresh() async {
    state = state.copyWith(sync: NotificationSync.unavailable);
  }

  @override
  Future<void> renewToken() async {
    state = state.copyWith(sync: NotificationSync.synced);
  }
}

void main() {
  testWidgets('환경설정에서 새 개인정보 처리방침 페이지를 연다', (tester) async {
    Uri? opened;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          notificationViewModelProvider.overrideWith(
            () => _TestNotifications(),
          ),
          appVersionProvider.overrideWith((ref) async => '1.1.11'),
          openPrivacyPolicyProvider.overrideWithValue((uri) async {
            opened = uri;
            return true;
          }),
        ],
        child: const MaterialApp(home: SettingsScreen()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('개인정보 처리방침'));
    expect(
      opened.toString(),
      'https://quiz-monster-admin.vercel.app/privacy',
    );
  });

  testWidgets('소개 문구 없이 다운로드 URL만 공유하고 리뷰는 스토어로 직접 연결한다', (
    tester,
  ) async {
    const share = MethodChannel('dev.fluttercommunity.plus/share');
    final review = _Review();
    final messenger = tester.binding.defaultBinaryMessenger;
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(share, (call) async {
      calls.add(call);
      return '';
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(share, null),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appStoreServiceProvider.overrideWithValue(
            AppStoreService(review: review),
          ),
          notificationViewModelProvider.overrideWith(
            () => _TestNotifications(),
          ),
          appVersionProvider.overrideWith((ref) async => '1.0.0'),
        ],
        child: const MaterialApp(home: SettingsScreen()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('친구에게 공유하기'));
    await tester.pumpAndSettle();
    expect(calls.single.method, 'share');
    final params = calls.single.arguments as Map;
    expect(
      params['uri'],
      'https://quiz-monster-admin.vercel.app/download',
    );
    expect(params.containsKey('text'), isFalse);
    expect(params.containsKey('subject'), isFalse);
    expect(params.containsKey('title'), isFalse);
    expect(params['originWidth'], greaterThan(0));
    expect(params['originHeight'], greaterThan(0));
    await tester.tap(find.text('리뷰 작성하기'));
    await tester.pumpAndSettle();
    expect(review.listing, '6741863450');
  });

  testWidgets('거절 상태에서 취소하면 유지하고 확인해야 앱 설정을 연다', (tester) async {
    final notifier = _TestNotifications();
    var opened = 0;
    const channel = MethodChannel(
      'flutter.baseflow.com/permissions/methods',
    );
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      (call) async {
        if (call.method == 'openAppSettings') opened++;
        return true;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          notificationViewModelProvider.overrideWith(() => notifier),
          appVersionProvider.overrideWith((ref) async => '1.0.0'),
        ],
        child: const MaterialApp(home: SettingsScreen()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('알림 허용'));
    await tester.pumpAndSettle();
    expect(find.text('설정 열기'), findsNothing);
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(find.text('알림 권한이 필요해요'), findsOneWidget);
    await tester.tap(find.text('취소'));
    await tester.pumpAndSettle();
    expect(opened, 0);
    expect(notifier.selections, isEmpty);
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    await tester.tap(find.text('설정 열기'));
    await tester.pumpAndSettle();
    expect(opened, 1);
    expect(notifier.selections, [true]);
    expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);
  });

  testWidgets('홈 설정 버튼에서 진입하고 복귀한 뒤 찜 버튼도 사용할 수 있다', (tester) async {
    final fonts = FontLoader('Roboto')
      ..addFont(rootBundle.load('assets/fonts/Roboto-Medium.ttf'));
    await fonts.load();
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => Scaffold(
            body: CustomScrollView(slivers: [QuizAppBar(const [])]),
          ),
        ),
        GoRoute(
          path: '/settings',
          name: SettingsScreen.routeName,
          builder: (_, _) => const SettingsScreen(),
        ),
        GoRoute(
          path: '/wishlist',
          name: WishlistScreen.routeName,
          builder: (_, state) =>
              Text('찜 목록: ${(state.extra as List).length}'),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appVersionProvider.overrideWith((ref) async => '1.2.3'),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('환경설정'));
    await tester.pumpAndSettle();
    expect(find.text('문의사항'), findsOneWidget);
    await tester.tap(find.byTooltip('뒤로 가기'));
    await tester.pumpAndSettle();
    expect(find.text('QUIZ MONSTER'), findsOneWidget);
    await tester.tap(find.byTooltip('찜한 퀴즈'));
    await tester.pumpAndSettle();
    expect(find.text('찜 목록: 0'), findsOneWidget);
  });

  for (final sync in [
    NotificationSync.failed,
    NotificationSync.pending,
    NotificationSync.unavailable,
    NotificationSync.tokenConflict,
  ]) {
    testWidgets('알림 $sync 상태에서 별도 버튼 없이 사용자 변경 실패만 토스트로 표시한다', (
      tester,
    ) async {
      const channel = MethodChannel('PonnamKarthik/fluttertoast');
      final messages = <String>[];
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (call) async {
        messages.add((call.arguments as Map)['msg'] as String);
        return true;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(channel, null),
      );
      final ready = sync != NotificationSync.unavailable;
      final notifier = _TestNotifications(
        initial: NotificationState(
          ready: ready,
          enabled: ready,
          permission: AuthorizationStatus.authorized,
        ),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            notificationViewModelProvider.overrideWith(
              () => notifier,
            ),
            appVersionProvider.overrideWith((ref) async => '1.0.0'),
          ],
          child: const MaterialApp(home: SettingsScreen()),
        ),
      );
      await tester.pumpAndSettle();
      notifier.backgroundSync(sync);
      await tester.pumpAndSettle();
      expect(find.text('알림 설정 다시 확인'), findsNothing);
      expect(find.text('알림 등록 다시 시도'), findsNothing);
      expect(messages, isEmpty);
      final toggle = find.byType(Switch);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      if (sync == NotificationSync.tokenConflict) {
        expect(tester.widget<Switch>(toggle).value, isTrue);
        expect(messages, isEmpty);
      } else {
        if (ready) expect(notifier.selections, [false]);
        expect(tester.widget<Switch>(toggle).value, isFalse);
        expect(messages.single, contains('동기화에 실패'));
      }
      expect(find.byType(SnackBar), findsNothing);
    });
  }

  testWidgets('좁은 화면에서 큰 글자로 버전 조회 오류를 읽고 재시도한다', (tester) async {
    tester.view.physicalSize = const Size(320, 460);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var attempts = 0;
    await tester.pumpWidget(
      ProviderScope(
        // 자동 재시도 없이 사용자가 직접 복구하는 경로를 검증한다.
        retry: (_, _) => null,
        overrides: [
          appVersionProvider.overrideWith((ref) async {
            if (++attempts == 1) throw Exception('조회 실패');
            return '1.23.456';
          }),
        ],
        child: const MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(2)),
            child: SettingsScreen(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('버전 정보를 불러오지 못했어요.'), findsOneWidget);
    final retry = find.byTooltip('버전 다시 확인');
    await tester.ensureVisible(retry);
    await tester.pumpAndSettle();
    await tester.tap(retry);
    await tester.pumpAndSettle();
    expect(find.text('1.23.456'), findsOneWidget);
    expect(retry, findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('환경설정 경로에서 빌드 버전과 이메일을 표시하고 복사한다', (tester) async {
    PackageInfo.setMockInitialValues(
      appName: '퀴즈몬스터',
      packageName: 'test',
      version: '2.3.4',
      buildNumber: '20304',
      buildSignature: '',
    );
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final router = container.read(goRouterProvider);
    addTearDown(router.dispose);
    router.go('/settings');
    String? copied;
    String? toastMessage;
    const toastChannel = MethodChannel('PonnamKarthik/fluttertoast');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      toastChannel,
      (call) async {
        toastMessage = (call.arguments as Map)['msg'] as String;
        return true;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(toastChannel, null),
    );
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null),
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('환경설정'), findsOneWidget);
    expect(find.text('2.3.4'), findsOneWidget);
    expect(find.text(developerEmail), findsOneWidget);
    expect(
      tester.widget<Switch>(find.byType(Switch)).onChanged,
      isNull,
    );
    await tester.tap(find.text('문의사항'));
    await tester.pumpAndSettle();
    expect(copied, developerEmail);
    expect(toastMessage, '이메일을 복사했어요.');
  });
}

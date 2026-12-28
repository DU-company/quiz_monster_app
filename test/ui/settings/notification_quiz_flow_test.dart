import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_monster/core/provider/monetization_recorder_provider.dart';
import 'package:quiz_monster/core/provider/quiz_round_provider.dart';
import 'package:quiz_monster/core/router/router_provider.dart';
import 'package:quiz_monster/core/service/notification_installation_store.dart';
import 'package:quiz_monster/core/service/notification_service.dart';
import 'package:quiz_monster/data/data_sources/notification_data_source.dart';
import 'package:quiz_monster/data/data_sources/quiz_data_source.dart';
import 'package:quiz_monster/data/data_sources/quiz_statistics_data_source.dart';
import 'package:quiz_monster/data/entities/quiz_entity.dart';
import 'package:quiz_monster/data/models/pagination_state.dart';
import 'package:quiz_monster/ui/ad/adaptive_banner.dart';
import 'package:quiz_monster/ui/ad/banner_ad_view_model.dart';
import 'package:quiz_monster/ui/ad/interstitial_ad_view_model.dart';
import 'package:quiz_monster/ui/quiz/base/quiz_view_model.dart';
import 'package:quiz_monster/ui/quiz/etc/fly/fly_screen.dart';
import 'package:quiz_monster/ui/quiz/timing/quiz_sound.dart';
import 'package:quiz_monster/ui/settings/notification_listener.dart'
    as app;
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/quiz_statistics_test.dart'
    show FakeStatisticsSource, quiz;
import '../ad/fake_banner.dart';
import 'notification_view_model_test.dart'
    show FakeDataSource, FakeService, MemoryInstallationStore;

class _Notifications extends FakeService {
  @override
  Future<RemoteMessage?> initialMessage() async =>
      const RemoteMessage(messageId: 'cold');
}

class _Home extends QuizViewModel {
  @override
  PaginationState build() =>
      PaginationSuccess(items: [quiz(100, QuizType.fly)]);
}

class _Offline extends Fake implements QuizDataSource {}

void main() {
  testWidgets('알림으로 앱을 열고 찜에서 시작한 판은 알림 복귀와 종료 취소에도 한 번만 기록된다', (
    tester,
  ) async {
    final fonts = FontLoader('Roboto')
      ..addFont(rootBundle.load('assets/fonts/Roboto-Medium.ttf'));
    await fonts.load();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(480, 920);
    addTearDown(tester.view.reset);
    final lifecycle = tester.binding.handleAppLifecycleStateChanged;
    lifecycle(AppLifecycleState.resumed);
    SharedPreferences.setMockInitialValues({
      'wishlist': <String>['100'],
    });
    final notifications = _Notifications();
    addTearDown(notifications.dispose);
    final source = FakeDataSource();
    final starts = FakeStatisticsSource();
    final banners = FakeBannerSdk();
    final events = <Map<String, Object>>[];
    final container = ProviderContainer(
      overrides: [
        notificationServiceProvider.overrideWithValue(notifications),
        notificationDataSourceProvider.overrideWithValue(source),
        notificationInstallationStoreProvider.overrideWithValue(
          MemoryInstallationStore(),
        ),
        quizViewModelProvider.overrideWith(_Home.new),
        quizDataSourceProvider.overrideWithValue(_Offline()),
        quizStatisticsDataSourceProvider.overrideWithValue(starts),
        interstitialAdLoaderProvider.overrideWithValue(null),
        bannerAdSdkProvider.overrideWithValue(banners.sdk),
        bannerWidgetBuilderProvider.overrideWithValue(banners.widget),
        countdownBeepProvider.overrideWithValue((
          play: (_) {},
          stop: () {},
        )),
        measurementSessionProvider.overrideWithValue((
          sessionId: 1,
          platform: TargetPlatform.iOS,
          appVersion: '1',
          experimentGroup: 0,
          write: (event) async => events.add(event),
        )),
      ],
    );
    addTearDown(container.dispose);
    final router = container.read(goRouterProvider);
    addTearDown(router.dispose);
    final messenger = GlobalKey<ScaffoldMessengerState>();
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          routerConfig: router,
          scaffoldMessengerKey: messenger,
          builder: (_, child) => app.NotificationListener(
            messengerKey: messenger,
            child: child!,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(source.calls, hasLength(1));
    expect(starts.ids, isEmpty);
    expect(container.read(quizRoundProvider), isNull);
    expect(router.state.uri.path, '/quiz');
    final banner = banners.ads.single;
    banner.loaded();
    await tester.pump();
    await tester.tap(find.byTooltip('찜한 퀴즈'));
    await tester.pumpAndSettle();
    expect(find.text('찜한 퀴즈'), findsOneWidget);
    await tester.tap(find.text('test'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('게임 설정하기'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('다음'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('시작하기'));
    await tester.pumpAndSettle();
    expect(find.byKey(ObjectKey(banner)), findsOneWidget);
    banner.impression();
    await tester.pump(const Duration(milliseconds: 5500));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();
    expect(find.byType(FlyScreen), findsOneWidget);
    final round = container.read(quizRoundProvider)!;
    expect(round.entry, GameEntry.wishlist);
    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    lifecycle(AppLifecycleState.paused);
    const tap = RemoteMessage(messageId: 'opened');
    notifications.openedEvents.add(tap);
    lifecycle(AppLifecycleState.resumed);
    notifications.openedEvents.add(tap);
    await tester.pump();
    expect(source.calls, hasLength(2));
    // 이미 열었던 두 알림을 전경에서 다시 받아도 게임 위에 표시하지 않는다.
    for (final id in ['cold', 'opened']) {
      notifications.messageEvents.add(
        RemoteMessage(
          messageId: id,
          notification: const RemoteNotification(title: '이미 확인한 알림'),
        ),
      );
    }
    await tester.pump();
    expect(find.byType(SnackBar), findsNothing);
    expect(container.read(quizRoundProvider), round);
    expect(find.text('게임 계속하기'), findsOneWidget);
    await tester.tap(find.text('게임 계속하기'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(FlyScreen), findsOneWidget);
    expect(events.where((e) => e['event'] == 'game_exit'), isEmpty);
    await tester.tap(find.byTooltip('게임 종료'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('종료하기'));
    await tester.pumpAndSettle();
    expect(router.state.uri.path, '/quiz');
    expect(starts.ids, [100]);
    expect(
      events
          .map((e) => e['event'])
          .where((name) => name.toString().startsWith('game_')),
      ['game_start_confirmed', 'game_playable', 'game_exit'],
    );
    expect(
      events
          .where((e) => e['event'] == 'ad_impression')
          .map((e) => e['placement']),
      ['countdownBanner'],
    );
    expect(
      events.where((e) => e['event'] == 'ad_skipped'),
      hasLength(1),
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });
}

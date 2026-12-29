import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:quiz_monster/core/exception/custom_exception.dart';
import 'package:quiz_monster/data/data_sources/app_version_data_source.dart';
import 'package:quiz_monster/data/entities/app_version_entity.dart';
import 'package:quiz_monster/data/models/app_update.dart';
import 'package:quiz_monster/data/repositories/app_update_repository.dart';
import 'package:quiz_monster/ui/app_update/app_update_gate.dart';
import 'package:quiz_monster/ui/app_update/app_update_view_model.dart';
import 'package:quiz_monster/ui/app_update/update_mascot.dart';
import 'package:shared_preferences/shared_preferences.dart';

AppVersionEntity policy({
  String min = '1.1.10',
  String latest = '1.1.12',
}) => AppVersionEntity.fromJson({
  'min_version': min,
  'latest_version': latest,
  'optional_message': '  새 미니게임을 만나 보세요.  ',
  'required_title': '  ',
});

class _Source implements AppVersionDataSource {
  Future<AppVersionEntity?> Function() response = () async =>
      policy();
  final requests = <String>[];

  @override
  Future<AppVersionEntity?> fetch(String platform) {
    requests.add(platform);
    return response();
  }
}

Future<void> _start(
  WidgetTester tester,
  _Source source, {
  AppMarket market = AppMarket.android,
  Future<bool> Function(Uri)? open,
}) async {
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => const Scaffold(body: Text('홈')),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: [
        appMarketProvider.overrideWithValue(market),
        appVersionDataSourceProvider.overrideWithValue(source),
        openStoreProvider.overrideWithValue(
          open ?? (_) async => true,
        ),
      ],
      child: MaterialApp.router(
        routerConfig: router,
        builder: (_, child) => AppUpdateGate(child: child!),
      ),
    ),
  );
  await tester.pump();
}

Future<void> resume(WidgetTester tester) async {
  tester.binding.handleAppLifecycleStateChanged(
    AppLifecycleState.inactive,
  );
  tester.binding.handleAppLifecycleStateChanged(
    AppLifecycleState.resumed,
  );
  await tester.pumpAndSettle();
}

void main() {
  late _Source source;

  setUp(() {
    source = _Source();
    SharedPreferences.setMockInitialValues({});
    PackageInfo.setMockInitialValues(
      appName: '퀴즈몬스터',
      packageName: 'com.du.quiz_monster',
      version: '1.1.10',
      buildNumber: '10110',
      buildSignature: '',
    );
  });

  test('버전 숫자 비교와 최소·최신 경계값, 빈 문구 대체', () {
    final required = AppUpdate.evaluate('1.1.9', policy())!;
    expect(required.mandatory, isTrue);
    expect(required.title, '업데이트가 필요해요!');
    final optional = AppUpdate.evaluate('1.1.10', policy())!;
    expect(optional.mandatory, isFalse);
    expect(optional.title, '새로운 퀴즈가 추가됐어요!');
    expect(optional.message, '새 미니게임을 만나 보세요.');
    expect(AppUpdate.evaluate('1.1.12', policy()), isNull);
    expect(AppUpdate.evaluate('1.2.0', policy()), isNull);
  });

  test('강제와 선택 업데이트는 기본 본문을 공유한다', () {
    final defaults = AppVersionEntity.fromJson({
      'min_version': '1.1.10',
      'latest_version': '1.1.12',
    });
    for (final version in ['1.1.9', '1.1.10']) {
      expect(
        AppUpdate.evaluate(version, defaults)!.message,
        '업데이트 얼마 안 걸려요.\n한 30초? 아마도요.',
      );
    }
  });

  test('정책이 없으면 통과하고 잘못된 정책은 저장소 예외로 변환한다', () async {
    final repository = AppUpdateRepository(source);
    source.response = () async => null;
    expect(await repository.check(AppMarket.android), isNull);
    for (final min in ['invalid', '1.2.0']) {
      source.response = () async => policy(min: min);
      await expectLater(
        repository.check(AppMarket.ios),
        throwsA(isA<CustomException>()),
      );
    }
  });

  testWidgets('강제 안내는 바깥 터치, 뒤로 가기, 스토어 복귀와 재조회 오류에도 유지된다', (
    tester,
  ) async {
    source.response = () async => policy(min: '1.1.11');
    Uri? opened;
    await _start(
      tester,
      source,
      open: (uri) async {
        opened = uri;
        return true;
      },
    );
    await tester.pumpAndSettle();
    expect(find.text('홈'), findsNothing);
    expect(find.text('나중에 할래'), findsNothing);
    expect(find.byType(UpdateMascot), findsOneWidget);
    expect(find.byIcon(Icons.system_update_rounded), findsNothing);
    expect(find.textContaining('1.1.'), findsNothing);
    await tester.tapAt(const Offset(4, 4));
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.text('좋아, 업데이트할게'));
    await tester.pumpAndSettle();
    expect(opened?.host, 'play.google.com');
    expect(opened?.queryParameters['id'], 'com.du.quiz_monster');
    await resume(tester);
    expect(find.text('좋아, 업데이트할게'), findsOneWidget);
    source.response = () async => throw Exception();
    await resume(tester);
    expect(find.text('좋아, 업데이트할게'), findsOneWidget);
    expect(find.text('홈'), findsNothing);
    source.response = () async => policy(latest: '1.1.10');
    await resume(tester);
    expect(find.text('홈'), findsOneWidget);
    expect(source.requests, List.filled(4, 'android'));
  });

  testWidgets('선택 안내는 재시작해도 같은 날 한 번만 표시하고 강제 전환은 바로 반영한다', (
    tester,
  ) async {
    await _start(tester, source);
    await tester.pumpAndSettle();
    expect(find.text('새 미니게임을 만나 보세요.'), findsOneWidget);
    await resume(tester);
    await tester.tap(find.text('나중에 할래'));
    await tester.pumpAndSettle();
    await resume(tester);
    expect(find.text('나중에 할래'), findsNothing);
    await _start(tester, source);
    await tester.pumpAndSettle();
    expect(find.text('나중에 할래'), findsNothing);
    expect(find.text('홈'), findsOneWidget);
    source.response = () async => policy(min: '1.1.11');
    await resume(tester);
    expect(find.text('업데이트가 필요해요!'), findsOneWidget);
    expect(find.text('홈'), findsNothing);
  });

  testWidgets('iOS 스토어 열기 실패 후 재시도하고 성공하면 선택 안내를 닫는다', (
    tester,
  ) async {
    final opened = <Uri>[];
    await _start(
      tester,
      source,
      market: AppMarket.ios,
      open: (uri) async {
        opened.add(uri);
        return opened.length > 1;
      },
    );
    await tester.pumpAndSettle();
    expect(source.requests, ['ios']);
    await tester.tap(find.text('업데이트하고 한 판!'));
    await tester.pumpAndSettle();
    expect(find.textContaining('스토어를 열지 못했어'), findsOneWidget);
    expect(
      opened.single.toString(),
      'https://apps.apple.com/app/id6741863450',
    );
    await tester.tap(find.text('업데이트하고 한 판!'));
    await resume(tester);
    expect(find.text('업데이트하고 한 판!'), findsNothing);
  });

  testWidgets('첫 조회가 지연되면 4초 후 진입하며 복귀 시 다시 확인한다', (tester) async {
    final delayed = Completer<AppVersionEntity?>();
    source.response = () => delayed.future;
    await _start(tester, source);
    expect(find.text('홈'), findsNothing);
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(find.text('홈'), findsOneWidget);
    source.response = () async => policy(min: '1.1.12');
    await resume(tester);
    expect(find.text('홈'), findsNothing);
    expect(find.text('업데이트가 필요해요!'), findsOneWidget);
  });

  testWidgets('팝업을 띄워 둬도 퀴몬의 시선은 고정된다', (tester) async {
    for (final mandatory in [true, false]) {
      await tester.pumpWidget(
        ProviderScope(
          child: Center(child: UpdateMascot(mandatory: mandatory)),
        ),
      );
      await tester.pump(const Duration(milliseconds: 550));
      expect(tester.binding.hasScheduledFrame, isFalse);
      await tester.pump(const Duration(seconds: 5));
      expect(tester.binding.hasScheduledFrame, isFalse);
    }
  });

  testWidgets('작은 화면과 큰 글자에서도 선택 안내를 스크롤해 닫을 수 있다', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 420);
    tester.platformDispatcher.textScaleFactorTestValue = 1.8;
    addTearDown(tester.view.reset);
    addTearDown(
      tester.platformDispatcher.clearTextScaleFactorTestValue,
    );
    source.response = () async => AppVersionEntity.fromJson({
      'min_version': '1.1.9',
      'latest_version': '1.2.0',
      'optional_title': '친구들이랑 새로 나온 미니게임 한 판 어때?',
    });
    await _start(tester, source);
    await tester.pumpAndSettle();
    expect(find.textContaining('업데이트 얼마 안 걸려요.'), findsOneWidget);
    final later = find.text('나중에 할래');
    await tester.ensureVisible(later);
    await tester.pumpAndSettle();
    await tester.tap(later);
    await tester.pumpAndSettle();
    expect(find.byType(UpdateMascot), findsNothing);
    expect(tester.takeException(), isNull);
  });

  test('새 날짜 또는 다른 최신 버전이면 선택 안내를 다시 표시한다', () async {
    Future<AppUpdate?> check(int day) =>
        withClock(Clock.fixed(DateTime(2026, 12, day)), () async {
          final container = ProviderContainer.test(
            overrides: [
              appMarketProvider.overrideWithValue(AppMarket.android),
              appVersionDataSourceProvider.overrideWithValue(source),
            ],
          );
          return container.read(appUpdateProvider.future);
        });
    expect(await check(28), isNotNull);
    expect(await check(28), isNull);
    expect(await check(29), isNotNull);
    source.response = () async => policy(latest: '1.2.0');
    expect(await check(29), isNotNull);
  });
}

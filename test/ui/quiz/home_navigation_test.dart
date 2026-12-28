import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:quiz_monster/core/router/router_provider.dart';
import 'package:quiz_monster/core/service/quiz_icon_cache.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';
import 'package:quiz_monster/data/entities/quiz_entity.dart';
import 'package:quiz_monster/data/models/pagination_state.dart';
import 'package:quiz_monster/data/models/quiz_model.dart';
import 'package:quiz_monster/ui/ad/monetization_settings_provider.dart';
import 'package:quiz_monster/ui/mini_game/wake/wake_sound.dart';
import 'package:quiz_monster/ui/quiz/base/quiz_view_model.dart';
import 'package:quiz_monster/ui/quiz/base/widgets/quiz_app_bar.dart';
import 'package:quiz_monster/ui/quiz/base/widgets/quiz_card.dart';
import 'package:quiz_monster/ui/quiz/base/widgets/start_quiz_dialog.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Catalog extends QuizViewModel {
  _Catalog(this.items);
  final List<QuizModel> items;
  @override
  PaginationState build() =>
      PaginationSuccess<QuizModel>(items: items);
}

const _iconUrl =
    'https://example.org/storage/v1/object/public/quiz-icons/'
    '00000000-0000-4000-8000-000000000001.svg';

Finder get _cardIcon => find.descendant(
  of: find.byType(QuizCard),
  matching: find.byType(SvgPicture),
);

QuizModel _model(
  int id,
  QuizGroup group,
  String title, {
  String? iconUrl,
}) => QuizModel(
  id: id,
  title: title,
  iconUrl: iconUrl,
  subTitle: '화면의 설명 $id',
  desc: '',
  type: QuizType.question,
  group: group,
);

Future<GoRouter> _pumpHome(
  WidgetTester tester,
  List<QuizModel> items, {
  double scale = 1,
  Size size = const Size(320, 640),
  http.Client? iconClient,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  SharedPreferences.setMockInitialValues({'wishlist': <String>[]});
  const toast = MethodChannel('PonnamKarthik/fluttertoast');
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(toast, (_) async => true);
  addTearDown(() => messenger.setMockMethodCallHandler(toast, null));
  if (iconClient != null) addTearDown(iconClient.close);

  final container = ProviderContainer(
    overrides: [
      wakeSoundProvider.overrideWithValue((
        snore: (play: (_) {}, stop: () {}),
        click: (play: (_) {}, stop: () {}),
      )),
      quizViewModelProvider.overrideWith(() => _Catalog(items)),
      monetizationSettingsProvider.overrideWithValue(
        const AsyncData({}),
      ),
      if (iconClient != null)
        quizIconCacheProvider.overrideWithValue(
          QuizIconCache(client: iconClient),
        ),
    ],
  );
  final router = container.read(goRouterProvider);
  addTearDown(container.dispose);
  addTearDown(router.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(
        theme: container.read(themeProvider),
        routerConfig: router,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return router;
}

Future<ByteData> _homePixels(WidgetTester tester) async {
  final frame = tester.renderObject<RenderRepaintBoundary>(
    find
        .ancestor(
          of: find.byType(CustomScrollView),
          matching: find.byType(RepaintBoundary),
        )
        .first,
  );
  final data = await tester.runAsync(() async {
    final image = await frame.toImage();
    try {
      return await image.toByteData();
    } finally {
      image.dispose();
    }
  });
  return data!;
}

void main() {
  for (final size in [const Size(320, 640), const Size(1133, 744)]) {
    testWidgets('홈 미니게임에서 퀴몬 깨우기 진입 및 복귀 $size', (tester) async {
      final router = await _pumpHome(tester, [
        _model(1, QuizGroup.guess, '퀴즈'),
      ], size: size);
      if (size.width < size.height) {
        await tester.drag(find.text('추첨볼'), const Offset(-260, 0));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.text('퀴몬 깨우기'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(router.state.uri.path, '/mini-game/wake');
      router.pop();
      await tester.pumpAndSettle();
      expect(router.state.uri.path, '/quiz');
    });
  }

  testWidgets('태블릿 회전 후에도 카드 보기와 선택한 분류를 유지한다', (tester) async {
    await _pumpHome(tester, [
      for (var i = 1; i <= 8; i++)
        _model(i, QuizGroup.guess, '국기 $i'),
      _model(11, QuizGroup.values[1], '라이어 과일'),
    ], size: const Size(1133, 744));
    expect(
      tester.getCenter(find.text('미니게임')).dx,
      lessThan(tester.getCenter(find.text('퀴즈')).dx),
    );
    expect(
      tester.getCenter(find.text('주사위')).dx,
      closeTo(tester.getCenter(find.text('돌림판')).dx, 1),
    );
    await tester.tap(find.byTooltip('카드형으로 보기'));
    await tester.pumpAndSettle();
    expect(
      tester.getCenter(find.byKey(const ValueKey(1))).dy,
      closeTo(tester.getCenter(find.byKey(const ValueKey(3))).dy, 1),
    );
    await tester.tap(find.text('라이어 게임'));
    await tester.pumpAndSettle();
    tester.view.physicalSize = const Size(744, 1133);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey(11)), findsOneWidget);
    expect(find.byTooltip('목록형으로 보기'), findsOneWidget);
    expect(
      tester.getCenter(find.text('주사위')).dy,
      closeTo(tester.getCenter(find.text('돌림판')).dy, 1),
    );
  });

  testWidgets('카테고리와 미니게임 아이콘·라벨을 누르고 있어도 배경이 변하지 않는다', (
    tester,
  ) async {
    await _pumpHome(tester, [_model(1, QuizGroup.guess, '국기 맞추기')]);
    final tile = find.ancestor(
      of: find.text('주사위'),
      matching: find.byType(InkWell),
    );
    for (final target in [
      find.text('맞추기'),
      find.text('라이어 게임'),
      find.descendant(of: tile, matching: find.byType(SvgPicture)),
      find.text('주사위'),
    ]) {
      final before = await _homePixels(tester);
      final press = await tester.startGesture(
        tester.getCenter(target),
      );
      await tester.pump(const Duration(milliseconds: 120));
      await tester.pump(const Duration(milliseconds: 160));
      expect(
        listEquals(
          before.buffer.asUint8List(),
          (await _homePixels(tester)).buffer.asUint8List(),
        ),
        isTrue,
        reason: target.toString(),
      );
      await press.cancel();
      await tester.pumpAndSettle();
    }
  });

  testWidgets(
    'iPad에서 아래로 당겨도 빨간 헤더와 둥근 시트, 미니게임 위치가 유지된다',
    (tester) async {
      tester.view.padding = const FakeViewPadding(top: 24);
      addTearDown(tester.view.resetPadding);
      await _pumpHome(tester, [
        for (var i = 1; i <= 12; i++)
          _model(i, QuizGroup.guess, '퀴즈 제목 $i'),
      ], size: const Size(744, 1133));
      final title = find.text('QUIZ MONSTER');
      final slogan = find.byType(QuizSlogan);
      final menuOrigin = tester.getTopLeft(title);
      final edge = find.byKey(const ValueKey('home-sheet-edge'));
      final initial = tester.getTopLeft(edge);
      final sloganOrigin = tester.getTopLeft(slogan);
      final shortcuts = find.text('미니게임');
      final shortcutsOrigin = tester.getTopLeft(shortcuts);
      expect(menuOrigin.dy, greaterThanOrEqualTo(24));

      final gesture = await tester.startGesture(
        const Offset(360, 380),
      );
      await gesture.moveBy(const Offset(0, 40));
      await tester.pump();
      await gesture.moveBy(const Offset(0, 160));
      await tester.pump();
      final pulled = tester.getTopLeft(edge);
      expect(tester.getTopLeft(slogan), sloganOrigin);
      expect(pulled, initial);
      expect(tester.getTopLeft(shortcuts), shortcutsOrigin);
      expect(tester.getTopLeft(title), menuOrigin);

      final primary = ProviderScope.containerOf(
        tester.element(title),
        listen: false,
      ).read(themeServiceProvider).color.primary;
      final pixels = await _homePixels(tester);
      // 왼쪽 여백 한 줄을 상태 표시줄부터 당겨진 시트 직전까지 검사한다.
      final rgba = ((primary.toARGB32() << 8) | 0xff) & 0xffffffff;
      final width = tester
          .getSize(find.byType(CustomScrollView))
          .width
          .round();
      for (var y = 0; y < pulled.dy.floor(); y++) {
        expect(
          pixels.getUint32((y * width + 4) * 4),
          rgba,
          reason: 'y=$y',
        );
      }
      final edgeY = pulled.dy.ceil() + 2;
      expect(pixels.getUint32((edgeY * width + 1) * 4), rgba);
      expect(pixels.getUint32((edgeY * width + width - 2) * 4), rgba);
      expect(
        pixels.getUint32((edgeY * width + width ~/ 2) * 4),
        0xffffffff,
      );
      await gesture.up();
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(edge), initial);
      expect(tester.getTopLeft(title), menuOrigin);

      // 목록 중간에서 시작한 드래그도 상단 경계를 넘지 않는다.
      final scroll = await tester.startGesture(
        const Offset(360, 550),
      );
      await scroll.moveBy(const Offset(0, -40));
      await tester.pump();
      await scroll.moveBy(const Offset(0, -200));
      await tester.pump();
      expect(tester.getTopLeft(edge).dy, lessThan(initial.dy));
      await scroll.moveBy(const Offset(0, 440));
      await tester.pump();
      expect(tester.getTopLeft(edge), initial);
      expect(tester.getTopLeft(shortcuts), shortcutsOrigin);
      await scroll.up();
      await tester.pumpAndSettle();
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets('홈 두 줄 슬로건과 목록의 글자 크기를 유지하고 메뉴만 고정한다', (tester) async {
    await _pumpHome(tester, [
      for (var i = 1; i <= 12; i++)
        _model(i, QuizGroup.guess, '퀴즈 제목 $i'),
    ]);
    const slogan = "WHO'S DRUNK?\nLET'S PLAY!";
    TextStyle style(String label) =>
        tester.widget<Text>(find.text(label)).style!;
    expect(style('QUIZ MONSTER').fontSize, 14);
    expect(style(slogan).fontFamily, 'Roboto');
    expect(style(slogan).fontSize, 26);
    expect(style(slogan).fontWeight, FontWeight.w500);
    expect(style('퀴즈').fontSize, 20);
    expect(
      tester.widget<TabBar>(find.byType(TabBar)).labelStyle!.fontSize,
      16,
    );
    expect(style('퀴즈 제목 1').fontFamily, 'NotoSans');
    expect(style('퀴즈 제목 1').fontSize, 18);
    expect(style('화면의 설명 1').fontSize, 14);
    expect(tester.getSize(find.byType(QuizCard).first).height, 96);
    final top = tester.getTopLeft(find.text('QUIZ MONSTER'));
    await tester.drag(find.text('퀴즈'), const Offset(0, -240));
    await tester.pumpAndSettle();
    expect(find.text(slogan).hitTestable(), findsNothing);
    expect(
      tester
          .getTopLeft(find.byKey(const ValueKey('home-sheet-edge')))
          .dy,
      48,
    );
    expect(tester.getTopLeft(find.text('QUIZ MONSTER')), top);
    expect(find.byTooltip('찜한 퀴즈').hitTestable(), findsOneWidget);
    expect(find.byTooltip('환경설정').hitTestable(), findsOneWidget);
  });

  testWidgets('가로 분류 탭이 순서대로 해당 그룹만 표시한다', (tester) async {
    const groups = {
      '맞추기': QuizGroup.guess,
      '라이어 게임': QuizGroup.liar,
      '이어말하기': QuizGroup.continuation,
      '몸으로 말해요': QuizGroup.charades,
      '스피드 게임': QuizGroup.speed,
      '기타 게임': QuizGroup.other,
    };
    await _pumpHome(tester, [
      for (final group in groups.values)
        _model(200 + group.index, group, group.name),
    ]);
    expect(
      tester.widgetList<Tab>(find.byType(Tab)).map((tab) => tab.text),
      groups.keys,
    );
    for (final entry in groups.entries) {
      final tab = find.text(entry.key);
      await tester.ensureVisible(tab);
      await tester.pumpAndSettle();
      await tester.tap(tab);
      await tester.pumpAndSettle();
      expect(tab.hitTestable(), findsOneWidget);
      expect(
        tester.widget<QuizCard>(find.byType(QuizCard)).model.group,
        entry.value,
      );
    }
  });

  testWidgets('홈에서 받은 주제 아이콘을 찜에서 다시 요청하지 않는다', (tester) async {
    final requests = <String>[];
    await _pumpHome(
      tester,
      [_model(300, QuizGroup.guess, '새 퀴즈', iconUrl: _iconUrl)],
      iconClient: MockClient((request) async {
        requests.add(request.url.toString());
        return http.Response(
          '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">'
          '<circle cx="12" cy="12" r="8"/></svg>',
          200,
          headers: {'content-type': 'image/svg+xml'},
        );
      }),
    );
    void expectRemoteIcon() {
      expect(requests, [_iconUrl]);
      expect(
        tester.widget<SvgPicture>(_cardIcon).bytesLoader,
        isNot(isA<SvgAssetLoader>()),
      );
    }

    expectRemoteIcon();
    await tester.tap(find.byTooltip('찜하기'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('찜한 퀴즈'));
    await tester.pumpAndSettle();
    expect(find.text('내가 찜한 퀴즈 1개'), findsOneWidget);
    expectRemoteIcon();
  });

  testWidgets('아이콘이 404여도 목록·카드·찜에서 기본 그림과 찜·시작 동작을 유지한다', (
    tester,
  ) async {
    final requests = <String>[];
    await _pumpHome(
      tester,
      [_model(3, QuizGroup.guess, '인물 맞추기', iconUrl: _iconUrl)],
      iconClient: MockClient((request) async {
        requests.add(request.url.toString());
        return http.Response('Not found', 404);
      }),
    );
    void expectDefaultIcon(double size) {
      expect(
        tester.widget<SvgPicture>(_cardIcon).bytesLoader,
        const SvgAssetLoader('assets/icons/quiz-default.svg'),
      );
      expect(tester.getSize(_cardIcon), Size.square(size));
    }

    expect(requests, contains(_iconUrl));
    expectDefaultIcon(32);
    expect(tester.getSize(find.byType(QuizCard)).height, 96);
    expect(find.text('미니게임'), findsOneWidget);
    expect(find.text('화면의 설명 3'), findsOneWidget);
    await tester.tap(find.byTooltip('카드형으로 보기'));
    await tester.pumpAndSettle();
    expectDefaultIcon(36);
    expect(
      tester.widget<QuizCard>(find.byType(QuizCard)).grid,
      isTrue,
    );
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Text && widget.semanticsLabel == '화면의 설명 3',
      ),
      findsOneWidget,
    );
    await tester.tap(find.byTooltip('찜하기'));
    await tester.pumpAndSettle();
    expect(find.byType(StartQuizDialog), findsNothing);
    expect(find.byIcon(CupertinoIcons.heart_fill), findsOneWidget);
    await tester.tap(find.byTooltip('목록형으로 보기'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('찜 해제'), findsOneWidget);
    await tester.tap(find.byTooltip('찜한 퀴즈'));
    await tester.pumpAndSettle();
    expect(find.text('내가 찜한 퀴즈 1개'), findsOneWidget);
    expect(find.text('맞추기'), findsOneWidget);
    expectDefaultIcon(32);
    await tester.tap(find.text('인물 맞추기'));
    await tester.pumpAndSettle();
    expect(find.byType(StartQuizDialog), findsOneWidget);
    expect(
      tester
          .widget<StartQuizDialog>(find.byType(StartQuizDialog))
          .model
          .iconUrl,
      _iconUrl,
    );
    await tester.tap(find.byTooltip('닫기'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('찜 해제'));
    await tester.pumpAndSettle();
    expect(find.text('아직 찜한 퀴즈가 없어요'), findsOneWidget);
    expect(find.byType(StartQuizDialog), findsNothing);
    await tester.tap(find.text('홈으로'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('찜하기'), findsOneWidget);
    expect(
      (await SharedPreferences.getInstance()).getStringList(
        'wishlist',
      ),
      isEmpty,
    );
  });

  testWidgets('시작 전 상세 주소를 거부하고 목록 복귀 시 분류·보기·세로 위치를 복원한다', (
    tester,
  ) async {
    final router = await _pumpHome(tester, [
      for (var i = 1; i <= 22; i++)
        _model(200 + i, QuizGroup.other, '기타 항목 $i'),
    ]);
    expect(find.textContaining('등록된 퀴즈가 없어요'), findsOneWidget);
    await tester.drag(find.byType(TabBar), const Offset(-800, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('기타 게임'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('카드형으로 보기'));
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.byKey(const ValueKey(201))).dy,
      tester.getTopLeft(find.byKey(const ValueKey(202))).dy,
    );
    await tester.drag(find.text('퀴즈'), const Offset(0, -420));
    await tester.pumpAndSettle();
    double offset() => tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position
        .pixels;
    final before = offset();
    expect(before, greaterThan(200));
    expect(find.byTooltip('환경설정').hitTestable(), findsOneWidget);
    router.go('/quiz-detail/201');
    await tester.pumpAndSettle();
    expect(find.textContaining('퀴즈 주소를 확인할 수 없습니다.'), findsOneWidget);
    await tester.tap(find.text('목록으로'));
    await tester.pumpAndSettle();
    expect(offset(), closeTo(before, 1));
    expect(
      tester.widget<QuizCard>(find.byType(QuizCard).first).grid,
      isTrue,
    );
    expect(
      tester
          .widget<QuizCard>(find.byType(QuizCard).first)
          .model
          .group,
      QuizGroup.other,
    );
    await tester.drag(
      find.byType(CustomScrollView),
      const Offset(0, 1200),
    );
    await tester.pumpAndSettle();
    expect(find.text('기타 게임').hitTestable(), findsOneWidget);
    expect(find.byTooltip('목록형으로 보기'), findsOneWidget);
  });

  testWidgets('320 폭·큰 글자에서 두 열의 긴 제목과 홀수 마지막 카드가 잘리지 않는다', (
    tester,
  ) async {
    await _pumpHome(tester, [
      _model(1, QuizGroup.guess, '긴 퀴즈 제목을 읽어 보세요'),
      _model(2, QuizGroup.guess, '수도'),
      _model(3, QuizGroup.guess, '인물'),
    ], scale: 2);
    // 확대 글씨에서는 미니게임 페이지 아래의 퀴즈 영역으로 먼저 스크롤한다.
    await tester.drag(find.text('미니게임'), const Offset(0, -200));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byTooltip('카드형으로 보기'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('카드형으로 보기'));
    await tester.pumpAndSettle();
    expect(
      tester.getSize(find.byType(QuizCard).first).height,
      greaterThan(147),
    );
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey(3)),
      180,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey(3)), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

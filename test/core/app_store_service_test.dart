import 'package:clock/clock.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:quiz_monster/core/service/app_store_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('dev.britannio.in_app_review');
  final messenger = TestDefaultBinaryMessengerBinding
      .instance
      .defaultBinaryMessenger;
  final service = AppStoreService();
  final calls = <MethodCall>[];
  var available = true;
  void version(String value) {
    PackageInfo.setMockInitialValues(
      appName: '퀴즈몬스터',
      packageName: 'com.du.quizmonster',
      version: value,
      buildNumber: '1',
      buildSignature: '',
    );
  }

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    version('1.0.0');
    calls.clear();
    available = true;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return call.method == 'isAvailable' ? available : null;
    });
  });
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('다섯 번째 결과부터 요청 가능하며 재실행 후에도 유지한다', () async {
    for (var i = 0; i < 4; i++) {
      expect(await service.recordResult(), isFalse);
    }
    await service.requestIfEligible(() => true);
    expect(calls, isEmpty);
    expect(await AppStoreService().recordResult(), isTrue);
    expect(await AppStoreService().recordResult(), isTrue);
  });

  test('안내창을 지원하지 않거나 비동기 확인 중 화면을 떠나면 기회를 소진하지 않는다', () async {
    SharedPreferences.setMockInitialValues({
      'review.completedRounds': 5,
    });
    available = false;
    await service.requestIfEligible(() => true);
    available = true;
    var checked = false;
    await service.requestIfEligible(() {
      if (checked) return false;
      checked = true;
      return true;
    });
    expect(calls.map((call) => call.method), [
      'isAvailable',
      'isAvailable',
    ]);
    await service.requestIfEligible(() => true);
    expect(calls.last.method, 'requestReview');
  });

  test('같은 버전 또는 120일 미만이면 반복 요청하지 않는다', () async {
    SharedPreferences.setMockInitialValues({
      'review.completedRounds': 5,
    });
    Future<void> request(int day) => withClock(
      Clock.fixed(DateTime.utc(2026).add(Duration(days: day))),
      () => service.requestIfEligible(() => true),
    );
    await request(0);
    await request(120);
    version('1.1.0');
    await request(119);
    expect(
      calls.where((c) => c.method == 'requestReview'),
      hasLength(1),
    );
    await request(120);
    expect(
      calls.where((c) => c.method == 'requestReview'),
      hasLength(2),
    );
  });
}

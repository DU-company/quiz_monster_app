import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_monster/ui/quiz/timing/quiz_sound.dart';

class _Player extends Fake implements AudioPlayer {
  final prepared = Completer<void>();
  Completer<void>? seekGate;
  final calls = <Object>[];

  @override
  Future<void> setReleaseMode(ReleaseMode mode) async =>
      calls.add(mode);

  @override
  Future<void> setSourceAsset(String path) {
    calls.add(path);
    return prepared.future;
  }

  @override
  Future<void> seek(Duration position) async {
    calls.add(position);
    await seekGate?.future;
  }

  @override
  Future<void> resume() async => calls.add('play');

  @override
  Future<void> stop() async => calls.add('stop');

  @override
  Future<void> dispose() async => calls.add('dispose');
}

void main() {
  const lead = Duration(milliseconds: 220);
  late _Player player;
  late TimedSound sound;

  void create() {
    player = _Player();
    sound = TimedSound(
      player,
      'three_counts.mp3',
      const Duration(seconds: 3),
      leadIn: lead,
    );
  }

  testWidgets('효과음을 미리 준비하고 복귀 위치와 준비 지연만큼 건너뛴다', (tester) async {
    create();
    await tester.pump();
    expect(player.calls, [ReleaseMode.stop, 'three_counts.mp3']);
    sound.play(const Duration(milliseconds: 700));
    await tester.pump(const Duration(milliseconds: 80));
    player.prepared.complete();
    await tester.pump();
    expect(player.calls.skip(2), [
      const Duration(seconds: 1),
      'play',
    ]);
    sound.stop();
    await sound.dispose();
    expect(player.calls.skip(4), ['stop', 'dispose']);
  });

  testWidgets('반복음은 준비 도중 한 주기가 지나도 현재 위치부터 반복하고 명시적으로 중지한다', (
    tester,
  ) async {
    player = _Player();
    sound = TimedSound(
      player,
      'audio/qmon_sleep.mp3',
      const Duration(milliseconds: 3150),
      loop: true,
    );
    sound.play(Duration.zero);
    await tester.pump(const Duration(milliseconds: 3200));
    player.prepared.complete();
    await tester.pump();
    sound.stop();
    await sound.dispose();
    expect(player.calls, [
      ReleaseMode.loop,
      'audio/qmon_sleep.mp3',
      const Duration(milliseconds: 50),
      'play',
      'stop',
      'dispose',
    ]);
  });

  testWidgets('짧은 틱은 준비 시간이 걸려도 소리의 첫 부분을 잘라내지 않는다', (tester) async {
    player = _Player();
    sound = TimedSound(
      player,
      'wheel_tick.wav',
      const Duration(milliseconds: 60),
      preserveAttack: true,
    );
    sound.play(Duration.zero);
    await tester.pump(const Duration(milliseconds: 9));
    player.prepared.complete();
    await tester.pump();
    expect(player.calls.skip(2), [Duration.zero, 'play']);
    await sound.dispose();
  });

  testWidgets('준비 중 문제를 넘기면 이전 소리는 재생하지 않고 최신 요청만 실행한다', (
    tester,
  ) async {
    create();
    sound.play(Duration.zero);
    await tester.pump(const Duration(milliseconds: 500));
    sound.stop();
    sound.play(Duration.zero);
    player.prepared.complete();
    await tester.pump();
    expect(player.calls.skip(2), ['stop', lead, 'play']);
    await sound.dispose();
  });

  testWidgets('재생 위치 설정 도중 중지하거나 폐기하면 늦은 재생이 없다', (tester) async {
    create();
    player.prepared.complete();
    player.seekGate = Completer<void>();
    sound.play(Duration.zero);
    await tester.pump();
    expect(player.calls.last, lead);
    sound.stop();
    final disposed = sound.dispose();
    player.seekGate!.complete();
    await disposed;
    sound.play(Duration.zero);
    await tester.pump();
    expect(player.calls.skip(2), [lead, 'stop', 'dispose']);
  });

  testWidgets('경고 구간이 이미 지나면 지연된 음원을 재생하지 않는다', (tester) async {
    create();
    sound.play(Duration.zero);
    await tester.pump(const Duration(seconds: 3));
    player.prepared.complete();
    await tester.pump();
    expect(player.calls, [ReleaseMode.stop, 'three_counts.mp3']);
    await sound.dispose();
  });

  testWidgets('음원 준비에 실패해도 중지·해제는 동작하고 예외가 전파되지 않는다', (tester) async {
    create();
    await tester.pump();
    player.prepared.completeError(StateError('unavailable'));
    sound.play(Duration.zero);
    await tester.pump();
    sound.stop();
    await sound.dispose();
    expect(player.calls, isNot(contains('play')));
    expect(player.calls.last, 'dispose');
    expect(tester.takeException(), isNull);
  });
}

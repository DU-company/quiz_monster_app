import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/ui/quiz/timing/game_clock.dart';

typedef QuizSound = ({
  void Function(Duration offset) play,
  void Function() stop,
});

final countdownBeepProvider = Provider.autoDispose<QuizSound>((ref) {
  final sound = TimedSound(
    AudioPlayer(),
    'beep.mp3',
    const Duration(seconds: 4),
  );
  ref.onDispose(sound.dispose);
  return (play: sound.play, stop: sound.stop);
});

final warningSoundProvider = Provider.autoDispose<QuizSound>((ref) {
  final sound = TimedSound(
    AudioPlayer(),
    'three_counts.mp3',
    const Duration(seconds: 3),
    // 첫 째깍 소리 앞에 있는 무음만 건너뛴다.
    leadIn: const Duration(milliseconds: 220),
  );
  ref.onDispose(sound.dispose);
  return (play: sound.play, stop: sound.stop);
});

class TimedSound {
  TimedSound(
    this._player,
    this._asset,
    this._window, {
    this.leadIn = Duration.zero,
    this.preserveAttack = false,
    this.loop = false,
  }) {
    _enqueue(_prepare);
  }

  final AudioPlayer _player;
  final String _asset;
  final Duration _window;
  final Duration leadIn;
  final bool preserveAttack;
  final bool loop;
  Future<void> _queue = Future.value();
  int _generation = 0;
  bool _prepared = false;
  bool _disposed = false;

  Future<void> _prepare() async {
    await _player.setReleaseMode(
      loop ? ReleaseMode.loop : ReleaseMode.stop,
    );
    await _player.setSourceAsset(_asset);
    _prepared = true;
  }

  void _enqueue(Future<void> Function() action) {
    _queue = _queue.then((_) async {
      try {
        await action();
      } catch (_) {
        // 효과음 실패가 게임 진행이나 다음 중지·해제를 막지 않게 한다.
      }
    });
  }

  void play(Duration offset) {
    if (_disposed) return;
    final generation = ++_generation;
    final delay = gameStopwatch()..start();
    bool valid() =>
        generation == _generation &&
        (loop || offset + delay.elapsed < _window);
    _enqueue(() async {
      if (!valid()) return;
      if (!_prepared) await _prepare();
      if (!valid()) return;
      var position =
          offset + (preserveAttack ? Duration.zero : delay.elapsed);
      if (loop) {
        position = Duration(
          microseconds:
              position.inMicroseconds % _window.inMicroseconds,
        );
      }
      await _player.seek(leadIn + position);
      if (valid()) await _player.resume();
    });
  }

  void stop() {
    if (_disposed) return;
    _generation++;
    _enqueue(_player.stop);
  }

  Future<void> dispose() {
    if (!_disposed) {
      _disposed = true;
      _generation++;
      _enqueue(_player.dispose);
    }
    return _queue;
  }
}

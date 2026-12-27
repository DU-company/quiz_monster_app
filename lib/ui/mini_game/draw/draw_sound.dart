import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/ui/mini_game/draw/view_model/draw_state.dart';
import 'package:quiz_monster/ui/quiz/timing/quiz_sound.dart';

// 착지 후 짧은 잔향까지 재생한다.
const _ballSoundDuration = Duration(milliseconds: 3720);

final drawSoundProvider = Provider.autoDispose
    .family<QuizSound, DrawGame>((ref, game) {
      final tick = game == DrawGame.wheel;
      // 빠르게 이어지는 돌기에도 직전 틱의 꼬리를 끊지 않는다.
      final sounds = List.generate(tick ? 3 : 1, (_) {
        final sound = TimedSound(
          AudioPlayer(),
          tick ? 'wheel_tick.wav' : 'ball_draw.mp3',
          tick
              ? const Duration(milliseconds: 60)
              : _ballSoundDuration,
          preserveAttack: tick,
        );
        ref.onDispose(sound.dispose);
        return sound;
      });
      var next = 0;
      return (
        play: (offset) => sounds[next++ % sounds.length].play(offset),
        stop: () {
          for (final sound in sounds) {
            sound.stop();
          }
        },
      );
    });

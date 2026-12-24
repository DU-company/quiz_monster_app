import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/ui/mini_game/throw/view_model/throw_state.dart';
import 'package:quiz_monster/ui/quiz/timing/quiz_sound.dart';

final throwSoundProvider = Provider.autoDispose
    .family<QuizSound, ThrowGame>((ref, game) {
      final (asset, duration) = switch (game) {
        ThrowGame.dice => (
          'dice_throw.mp3',
          const Duration(milliseconds: 692),
        ),
        ThrowGame.yut => (
          'yut_throw.mp3',
          const Duration(milliseconds: 664),
        ),
      };
      final sound = TimedSound(AudioPlayer(), asset, duration);
      ref.onDispose(sound.dispose);
      return (play: sound.play, stop: sound.stop);
    });

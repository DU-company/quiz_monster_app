import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/ui/quiz/timing/quiz_sound.dart';

const sleepCycle = Duration(milliseconds: 3150);

typedef WakeSounds = ({QuizSound snore, QuizSound click});

final wakeSoundProvider = Provider.autoDispose<WakeSounds>((ref) {
  final snore = TimedSound(
    AudioPlayer(),
    'audio/qmon_sleep.mp3',
    sleepCycle,
    loop: true,
  );
  final click = TimedSound(
    AudioPlayer(),
    'audio/qmon_click.mp3',
    const Duration(milliseconds: 117),
    preserveAttack: true,
  );
  ref.onDispose(snore.dispose);
  ref.onDispose(click.dispose);
  return (
    snore: (play: snore.play, stop: snore.stop),
    click: (play: click.play, stop: click.stop),
  );
});

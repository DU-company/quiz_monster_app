import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/ui/quiz/timing/game_clock.dart';

final imageWaitLimitProvider = Provider(
  (ref) => const Duration(seconds: 5),
);

typedef ImageAttempt = ({int? roundId, int index, int sequence});

enum ImageLoadState { waiting, visible, failed }

final imageLoadProvider = NotifierProvider.autoDispose.family(
  (ImageAttempt attempt) => ImageLoadViewModel(),
);

class ImageLoadViewModel extends Notifier<ImageLoadState> {
  final _deadline = GameClock();

  void setActive(bool active) => _deadline.setActive(active);

  @override
  ImageLoadState build() {
    _deadline.start();
    _deadline.at(
      ref.read(imageWaitLimitProvider),
      () => resolve(false),
    );
    ref.onDispose(_deadline.stop);
    return ImageLoadState.waiting;
  }

  bool resolve(bool success) {
    if (!ref.mounted || state != ImageLoadState.waiting) return false;
    _deadline.stop();
    state = success ? ImageLoadState.visible : ImageLoadState.failed;
    return true;
  }
}

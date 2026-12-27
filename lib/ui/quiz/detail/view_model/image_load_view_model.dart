import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/ui/quiz/timing/game_clock.dart';

final imageWaitLimitProvider = Provider(
  (ref) => const Duration(seconds: 5),
);

typedef ImageAttempt = ({int? roundId, int index, int sequence});

enum ImageLoadState { waiting, visible, failed, timedOut }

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
      () => _finish(ImageLoadState.timedOut),
    );
    ref.onDispose(_deadline.stop);
    return ImageLoadState.waiting;
  }

  bool resolve(bool success) => _finish(
    success ? ImageLoadState.visible : ImageLoadState.failed,
  );

  bool _finish(ImageLoadState result) {
    if (!ref.mounted || state != ImageLoadState.waiting) return false;
    _deadline.stop();
    state = result;
    return true;
  }
}

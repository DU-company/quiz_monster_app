import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

final imageWaitLimitProvider = Provider(
  (ref) => const Duration(seconds: 5),
);

typedef ImageAttempt = ({int? roundId, int index, int sequence});

enum ImageLoadState { waiting, visible, failed }

final imageLoadProvider = NotifierProvider.autoDispose.family(
  (ImageAttempt attempt) => ImageLoadViewModel(),
);

class ImageLoadViewModel extends Notifier<ImageLoadState> {
  late Timer _deadline;

  @override
  ImageLoadState build() {
    _deadline = Timer(
      ref.read(imageWaitLimitProvider),
      () => resolve(false),
    );
    ref.onDispose(_deadline.cancel);
    return ImageLoadState.waiting;
  }

  bool resolve(bool success) {
    if (!ref.mounted || state != ImageLoadState.waiting) return false;
    _deadline.cancel();
    state = success ? ImageLoadState.visible : ImageLoadState.failed;
    return true;
  }
}

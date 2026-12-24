import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

class QuizImageFrames extends ImageStreamCompleter {
  void emit(ui.Image image) =>
      setImage(ImageInfo(image: image.clone()));
  void fail() => reportError(exception: StateError('decode failed'));
}

class ControlledQuizImage extends ImageProvider<ControlledQuizImage> {
  final frames = QuizImageFrames();

  @override
  Future<ControlledQuizImage> obtainKey(
    ImageConfiguration configuration,
  ) => SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(
    ControlledQuizImage key,
    ImageDecoderCallback decode,
  ) => frames;
}

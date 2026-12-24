import 'package:flutter/widgets.dart';

/// 한국어는 공백에서 먼저 줄을 바꾼다. 화면 읽기에는 원문을 제공한다.
String keepQuizWordsTogether(String text) => text.replaceAllMapped(
  RegExp(r'\S+'),
  (word) => word[0]!.characters.join('\u2060'),
);

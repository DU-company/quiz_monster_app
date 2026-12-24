import 'package:flutter_riverpod/legacy.dart';

final levelProvider = StateProvider<int?>((ref) => null);

String levelLabel(int? level) => switch (level) {
  1 => '쉬움',
  2 => '보통',
  3 => '어려움',
  _ => '랜덤',
};

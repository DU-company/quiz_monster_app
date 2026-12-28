import 'package:flutter_riverpod/legacy.dart';

final levelProvider = StateProvider<int?>((ref) => null);

const levelIconAssets = <int?, String>{
  null: 'assets/icons/level/random.svg',
  1: 'assets/icons/level/easy.svg',
  2: 'assets/icons/level/normal.svg',
  3: 'assets/icons/level/hard.svg',
};

String levelLabel(int? level) => switch (level) {
  1 => '쉬움',
  2 => '보통',
  3 => '어려움',
  _ => '랜덤',
};

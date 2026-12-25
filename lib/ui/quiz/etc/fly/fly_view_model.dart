import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/ui/quiz/etc/fly/fly_field.dart';
import 'package:quiz_monster/ui/quiz/etc/fly/fly_state.dart';
import 'package:quiz_monster/ui/quiz_settings/level/level_provider.dart';

final flyRandomProvider = Provider<Random>((ref) => Random());

// 같은 화면의 타이머 갱신이나 크기 변경은 새 문제가 아니다.
final flyViewModelProvider = Provider.autoDispose.family((
  ref,
  Object question,
) {
  final random = ref.read(flyRandomProvider);
  return FlyState(
    rollFlyCount(ref.read(levelProvider), random),
    random,
  );
});

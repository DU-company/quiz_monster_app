import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/ui/mini_game/draw/view_model/draw_state.dart';

typedef DrawSettings = ({
  List<String> entries,
  List<int> multipliers,
});

/// 게임 화면이 닫혀도 루트 ProviderScope가 살아 있는 동안만 설정을 유지한다.
final drawSettingsProvider = NotifierProvider.family(
  DrawSettingsNotifier.new,
);

class DrawSettingsNotifier extends Notifier<DrawSettings> {
  DrawSettingsNotifier(DrawGame _);

  @override
  DrawSettings build() => (entries: const [], multipliers: const []);

  void update(DrawSettings settings) {
    // 당첨자, 진행 단계, 추첨 내역은 화면에만 남긴다.
    state = settings;
  }
}

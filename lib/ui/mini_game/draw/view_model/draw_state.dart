import 'package:flutter/widgets.dart' show StringCharacters;

enum DrawGame {
  wheel(6),
  balls(6);

  const DrawGame(this.maxLength);

  final int maxLength;
}

enum DrawPhase { ready, running, settled }

String? drawEntryError(DrawGame game, String raw) {
  if (raw.contains(RegExp(r'[\r\n\u0085\u2028\u2029]'))) {
    return '줄바꿈 없이 하나씩 입력해 주세요.';
  }
  final entry = raw.trim();
  if (entry.isEmpty) {
    return game == DrawGame.wheel ? '항목을 입력해 주세요.' : '이름을 입력해 주세요.';
  }
  if (entry.characters.length > game.maxLength) {
    return '${game.maxLength}자 이내로 입력해 주세요.';
  }
  return null;
}

({List<String> entries, String? error}) validateDrawEntries(
  DrawGame game,
  List<String> values,
) {
  final entries = <String>[];
  for (final (i, value) in values.indexed) {
    final error = drawEntryError(game, value);
    if (error != null) {
      return (
        entries: const <String>[],
        error: '${i + 1}번째 항목을 확인해 주세요. $error',
      );
    }
    entries.add(value.trim());
  }
  return (entries: List<String>.unmodifiable(entries), error: null);
}

Map<int, String> drawEntryLabels(List<String> entries) {
  final total = <String, int>{};
  for (final name in entries) {
    total[name] = (total[name] ?? 0) + 1;
  }
  final seen = <String, int>{};
  final labels = <int, String>{};
  for (final (id, name) in entries.indexed) {
    final order = seen[name] = (seen[name] ?? 0) + 1;
    labels[id] = total[name] == 1 ? name : '$name $order';
  }
  // 사용자가 직접 입력한 '민지 1'과 자동으로 붙인 순번까지 겹치면 항목 순서로 구분한다.
  if (labels.values.toSet().length != entries.length) {
    return {
      for (final (id, name) in entries.indexed) id: '${id + 1}·$name',
    };
  }
  return labels;
}

class DrawState {
  DrawState({
    required this.entries,
    this.runId = 0,
    this.phase = DrawPhase.ready,
    this.history = const [],
    this.winnerId,
    this.multipliers = const [],
  });

  final List<String> entries;
  final int runId;
  final DrawPhase phase;
  final List<int> history;
  final int? winnerId;
  final List<int> multipliers;

  late final Map<int, String> labels = Map.unmodifiable(
    drawEntryLabels(entries),
  );

  // 추첨볼만 정착한 ID를 기록하므로 돌림판은 항상 전체 항목이 후보가 된다.
  late final List<int> candidates = List.unmodifiable(
    labels.keys.toSet()..removeAll(history),
  );

  bool get exhausted => entries.isNotEmpty && candidates.isEmpty;
  String display(int id) => labels[id]!;
}

enum VoteChoice {
  common('공공'),
  personal('개인');

  const VoteChoice(this.label);
  final String label;
  String get title => '$label의 이익';
}

class PublicGoodSettings {
  static const minPlayers = 3;
  static const maxPlayers = 20;
  static const defaultCommon = '1인당 1,000원 기부';

  const PublicGoodSettings({
    this.players = 5,
    this.topic = '편의점 안주 사기',
    this.common = defaultCommon,
    this.personal = '기부금 면제',
    this.penalty = '술 한 잔',
    this.disclose = true,
  });

  final int players;
  final String topic;
  final String common;
  final String personal;
  final String penalty;
  final bool disclose;

  static int quorumFor(int players) => players ~/ 2 + 1;
  int get quorum => quorumFor(players);

  bool get isValid =>
      players >= minPlayers &&
      players <= maxPlayers &&
      [
        topic,
        common,
        personal,
      ].every((value) => value.trim().isNotEmpty);

  String action(VoteChoice choice) =>
      choice == VoteChoice.common ? common : personal;

  String? penaltyFor(VoteChoice choice) {
    final value = penalty.trim();
    return choice == VoteChoice.personal && value.isNotEmpty
        ? value
        : null;
  }
}

/// 익명 투표는 매번 합계만 갱신하고 번호나 투표 순서는 보관하지 않는다.
class BallotBox {
  const BallotBox(this.settings)
    : total = 0,
      common = 0,
      _commonSeats = const [];

  BallotBox._(
    this.settings,
    this.total,
    this.common,
    this._commonSeats,
  );

  final PublicGoodSettings settings;
  final int total;
  final int common;
  final List<int> _commonSeats;

  int get personal => total - common;
  bool get full => total == settings.players;
  bool get passed => full && common >= settings.quorum;
  int get donation =>
      passed && settings.common == PublicGoodSettings.defaultCommon
      ? common * 1000
      : 0;

  BallotBox cast(VoteChoice choice) {
    if (full) return this;
    final forCommon = choice == VoteChoice.common;
    return BallotBox._(
      settings,
      total + 1,
      common + (forCommon ? 1 : 0),
      settings.disclose && forCommon
          ? [..._commonSeats, total + 1]
          : _commonSeats,
    );
  }

  List<int> voters(VoteChoice choice) {
    if (!full || !settings.disclose) return const [];
    return [
      for (int seat = 1; seat <= total; seat++)
        if (_commonSeats.contains(seat) ==
            (choice == VoteChoice.common))
          seat,
    ];
  }
}

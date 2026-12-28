/// record_mini_game_start에 보내는 고정 키. 참가자와 추첨 결과는 포함하지 않는다.
enum MiniGameKey {
  dice,
  yut,
  wheel,
  balls,
  wake,
  reaction,
  senseTimer;

  String get rpcKey => this == senseTimer ? 'sense_timer' : name;
}

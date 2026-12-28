-- quiz-icons 버킷에 동일한 이름의 SVG를 먼저 업로드한다.
do $$
declare
  icon constant text := 'b15988ae-ef98-4d4a-9550-cad1e63e98bf.svg';
  guide uuid;
begin
  if exists (select from public.quiz where game_type = 'sense_timer') then return; end if;
  if not exists (select from storage.objects where bucket_id = 'quiz-icons' and name = icon
                 and metadata->>'mimetype' = 'image/svg+xml') then
    raise exception 'Sense timer SVG not found';
  end if;
  insert into public.quiz_icons (path, name) values (icon, '감각 타이머');
  insert into public.quiz_guide (name, play_mode, instructions)
  values ('감각 타이머', 'individual', array[
    '시작을 누르면 첫 1초만 시간 표시.',
    '목표 시간이 됐다고 느낄 때 멈추기.',
    '5회 측정 후 평균 오차가 가장 작은 사람 승리.'
  ]) returning id into guide;
  insert into public.quiz
    (title, "subTitle", "desc", "isEtc", "hasPass", game_type, quiz_group, icon_path, description, guide_id)
  values (
    '감각 타이머', '눈 감고도 5초 가능?',
    E'(개인전)\n첫 1초 뒤에 숫자가 사라지는 타이머.\n목표 시간에 맞춰 멈추기. 5회 평균 오차가 가장 작은 사람 승리.',
    true, false, 'sense_timer', 'other', icon,
    E'숫자가 사라진 뒤,\n감으로 목표 시간 맞히기.', guide
  );
end $$;

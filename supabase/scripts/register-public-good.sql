-- quiz-icons에 동일한 UUID의 SVG를 업로드한 뒤 실행한다.
do $$
declare
  icon constant text := '15ac48d3-0d0a-45c8-a8de-d5bc35ddb877.svg';
  guide uuid;
begin
  if exists (select from public.quiz where game_type = 'public_good') then return; end if;
  if not exists (select from storage.objects where bucket_id = 'quiz-icons' and name = icon
                 and metadata->>'mimetype' = 'image/svg+xml') then
    raise exception 'Public good SVG not found';
  end if;
  insert into public.quiz_icons (path, name) values (icon, '공공의 이익');
  insert into public.quiz_guide (name, play_mode, min_players, instructions)
  values ('공공의 이익', 'group', 3, array[
    '주제와 두 선택지를 정한 뒤 한 명씩 비밀투표.',
    '공공이 과반수면 각자 선택한 내용 적용.',
    '동점이거나 개인이 더 많으면 개인의 이익만 적용.',
    '페널티를 설정한 경우 개인 선택자에게만 적용.'
  ]) returning id into guide;
  insert into public.quiz
    (title, "subTitle", "desc", "isEtc", "hasPass", game_type, quiz_group, icon_path, description, guide_id)
  values (
    '공공의 이익', '다 같이 낼까, 나만 빠질까?',
    E'(단체전)\n공공과 개인 중 하나를 선택하는 비밀투표.\n공공이 과반수일 때만 공공의 이익 성립.',
    true, false, 'public_good', 'other', icon,
    E'편의점 안주 값, 같이 낼 사람은 몇 명?\n주제와 선택지는 자유롭게 변경 가능.', guide
  );
end $$;

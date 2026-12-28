-- 문항이 없는 감각 타이머도 기존 반응속도 게임과 같은 방식으로 처리한다.
alter table public.quiz
  drop constraint dashboard_game_type,
  add constraint dashboard_game_type
  check (game_type in ('image', 'question', 'pass', 'liar', 'fly', 'reaction', 'sense_timer'));

-- 대시보드의 단건/일괄 입력 검증에서 문항을 받지 않는 유형만 확장한다.
do $$
declare
  fn text;
  previous text := $types$kind in ('fly','reaction')$types$;
  updated text := $types$kind in ('fly','reaction','sense_timer')$types$;
begin
  for fn in
    select pg_get_functiondef(oid) from pg_proc
    where oid in (
      'public.dashboard_validate_item()'::regprocedure,
      'public.dashboard_insert_items(bigint,jsonb)'::regprocedure
    )
  loop
    if strpos(fn, updated) > 0 then continue; end if;
    if strpos(fn, previous) = 0 then
      raise exception 'Unexpected quiz item validation contract';
    end if;
    execute replace(fn, previous, updated);
  end loop;
end $$;

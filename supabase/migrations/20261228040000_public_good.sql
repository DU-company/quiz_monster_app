-- 투표 내용은 기기 내에서 처리한다. 문항 입력 대상에서만 제외한다.
do $$
declare
  fn text;
  previous text := $types$kind in ('fly','reaction','sense_timer')$types$;
  updated text := $types$kind in ('fly','reaction','sense_timer','public_good')$types$;
begin
  perform set_config('lock_timeout', '3s', true);
  alter table public.quiz
    drop constraint dashboard_game_type,
    add constraint dashboard_game_type
    check (game_type in ('image', 'question', 'pass', 'liar', 'fly', 'reaction', 'sense_timer', 'public_good'));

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

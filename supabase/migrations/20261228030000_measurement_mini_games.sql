-- 구버전의 퀴즈와 누적 통계는 유지하고 미니게임 집계 키만 확장한다.
alter table public.mini_game_start_daily_counts
  drop constraint mini_game_start_daily_counts_game_key_check,
  add constraint mini_game_start_daily_counts_game_key_check
  check (game_key in ('dice', 'yut', 'wheel', 'balls', 'wake', 'reaction', 'sense_timer'));

create or replace function public.record_mini_game_start(p_game_key text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  recorded_at_ timestamptz := statement_timestamp();
begin
  if p_game_key is null or p_game_key not in ('dice', 'yut', 'wheel', 'balls', 'wake', 'reaction', 'sense_timer') then
    raise exception 'Unknown mini game' using errcode = '22023';
  end if;

  insert into public.mini_game_start_daily_counts as counts
    (game_key, stat_date, start_count, updated_at)
  values (p_game_key, (recorded_at_ at time zone 'Asia/Seoul')::date, 1, recorded_at_)
  on conflict (stat_date, game_key) do update
    set start_count = counts.start_count + 1,
        updated_at = greatest(counts.updated_at, excluded.updated_at);
end;
$$;

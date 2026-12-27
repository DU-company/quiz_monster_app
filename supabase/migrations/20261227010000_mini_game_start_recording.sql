-- 앱의 퀴즈 ID와 분리해 미니게임 실행 횟수만 한국 날짜별로 집계한다.
create table public.mini_game_start_daily_counts (
  game_key text not null check (game_key in ('dice', 'yut', 'wheel', 'balls')),
  stat_date date not null,
  start_count bigint not null default 0 check (start_count >= 0),
  updated_at timestamptz not null default now(),
  primary key (stat_date, game_key)
);

alter table public.mini_game_start_daily_counts enable row level security;
revoke all on public.mini_game_start_daily_counts from public, anon, authenticated;
grant select on public.mini_game_start_daily_counts to authenticated;
create policy dashboard_mini_game_start_counts_read
  on public.mini_game_start_daily_counts for select to authenticated
  using (public.is_dashboard_admin());

create function public.record_mini_game_start(p_game_key text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  recorded_at_ timestamptz := statement_timestamp();
begin
  if p_game_key is null or p_game_key not in ('dice', 'yut', 'wheel', 'balls') then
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

revoke all on function public.record_mini_game_start(text) from public;
grant execute on function public.record_mini_game_start(text) to anon, authenticated;

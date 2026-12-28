-- 로컬 격리 DB 전용. is_dashboard_admin()은 test.admin 플래그로 대체한다.
begin;
do $$ begin
  if current_database() <> 'quiz_statistics_mini_test' then
    raise exception 'Requires isolated quiz_statistics_mini_test database';
  end if;
end $$;
set local role anon;
select public.record_mini_game_start('dice');
select public.record_mini_game_start('dice');
select public.record_mini_game_start('wheel');
select public.record_mini_game_start('wake');
select public.record_mini_game_start('reaction');
select public.record_mini_game_start('sense_timer');
do $$
declare
  game text;
begin
  foreach game in array array[null, '', 'quiz', 'DICE', 'balls '] loop
    begin
      perform public.record_mini_game_start(game);
      raise exception 'Unexpected game accepted';
    exception when invalid_parameter_value then null;
    end;
  end loop;
  begin
    perform * from public.mini_game_start_daily_counts;
    raise exception 'anon can read';
  exception when insufficient_privilege then null;
  end;
  assert not has_table_privilege(current_user,'public.mini_game_start_daily_counts','INSERT, UPDATE, DELETE, TRUNCATE');
end $$;
set local role authenticated;
select public.record_mini_game_start('yut');
select public.record_mini_game_start('balls');
do $$ begin
  assert not exists (select from public.mini_game_start_daily_counts), 'non-admin can read';
  assert not has_table_privilege(current_user,'public.mini_game_start_daily_counts','INSERT, UPDATE, DELETE, TRUNCATE');
end $$;
set local test.admin = 'yes';
do $$ begin
  assert (select count(*) = 7 and sum(start_count) = 8 from public.mini_game_start_daily_counts);
  assert (select start_count = 2 from public.mini_game_start_daily_counts where game_key = 'dice');
  assert not exists (select from public.mini_game_start_daily_counts where stat_date <> (updated_at at time zone 'Asia/Seoul')::date);
end $$;
rollback;

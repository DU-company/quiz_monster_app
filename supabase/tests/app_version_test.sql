-- 새 격리 DB에 마이그레이션을 적용한 직후 실행한다.
begin;

do $$
declare
  client text;
begin
  assert (select count(*) = 2 from public.app_version
          where min_version = '0.0.0' and latest_version = '0.0.0');
  assert (select relrowsecurity from pg_class where oid = 'public.app_version'::regclass);
  foreach client in array array['anon', 'authenticated'] loop
    assert has_table_privilege(client, 'public.app_version', 'SELECT');
    assert not has_table_privilege(client, 'public.app_version', 'INSERT, UPDATE, DELETE, TRUNCATE');
  end loop;

  update public.app_version set min_version = '1.1.9', latest_version = '1.1.10'
    where platform = 'android';
  begin
    update public.app_version set min_version = '1.1.11' where platform = 'android';
    raise exception '최소 버전이 최신 버전보다 높습니다';
  exception when check_violation then null;
  end;
  begin
    update public.app_version set latest_version = '2.0';
    raise exception '잘못된 버전 형식이 허용되었습니다';
  exception when check_violation then null;
  end;
  begin
    insert into public.app_version (platform) values ('web');
    raise exception '지원하지 않는 플랫폼이 허용되었습니다';
  exception when check_violation then null;
  end;
end $$;

set local role anon;
do $$ begin
  assert (select latest_version = '1.1.10' from public.app_version where platform = 'android');
end $$;
set local role authenticated;
do $$ begin
  assert (select latest_version = '0.0.0' from public.app_version where platform = 'ios');
end $$;

rollback;

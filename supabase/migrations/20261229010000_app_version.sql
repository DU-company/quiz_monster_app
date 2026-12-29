-- Android와 iOS의 배포 시점이 다르므로 정책을 따로 관리한다.
create table public.app_version (
  platform text primary key check (platform in ('android', 'ios')),
  min_version text not null default '0.0.0',
  latest_version text not null default '0.0.0',
  required_title text,
  required_message text,
  optional_title text,
  optional_message text,
  constraint valid_min_version check (
    min_version ~ '^(0|[1-9][0-9]{0,8})([.](0|[1-9][0-9]{0,8})){2}$'
  ),
  constraint valid_latest_version check (
    latest_version ~ '^(0|[1-9][0-9]{0,8})([.](0|[1-9][0-9]{0,8})){2}$'
  ),
  constraint ordered_versions check (
    string_to_array(min_version, '.')::integer[] <=
    string_to_array(latest_version, '.')::integer[]
  )
);

alter table public.app_version enable row level security;
revoke all on public.app_version from public, anon, authenticated;
grant select on public.app_version to anon, authenticated;
create policy read_app_version on public.app_version
  for select to anon, authenticated using (true);

-- 처음에는 어떤 버전에도 안내하지 않는다. 스토어 배포 확인 후 값을 올린다.
insert into public.app_version (platform) values ('android'), ('ios');

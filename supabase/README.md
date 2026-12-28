# 알림 토큰 저장소

이 디렉터리는 앱의 알림 기능만 관리한다. 기존 대시보드 마이그레이션과 `.supabase-local/`의 로컬 데이터는 옮기거나 삭제하지 않는다. 기존 알림 배포 상태는 NOTIFICATION_SETUP.md를 참고한다. 이번 예약 확장은 아직 원격에 적용하지 않았다.

## 데이터 계약

`push_tokens`는 다음 6개 필드만 사용한다.

| 필드            | 용도                                        |
| --------------- | ------------------------------------------- |
| installation_id | 설치별 UUID 기본키                          |
| credential_hash | 설치 비밀값의 SHA-256 해시                  |
| fcm_token       | 현재 FCM 주소, 없으면 null                  |
| enabled         | 앱 선택 ON과 OS 권한 허용을 모두 만족하는지 |
| revision        | 늦게 도착한 이전 요청을 거절하는 요청 번호  |
| updated_at      | 서버가 마지막으로 반영한 시각               |

OS 권한과 사용자 선택은 앱이 따로 보관하고 서버에는 합쳐진 enabled를 보낸다. platform, 생성 시각, 토큰 교체 시각, 별도 무효화 시각은 저장하지 않는다. `push_token_rate_limits`는 전역·설치별 요청 제한을 여러 API 인스턴스가 공유하기 위한 보조 테이블이다.

설치 ID와 난수 비밀값, 요청 내용과 번호를 하나의 OS 보안 저장 항목으로 먼저 보관한다. Android에서는 해당 저장 파일만 백업/기기 이전에서 제외하고 iOS에서는 this-device Keychain을 사용한다. iOS 삭제·재설치 시 Keychain이 남을 수 있다. 저장소 오류를 새 설치 생성으로 숨기지 않는다. 사용자 선택은 SharedPreferences에도 보관하지만 보안 저장소의 최신 선택이 우선한다.

## API

`POST /functions/v1/notification-installations`, Content-Type: application/json, `X-Installation-Secret`: 설치별 32바이트 난수의 64자리 소문자 hex.

- 등록 body: action=register, installation_id. 새 설치는 비활성 revision 0으로 생성한다.
- 동기화 body: action=sync, installation_id, revision, enabled, fcm_token. OFF이면 token은 null이어도 된다.
- 성공 응답: revision, enabled. 토큰·비밀값·해시는 응답에 포함하지 않는다.
- 같은 번호와 같은 내용은 재전송 가능하다. 낮은 번호나 같은 번호의 다른 내용은 409다. 타 설치의 토큰을 빼앗지 않고 token_conflict를 반환한다.
- 401은 설치 인증 오류, 409는 revision/token 충돌, 429는 빈도 제한, 503은 서버 일시 실패다. 앱은 선택을 보관하고 다음 실행/복귀에서 다시 동기화한다. 충돌은 새 선택 또는 사용자의 재등록 동작으로 복구한다.

요청은 최대 8 KiB, 토큰은 최대 4096자다. 현재 분당 전역 register 30회, sync 1000회, 설치별 60회로 제한한다. 앱이 매 동기화 전 register를 호출하므로 register 한도는 기존 설치의 동기화에도 적용된다. 실제 사용량에 맞는 한도 조정은 운영 적용 전에 필요하다. 전역 한도는 익명 등록 남용을 제한하지만 공격자가 전체 한도를 소진하는 문제까지 해결하지는 않는다.

앱의 테이블 직접 접근과 RPC 실행은 금지한다. Edge Function에서만 서버 키로 등록 RPC를 호출하며 매번 설치 비밀값을 검증한다. 등록 함수는 verify_jwt=false이고 설치 비밀값을 검증한다. 별도 발송 함수는 서버 전용 발송 키로 인증한다. 서버 키는 앱에 넣지 않는다.

## 발송 담당 계약

서버 역할로 `notification_active_tokens()`를 호출하면 enabled=true이면서 토큰이 있는 설치 ID/토큰만 반환한다. 발송 직전에 조회하고, 발송에 실패한 **현재 토큰**만 `notification_invalidate_token(p_installation_id, p_fcm_token)`으로 무효화한다. 이미 새 토큰으로 바뀌었으면 false이고 새 값은 유지된다.

무효화는 토큰을 null, enabled를 false로 만들고 revision은 유지한다. 기존 요청 재전송은 충돌로 거절된다. 더 높은 번호의 새 요청은 같은 토큰도 다시 등록할 수 있으므로 영구 실패 토큰은 클라이언트가 새 FCM 토큰을 발급받도록 해야 한다. Phase 5에서 발송 큐와 서버 발송 API를 추가했다. 오프라인 OFF는 서버에 동기화될 때까지 발송을 막을 수 없다.

## 적용·복구

1. 관리 대상 DB와 기존 migration 이력을 확인하고, 기존 스키마를 복사한 **격리 로컬 DB**에 먼저 적용한다. 이 디렉터리만으로 기존 퀴즈 DB 전체를 재구축할 수 없다.
2. `migrations/20261003010000_notification_installations.sql`을 적용한다. 기존 퀴즈 객체는 수정하지 않는다. 로컬 데이터를 지우는 reset은 사용하지 않는다.
3. `tests/notification_installations_test.sql`을 실행한다. 테스트는 트랜잭션을 rollback하여 테스트 행을 남기지 않는다.
4. Edge Function에 테스트 DB의 SUPABASE_URL/SUPABASE_SERVICE_ROLE_KEY를 주입해 구동한다. 키와 토큰은 명령 로그에 출력하지 않는다.
5. 필요하면 `rollback/notification_installations.sql`로 이번에 추가한 객체만 제거한다. 알림 데이터는 삭제되므로 적용 대상과 백업을 확인한다. migration 이력 도구를 사용했다면 이력도 해당 도구의 절차에 맞게 관리한다.
6. 원격 적용은 대상 프로젝트를 확인하고 별도로 실행한다. migration 적용 후 Edge Function을 배포하고 테스트 설치의 등록/OFF를 확인한다.

검증 명령 예시(환경변수는 로컬 테스트 환경으로 미리 설정):

```sh
psql "$NOTIFICATION_TEST_DB_URL" -v ON_ERROR_STOP=1 -f supabase/migrations/20261003010000_notification_installations.sql
psql "$NOTIFICATION_TEST_DB_URL" -v ON_ERROR_STOP=1 -f supabase/tests/notification_installations_test.sql
deno test supabase/functions/notification-installations/handler_test.ts
flutter test test/data test/ui
flutter test test/data/notification_api_integration_test.dart
```

실제 API 통합 테스트는 NOTIFICATION_TEST_URL과 NOTIFICATION_TEST_ANON_KEY가 필요하며 미설정이면 skip된다. 이 테스트는 가짜 토큰의 테스트 설치를 생성하므로 격리 DB에만 실행한다. 실제 Firebase 토큰 발급·기기 알림 수신을 대신하지 않는다.

## 로컬 검증 기록 (2026-10-03)

- 기존 로컬 DB의 스키마만 별도 테스트 DB에 복사하여 migration과 SQL 테스트 통과.
- 실제 PostgREST + Deno handler + Flutter DataSource/Repository 통합 테스트 1개 통과: 등록, 교체, OFF, 재생성 후 선택 유지, 잘못된 비밀값, 오래된 ON, 직접 조회 차단.
- Edge handler 단위 테스트 10개, 앱/퀴즈 테스트 54개 통과. 환경변수 없는 일반 테스트에서는 실제 API 테스트 1개 skip.
- 적용 후 복구 SQL 실행 시 기존 스키마·정책·권한 보존 확인. Android 디버그 빌드, 변경 Dart 포맷, diff 검사 통과.
- flutter analyze는 기존 MyApp 참조 오류 등을 포함한 106건으로 실패했고 변경 알림 코드 진단은 없다.
- Firebase/APNs 연결, iOS 빌드와 실기기 수신, Supabase Edge 런타임 배포 검증은 실제 환경 준비 후 검증 대상.

## Phase 5 서버 발송

신규 `functions/send-notification/`은 FCM HTTP v1, 서버 OAuth, 작업별 발송·재시도·무효 토큰 정리를 처리한다. `20261003020000_notification_delivery.sql`의 push_jobs/push_deliveries는 중복 방지와 부분 실패를 기록하고 push_tokens 구조는 유지한다. 수동 호출·비활성 스케줄 설치와 계정 준비는 [NOTIFICATION_SETUP.md](NOTIFICATION_SETUP.md)에 정리했다.

Phase 5 검증: Deno 테스트 61개, 실제 격리 DB/PostgREST + handler 통합 1개, SQL 큐·권한·복구 테스트 통과. 스케줄 생성 SQL은 stub 확장에서 한국 시간/요일 변환·비활성 설치·인용 처리·제거를 검증했다. 실제 pg_cron/pg_net 실행과 원격 배포·실기기 발송은 미실행이다. 앱 회귀 54개 통과(환경변수 없는 API 1개 skip), analyze 기존 106건.

추가 검증 명령:

```sh
deno test --allow-read --allow-write supabase/functions/notification-installations/handler_test.ts supabase/functions/send-notification supabase/scripts
deno check supabase/functions/send-notification/index.ts supabase/scripts/*.ts
deno lint supabase/functions/send-notification supabase/scripts
deno fmt --check supabase/functions/send-notification supabase/scripts
```

`tests/notification_delivery_integration_test.ts`는 격리 PostgREST 직접 주소 NOTIFICATION_TEST_REST_URL과 서버 키 NOTIFICATION_TEST_SERVICE_KEY를 환경변수로 받아 실제 DB와 모의 FCM을 연결한다. 외부 FCM은 호출하지 않는다. `tests/notification_schedule_test.sql`은 quiz_notifications_로 시작하는 일회용 DB에서만 실행하며 실제 cron/net 스키마가 있으면 거부한다. 상대경로 구조를 유지해 psql -f로 실행한다.

## 대시보드 예약 확장 (Phase 2, 운영 미적용)

`migrations/20261004010000_notification_scheduling.sql`은 기존 두 알림 SQL 이후 적용한다. 기존 4개 테이블과 설치 API를 유지하고 예약 시각·시작 여부·출처·즉시/예약 구분만 추가한다. 발송 API의 예약 요청과 워커 처리 예산은 [NOTIFICATION_SETUP.md](NOTIFICATION_SETUP.md), 데이터 보존 복구는 [rollback/notification_scheduling.md](rollback/notification_scheduling.md)를 따른다.

격리 `quiz_notifications_` 접두사 DB에서 다음 순서로 검증한다. 기존 앱 DB를 초기화하지 않으며 실제 FCM을 호출하지 않는다.

1. 두 기존 알림 SQL → 신규 예약 SQL 적용.
2. `tests/notification_installations_test.sql`, `tests/notification_delivery_test.sql`, `tests/notification_scheduling_test.sql` 실행. 테스트 데이터는 rollback한다.
3. `tests/notification_schedule_test.sql`로 비활성 크론 설치와 워커 단독 재설치가 금·토 설정을 보존하는지 확인한다. 이 테스트는 실제 cron/net 대신 격리 스텁을 사용한다.
4. 앞의 Deno test/check/lint/fmt 명령으로 기존 전송과 예약/배치 처리 테스트를 실행한다.

실제 pg_cron/pg_net 실행, Firebase 수신, 네트워크 포함 운영 처리량은 별도 배포 검증 대상이다. 예약 대기 중에는 remaining=0일 수 있으므로 state=waiting을 완료로 해석하지 않는다.


## 퀴즈 시작 통계 RPC (Phase 2)

`record_quiz_start(p_quiz_id bigint) returns void`는 비로그인 앱의 통계 전송 API다. 기존 `quiz_start_daily_counts`에 서버 KST 날짜로 1씩 원자적으로 증가시키고 `updated_at`을 요청 시작 시각으로 갱신한다. 동시 요청의 처리 순서에 따라 시각은 역행할 수 있지만 count 증가에는 영향을 주지 않는다.

- 의존 테이블은 웹 저장소의 `202610040004_quiz_start_daily_counts.sql`로 이미 관리된다. 테이블이 없으면 먼저 적용 이력을 조사한다. 이 앱 디렉터리만 `db reset`하거나 기존 원격 migration을 재실행하지 않는다.
- 신규 migration: `migrations/20261008010000_quiz_start_recording.sql`. 신규 함수만 생성하며 기존 테이블/RLS/퀴즈 RPC는 변경하지 않는다.
- anon/authenticated는 이 RPC만 실행할 수 있다. 테이블 직접 쓰기는 계속 차단되고 관리자 조회 정책도 유지된다. 공개 RPC는 실행 사실을 증명하거나 사용자별 호출을 인증하지 않는다.
- 앱은 ID만 전달하고 응답 유실·오프라인을 허용한다. 자동 재시도/서버 이벤트 중복 제거는 없다. 통계 전송 함수·호출 지점의 한 줄 주석은 앱 연결 단계에 적용한다(SQL에서는 `-- 통계 API 전송` 사용).

### 로컬 검증

원본 로컬 DB의 public/auth 스키마와 소유권·권한을 복사한 별도 `quiz_statistics_` 접두사 DB를 사용한다. quiz 카테고리 데이터만 넣고 실제 사용자/통계 데이터는 복사하지 않는다. auth 스키마 복원에는 로컬 supabase_admin 역할이 필요하다. public 스키마를 재생성하면 원본의 기본 PUBLIC USAGE가 누락될 수 있으므로 원본 ACL과 대조해 복사본만 맞춘다.

```sh
# DATABASE에는 직접 만든 격리 검증 DB 이름만 지정한다.
docker exec -i supabase_db_quiz_monster_local psql -U postgres -d "$DATABASE" -v ON_ERROR_STOP=1 < supabase/migrations/20261008010000_quiz_start_recording.sql
docker exec -i supabase_db_quiz_monster_local psql -U supabase_admin -d "$DATABASE" -v ON_ERROR_STOP=1 < supabase/tests/quiz_start_recording_test.sql
python3 supabase/tests/quiz_start_recording_concurrency_test.py supabase_db_quiz_monster_local "$DATABASE"
```

SQL 테스트는 권한·잘못된 ID·관리자 조회·KST 자정 경계·갱신 시각을 검증하고 ROLLBACK한다. 시계 고정은 테스트 트랜잭션 안에서 함수 정의를 임시 교체해 검증하며 운영에 적용하지 않는다. 동시성 테스트는 비어 있는 통계 테이블을 요구하며 8개 연결로 신규 행과 기존 행에 총 400회를 기록한다. 결과는 검증 DB에만 남긴다. 재실행은 새 격리 DB에서 한다.

### 복구와 적용 상태

`rollback/quiz_start_recording.sql`은 신규 함수만 삭제한다. 누적 통계와 기존 RLS/권한은 보존한다. 함수 제거 동안 앱 통계는 실패하므로 이 구간 수치는 누락될 수 있다. migration 관리 시스템에 등록했다면 해당 환경에서 이 버전의 상태만 맞추거나 새 복구 migration으로 남긴다. 다른 버전의 이력은 변경하지 않는다.

2026-10-08 검증: `quiz_statistics_phase2_20261008` 별도 로컬 DB에서 SQL 테스트·400회 동시 증가·rollback 후 public/auth 전체 스키마와 ACL 일치·400회 누적 보존·재적용 확인. 스키마 비교에서는 pg_dump 무작위 restrict 구분자만 제외했다. 원본 로컬 postgres DB와 운영 DB에는 RPC를 적용하지 않았다. 검증 DB는 다음 통합 검증용으로 보존했다.

### 앱 통계 HTTP 통합 검증 (Phase 4)

`test/data/quiz_statistics_api_test.dart`는 기본 실행에서 건너뛴다. 기존 원본 로컬 DB와 운영 DB에는 실행하지 않는다. Phase 2의 격리 DB에만 연결한 임시 PostgREST를 loopback `127.0.0.1:55439`에 띄우고 다음 환경변수를 주입해 실행한다.

- `QUIZ_STATISTICS_TEST_URL`: `http://127.0.0.1:55439`
- `QUIZ_STATISTICS_TEST_ANON_KEY`: 임시 PostgREST JWT secret으로 서명한 `role=anon` 테스트 JWT
- `QUIZ_STATISTICS_TEST_ADMIN_KEY`: 같은 secret으로 서명한 `role=authenticated`, `sub=<격리 관리자 UUID>` 테스트 JWT

관리자 fixture는 격리 DB의 `auth.users`에 허용 이메일과 `email_confirmed_at`, `auth.identities`에 Google provider와 `email_verified=true`로 준비한다. JWT와 DB 연결 비밀번호는 Git·로그에 남기지 않는다. 테스트의 dart:io HTTP 프록시는 Kong 없이 PostgREST를 검증하기 위해 `/rest/v1` 접두사만 제거하며 실제 네트워크 요청·Dart DataSource·Repository를 사용한다.

```sh
flutter test test/data/quiz_statistics_api_test.dart
```

2026-10-08 검증 결과: `quiz_statistics_phase2_20261008`에만 연결한 PostgREST v16.4로 1개 테스트 통과. 퀴즈 80의 KST 당일 값이 400에서 401로 증가했고, 내장 HTTP 프록시로 정리한 최종 재검증에서 401에서 402로 증가했다. 웹 `src/lib/server/analytics.ts`와 동일한 `quiz_id,stat_date,start_count` 필드·날짜 필터·정렬·페이지 범위로 관리자 조회가 성공했고, anon 직접 조회/쓰기는 거부되었다. 잘못된 quiz ID는 Repository 예외로 변환되었다. 이는 API 계약 검증이며 기기 UI나 실제 웹 화면 검증을 대신하지 않는다.

검증 후 임시 PostgREST 컨테이너와 관리자 사용자/identity, 임시 자격증명 파일을 제거했다. 격리 DB에는 검증 count 402를 유지했다. 원본 로컬 DB·운영 DB·앱 `.env`는 수정하지 않았다. 재실행은 격리 API와 관리자 fixture를 다시 준비해야 하며, 매 실행 시 해당 격리 통계만 1 증가한다.

### 운영 적용 (2026-11-05)

사용자 요청으로 운영 프로젝트 `ecgixrbdqlkshkpnelsa`에 `20261008010000_quiz_start_recording.sql`을 적용했다. 함수 생성·권한과 해당 migration 이력만 단일 트랜잭션으로 등록하고 PostgREST 스키마 캐시를 갱신했다. 기존 테이블 ACL과 데이터는 유지했다. anon 역할로 2회 증가, 잘못된 ID 거부, 직접 INSERT 차단을 검증한 뒤 테스트 트랜잭션 전체를 rollback했다. 최종 통계는 0행이며 테스트 수치는 남지 않았다. 적용·검증 기록은 Git 제외 `.local-backups/statistics-deploy-20261105/`에 있다. 실기기 시작 흐름·스토어 앱 배포는 별도 미완료다.

2026-11-05 후속 확인: 사용자가 USB 연결 iPhone에서 실제 통계 집계 성공을 확인했다. 앱 시작 경로 연결·중복 방지와 관련 테스트를 함께 커밋한다. 광고 SDK 모든 분기의 실기기 확인과 스토어 배포까지 완료한 의미는 아니다.

## 미니게임 실행 통계

`record_mini_game_start(p_game_key text)`는 실행이 시작되면 `mini_game_start_daily_counts`의 한국 날짜(`stat_date`)와 게임 키(`game_key`)별 `start_count`를 1씩 증가시킨다. 주사위는 `dice`, 윷 던지기는 `yut`, 돌림판은 `wheel`, 추첨볼은 `balls`, 퀴몬 깨우기는 `wake`, 반응속도는 `reaction`, 감각 타이머는 `sense_timer`다. 반응속도는 첫 신호 대기 시작 시, 감각 타이머는 첫 시작 입력 시 한 판에 한 번 집계한다. 퀴몬 깨우기는 한 판의 첫 유효 버튼 입력만 집계한다. 기존 퀴즈 ID와 집계는 그대로 유지한다.

- 명단 입력, 화면 진입, 진행 중 중복 입력, 초기화, 결과 확인은 제외한다. 앱은 참가자 이름, 결과, 기기 식별자를 전달하지 않는다.
- 공개 RPC는 anon과 authenticated가 실행할 수 있다. 직접 쓰기는 차단하며 authenticated의 조회는 `is_dashboard_admin()` 정책을 따른다. 서버에서 실제 플레이 여부를 검증하지 않으며, 오프라인이나 요청 실패 시 재전송하지 않으므로 집계값은 이용 추세 확인용이다.
- `migrations/20261227010000_mini_game_start_recording.sql`과 `migrations/20261228010000_wake_start_recording.sql`, `migrations/20261228030000_measurement_mini_games.sql`을 차례로 적용한 뒤 앱을 배포한다. `rollback/mini_game_start_recording.sql`은 RPC만 제거해 누적 데이터를 보존한다.
- `tests/mini_game_start_recording_test.sql`은 격리된 `quiz_statistics_mini_test` DB에서만 실행한다. 테스트용 anon, authenticated 역할을 만들고 `public.is_dashboard_admin()`이 `current_setting('test.admin', true) = 'yes'`를 반환하도록 구성한다.

## 감각 타이머

`migrations/20261228020000_sense_timer.sql`은 기타 게임에 쓸 `sense_timer` 유형을 허용하고 대시보드의 문항 등록 대상에서 제외한다. `quiz-icons/b15988ae-ef98-4d4a-9550-cad1e63e98bf.svg`를 같은 이름으로 공개 `quiz-icons` 버킷에 업로드한 후 `scripts/register-sense-timer.sql`로 아이콘, 안내, 카테고리를 함께 등록한다. ID는 DB에서 발급한다. 구버전 호환용으로 유지한다. 새 앱은 반응속도와 감각 타이머를 퀴즈 목록에서 제외하고 오프라인 미니게임으로 제공한다.

## 공공의 이익

`migrations/20261228040000_public_good.sql`로 문항 없는 `public_good` 유형을 추가한다. `quiz-icons/15ac48d3-0d0a-45c8-a8de-d5bc35ddb877.svg`를 같은 이름으로 공개 `quiz-icons` 버킷에 올리고 `scripts/register-public-good.sql`로 기타 게임 카테고리와 시작 안내를 등록한다. 기존 퀴즈 ID는 변경하지 않는다. 시작 횟수만 기존 퀴즈 통계로 집계하고 투표 주제와 결과는 전송하지 않는다.

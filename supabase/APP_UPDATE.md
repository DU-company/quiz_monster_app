# 퀴즈몬스터 업데이트 운영

## 최초 설정

1. Supabase SQL Editor에서 [테이블 생성 SQL](migrations/20261229010000_app_version.sql)을 한 번 실행한다. 초기값은 두 플랫폼 모두 안내가 꺼진 상태다.
2. 버전 확인 기능을 포함한 앱을 배포한다. 이 기능이 없는 이전 앱에는 팝업이 표시되지 않는다.
3. 새 버전이 대상 사용자 모두에게 설치 가능한지 각 스토어에서 확인한 후 해당 플랫폼의 행만 수정한다. Google Play 단계적 출시 중에는 최소 지원 버전을 올리지 않는다.

앱 클라이언트에는 조회만 허용한다. 운영자는 SQL Editor 또는 Table Editor에서 수정한다. 스토어 주소는 앱의 AppMarket에 고정되어 있다.

## 운영 예시

아래 버전은 예시다. 실제 배포한 버전의 점으로 구분한 세 숫자(예시 `1.1.12`)를 사용하고 빌드 번호(`+10112`)는 제외한다. iOS는 아래 조건을 `platform = 'ios'`로 바꿔 별도로 적용한다.

### 선택 업데이트

```sql
update public.app_version
set latest_version = '1.1.12',
    optional_title = null,
    optional_message = null
where platform = 'android';
```

### 강제 업데이트

```sql
update public.app_version
set min_version = '1.1.11',
    latest_version = '1.1.12',
    required_title = null,
    required_message = null
where platform = 'android';
```

위 예시에서 1.1.10 이하는 필수, 1.1.11은 선택, 1.1.12 이상은 안내 없음으로 동작한다. 모든 구버전에서 필수로 만들려면 두 버전을 동일하게 둔다. 문구를 비우거나 NULL로 설정하면 앱 기본 문구를 사용한다. 두 안내의 기본 본문은 “업데이트 얼마 안 걸려요. 한 30초? 아마도요.”로 같다. 필수 안내의 기본 제목은 “업데이트가 필요해요!”다. 선택 안내의 기본 제목은 “새로운 퀴즈가 추가됐어요!”이므로 퀴즈 추가가 없는 배포라면 optional_title을 변경한다. 기본 본문의 30초는 예상 시간을 표현한 농담으로, 업데이트 크기가 크면 안내 문구를 조정한다.

### 긴급 해제

```sql
-- 선택 안내만 남기려면 min_version만 '0.0.0'으로 낮춘다.
update public.app_version
set min_version = '0.0.0', latest_version = '0.0.0',
    required_title = null, required_message = null,
    optional_title = null, optional_message = null
where platform = 'android';
```

## 확인 시점과 장애 처리

- 앱 시작과 포그라운드 복귀 시 확인한다. 정책 변경 후 앱을 다시 열면 반영된다.
- 선택 안내는 기기 현지 날짜 기준 최신 버전별로 하루 한 번 노출한다. 같은 날 필수로 전환하면 다음 조회에 반영한다.
- 최초 조회가 실패하거나 4초를 초과하면 진입을 허용한다. 이미 확인한 필수 안내는 같은 실행 중 재조회가 실패해도 유지한다. 서버 API 접근을 막는 기능은 없다.
- 스토어가 열리지 않으면 다시 시도할 수 있다. 실제 배포 전에 Android와 iOS 기기에서 스토어 이동, 설치 전 복귀, 설치 후 새 버전 실행을 확인한다.

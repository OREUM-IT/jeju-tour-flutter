# 오름잇 · OREUM IT — Flutter

[오름잇 웹](https://www.oreumit.com)을 Dart/Flutter로 옮긴 클라이언트입니다. 웹 저장소의 화면(`client/`)과 공유 규칙(`src/shared/`)을 기준으로 전체 화면을 다시 구현했고, 지금은 웹 main 2cb10b1(2026-12-08)을 따릅니다. 일정 생성·경로 분석·기상·챌린지 판정 같은 서버 기능은 기존 API(`https://www.oreumit.com/api/`)를, 로그인은 웹이 2026-11-30부터 쓰는 Supabase 서울 프로젝트(`siwuksvbbcdojsvmkffz`)를 그대로 씁니다. 웹·Android·iOS 프로젝트를 포함합니다. 웹과의 차이, 남은 결정, 알려진 한계(Flutter 웹 빌드의 한계 포함)는 [이식 내역](docs/MIGRATION.md)에 있습니다.

## 실행

검증 환경: Flutter 3.47.6 / Dart 3.13.5. 의존성 버전은 `pubspec.lock`으로 고정합니다.

```sh
flutter pub get --enforce-lockfile
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
flutter build web --release --no-web-resources-cdn --no-wasm-dry-run
python scripts/preview.py --port 8080
```

브라우저에서 `http://127.0.0.1:8080`을 엽니다. 미리보기 서버는 `/api/*`(모든 메서드·Authorization/Cookie/Set-Cookie·바이너리 본문 8 MB까지)와 빌드에 없는 `/assets/i18n/*`·`/assets/data/*`를 `https://www.oreumit.com`으로 프록시하고, 그 밖의 경로는 `index.html`로 돌려줍니다(go_router 주소). Origin은 서버로 넘기지 않으므로 서버의 출처 검사(아래 웹 배포)는 미리보기에서 드러나지 않습니다. Python 3.10 이상이 필요하고 별도 Python 패키지는 필요하지 않습니다.

Android·iOS:

```sh
flutter run -d <device-id>
```

기본 네이티브 API 주소는 `https://www.oreumit.com/api/`입니다(apex `oreumit.com`은 308 리디렉션이라 쓰지 않습니다). 웹 빌드는 같은 출처의 `/api/`를 씁니다. Supabase 주소와 공개(publishable) 키는 `lib/core/api/api_config.dart`에 있고 웹의 `src/shared/supabase.ts`와 함께 바뀌어야 합니다. 그 밖의 API 키와 비밀 값은 앱에 넣지 않습니다.

### 빌드 설정 (`--dart-define`)

| 이름 | 기본값 | 용도 |
| --- | --- | --- |
| `API_BASE_URL` | 웹: 같은 출처 `/api/`, 앱: `https://www.oreumit.com/api/` | 다른 API 서버 |
| `SITE_ORIGIN` | 웹: 같은 출처, 앱: `https://www.oreumit.com` | 사전(`/assets/i18n/`)과 정적 자료(`/assets/data/`)를 받는 사이트 주소. 웹으로 여는 링크와 개인정보처리방침 주소는 이 값과 무관하게 `https://www.oreumit.com`입니다 |
| `MAP_TILE_URL` · `MAP_TILE_ATTRIBUTION` · `MAP_TILE_ATTRIBUTION_URL` · `MAP_TILE_SUBDOMAINS` | CARTO Voyager(OSM 자료) | 바탕 지도 타일 (결정 필요, 아래) |
| `MAP_SATELLITE_URL` · `MAP_SATELLITE_ATTRIBUTION` | 없음 | 실시간 기상의 위성 바탕. 비어 있으면 일반 지도 |
| `AGENT_NATIVE_ORIGIN` | `false` | 서버가 Flutter 앱의 AI 추천 요청을 받게 되면 `true` (결정 필요, 아래) |
| `CHALLENGE_LIVE_HALL` | `false` | 명예의 전당을 웹처럼 고정 예시 대신 `GET /api/challenge/hall` 순위로 |

## 메뉴와 화면

웹과 같은 다섯 메뉴 **홈 · 테마 · 코스 만들기 · 내 여행 · 커뮤니티**입니다. 1280px 이상에서는 머리줄에 글자 메뉴가 보이고, 그보다 좁으면 하단 탭 5칸이 보입니다(가운데 코스 만들기 강조). 하단 탭은 높이가 56px 이상이고, 칸에 들어가지 않는 이름은 네 줄까지 줄을 바꾸며 시스템 글자 크기가 커지면 탭 줄도 함께 높아집니다. 머리줄에는 언어(12개를 웹과 같은 2열 격자로, 그 아래 자동 번역 스위치)·로그인/내 계정·화면 모드(화이트·블랙·한라봉, 기본 한라봉 — `oreum-theme`)·설명(이용안내 슬라이드 9장)이 있고, 화면 끝에는 데이터 출처 · 규제 확인 · 개인정보처리방침 · REPLAY가 있습니다. 앱을 처음 열면 3초 탑승권 시작 화면(프로세스당 한 번, 바로가기 주소로 열면 생략) 뒤에 이용 안내 창이 뜨며 「오늘 하루 안 보기」는 제주 날짜(`oreum-welcome-hide-until`)로 기억합니다. 서버가 점검 중이면 각 화면의 스크롤 맨 앞(머리줄 바로 아래)에 화면 폭 전체의 점검 안내 띠가 놓이고, 웹처럼 화면을 내리면 함께 올라가 사라집니다.

- **홈** — 머리 슬라이드(제주 테마 8개), 코스 만들기 안내, 테마로 찾기, 여행정보(제주 날씨 지도·환율과 환전 안내·면세점·시티투어), 권역별 인기 관광지 10곳(「인기 100곳 모두 보기」는 지도의 인기 관광지 필터), 권역 추천 코스, 한라산 카드, 담은 장소 바.
- **테마** — 테마 포스터 8개와 분류로 찾기, 맞춤 여행 설문(`?quiz=1`: 문항·검토·성향 레이더·장소 후보·AI 장소 후보·기기/계정 임시 저장), 나만의 테마(로그인), 그리고 테마 안의 화면:
  - 한라산 — 등반 플래너(조건·일차별 시간표·날씨·버스 안내와 시간표·AI 설명·경로 지도·저장), 0 to 1947 챌린지(단계 인증·1947-Peak 단독 인증·안전 하산 기록·내 진행·명예의 전당·공식 등정인증서 수), 코스 그리기(프리셋·고도·경사·길 안내·GPX 가져오기·기기 저장), 실시간 기상(기상청 실황·자동기상관측장비(AWS)·특보·산악 관측소·따라가기).
  - 맛집 기행(네 탭·영업 중 판단)·취향 상담, 제주환상자전거길(구간·인증센터·지도).
- **코스 만들기** — 지도(분류·라벨 칩, 공공자료 허브 오름·캠핑·숙박·충전소·주유소, AI 장소 검색, 드라마 촬영지, 묶음 핀, 일정의 도로 구간 선), 일정 정보(14일 달력·교통·항공편·배편·주민 할인), 담은 장소, 추천(권역·혼잡·실내 대안), 생성된 일정(일정 엔진·도로 구간·우도 도항선·숙소 이동·웹에서 고른 렌터카 업체의 인수·반납 시간), 여행 비서, 검토한 설문 조건, 플랜 저장·덮어쓰기(로그인).
- **장소 시트**(어디서나) — 사진, 영업 상태·요금 요약, 한국관광공사 소개·오디(Odii) 오디오 해설과 읽어 주기, 혼잡 예보, 무장애 정보, 우도·가파도·마라도·추자도 배편, 주변 버스와 시간표, 공공자료, 네이버 검색 링크, 이 장소의 규제 확인 카드.
- **내 여행** — 코스 플랜(서버 저장, 열기·삭제·기기 플랜 가져오기), 저장한 등반 일정(플래너와 같은 시간표·경로 지도·챌린지 카드로 다시 보기, 계획이 없으면 다시 생성), 탐방 예약·등정 인증서 기록, 승차권·예약 보관함. 로그아웃 상태면 같은 자리에 로그인 화면.
- **커뮤니티** — 글 목록·상세·작성(저장한 코스·등반 일정 사본 첨부), 신고. 손님 쿠키는 기기 보안 저장소(Keychain/Keystore)에 보관합니다.
- **그 밖** — 내 계정(이메일 가입과 가입 동의·인증코드·비밀번호 재설정, Google·카카오·네이버·LINE 로그인과 계정 연결, 프로필, AI 추천 기록, 회원 탈퇴), 데이터 출처, 규제 확인(5탭·지역 보고서·에코투어리즘·에코 스탬프·규정 카드).

### 주소

앱 주소는 경로이고(go_router), 웹 사이트의 질의 주소도 그대로 받습니다. 웹 빌드의 시작 주소와 앱이 넘겨받은 `https://www.oreumit.com/?…` 링크가 같은 화면을 엽니다. 웹의 공유 링크 `https://www.oreumit.com/app/?…`도 `/?…`와 같은 화면으로 읽습니다. 그 링크에 실린 로그인 복귀 값(`code`·토큰 등)은 화면 주소로 옮기지 않고, Android·iOS에서는 로그인 처리도 그 링크를 받지 않습니다. 질의의 퍼센트 인코딩이 깨진 주소(예: 메신저에서 잘린 링크)도 웹과 같은 화면을 엽니다. 디코딩할 수 없는 키나 값은 버리지 않고 적힌 그대로 두며 나머지 쌍은 그대로 읽습니다. Flutter 웹 빌드의 시작 주소도 같게 처리합니다(웹 릴리스 빌드를 Chromium에서 `/theme?quiz=%FF`로 열어 화면이 오류 없이 뜨는 것을 확인). 경로 자체의 인코딩이 깨진 주소(`/community/%FF`)는 이 처리에 들어 있지 않습니다. 운영체제가 사이트 링크를 앱으로 넘기는 설정은 아직 없어 휴대폰에서 사이트 링크는 브라우저로 열립니다(결정 4).

| 앱 경로 | 웹 주소 |
| --- | --- |
| `/home`, `/home/info/{weather,exchange,duty,tour}` | `/`, `/?info=…` |
| `/theme` (`?quiz=1`), `/theme/hike/{plan,cert,route,weather}`, `/theme/food?from=`, `/theme/bike?from=` | `/?theme` (`&quiz=1`), `/?bike` |
| `/course?tab=map·course·info·basket·recommend·itinerary&cat=&badge=` (`badge`는 라벨 또는 `pop`·`marked`) | — |
| `/saved`, `/community`, `/community/{id}` | `/?community`, `/?community={id}` |
| `/account`, `/data`, `/rules?tab=&scope=&place=&oreum=&zone=&card=#eco-stamps` | `/?account`, `/?rules={tab}&…` |

## 구조

```text
lib/app/        앱 틀 · 주소 · 메뉴 · 시작 화면 · 기능 사이 이동(AppIntents) · 공유 플랜 저장소 공급자
lib/features/   화면 묶음마다 폴더 하나와 entry.dart (아래)
lib/ui/         공통 화면 부품 · 아이콘 · 지도 바탕 · 여행 비서 버튼이 가리지 않을 영역
lib/core/       API 클라이언트, 제주 시계, 캐시, 기기 설정, 점검 상태, 개인정보처리방침 주소, 서버 미리 깨우기
lib/data/       공개 자료 저장소와 Riverpod 공급자
lib/models/     웹 types.ts 모델
lib/stores/     기기에 남는 앱 상태와 회원 플랜 저장소
lib/i18n/       12개 언어 · 자동 번역 · 자국 통화
lib/auth/       Supabase 로그인 · 회원 요청 머리글
lib/theme/      색 토큰 · 글자 · 기준 너비
test/           화면 묶음별 위젯·논리 테스트, 웹 테스트 벡터, 앱 틀 테스트
scripts/        웹 빌드와 로컬 API 프록시
```

- `lib/core/api/` — `ApiClient`: 봉투 파싱(`message|code|field`), 요청별 시간 제한·취소, 바이트 업·다운로드, 상태 코드와 머리글을 그대로 받는 `requestRaw`(AI 작업 202 대기·Retry-After, 탐방 기록의 `hints`), 공개 경로는 Bearer 생략. `cookie_jar.dart`는 기기(Android·iOS)용 쿠키 보관함 둘입니다: 서버가 발급하는 커뮤니티 손님 쿠키(`oreum_community_guest_v1`, `/api/community` 요청)와 앱이 기기에서 직접 만드는 기록 작성자 쿠키(`oreum_record_owner_v1`, 첫 요청부터 모든 `/api` 요청). 둘 다 보안 저장소에 두고, 저장소가 비어 있는 것과 읽지 못한 것을 구분합니다(`CheckedSecretStorage`). 각 보관함은 처음 쓰일 때 저장소를 읽습니다(기록 작성자는 앱의 첫 API 요청, 커뮤니티 손님은 첫 `/api/community` 요청). 그때 읽지 못하면 200ms 간격으로 세 번까지 읽어 본 뒤 그 실행 동안 메모리의 값을 쓰며, 읽기에 성공하기 전에는 저장된 값을 덮어쓰거나 지우지 않습니다. 웹 빌드에서는 브라우저가 서버의 쿠키를 보관합니다.
- `lib/core/kst.dart` — 제주(KST) 날짜·분·요일, 30초 시계. `lib/core/cache/memo_store.dart` — TTL·중복 요청 합치기 캐시(`MemoStore`). 불러오기를 시작하면 값은 곧바로 '불러오는 중'이 되고, 듣는 쪽에는 호출한 코드가 끝난 뒤(마이크로태스크)에 알리므로 `initState`·`build`·공급자 본문에서 `load()`·`get()`을 불러도 됩니다. 공공자료 허브 저장소(`HubCatalogueRepository.load`)와 `OvertourismStore.load`는 시작을 곧바로 알리므로 지금처럼 프레임이 끝난 뒤에 부릅니다. `lib/core/maintenance.dart` — 점검 상태(`GET /api/maintenance`)와 고정 안내 문구. `lib/core/privacy.dart` — 개인정보처리방침 주소. `lib/core/warmup.dart` — 시작할 때 서버 미리 깨우기(모든 플랫폼에서 `/api/warm`·`/api/member/warm`·`/api/agent/warm`, 4분에 한 번).
- `lib/data/` — 장소·날씨·메타·기상청·혼잡·환율·설정·공공자료 허브·정적 JSON 저장소, `lib/data/static/` 우도·부속섬 배편·출발지.
- `lib/stores/` — 담은 코스(`oreum-course-draft`)·관심 장소(`oreum-course-marks`)·공공자료 장소(`oreum-hub-places-v1`)·충전소 좌표 보정·검색 규칙·설문 세션(메모리), 회원 코스 플랜(`SavedPlansStore` — 코스 빌더·내 여행·계정·커뮤니티가 같은 인스턴스 `savedPlansProvider`를 씀), 이식 전 앱의 기기 일정 목록(`oreum.flutter.saved.v1`, 가져오기 전용).
- `lib/i18n/` — 웹과 같은 12개 화면 언어(ko·en·ja·zh·zh-TW·yue·th·id·ms·ru·es·vi, `oreum-locale`). 한국어 문구가 번역 키입니다: `context.t('코스 빌더')`. 찾는 순서는 사전 → 자동 번역 캐시 → (광둥어만) 번체 → 영어 → 한국어 키이며, 원화에 자국 통화 어림값을 붙입니다. 어림값에 쓰는 환율(`oreum-krw-rates`, 12시간 보관)은 환율 저장소를 만들 때 읽으므로, 12시간 안에 앱을 다시 켜면 첫 금액부터 어림값이 붙고 보관한 환율에 그 통화가 있으면 서버에 다시 묻지 않습니다(웹은 첫 호출 때 읽습니다). 스페인어·베트남어 사전은 웹과 같이 일부 문구만 담고 있습니다. 사전은 웹 2cb10b1의 22개 파일과 키·값이 같고 공백만 뺀 JSON으로 앱(`assets/i18n/`)에 들어 있으며(그중 `zh-TW.json`·`places.zh-TW.json`·`places.yue.json`은 웹 저장소에 파일이 없고 웹 빌드가 간체 사전에서 만듭니다), 실행 중 사이트의 `/assets/i18n/`(앱은 `https://www.oreumit.com`, 웹 빌드는 같은 출처의 프록시)에서 ETag로 새로 받습니다. 사전에 없는 문구는 `POST /api/translate`로 묶어 번역해 `oreum-mt-<언어>`에 남깁니다. `i18nProvider`는 사전을 읽어 둔 i18n 객체를 앱이 켜져 있는 동안 하나만 유지해야 합니다. 그래서 이 공급자 안에서 `ChangeNotifierProvider`(환율 저장소)에 의존할 때는 `.notifier`로 객체만 받고 공급자 자체를 watch하지 않습니다. 공급자를 watch하면 알림이 올 때마다 `i18nProvider`가 다시 만들어져 사전이 없는 객체로 바뀌고 화면이 한국어로 돌아갑니다.
- `lib/auth/` — 세션(Keychain/Keystore, PKCE), 이메일·소셜 로그인과 계정 연결, `memberHeaders`·`memberAuthHeaders`(계정이 바뀌면 '로그인 후 이용해 주세요.'), `MemberSession`, 로그인 후 돌아갈 곳, 네이버 프로필 채우기, 머리줄에 보이는 별명, 탈퇴 뒤 이 기기의 로그인 지우기(`forgetSession`), 로그인 복귀 링크 판정(`AuthRedirect.isCallback`). Android·iOS에서는 `kr.oreumit.app://auth-callback` 또는 `https://www.oreumit.com/?account…` 링크가 `code`나 `error`·`error_code`·`error_description`을 싣고 `access_token`·`refresh_token`은 싣지 않았을 때만 로그인 복귀로 처리하고, 토큰이 실린 링크는 통째로 무시합니다(웹의 Capacitor 앱도 코드와 오류 값만 넘깁니다). Flutter 웹 빌드는 자기 주소에 `code`·`access_token`·`error`·`error_code`·`error_description` 가운데 하나가 있으면 로그인 복귀로 처리합니다(SDK의 기본 규칙이며, 기기와 달리 토큰이 실린 주소도 받습니다). 저장된 로그인의 키는 Supabase 프로젝트별이며, 이전 프로젝트용 빌드가 남긴 로그인은 읽지도 지우지도 않습니다.
- `lib/app/` — `app.dart`(MaterialApp.router·시작 화면·이용 안내·앱 링크·점검 시작을 스크린 리더에 한 번 알리기), `router.dart`(StatefulShellRoute 5개 메뉴 + 계정·데이터 출처·규제 확인), `locations.dart`(경로 ↔ 웹 주소, `/app/` 공유 링크, 인코딩이 깨진 질의도 읽는 `queryOf`), `intents.dart`(`AppIntents`: openPlaces·openCourse·loadCourse·applyCustomTheme·openFood/openBike·goCertify·loadSaved·openTravelInfo·openAccount·themeCreateHandled·clearQuiz·openPlaceSheet·openRules·openPost …), `shell.dart`(점검 안내 띠를 그려 `PageChrome.top`으로 넘기고, `lib/ui/page_scroll.dart`의 `PageScroll`이 각 화면 스크롤의 첫 항목으로 놓음)·`header.dart`·`bottom_nav.dart`·`footer.dart`(개인정보처리방침 링크), `intro_splash.dart`, `welcome_modal.dart`, `guide_slides.dart`, `menus.dart`, `saved_products.dart`·`saved_plans.dart`.
- `lib/features/` — `home`·`theme`·`food`(홈·테마·맛집), `questionnaire`(설문·AI 후보·기록), `course`(코스 빌더·일정 엔진), `explore`(지도 탭)·`place`(장소 시트·배편·버스 시간표), `hike`(한라산 허브·등반 플래너·탐방 기록), `challenge`·`route`·`bike`, `weather`, `rules`, `account`·`trips`·`tickets`·`community`·`data`. 다른 화면 묶음은 서로의 내부 파일이 아니라 `entry.dart`의 공개 위젯·함수와 `AppIntents`로 연결합니다. `challenge/record_access.dart`는 `GET /api/records/access`로 이 기기·계정이 남긴 기록을 받아 이어 갈 수 있는 도전을 가리고(기록 전송은 이 응답을 기다리지 않습니다), `account/privacy_consent.dart`는 가입 동의와 개인정보처리방침 링크, `account/account_delete.dart`는 회원 탈퇴입니다.
- `lib/ui/` — 웹 `components/ui.tsx`·`Icon.tsx`를 옮긴 부품: 버튼·입력·칩(`ChipsMore`, 앞 아이콘)·탭, 카드·섹션·배지, 스피너·빈 화면·알림, 반응형 창(`modal` — 640px 아래 아래쪽 시트, 고정 하단 버튼 줄), 토스트(1280px 미만에서 하단 탭 위 16px 이상 — 글자 크기를 키워 탭이 높아지면 따라 올라감, `ToastClearance`), `AppScreen`·`PageScroll`(화면 하나의 세로 스크롤 — 앱 틀이 넘긴 점검 안내 띠로 시작해 화면 끝 줄로 끝남), 아이콘, 기상 출처 줄(`wx_credit`), 지도 바탕(`map/`), `fab_avoid.dart`(여행 비서 버튼이 가리지 않을 영역).
- 글 입력 칸의 이름: 모든 글 입력 칸은 스크린 리더에 웹과 같은 이름(웹의 `<label>` 글, `aria-label`, 둘 다 없으면 안내 문구)을 가진 입력 칸 하나로 전달되고, 글을 입력한 뒤에도 이름이 남습니다. 이름은 `lib/ui/inputs.dart`의 `FieldName`으로 붙입니다. `TextField`를 `Semantics(textField: true, …)`로 감싸면 웹 빌드에서 입력 칸이 둘로 나뉘므로 쓰지 않습니다. `FieldBlock`(`lib/features/account/form_kit.dart`)은 안에 든 `OreumField`에 자기 라벨을 이름으로 주고(끝의 '(필수)'·'(선택)'은 빼고, `OreumField.semanticLabel`이 있으면 그것이 우선), `OreumInput`은 라벨이나 `semanticLabel`, `SearchField`는 `semanticLabel`이나 안내 문구, `TagInput`은 라벨이 이름입니다. 블록의 이름은 `OreumField`만 받으므로 블록 하나에는 `OreumField`를 하나만 둡니다(둘을 두면 같은 이름이 됩니다). 이름과 안내 문구가 같은 문장이면 한 번만 읽습니다(`oreumFieldDecoration(hintIsName:)`). 이때 안내 문구는 자동 완성 설정으로 넘어가지 않으므로, `autofillHints`를 쓰는 칸에는 안내 문구와 다른 라벨이나 `semanticLabel`을 줍니다(지금의 일곱 칸은 모두 그렇습니다). 설문의 필수 입력 칸은 웹처럼 이름에 '(입력 필요)'가 들어갑니다.
- 글꼴: `assets/fonts/PretendardVariable.ttf`(SIL OFL 1.1). 사진 출처는 `assets/images/CREDITS.md`.
- 테스트: `test/flutter_test_config.dart`가 모든 테스트에 플러그인 대역(path_provider·보안 저장소·app_links)을 깔고 홈 슬라이드 자동 넘김을 끕니다. 앱 전체를 올리는 위젯 테스트에서는 장소 목록(`GET /course/places`)이 끝나지 않습니다(응답을 `compute()`로 풀기 때문). 목록이 채워졌거나 실패했거나 오래된 상태가 필요한 테스트는 `placesRepositoryProvider`를 바꿔 끼웁니다(`test/app/theme_quiz_open_test.dart`의 `FakePlaces`).

## 웹 링크로 남기는 것

앱에서 직접 하지 않고 웹 또는 공식 사이트로 여는 기능입니다. 자세한 이유는 [이식 내역](docs/MIGRATION.md#웹-링크로-남기는-것).

- 관리자 검토(챌린지 기록·정상 인증·기상 하산 승인/거절)와 자기 기록 삭제 — 서버는 검토를 로그인한 관리자에게서만, 삭제를 기록을 남긴 사람과 관리자에게서만 받습니다. 앱에는 관리자 검토 화면과 자기 기록 삭제가 없습니다.
- 서버 공용 경로 목록(`/api/routes`) — 앱은 코스 그리기 경로를 기기에 저장.
- 비밀번호 재설정·가입 이메일 확인 — 가입 확인은 메일의 인증코드를 앱에 입력해 마칩니다. 비밀번호 재설정은 앱의 로그인 복귀 주소(`kr.oreumit.app://auth-callback`)가 Supabase 허용 목록에 들어가기 전까지 `www.oreumit.com/?account=1`에서 요청해 마친 뒤 앱에서 새 비밀번호로 로그인합니다(결정 1). 허용된 뒤에도 재설정 메일의 링크는 메일을 요청한 그 기기에서 열어야 하고, 코드가 아니라 토큰을 실은 채 돌아오는 링크로는 로그인되지 않습니다. 앱에는 재설정 코드를 넣는 칸이 없으므로, 링크로 새 비밀번호 화면이 열리지 않으면 웹에서 재설정한 뒤 앱에서 새 비밀번호로 로그인합니다.
- 개인정보처리방침 — 항상 운영 사이트의 `https://www.oreumit.com/privacy`를 외부 브라우저로 엽니다.
- 지역 보고서 인쇄·PDF, 경로 안내표 인쇄 — 웹 페이지로 열기(앱은 공유만).
- 데이터 출처의 개발자용 항목(환경 변수·빌드 파일·갱신 스크립트)과 진단·상태 API.
- 공식 외부 시스템(한라산 탐방 예약·QR·등정인증서, 자전거길 인증, 예약 사이트, 기상청, 항공·배편 예매) — 외부 브라우저로 열고 자격 정보를 받지 않습니다.

## 결정이 필요한 항목

1. **로그인 — Supabase 리디렉션 허용 목록** — 앱의 로그인 복귀 주소 `kr.oreumit.app://auth-callback`을 서울 프로젝트(`siwuksvbbcdojsvmkffz`) Supabase Auth의 Redirect URLs에 관리자가 추가해야 기기에서 소셜 로그인·이메일 확인·비밀번호 재설정이 앱으로 돌아옵니다. 웹 저장소의 운영 설정 문서에는 웹 주소와 Capacitor 앱의 `com.oreumit://auth-callback`만 적혀 있습니다. Flutter 웹 빌드를 배포하게 되면 `<Flutter 웹 출처>/?account=1`도 추가합니다. 그 전에는 소셜 로그인이 앱으로 돌아오지 않습니다. 이메일 가입은 메일의 인증코드를 앱에 입력해 마칠 수 있고, 비밀번호 재설정은 웹에서 요청해 웹에서 마친 뒤 앱에서 로그인합니다. 앱은 재설정 메일을 PKCE(메일을 요청한 기기만 쓸 수 있는 일회용 코드가 돌아오는 방식)로 요청하므로, 앱에서 요청한 메일의 링크를 웹에서 이어 갈 수 있는지는 운영 서비스에서 확인하지 못했습니다. 허용된 뒤에도 기기의 앱은 `code`나 오류 값을 실은 복귀 링크만 처리하고 토큰이 실린 링크는 무시합니다. 저장된 로그인은 프로젝트별이라 이전 빌드의 사용자는 모두 한 번 다시 로그인합니다(계정과 자료는 그대로). 이전 프로젝트용 로그인은 보안 저장소에 읽지 않은 채 남습니다.
2. **지도 타일 제공자** — 웹의 Google Maps 키는 브라우저 전용이라 재사용하지 않습니다. 기본값은 CARTO Voyager 래스터(OSM 자료)이며 운영 트래픽의 약관·비용을 확인해야 합니다. 정식 제공자와 실시간 기상용 위성 영상을 정하면 `MAP_TILE_*`·`MAP_SATELLITE_*`로 빌드합니다.
3. **AI 추천의 Origin 정책** — `/api/agent/recommend*`는 허용된 Origin이 없는 요청을 거절하고, 네이티브 앱은 Origin을 보내지 않습니다(웹 출처를 흉내 내지 않습니다). 서버의 앱 예외는 Capacitor 앱의 출처(`https://localhost`·`capacitor://localhost`)만 받으므로 Flutter 앱에는 해당하지 않습니다. 서버가 Flutter 앱용 규칙을 정한 뒤 `AGENT_NATIVE_ORIGIN=true`로 빌드합니다. 그 전까지 이 값은 끈 채로 두며 Android·iOS의 AI 장소 후보는 「사용할 수 없음」으로 보입니다. Flutter 웹 빌드는 브라우저가 보내는 자기 출처가 서버의 허용 목록에 있어야 동작합니다.
4. **앱 링크** — 앱은 공유 링크 `https://www.oreumit.com/app/?…`를 읽을 수 있지만 운영체제에 묶지 않았습니다. 묶는다면 `/app/`만 묶고 `/`는 묶지 않습니다. `/`를 묶으면 웹 로그인이 돌아오는 주소(`/?account=1&code=…`)까지 앱으로 넘어옵니다. 서버의 `/.well-known/assetlinks.json`에는 Capacitor 패키지(`oreumit.com.app`)만 있어, Flutter 패키지를 검증하려면 서버에 패키지와 서명 지문을 추가해야 합니다.
5. **인증 전송 동의·위치 신선도** — 단계 인증·단독 인증·안전 하산 인증·자전거 스탬프는 웹과 달리 전송 동의 체크와 최근 2분 이내에 잰 위치를 요구합니다. 앱에만 있는 이 동작을 유지할지 웹과 맞출지 정합니다.
6. **어느 네이티브 앱을 낼지** — 웹 저장소에는 자체 Android 앱(Capacitor, `mobile/`, 앱 ID `oreumit.com.app`, 로그인 복귀 주소 `com.oreumit://auth-callback`)이 있습니다. 이 Flutter 앱의 Android ID는 `kr.oreumit.jeju_tour_flutter`이고 디버그 서명입니다. 어느 앱을 스토어에 낼지, Flutter 앱을 낸다면 ID와 서명을 어떻게 할지 정해야 합니다.
7. **Flutter 웹 호스팅** — 서버는 커뮤니티·정상 인증·챌린지·경로(`/api/routes`)의 쓰기 요청에서 Origin과 Host를 비교해 다르면 403으로 거절합니다. 다른 호스트의 프록시(`vercel.json`)로 서비스하면 브라우저가 보내는 Origin은 Flutter 호스트이고 API의 Host는 `www.oreumit.com`이라 이 쓰기가 막힙니다. 같은 호스트에서 서비스할지, 서버가 Flutter 웹 출처를 허용할지 정하기 전까지 Flutter 웹 빌드는 미리보기 전용입니다. 프록시가 실제로 넘기는 머리글은 배포에서 확인하지 못했으므로, 출시 전에 스테이징 배포에서 POST 한 번을 반드시 시험합니다.
8. **앱에 없는 웹 기능** — 옮길지 그대로 둘지 정해야 합니다: 알림함과 푸시 알림, 탐방로 레이더와 관측소 강수 이력, 렌터카 업체 찾기(앱은 웹에서 고른 업체를 유지하지만 고르거나 해제할 수 없음), 공공자료 허브의 압축 형식과 충전소 지연 로드, 홈 홍보 팝업, 머리줄 공유 버튼, 자기 기록 삭제, 코스 그리기 경로의 서버 저장(`/api/routes`), 화면 오류 수집.
9. **작은 문구 결정** — 다른 곳에서 시작한 도전 안내는 웹 문구 그대로라 앱에서도 「브라우저」라고 합니다. 가입 동의를 체크하지 않으면 앱은 체크 칸 아래에 '필수'라고만 씁니다(웹은 브라우저가 띄우는 안내). 점검 안내 띠는 번역하지 않는 고정 한국어·영어 문장입니다. 가입·로그인을 막을 때 보이는 점검 문장은 사전에 없어 자동 번역을 쓰지 않으면 한국어로 보이고, 외부 링크를 열지 못했을 때의 '링크를 열지 못했어요.'는 번역을 거치지 않습니다. 앱 전용 문구를 둘지 정합니다.
10. **기기 식별자와 개인정보처리방침** — Android·iOS 앱은 켜자마자 자동으로 나가는 요청(점검 여부 확인, 서버 미리 깨우기)부터 기기에서 만든 기록 작성자 값(쿠키 `oreum_record_owner_v1`)을 모든 `/api` 요청에 붙입니다. 설치 뒤 처음 켤 때도 같아서 사용자가 아무것도 누르지 않아도 전송되며, 기록을 남기거나 AI를 쓰지 않는 사람의 기기도 마찬가지입니다(웹의 Capacitor 앱도 같은 방식이고, 브라우저는 서버가 줄 때에만 쿠키를 갖습니다). 2026-12-09부터 시행되는 개인정보처리방침(웹 저장소 `prototype/legal/privacy.html`)은 이 값을 「로그인하지 않고 남긴 기록·글의 작성자 확인용」과 AI·번역 사용 횟수를 세는 데 쓴다고 적고 보관 위치로 쿠키(웹)와 앱 저장소(Android 앱)를 듭니다. 모든 설치가 첫 요청부터 보내는 것과 iOS 앱까지 이 문구에 들어가는지 서비스 소유자가 확인해야 합니다. 이 값은 보안 저장소에 있어 iOS에서는 앱을 삭제해도 남을 수 있으므로(운영체제 동작, 실제 기기에서 확인하지 못함), 방침 4항의 「앱을 삭제하면 지워집니다」도 함께 확인해야 합니다.
11. **로그아웃 범위** — 앱의 「로그아웃」은 이 기기의 로그인만 지우고, 웹의 로그아웃은 그 회원의 모든 세션을 끝냅니다. 그래서 앱에서 로그아웃해도 다른 기기의 로그인은 남습니다. 로그아웃 요청이 실패해도 이 기기의 로그인은 이미 지워져 로그인 화면이 실패 문구 없이 나오며, 이때 서버의 세션은 끝나지 않았을 수 있습니다. 웹과 같은 범위로 맞출지 정합니다.
12. **웹 빌드의 색 이모지 글꼴** — Flutter 웹 빌드에는 색 이모지 글꼴이 들어 있지 않아 일부 이모지가 단색으로 그려집니다(홈 머리 슬라이드의 「문화」·「드라마 배경」 칩에서 확인). 고치려면 색 이모지 글꼴을 빌드에 함께 실어야 하고 그만큼 빌드 크기가 늘어나므로, 넣을지 정합니다.

## 웹 배포

Vercel에서 이 저장소를 **새 프로젝트**로 연결하면 `vercel.json`이 Flutter 빌드, `https://www.oreumit.com`으로의 API·사전 프록시, SPA 주소 되돌림, 웹과 같은 보안 응답 머리글(`X-Content-Type-Options`·`X-Frame-Options`·`Referrer-Policy`·`Permissions-Policy`, `/api/` 밖 경로의 `Content-Security-Policy: frame-ancestors 'self'`)를 설정합니다. 프록시를 둔다고 같은 출처가 되지는 않습니다. 서버는 쓰기 요청의 Origin과 Host를 비교하므로, `www.oreumit.com`이 아닌 호스트에 배포하면 커뮤니티·정상 인증·챌린지·경로 쓰기가 403이 됩니다. 그래서 이 배포는 결정 7 전까지 미리보기 전용입니다. `scripts/build_web.sh`는 Flutter가 없는 빌드 환경에서 지정 버전의 공식 SDK를 내려받습니다(`FLUTTER_VERSION`).

GitHub Actions는 형식 검사·분석·테스트·웹 빌드를 수행하고 `oreum-it-flutter-web` 산출물을 보관합니다. 자동 배포는 포함하지 않습니다.

## 데이터와 권한

- 회원 자료(코스 플랜, 저장한 등반 일정, 탐방 기록·등정인증서, 나만의 테마, 설문 임시 저장, 에코 스탬프, 프로필)는 로그인한 계정으로 서버에 저장됩니다.
- 기기에 남는 것: 담은 코스·관심 장소·공공자료 장소, 화면 모드·언어·자국 통화, 챌린지 별명(`peak-nick`), 코스 그리기 경로, 로그아웃 상태의 설문 임시 저장과 에코 스탬프, 자동 번역 캐시. 앱 데이터를 지우면 함께 지워집니다. 보안 저장소(Keychain/Keystore)에는 로그인, 기록 작성자 값, 커뮤니티 손님 쿠키를 따로 둡니다. iOS의 Keychain 항목은 앱을 삭제해도 남을 수 있어(운영체제 동작, 실제 기기에서 확인하지 못함) 개인정보처리방침 4항의 「앱을 삭제하면 지워집니다」가 iOS 앱에 맞는지 결정 10에서 함께 확인합니다.
- 챌린지 인증은 동의 후 인증 버튼을 누를 때만 별명·GPS·사진을 서버로 보냅니다. 사진은 원본 EXIF를 읽고 크기를 줄이며, EXIF에 없는 촬영 시각·GPS를 만들지 않습니다.
- 기록 작성자 쿠키: Android·iOS에서는 앱이 `oreum_record_owner_v1` 값을 직접 만듭니다(무작위 32바이트, base64url 43자 — 웹의 Capacitor 앱과 같은 방식). 보안 저장소(Keychain/Keystore)에 두고 첫 요청부터 모든 `/api` 요청에 쿠키로 붙이며, 서버가 발급하는 것은 커뮤니티 손님 쿠키뿐입니다. Flutter 웹 빌드는 서버가 준 쿠키를 브라우저가 보관합니다. 별명으로 남기는 기록(0 to 1947 챌린지·정상 인증·자전거길 스탬프)의 작성자이며, 2026-12-09부터는 서버가 AI·번역 사용 한도를 사람별로 셀 때도 이 쿠키를 봅니다(회원 토큰이 확인된 요청은 회원 기준). 기록을 남기거나 AI를 쓰지 않는 사람의 기기도 첫 API 요청부터 이 값을 보내므로, 2026-12-09 시행 개인정보처리방침이 이를 포함하는지 확인이 필요합니다(결정 10). 이 기록들은 로그인 토큰 없이 보내므로 도전은 출발 인증을 한 기기에서만 이어서 인증할 수 있고, 쿠키를 잃으면 그 도전을 이어 갈 수 없습니다. 기록 전송은 `GET /api/records/access`를 기다리지 않으며, 그 호출은 어느 기록이 보는 사람의 것인지만 알려 줍니다.
- 보안 저장소를 읽지 못할 때: 앱을 켠 직후의 첫 API 요청 때 저장소를 읽으며, 읽기를 200ms 간격으로 세 번 시도하고, 모두 실패하면 그 실행 동안 메모리에만 둔 임시 작성자 값을 씁니다. 읽기에 성공하기 전에는 저장된 값을 덮어쓰거나 지우지 않습니다. 그 상태에서는 API 요청이 있을 때 30초에 한 번까지 저장소를 다시 읽어, 저장된 값이 없을 때에만 그 실행의 값을 저장합니다(저장된 값이 있으면 그 실행은 끝까지 자기 값을 쓰고 다음 실행부터 저장된 값으로 돌아갑니다). 저장소에 다른 값이 이미 있었거나 끝까지 저장하지 못한 실행에서 시작한 도전은 그 실행 안에서만 마칠 수 있습니다. 저장된 값이 없어 그 실행의 값을 저장한 경우에는 다음 실행에서도 이어 갈 수 있습니다. Android에서는 저장소 플러그인의 기본 동작이 복호화하지 못한 항목을 지우므로 그때는 새 작성자 값이 만들어집니다.
- 가입 동의: 이메일 가입 첫 단계에서 「만 14세 이상이며 개인정보처리방침에 동의합니다.」를 체크해야 가입 요청을 보냅니다. 체크하지 않고 가입을 누르면 체크 칸으로 초점을 옮겨 오류 색(`danger`) 테두리로 표시하고, 그 아래에 같은 색으로 '필수'를 쓰며 스크린 리더에도 알립니다. 간편 로그인으로 처음 가입하면 같은 동의로 봅니다. 개인정보처리방침(`https://www.oreumit.com/privacy`) 링크는 가입 동의 줄, 로그인 화면의 간편 로그인 안내, 화면 끝에 있고, 스크린 리더에 링크로 전달되며(웹 빌드는 Chrome의 접근성 트리에서 확인) 방침을 앱 밖 브라우저로 엽니다.
- 회원 탈퇴: 내 계정의 「회원 탈퇴」로 앱 안에서 탈퇴합니다. 되돌릴 수 없으며, 커뮤니티 글·댓글과 공개 기록은 함께 지우기를 고르지 않으면 남습니다. 끝나면 이 기기의 로그인을 지웁니다. 탈퇴 요청에 401이 오면, 앞선 요청이 이미 탈퇴를 끝냈는데 답만 잃었을 수 있으므로 Supabase에 그 회원을 묻습니다. 그런 회원이 없다는 답이면 탈퇴가 끝난 것으로 보고, 다른 곳에서 로그아웃해 세션만 끝난 경우(`session_not_found`)면 아무것도 지워지지 않았으므로 이 기기의 로그인만 지우고 완료 문구 없이 로그인 화면을 보여 줍니다. 그 사이 이 기기에 다른 회원이 로그인했다면 늦게 온 답은 그 회원의 로그인을 건드리지 않습니다.
- 로그아웃: 앱의 「로그아웃」은 이 기기의 로그인만 지웁니다(웹은 그 회원의 모든 세션을 끝냅니다 — 결정 11). 로그아웃 상태의 내 여행에 나오는 로그인 화면은 다른 메뉴에 갔다가 내 여행을 다시 열면 웹처럼 새로 시작하고, 내 여행이 열린 채 내 여행을 다시 누르면 입력한 내용이 남습니다.
- 점검 모드: 앱을 켤 때, 기기에서 앱으로 돌아올 때, 가입·로그인 직전에 서버에 점검 여부를 묻습니다. 점검 중에는 안내 띠를 띄우고 가입·로그인(이메일·소셜)을 시작하지 않습니다. 저장 같은 쓰기는 서버가 503으로 거절하고, 보기는 그대로 됩니다. 안내 띠는 각 화면 스크롤의 첫 항목이라 화면과 함께 올라가며, 한라산 허브의 네 탭에서도 허브 머리글보다 앞에 놓입니다. 공통 화면 스크롤을 쓰지 않는 상태(규제 확인의 자료 불러오는 중·불러오기 실패 화면, 커뮤니티의 로그인 상태 확인 중 화면)와 시작 화면·창·시트에는 띠가 없습니다. 점검이 켜지면 두 문장을 스크린 리더에 한 번 알립니다(iOS와 웹 빌드는 읽어 주기 알림, Android는 라이브 영역 하나). 시작 화면이 떠 있는 동안과 닫힌 뒤 1초 동안은 알리지 않고, 그 1초가 지난 뒤에 알립니다. 실제 기기의 스크린 리더로 들어 보지는 못했습니다.
- 카메라·위치·사진 권한 설명을 Android/iOS에 설정했습니다. Android는 디버그 서명이고 `ACCESS_MEDIA_LOCATION`이 없어 갤러리 사진의 GPS가 지워질 수 있습니다. iOS는 서명 팀이 없습니다.
- 로고·사진은 기존 오름잇 서비스의 자산입니다. 저장소 소유자의 기존 권리를 유지하며 임의의 오픈소스 라이선스를 부여하지 않습니다.

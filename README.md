# 오름잇 · OREUM IT — Flutter

[오름잇 웹](https://www.oreumit.com)을 Dart/Flutter로 옮긴 클라이언트입니다. 웹 저장소의 화면(`client/`)과 공유 규칙(`src/shared/`, HEAD 4d989c9)을 기준으로 전체 화면을 다시 구현했고, 일정 생성·경로 분석·기상·챌린지 판정·로그인 같은 서버 기능은 기존 API(`https://www.oreumit.com/api/`)와 Supabase를 그대로 씁니다. 웹·Android·iOS 프로젝트를 포함합니다. 웹과의 차이와 남은 결정은 [이식 내역](docs/MIGRATION.md)에 있습니다.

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

브라우저에서 `http://127.0.0.1:8080`을 엽니다. 미리보기 서버는 `/api/*`(모든 메서드·Authorization/Cookie/Set-Cookie·바이너리 본문 8 MB까지)와 빌드에 없는 `/assets/i18n/*`·`/assets/data/*`를 `https://www.oreumit.com`으로 프록시하고, 그 밖의 경로는 `index.html`로 돌려줍니다(go_router 주소). Python 3.10 이상, 별도 Python 패키지 불필요.

Android·iOS:

```sh
flutter run -d <device-id>
```

기본 네이티브 API 주소는 `https://www.oreumit.com/api/`입니다(apex `oreumit.com`은 308 리디렉션이라 쓰지 않습니다). 웹 빌드는 같은 출처의 `/api/`를 씁니다. API 키와 비밀 값은 앱에 넣지 않습니다.

### 빌드 설정 (`--dart-define`)

| 이름 | 기본값 | 용도 |
| --- | --- | --- |
| `API_BASE_URL` | 웹: 같은 출처 `/api/`, 앱: `https://www.oreumit.com/api/` | 다른 API 서버 |
| `SITE_ORIGIN` | `https://www.oreumit.com` | 공유 링크·웹 링크의 사이트 주소 |
| `MAP_TILE_URL` · `MAP_TILE_ATTRIBUTION` · `MAP_TILE_ATTRIBUTION_URL` · `MAP_TILE_SUBDOMAINS` | CARTO Voyager(OSM 자료) | 바탕 지도 타일 (결정 필요, 아래) |
| `MAP_SATELLITE_URL` · `MAP_SATELLITE_ATTRIBUTION` | 없음 | 실시간 기상의 위성 바탕. 비어 있으면 일반 지도 |
| `AGENT_NATIVE_ORIGIN` | `false` | 서버가 앱의 AI 추천 요청을 받게 되면 `true` (결정 필요, 아래) |
| `CHALLENGE_LIVE_HALL` | `false` | 명예의 전당을 웹처럼 고정 예시 대신 `GET /api/challenge/hall` 순위로 |

## 메뉴와 화면

웹과 같은 다섯 메뉴 **홈 · 테마 · 코스 만들기 · 내 여행 · 커뮤니티**입니다. 1280px 이상은 머리줄 글자 메뉴, 그보다 좁으면 하단 탭 5칸(가운데 코스 만들기 강조). 머리줄에는 언어(9개 + 자동 번역 스위치)·로그인/내 계정·화면 모드(화이트·블랙·한라봉, 기본 한라봉 — `oreum-theme`)·설명(이용안내 슬라이드 9장)이 있고, 화면 끝에는 데이터 출처 · 규제 확인 · REPLAY가 있습니다. 앱을 처음 열면 4초 탑승권 시작 화면(프로세스당 한 번, 바로가기 주소로 열면 생략) 뒤에 이용 안내 창이 뜨며 「오늘 하루 안 보기」는 제주 날짜(`oreum-welcome-hide-until`)로 기억합니다.

- **홈** — 머리 슬라이드(제주 테마 8개), 코스 만들기 안내, 테마로 찾기, 여행정보(제주 날씨 지도·환율과 환전 안내·면세점·시티투어), 권역별 인기 관광지 10곳(「인기 100곳 모두 보기」는 지도의 인기 관광지 필터), 권역 추천 코스, 한라산 카드, 담은 장소 바.
- **테마** — 테마 포스터 8개와 분류로 찾기, 맞춤 여행 설문(`?quiz=1`: 문항·검토·성향 레이더·장소 후보·AI 장소 후보·기기/계정 임시 저장), 나만의 테마(로그인), 그리고 테마 안의 화면:
  - 한라산 — 등반 플래너(조건·일차별 시간표·날씨·버스 안내와 시간표·AI 설명·경로 지도·저장), 0 to 1947 챌린지(단계 인증·1947-Peak 단독 인증·안전 하산 기록·내 진행·명예의 전당·공식 등정인증서 수), 코스 그리기(프리셋·고도·경사·길 안내·GPX 가져오기·기기 저장), 실시간 기상(기상청 실황·AWS·특보·산악 관측소·따라가기).
  - 맛집 기행(네 탭·영업 중 판단)·취향 상담, 제주환상자전거길(구간·인증센터·지도).
- **코스 만들기** — 지도(분류·라벨 칩, 공공자료 허브 오름·캠핑·숙박·충전소·주유소, AI 장소 검색, 드라마 촬영지, 묶음 핀, 일정의 도로 구간 선), 일정 정보(14일 달력·교통·항공편·배편·주민 할인), 담은 장소, 추천(권역·혼잡·실내 대안), 생성된 일정(일정 엔진·도로 구간·우도 도항선·숙소 이동), 여행 비서, 검토한 설문 조건, 플랜 저장·덮어쓰기(로그인).
- **장소 시트**(어디서나) — 사진, 영업 상태·요금 요약, 한국관광공사 소개·오디(Odii) 오디오 해설과 읽어 주기, 혼잡 예보, 무장애 정보, 우도·가파도·마라도·추자도 배편, 주변 버스와 시간표, 공공자료, 네이버 검색 링크, 이 장소의 규제 확인 카드.
- **내 여행** — 코스 플랜(서버 저장, 열기·삭제·기기 플랜 가져오기), 저장한 등반 일정(플래너와 같은 시간표·경로 지도·챌린지 카드로 다시 보기, 계획이 없으면 다시 생성), 탐방 예약·등정 인증서 기록, 승차권·예약 보관함. 로그아웃 상태면 같은 자리에 로그인 화면.
- **커뮤니티** — 글 목록·상세·작성(저장한 코스·등반 일정 사본 첨부), 신고. 손님 쿠키는 기기 보안 저장소(Keychain/Keystore)에 보관합니다.
- **그 밖** — 내 계정(이메일 가입·인증코드·비밀번호 재설정, Google·카카오·네이버·LINE 로그인과 계정 연결, 프로필, AI 추천 기록), 데이터 출처, 규제 확인(5탭·지역 보고서·에코투어리즘·에코 스탬프·규정 카드).

### 주소

앱 주소는 경로이고(go_router), 웹 사이트의 질의 주소도 그대로 받습니다. 웹 빌드의 시작 주소와 휴대폰의 `https://www.oreumit.com/?…` 링크가 같은 화면을 엽니다.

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
lib/ui/         공통 화면 부품 · 아이콘 · 지도 바탕 · FAB 피하기 영역
lib/core/       API 클라이언트, 제주 시계, 캐시, 기기 설정
lib/data/       공개 자료 저장소와 Riverpod 공급자
lib/models/     웹 types.ts 모델
lib/stores/     기기에 남는 앱 상태와 회원 플랜 저장소
lib/i18n/       9개 언어 · 자동 번역 · 자국 통화
lib/auth/       Supabase 로그인 · 회원 요청 머리글
lib/theme/      색 토큰 · 글자 · 기준 너비
test/           화면 묶음별 위젯·논리 테스트, 웹 테스트 벡터, 앱 틀 테스트
scripts/        웹 빌드와 로컬 API 프록시
```

- `lib/core/api/` — `ApiClient`: 봉투 파싱(`message|code|field`), 요청별 시간 제한·취소, 바이트 업·다운로드, 상태 코드와 머리글을 그대로 받는 `requestRaw`(AI 작업 202 대기·Retry-After, 탐방 기록의 `hints`), 공개 경로는 Bearer 생략, 커뮤니티 손님 쿠키 보관.
- `lib/core/kst.dart` — 제주(KST) 날짜·분·요일, 30초 시계. `lib/core/cache/memo_store.dart` — TTL·중복 요청 합치기 캐시.
- `lib/data/` — 장소·날씨·메타·기상청·혼잡·환율·설정·공공자료 허브·정적 JSON 저장소, `lib/data/static/` 우도·부속섬 배편·출발지.
- `lib/stores/` — 담은 코스(`oreum-course-draft`)·관심 장소(`oreum-course-marks`)·공공자료 장소(`oreum-hub-places-v1`)·충전소 좌표 보정·검색 규칙·설문 세션(메모리), 회원 코스 플랜(`SavedPlansStore` — 코스 빌더·내 여행·계정·커뮤니티가 같은 인스턴스 `savedPlansProvider`를 씀), 이식 전 앱의 기기 일정 목록(`oreum.flutter.saved.v1`, 가져오기 전용).
- `lib/i18n/` — 웹과 같은 9개 화면 언어(ko·en·ja·zh·zh-TW·yue·th·id·ms, `oreum-locale`). 한국어 문구가 번역 키입니다: `context.t('코스 빌더')`. 찾는 순서는 사전 → 자동 번역 캐시 → (광둥어만) 번체 → 영어 → 한국어 키이며, 원화에 자국 통화 어림값을 붙입니다. 사전은 앱에 들어 있고 실행 중 `https://www.oreumit.com/assets/i18n/`에서 ETag로 새로 받습니다. 사전에 없는 문구는 `POST /api/translate`로 묶어 번역해 `oreum-mt-<언어>`에 남깁니다.
- `lib/auth/` — 세션(Keychain/Keystore, PKCE), 이메일·소셜 로그인과 계정 연결, `memberHeaders`·`memberAuthHeaders`(계정이 바뀌면 '로그인 후 이용해 주세요.'), `MemberSession`, 로그인 후 돌아갈 곳, 네이버 프로필 채우기, 헤더 별명.
- `lib/app/` — `app.dart`(MaterialApp.router·시작 화면·이용 안내·앱 링크), `router.dart`(StatefulShellRoute 5개 메뉴 + 계정·데이터 출처·규제 확인), `locations.dart`(경로 ↔ 웹 주소), `intents.dart`(`AppIntents`: openPlaces·openCourse·loadCourse·applyCustomTheme·openFood/openBike·goCertify·loadSaved·openTravelInfo·openAccount·themeCreateHandled·clearQuiz·openPlaceSheet·openRules·openPost …), `shell.dart`·`header.dart`·`bottom_nav.dart`·`footer.dart`, `intro_splash.dart`, `welcome_modal.dart`, `guide_slides.dart`, `menus.dart`, `saved_products.dart`·`saved_plans.dart`.
- `lib/features/` — `home`·`theme`·`food`(홈·테마·맛집), `questionnaire`(설문·AI 후보·기록), `course`(코스 빌더·일정 엔진), `explore`(지도 탭)·`place`(장소 시트·배편·버스 시간표), `hike`(한라산 허브·등반 플래너·탐방 기록), `challenge`·`route`·`bike`, `weather`, `rules`, `account`·`trips`·`tickets`·`community`·`data`. 다른 화면 묶음은 서로의 내부 파일이 아니라 `entry.dart`의 공개 위젯·함수와 `AppIntents`로 연결합니다.
- `lib/ui/` — 웹 `components/ui.tsx`·`Icon.tsx`를 옮긴 부품: 버튼·입력·칩(`ChipsMore`, 앞 아이콘)·탭, 카드·섹션·배지, 스피너·빈 화면·알림, 반응형 창(`modal` — 640px 아래 아래쪽 시트, 고정 하단 버튼 줄), 토스트, `AppScreen`·`PageScroll`, 아이콘, 기상 출처 줄(`wx_credit`), 지도 바탕(`map/`), `fab_avoid.dart`(여행 비서 버튼이 가리지 않을 영역).
- 글꼴: `assets/fonts/PretendardVariable.ttf`(SIL OFL 1.1). 사진 출처는 `assets/images/CREDITS.md`.
- 테스트: `test/flutter_test_config.dart`가 모든 테스트에 플러그인 대역(path_provider·보안 저장소·app_links)을 깔고 홈 슬라이드 자동 넘김을 끕니다.

## 웹 링크로 남기는 것

앱에서 직접 하지 않고 웹 또는 공식 사이트로 여는 기능입니다. 자세한 이유는 [이식 내역](docs/MIGRATION.md#웹-링크로-남기는-것).

- 관리자 검토(챌린지 기록·정상 인증·기상 하산 승인/거절/삭제, 경로 삭제) — 앱에서 숨김.
- 서버 공용 경로 목록(`/api/routes`) — 앱은 코스 그리기 경로를 기기에 저장.
- 비밀번호 재설정·가입 이메일 확인 화면 — 앱 딥링크가 Supabase 허용 목록에 들어가기 전까지 `www.oreumit.com/?account=1`에서 마칩니다.
- 지역 보고서 인쇄·PDF, 경로 안내표 인쇄 — 웹 페이지로 열기(앱은 공유만).
- 데이터 출처의 개발자용 항목(환경 변수·빌드 파일·갱신 스크립트)과 진단·상태 API.
- 공식 외부 시스템(한라산 탐방 예약·QR·등정인증서, 자전거길 인증, 예약 사이트, 기상청, 항공·배편 예매) — 외부 브라우저로 열고 자격 정보를 받지 않습니다.

## 결정이 필요한 항목

1. **Supabase 리디렉션 허용 목록** — 앱 콜백 `kr.oreumit.app://auth-callback`을 Supabase Auth의 Redirect URLs에 관리자가 추가해야 기기에서 소셜 로그인·이메일 확인·비밀번호 재설정이 앱으로 돌아옵니다. 그 전에는 해당 흐름을 웹에서 마친 뒤 앱에서 다시 로그인합니다.
2. **지도 타일 제공자** — 웹의 Google Maps 키는 브라우저 전용이라 재사용하지 않습니다. 기본값은 CARTO Voyager 래스터(OSM 자료)이며 운영 트래픽의 약관·비용을 확인해야 합니다. 정식 제공자와 실시간 기상용 위성 영상을 정하면 `MAP_TILE_*`·`MAP_SATELLITE_*`로 빌드합니다.
3. **AI 추천의 Origin 정책** — `/api/agent/recommend*`는 허용된 Origin이 없는 요청을 거절하고, 네이티브 앱은 Origin을 보내지 않습니다(웹 출처를 흉내 내지 않습니다). 앱 출처 + 머리글 방식이나 로그인 토큰에 묶은 네이티브 예외 중 하나를 서버에서 정한 뒤 `AGENT_NATIVE_ORIGIN=true`로 빌드합니다. 그 전까지 Android·iOS의 AI 장소 후보는 「사용할 수 없음」으로 보입니다(웹 빌드는 같은 출처라 동작).

## 웹 배포

Vercel에서 이 저장소를 **새 프로젝트**로 연결하면 `vercel.json`이 Flutter 빌드, `https://www.oreumit.com`으로의 API·사전 프록시와 SPA 주소 되돌림을 설정합니다. 커뮤니티 쓰기는 Origin과 Host를 비교하므로 같은 출처(프록시)로 서비스해야 합니다. `scripts/build_web.sh`는 Flutter가 없는 빌드 환경에서 지정 버전의 공식 SDK를 내려받습니다(`FLUTTER_VERSION`).

GitHub Actions는 형식 검사·분석·테스트·웹 빌드를 수행하고 `oreum-it-flutter-web` 산출물을 보관합니다. 자동 배포는 포함하지 않습니다.

## 데이터와 권한

- 회원 자료(코스 플랜, 저장한 등반 일정, 탐방 기록·등정인증서, 나만의 테마, 설문 임시 저장, 에코 스탬프, 프로필)는 로그인한 계정으로 서버에 저장됩니다.
- 기기에 남는 것: 담은 코스·관심 장소·공공자료 장소, 화면 모드·언어·자국 통화, 챌린지 별명(`peak-nick`), 코스 그리기 경로, 로그아웃 상태의 설문 임시 저장과 에코 스탬프, 자동 번역 캐시. 앱 데이터를 지우면 함께 지워집니다.
- 챌린지 인증은 동의 후 인증 버튼을 누를 때만 별명·GPS·사진을 서버로 보냅니다. 사진은 원본 EXIF를 읽고 크기를 줄이며, EXIF에 없는 촬영 시각·GPS를 만들지 않습니다.
- 카메라·위치·사진 권한 설명을 Android/iOS에 설정했습니다. Android는 디버그 서명이고 `ACCESS_MEDIA_LOCATION`이 없어 갤러리 사진의 GPS가 지워질 수 있습니다. iOS는 서명 팀이 없습니다.
- 로고·사진은 기존 오름잇 서비스의 자산입니다. 저장소 소유자의 기존 권리를 유지하며 임의의 오픈소스 라이선스를 부여하지 않습니다.

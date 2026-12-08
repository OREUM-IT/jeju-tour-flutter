# 검증 기록

## 2026-12-08 · 웹 2cb10b1 기준

Linux · Flutter 3.47.6 / Dart 3.13.5

- `dart format --output=none --set-exit-if-changed lib test`: 변경 없음.
- `flutter analyze`: 문제 없음.
- `flutter test`: 1360개 통과, 1개 건너뜀.
- `flutter build web --release --no-web-resources-cdn --no-wasm-dry-run`: 성공. WASM 빌드는 검증하지 않았습니다.
- 브라우저: 웹 릴리스 빌드를 헤드리스 Chromium(Playwright)으로 열어 보았습니다. API와 Supabase 요청은 모두 가짜 응답으로 답했고 지도 타일과 외부 사진은 막았으며, Flutter 엔진이 받는 글꼴(`fonts.gstatic.com`)만 실제로 받았습니다. 운영 서비스에는 요청을 보내지 않았습니다. 폭 390px에서, 일부는 1280px에서도 본 것: 홈(한국어·러시아어·스페인어·베트남어)과 언어 메뉴, 환율이 들어온 뒤에도 고른 언어가 유지되는지, 로그아웃 상태의 계정 화면과 가입 동의, 화면 끝 줄과 링크, 점검 안내 띠(한라산 네 탭 포함), `/app/` 공유 링크, 회원 탈퇴, 화면 모드 세 가지, 시작 화면이 닫히는 때, 인코딩이 깨진 질의로 시작하기, 글 입력 칸의 테두리와 스크린 리더 이름, 키보드로 머리줄 메뉴 열고 닫기, 설문 시작 주소. 앱이 남긴 콘솔 오류는 없었습니다(가짜 응답을 준비하지 않은 API 주소의 404 줄만 남음).
- 수행하지 않음: 실제 기기와 TalkBack·VoiceOver, 운영 서비스에 연결한 동작, 서울 프로젝트 로그인(앱 리디렉션 주소가 아직 등록되지 않음), 운영 서버에 대한 기록 쓰기, Android/iOS 빌드·서명, Vercel 프록시 뒤의 Flutter 웹 빌드(`vercel.json`의 보안 헤더 포함).

## 2026-11-28 · 웹 소스 기준 이식 통합 후

Windows · Flutter 3.47.6 / Dart 3.13.5

- `dart format --output=none --set-exit-if-changed lib test`: 변경 없음.
- `flutter analyze`: 문제 없음.
- `flutter test`: 746개 통과(화면 묶음별 위젯·논리 테스트와 웹 테스트 벡터, 앱 틀·주소·딥링크, 로그인·번역·저장소).
- `flutter build web --release --no-web-resources-cdn --no-wasm-dry-run`: 성공. WASM 빌드는 검증하지 않았습니다.
- 수행하지 않음: 실제 브라우저·기기에서의 종합 동작, 로그인한 회원의 쓰기(플랜 저장·인증서 올리기·커뮤니티 글), 챌린지 인증 제출, Android/iOS 빌드·서명.

## 2026-11-16 · 이식 전 Flutter 화면

Windows · Flutter 3.47.6 / Dart 3.13.5

- `flutter analyze`: 문제 없음.
- `flutter test`: 14개 통과. 한글 API 입출력·오류·시간 초과, 일정 생성 조건, 좌표 검증, 코스 순서·영업시간·날짜 경계, 저장·삭제·복구, 잘못된 저장 JSON, 사진 처리·EXIF 미조작, 폭 360/1280의 기본 화면·이용안내를 확인했습니다.
- `flutter build web --release --no-web-resources-cdn --no-wasm-dry-run`: JavaScript 기반 웹 릴리스 빌드 성공. WASM 빌드를 검증한 것은 아닙니다.
- 공개 서비스 API: 메타데이터, 장소 목록, 일정 생성, 기상청 실황·AWS·특보, 예보, 경로 프리셋·분석 응답 확인. 인증·저장·삭제 등 운영 기록을 변경하는 요청은 실행하지 않았습니다.
- 브라우저: 로컬 미리보기 서버는 시작됐으나 이 환경의 `127.0.0.1:8080` 연결이 시간 초과되었습니다. 실제 브라우저에서 지도·메뉴·네트워크를 포함한 종합 동작 검증은 **미완료**입니다.
- Android/iOS: 플랫폼 프로젝트와 권한 설정 포함. APK/IPA 빌드·서명·기기 테스트는 수행하지 않았습니다.

웹 빌드 ZIP은 정적 파일입니다. 기존 API와 함께 실행하려면 소스 ZIP을 풀고 `build/web`에 웹 빌드 내용을 넣은 뒤 `python scripts/preview.py`를 실행하거나, `vercel.json`의 프록시 설정으로 배포합니다. ZIP 안의 `index.html`을 파일 탐색기에서 직접 여는 방식은 지원하지 않습니다.

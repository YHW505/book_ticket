# 케이플(Kayple) AI 기반 프론트엔드 개발자 채용 과제 — 티켓 예약 앱 & 웹

공연·뮤지컬·전시·스포츠 티켓을 조회하고 회차 및 매수를 선택해 예약할 수 있는 **Flutter 모바일 앱**과 **모바일 폭 React 웹**입니다.

- **GitHub 저장소:** https://github.com/YHW505/book_ticket
- **배포 웹 주소:** https://yhw505.github.io/book_ticket/
- **백엔드 API:** https://ticket.recruit.kayple.com

---

## 1. 프로젝트 구조

```text
bookticket/
├── lib/                 # Flutter 모바일 앱 소스 코드
├── android/             # Flutter Android 빌드 설정
├── ios/                 # Flutter iOS 설정
├── pubspec.yaml         # Flutter 패키지 설정
├── frontend/            # React 모바일 웹 소스 코드 (Vite + Tailwind CSS)
│   ├── src/
│   │   ├── api/         # API 클라이언트, 토큰 자동 갱신(Refresh), 에러 핸들링
│   │   ├── components/  # 모바일 폭 공통 레이아웃 (max-width: 430px)
│   │   ├── context/     # 인증 상태(AuthContext) 관리
│   │   ├── pages/       # 메인, 티켓 상세, 로그인, 회원가입, 예약 완료, 내 예약
│   │   └── utils/       # UTC -> KST 시간 변환, 금액 포맷, Idempotency-Key 생성
│   ├── vite.config.js   # GitHub Pages base('/book_ticket/') 및 Tailwind v4 설정
│   └── package.json
└── README.md

2. 실행 및 빌드 방법
디렉터리 이동 및 의존성 설치

Bash
cd frontend
npm install
로컬 개발 서버 실행

Bash
npm run dev
프로덕션 빌드 및 GitHub Pages 배포

Bash
npm run build
npm run deploy


3. 한 것 / 못 한 것
구현 완료 (한 것)
메인 화면: 지금 인기 티켓(GET /v1/tickets/popular) 1~6위 가로 스크롤 리스트 및 상태 배지(판매 중, 매진, 오픈 예정) 표시, 전체 티켓(GET /v1/tickets) 카테고리 필터(전체, 콘서트, 뮤지컬, 전시, 스포츠) 및 nextCursor 기반 더 보기 페이지네이션 구현

티켓 상세 및 예약: 회차별 일시(UTC → KST 변환)·잔여 좌석·가격 표시, 매수(1 ~ maxPerOrder 및 잔여 좌석 한도 내) 선택 및 총 결제 금액 계산, 중복 예약 방지를 위한 Idempotency-Key 헤더 적용

인증 및 복귀 흐름: 비로그인 상태에서 예약하기 클릭 시 로그인/회원가입 화면으로 이동한 뒤, 인증 완료 시 원래 보던 티켓 상세와 선택한 회차·매수 상태를 그대로 복원해 예약 이어하기 지원

회원가입 / 로그인 / 로그아웃: 이름, 연락처(010 11자리) 인증번호 요청·확인(000000, 타이머 처리), 아이디 중복 확인, 비밀번호 검증, 401 TOKEN_EXPIRED 시 /v1/auth/refresh 자동 갱신 및 로그아웃 처리

예약 완료 및 내 예약: 예약 완료 화면 구성 및 내 예약 목록(GET /v1/me/reservations) 조회, 429 / 503 / 504 / 409 오류 메시지 안내

미구현 (못 한 것)
과제 안내에 따라 예약 취소(POST /v1/reservations/{id}/cancel) 및 예약 단건 상세 조회(GET /v1/reservations/{id}) 화면은 구현하지 않았습니다.

과제 안내에 따라 모바일 폭(최대 430px) 화면만 구현했으며, PC 전용 와이드 레이아웃은 별도로 만들지 않았습니다.

4. AI가 만든 코드에서 직접 판단해 고친 부분
비로그인 예약 시도 후 복귀 시 선택 상태 유지: 로그인 후 단순 경로 복귀만 하면 선택한 회차와 매수가 초기화되어, location.state에 returnTo와 함께 draft(showId, quantity)를 넘겨 상세 화면 복귀 시 선택 상태가 유지되도록 수정했습니다.

토큰 갱신 중복 요청 방지: 401 TOKEN_EXPIRED 발생 시 리프레시 토큰 로테이션 특성을 고려해 진행 중인 갱신 요청을 단일 refreshPromise로 묶어 중복 호출을 막았습니다.

UTC → KST 변환 안정화: 사용자 기기 타임존과 무관하게 일관된 한국 시각이 출력되도록 UTC 시각에 +9시간을 더해 getUTC* 기준으로 포맷팅하도록 수정했습니다.

JSX / Tailwind CSS v4 / GitHub Pages 라우팅 정합성 수정: 프로젝트가 .jsx 기반인 점에 맞춰 컴포넌트를 변환하고, vite.config.js에 @tailwindcss/vite 연동, HashRouter import 누락 수정, base: '/book_ticket/' 설정을 적용했습니다.

5. 직접 확인한 것
환경: Chrome 데스크톱 브라우저(모바일 뷰포트 확인 포함) 및 GitHub Pages 배포 주소(https://yhw505.github.io/book_ticket/)

확인 내역: 메인 인기·전체 티켓 조회 및 카테고리 필터·더 보기 동작, 비로그인 상태에서 티켓 상세 → 회차/매수 선택 → 예약하기 → 회원가입(000000 인증) → 원래 티켓 상세 복귀 후 예약 완료 → 내 예약 목록 조회 및 로그아웃 흐름을 직접 눌러 확인했습니다.
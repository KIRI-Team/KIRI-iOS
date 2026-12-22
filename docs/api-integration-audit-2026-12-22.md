# KIRI iOS API 연결 점검 (2026-12-22)

## 기준 및 접근 한계

- 개발 Swagger `/v3/api-docs` 요청 결과: `HTTP 401`, `WWW-Authenticate: Basic realm="KIRI dev"`.
- Swagger JSON은 인증 정보가 없어 직접 내려받지 못했다. 임의 자격 증명이나 앱의 사용자 토큰을 Swagger 인증에 사용하지 않았다.
- 대신 공개 `KIRI-Team/KIRI-SERVER` 저장소 `develop`의 Controller, `*ControllerDocs`, DTO를 대조했다. 확인한 서버 커밋: `6499ff368ac4650e58a5074d656b8caafce59d2a`.
- 위 서버 코드에서 앱 도메인 Controller 매핑 64개, 경로 51개를 확인했다. 관리자 `/api/admin/**` API는 iOS 앱 API 범위에서 제외했다.

## 이번에 연결한 API

| API | 계약 | iOS 연결 지점 |
|---|---|---|
| `POST /api/v1/members/devices` | 인증, `{ fcmToken, deviceType: "IOS", deviceIdentifier }`; 같은 식별자는 갱신 | FCM 토큰 갱신과 인증 완료/세션 복원 시 등록 |
| `DELETE /api/v1/members/devices?deviceIdentifier=...` | 인증, 현재 회원의 기기 등록 삭제 | 로그아웃 및 회원 탈퇴 전 best effort 삭제; 서버의 이미 없음(`MEMBER_DEVICE404_1`)은 정상 종료로 처리 |
| `GET /api/v1/members/notification-settings` | `allNotificationEnabled`, `questionReminderTime` 응답 | 알림 설정 화면 진입 시 서버 설정 불러오기 |
| `PATCH /api/v1/members/notification-settings` | 전달한 `allNotificationEnabled` 또는 `questionReminderTime`만 변경; 질문 시간은 09:00–21:59 | 전체 푸시 토글과 알림 시간 저장 |
| `GET /api/v1/families/{familyId}/address` | 주소 필드는 미등록 시 null 가능 | 우리집 주소 화면에서 서버에 저장된 주소·좌표 복원 |
| `GET /api/v1/notifications/unread-count` | `{ unreadCount, badge }` | 홈·알림함 배지. 기존 전체 페이지 순회 제거 |
| `PATCH /api/v1/notifications/read-all` | 요청 본문 없이 `{ readCount }` 응답 | 알림함 전체 읽음. 개별 읽음 API 반복 호출 제거 |

## 전체 API 대조 결과

서버 Controller에 정의된 앱 API를 기존 `AuthService`와 SwiftUI 호출부에 대조했다. 위 7개 외의 인증/회원, 약관, 가족·초대, 질문·답변·콕, 미션·버킷, 일정, 리뷰, 이미지 업로드, 건의, 취향, 이벤트 API는 기존 서비스 메서드와 화면/이벤트 흐름에서 연결되어 있다. `POST /api/v1/events`는 미션 카드 클릭 이벤트를 보낸다.

알림 설정 화면의 “정기 알림 시간 설정” on/off 스위치에는 서버 DTO 필드가 없다. 서버는 질문 알림 시각만 제공하므로 그 스위치는 기존 로컬 상태로 유지했다. 전체 알림 토글은 서버의 `allNotificationEnabled`와 연결했다.

## 검증 범위

- 요청 경로, HTTP method, request/response DTO는 서버 `develop`의 Controller 및 Swagger 문서 주석과 대조했다.
- 실제 인증 API 요청은 실행하지 않았다. Swagger Basic 인증과 사용자 인증정보가 제공되지 않아 실서버 응답 검증은 미수행이다.
- iOS Debug 전체 빌드 및 실제 사용자 로그인 이후의 기기 등록·알림 설정 동작은 별도로 확인한다.

# Flutter Android WebView + FCM Project

## Project Overview
- **Framework**: Flutter
- **Platform**: Android
- **Type**: WebView-based app with Firebase Cloud Messaging

## Key Components
- WebView for web app integration
- Firebase Cloud Messaging for push notifications
- Android native integration

## Progress Checklist
- [x] Create copilot-instructions.md
- [x] Get Flutter project setup info
- [x] Scaffold Flutter project
- [x] Add dependencies
- [x] Configure Firebase
- [x] Implement main app code
- [x] Install dependencies
- [x] Create documentation

## Next Steps

### 1. Firebase 설정 완료
- Firebase Console에서 프로젝트 생성
- `google-services.json` 파일을 `android/app/` 디렉토리에 복사
- 현재 파일은 플레이스홀더이므로 실제 파일로 교체 필요

### 2. WebView URL 변경
- `lib/main.dart` 76번째 줄에서 실제 웹앱 URL로 변경
- 현재: `https://www.google.com` (테스트용)

### 3. Android SDK 설치 및 빌드
```bash
flutter doctor  # SDK 상태 확인
flutter pub get  # 이미 완료됨
flutter run      # 앱 실행 (연결된 기기 필요)
```

## Development Guidelines

### Code Structure
- `lib/main.dart`: 메인 앱 로직 (WebView + FCM)
- `android/app/build.gradle.kts`: Firebase 플러그인 설정
- `android/app/src/main/AndroidManifest.xml`: 권한 및 서비스 설정

### Important Notes
- minSdk는 21로 설정 (Firebase 요구사항)
- 알림 권한은 앱 시작 시 자동 요청
- FCM 토큰은 콘솔에 출력됨 (서버 전송 필요)

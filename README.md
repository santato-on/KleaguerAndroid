# Kleaguer Android

Flutter 기반 안드로이드 WebView 앱으로, Firebase Cloud Messaging을 통한 푸시 알림 기능을 지원합니다.

## 주요 기능

- **WebView**: 웹앱을 네이티브 앱처럼 실행
- **Firebase Cloud Messaging (FCM)**: 서버에서 보낸 푸시 알림 수신
- **알림 권한 관리**: Android 13 이상에서 알림 권한 자동 요청

## 프로젝트 구조

```
KleaguerAndroid/
├── android/                    # 안드로이드 네이티브 코드
│   ├── app/
│   │   ├── google-services.json  # Firebase 설정 파일 (필수)
│   │   └── build.gradle.kts      # 앱 수준 Gradle 설정
│   └── build.gradle.kts          # 프로젝트 수준 Gradle 설정
├── lib/
│   └── main.dart               # 메인 앱 코드
└── pubspec.yaml                # Flutter 패키지 의존성
```

## 사전 준비

### 1. Flutter 설치 확인
```bash
flutter doctor
```

### 2. Firebase 프로젝트 설정

1. [Firebase Console](https://console.firebase.google.com/)에 접속
2. 새 프로젝트 생성 또는 기존 프로젝트 선택
3. Android 앱 추가
   - 패키지 이름: `com.kleaguer.kleaguer_android`
4. `google-services.json` 다운로드
5. 다운로드한 파일을 `android/app/` 디렉토리에 복사

### 3. Android SDK 설치

```bash
# Android Studio 설치 또는
# Android SDK 명령줄 도구 설치
flutter doctor --android-licenses  # 라이선스 동의
```

## 빌드 및 실행

### 1. 패키지 설치
```bash
flutter pub get
```

### 2. 앱 실행 (디버그 모드)
```bash
# 연결된 기기 확인
flutter devices

# 앱 실행
flutter run
```

### 3. APK 빌드 (릴리즈 버전)
```bash
flutter build apk --release
```

생성된 APK 위치: `build/app/outputs/flutter-apk/app-release.apk`

## 설정 변경

### WebView URL 변경

`lib/main.dart` 파일의 76번째 줄에서 URL을 변경하세요:

```dart
..loadRequest(Uri.parse('https://your-webapp-url.com'));
```

### 앱 이름 변경

1. `android/app/src/main/AndroidManifest.xml`:
```xml
<application android:label="원하는 앱 이름">
```

2. `pubspec.yaml`:
```yaml
name: your_app_name
description: "앱 설명"
```

### FCM 토큰 확인

앱 실행 후 콘솔에서 FCM 토큰을 확인할 수 있습니다:
```
FCM Token: eyJhbGciOiJFUzI1NiIsInR5cCI6IkpXVCJ9...
```

이 토큰을 서버에 전송하여 푸시 알림을 보낼 수 있습니다.

## 푸시 알림 테스트

Firebase Console에서 테스트 알림 보내기:

1. Firebase Console > Cloud Messaging
2. "첫 번째 캠페인 보내기" 또는 "새 알림"
3. 알림 제목과 내용 입력
4. 테스트 메시지 전송 > FCM 토큰 입력

## 문제 해결

### Firebase 초기화 오류
- `google-services.json` 파일이 `android/app/` 디렉토리에 있는지 확인
- 패키지 이름이 `com.kleaguer.kleaguer_android`와 일치하는지 확인

### 빌드 오류
```bash
cd android
./gradlew clean
cd ..
flutter clean
flutter pub get
```

### 알림이 오지 않을 때
- Android 설정 > 앱 > Kleaguer > 알림 권한 확인
- FCM 토큰이 올바르게 생성되었는지 콘솔 로그 확인

## 의존성 패키지

- `webview_flutter`: ^4.10.0 - WebView 구현
- `firebase_core`: ^3.10.0 - Firebase 핵심 기능
- `firebase_messaging`: ^15.2.0 - FCM 푸시 알림
- `permission_handler`: ^11.3.1 - 권한 관리

## 라이선스

이 프로젝트는 사용자의 필요에 따라 자유롭게 수정하여 사용할 수 있습니다.


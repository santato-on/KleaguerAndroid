# Firebase 설정 가이드

## 1. Firebase 프로젝트 생성

1. https://console.firebase.google.com/ 접속
2. "프로젝트 추가" 클릭
3. 프로젝트 이름 입력 (예: Kleaguer)
4. Google Analytics 활성화 여부 선택 (선택사항)
5. 프로젝트 생성 완료

## 2. Android 앱 추가

1. Firebase 콘솔에서 Android 아이콘 클릭
2. **Android 패키지 이름**: `com.kleaguer.kleaguer_android` (중요!)
3. 앱 닉네임: Kleaguer Android (선택사항)
4. 디버그 서명 인증서 SHA-1: (선택사항, 일단 건너뛰기)
5. "앱 등록" 클릭

## 3. google-services.json 다운로드

1. Firebase 콘솔에서 `google-services.json` 파일 다운로드
2. 다운로드한 파일을 다음 경로에 복사:
   ```
   /home/santatoon/KleaguerAndroid/android/app/google-services.json
   ```
3. 기존 플레이스홀더 파일 덮어쓰기

## 4. Cloud Messaging 활성화

1. Firebase 콘솔 > 프로젝트 설정 > Cloud Messaging
2. Cloud Messaging API (V1) 활성화 확인
3. 서버 키 확인 (나중에 서버에서 알림 전송 시 사용)

## 5. 앱 빌드 및 테스트

```bash
cd /home/santatoon/KleaguerAndroid
flutter clean
flutter pub get
flutter run -d emulator-5554
```

## 6. FCM 토큰 확인

앱 실행 후 화면에 표시되는 FCM 토큰을 복사하세요.
이 토큰으로 서버에서 푸시 알림을 보낼 수 있습니다.

## 7. 테스트 알림 보내기

Firebase 콘솔에서 직접 테스트 알림을 보낼 수 있습니다:

1. Firebase 콘솔 > Cloud Messaging
2. "첫 번째 캠페인 만들기" 또는 "새 알림"
3. 알림 제목과 내용 입력
4. "테스트 메시지 전송"
5. 앱에서 복사한 FCM 토큰 입력
6. "테스트" 클릭

## 서버에서 알림 보내는 예시 (Node.js)

```javascript
const admin = require('firebase-admin');
const serviceAccount = require('./path-to-service-account-key.json');

admin.initializeApp({
  credential: admin.credential.cert(serviceAccount)
});

const message = {
  notification: {
    title: '새로운 알림',
    body: '메시지 내용'
  },
  token: '앱에서_받은_FCM_토큰'
};

admin.messaging().send(message)
  .then((response) => {
    console.log('알림 전송 성공:', response);
  })
  .catch((error) => {
    console.log('알림 전송 실패:', error);
  });
```

## 서버에서 알림 보내는 예시 (Python)

```python
import firebase_admin
from firebase_admin import credentials, messaging

cred = credentials.Certificate('path-to-service-account-key.json')
firebase_admin.initialize_app(cred)

message = messaging.Message(
    notification=messaging.Notification(
        title='새로운 알림',
        body='메시지 내용',
    ),
    token='앱에서_받은_FCM_토큰',
)

response = messaging.send(message)
print('알림 전송 성공:', response)
```

## 서버에서 알림 보내는 예시 (cURL)

```bash
curl -X POST https://fcm.googleapis.com/v1/projects/YOUR_PROJECT_ID/messages:send \
  -H "Authorization: Bearer YOUR_ACCESS_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{
    "message": {
      "token": "앱에서_받은_FCM_토큰",
      "notification": {
        "title": "새로운 알림",
        "body": "메시지 내용"
      }
    }
  }'
```

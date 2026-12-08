# 배드민턴 심판 학교

배드민턴 초보를 위한 규칙 퀴즈와 경기 점수판.

- **규칙 퀴즈**: 서브 위치, 인/아웃, 폴트 판정을 문제로 익히기
- **점수판**: 득점 효과음, 매치 포인트·듀스 설정, 팀 이름 변경, 경기 기록 저장
- **규칙 정리**: 핵심 규칙 한눈에 보기

## 실행

- 웹: `badminton-rules-game.html`을 브라우저로 열기 (GitHub Pages로도 제공)
- 아이폰: 사파리에서 웹 주소를 열고 공유 → **홈 화면에 추가**
- 안드로이드: Releases의 APK 설치

## 안드로이드 APK 빌드

Gradle 없이 Android SDK 도구(aapt2, d8, apksigner)로 빌드합니다.

```powershell
powershell -ExecutionPolicy Bypass -File android-app\build-apk.ps1
```

서명 키는 저장소 밖(`%USERPROFILE%\android-build\keystore`)에 보관합니다.

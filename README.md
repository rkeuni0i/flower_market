# 꽃다발 만들기

꽃, 소재, 포장지, 리본을 골라 나만의 꽃다발을 디자인하고 주문서 이미지로 공유하는 Flutter 앱입니다.

![앱 화면](design/ui_applied_1.png)

## 기능

- 꽃 15종, 소재 5종, 포장지 6종, 리본 6종으로 꽃다발 만들기
- 꽃을 끌어서 옮기기, 자동 정렬, 크기 선택
- 기기 안에 저장하고 만들던 꽃다발 이어서 열기
- 꽃집에 보낼 주문서를 이미지로 공유

로그인이나 서버가 없고, 만든 디자인은 기기 안에만 저장됩니다. 가격은 실제 시세가 아닌 예시입니다.

## 실행

```
flutter pub get
flutter run
```

## 확인

```
dart analyze
flutter test                     # 기능 테스트
flutter test tool/screens.dart   # 화면을 design/screens에 이미지로 저장
```

## 이미지

꽃과 포장지 그림은 Gemini 이미지 모델로 만들었습니다. 원본은 `design/art`, 앱에서 쓰는 파일은 `assets`에 있습니다.

- `tool/generate_art.py`: 원본 생성. `GEMINI_API_KEY` 환경 변수가 필요하고 비용이 듭니다.
- `tool/build_assets.py`: 원본을 잘라 앱용 이미지와 위치 정보 생성
- `tool/app_icon.py`: 앱 아이콘과 시작 화면 생성

글꼴은 [Pretendard](https://github.com/orioncactus/pretendard)(SIL Open Font License 1.1)입니다.

## 웹앱

https://rkeuni0i.github.io/flower_market/

`bash tool/deploy_web.sh`로 다시 배포합니다.

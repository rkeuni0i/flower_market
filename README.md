# oddbud

꽃, 소재, 포장지, 리본을 골라 나만의 꽃다발을 디자인하고 주문서 이미지로 공유하는 Flutter 앱입니다.

![홈](design/screens/home.png)

## 기능

- 꽃 15종, 소재 5종, 포장지 6종, 리본 6종으로 꽃다발 만들기
- 꽃을 끌어서 옮기기, 자동 정렬, 크기 선택
- 기기 안에 저장하고 만들던 꽃다발 이어서 열기
- 꽃집에 보낼 주문서를 이미지로 공유
- 상황과 예산으로 초안 추천받기, 메시지를 담은 선물 링크 보내기
- 둘러보기: 디자인 올리기, 좋아요, 댓글, 그대로 가져와 바꾸기
- 지도에서 꽃집 찾기, 꽃집에 남은 재료로만 만들기, 예시 주문 넣기
- 사장님 화면: 남은 송이 수와 품절 관리, 주문 처리, 들여올 꽃 계산

로그인이나 서버가 없고, 디자인과 글과 주문은 기기 안에만 저장됩니다. 주문할 수 있는 꽃집과 둘러보기 글은 예시입니다. 가격은 실제 시세가 아닌 예시이고, 꽃집이 사장님 화면에서 직접 정하면 그 가격으로 계산합니다.

## 실행

```
flutter pub get
flutter run
```

웹에서는 카카오맵을 쓸 수 있습니다. JavaScript 키를 `kakao_key.txt`에 넣으면 `tool/deploy_web.sh`가 읽습니다(깃에는 올리지 않습니다). 키가 없거나 웹이 아니면 OpenStreetMap을 보여 줍니다. 카카오톡으로 바로 보내기는 `kakao_share_key.txt`에 넣은 JavaScript 키를 쓰며, 그 카카오 앱에 웹앱 주소를 JavaScript SDK 도메인과 제품 링크 웹 도메인으로 등록해야 합니다.

```
flutter run -d chrome --web-port 5199 --dart-define=KAKAO_JS_KEY=키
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

글꼴은 [Pretendard](https://github.com/orioncactus/pretendard)(SIL Open Font License 1.1), 로고는 [Syne](https://fonts.google.com/specimen/Syne)(SIL Open Font License 1.1)을 바탕으로 만들었습니다.

## 웹앱

https://rkeuni0i.github.io/flower_market/

`bash tool/deploy_web.sh`로 다시 배포합니다.

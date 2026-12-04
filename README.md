# 미니월드 (Mini World)

귀여운 캐릭터로 섬마을을 돌아다니며 주민들과 이야기하고, 집을 꾸미고, 미니게임으로 코인을 모으는
오프라인 소셜 게임입니다. Godot 4.7 (GL Compatibility)로 만들었고 Android와 웹 브라우저에서 돌아갑니다.

- **브라우저에서 바로 하기:** https://jjongjjongs.github.io/My-mini-world/
- **안드로이드:** [릴리스](https://github.com/jjongjjongs/My-mini-world/releases)에서 APK를 받아 설치하세요.
  0.3.0부터는 앱을 켤 때 새 버전이 있는지 확인하고, 앱 안에서 내려받아 설치합니다.
  내려받은 설치 파일은 앱 안에 저장되고, 새 버전이 켜질 때 자동으로 지워집니다.

![광장](docs/images/plaza.jpg)

## 할 수 있는 것

- **캐릭터 꾸미기**: 머리 6종, 모자·귀 6종, 상의 4종, 하의 3종에 피부·눈·머리·옷 색을 조합할 수 있습니다.
  모든 캐릭터는 코드로 만든 오리지널 디자인입니다 (`game/avatar.gd`).
- **마을**: 분수 광장을 가운데 두고 주택가, 상점가(카페·옷가게·가구점·빵집·꽃집·잡화점), 놀이 구역,
  호수 공원, 모래사장이 길로 이어진 섬마을입니다. 집·나무·울타리·벤치·가로등 같은 물체는 모두 부딪히고,
  주민 10명은 길을 따라 걸어 다니며 벤치에 앉고, 춤추고, 인사하고, 채팅에 대답합니다.
- **미니맵**: 오른쪽 위에 내 위치와 주민이 보이고, 누르면 마을 전체 지도가 펼쳐집니다.
- **낚시**: 호수의 나무 다리와 선착장에서 낚시를 할 수 있습니다. 찌가 쏙 들어갈 때 당기면
  송사리부터 황금 잉어까지 6종의 물고기를 잡고 코인을 받습니다.
- **물놀이**: 모래사장 앞바다는 얕아서 첨벙거리며 걸어 들어갈 수 있습니다 (물속에서는 조금 느려집니다).
- **채팅·감정 표현**: 말풍선 채팅과 인사·춤·박수·만세·앉기 감정 표현이 있습니다.
- **우리 집**: 가구 12종을 코인으로 사서 손가락으로 끌어 격자에 맞춰 놓고, 돌리거나 보관할 수 있습니다.
  벽지와 바닥도 바꿀 수 있습니다.
  의자·소파·침대에는 앉을 수 있습니다.
- **미니게임**
  - 코인 러시: 45초 동안 코인을 모읍니다.
  - 점프 챌린지: 구름 발판을 밟아 꼭대기 별까지 올라갑니다.
- 진행 상황(이름, 외형, 코인, 가구, 잡은 물고기)은 기기에 저장됩니다.

| 호수 낚시 | 바닷가 물놀이 | 캐릭터 꾸미기 |
|---|---|---|
| ![](docs/images/lake.jpg) | ![](docs/images/beach.jpg) | ![](docs/images/creator.jpg) |
| **우리 집** | **코인 러시** | **점프 챌린지** |
| ![](docs/images/home.jpg) | ![](docs/images/coin.jpg) | ![](docs/images/jump.jpg) |

## 조작

| | 모바일 | PC / 웹 |
|---|---|---|
| 이동 | 왼쪽 조이스틱 | WASD / 방향키 (Shift: 걷기) |
| 카메라 | 화면 드래그, 두 손가락으로 확대·축소 | 마우스 드래그, 휠 |
| 점프 | 점프 버튼 | Space |
| 상호작용·낚싯대 당기기 | 분홍 버튼 | E |
| 지도 | 미니맵 누르기 | 미니맵 클릭 |
| 채팅 | 채팅 버튼 | Enter |
| 감정 표현 | 감정 버튼 | 1–5 |

## 개발

```
godot --headless --editor --import              # 처음 한 번
godot --headless --script res://tests/smoke.gd  # 게임플레이 테스트
godot --script res://ci/screenshots.gd -- <폴더> # 스크린샷
```

GitHub Actions(`.github/workflows/build.yml`)가 테스트를 돌리고 Android APK와 웹 빌드를 아티팩트로 올립니다.
APK 서명 키는 `ANDROID_SIGNING` 시크릿(JSON: `keystore_base64`, `alias`, `store_password`)으로 넣을 수 있고,
없으면 임시 키로 서명합니다.

### 릴리스

1. `release-version.txt`의 버전을 올립니다 (같은 버전으로는 다시 릴리스되지 않습니다).
2. Actions 탭 → **Mini World build** → **Run workflow**를 누릅니다.
3. `ANDROID_SIGNING` 키로 서명 → Android 15 에뮬레이터에서 설치·실행 확인 →
   `miniworld-v<버전>` 릴리스에 APK와 웹 빌드(zip)가 올라갑니다.

`main`에 올라갈 때마다 웹 빌드가 GitHub Pages에 배포됩니다.
처음 한 번 Settings → Pages → Source를 **GitHub Actions**로 바꿔야 합니다.

## 크레딧

- 글꼴: Source Han Sans 기반 (SIL Open Font License, `art/fonts/OFL.txt`)
- 그 밖의 모델, 텍스처, 캐릭터는 모두 이 저장소의 코드로 생성합니다.

# 픽셀 용사 키우기

픽셀아트로 그린 세로 화면 방치형 RPG입니다. 용사와 동료들이 알아서 달리며 몬스터를 물리치고,
모은 골드로 강해져서 더 먼 땅으로 나아갑니다. Godot 4.7로 만들었고 안드로이드와 웹에서 할 수 있습니다.

| 눈꽃 설원 | 불꽃 화산의 보스 | 어둠 동굴 |
| --- | --- | --- |
| ![](docs/images/snow.png) | ![](docs/images/volcano_boss.png) | ![](docs/images/cave.png) |

| 환생 | 돌아왔을 때 |
| --- | --- |
| ![](docs/images/rebirth.png) | ![](docs/images/away.png) |

| 들판의 보스 | 쿠폰을 쓴 정보 탭 |
| --- | --- |
| ![](docs/images/field_boss.png) | ![](docs/images/king_coupon.png) |

## 놀이 방법

- **자동 전투**: 용사가 달리다 몬스터를 만나면 알아서 싸웁니다. 화면을 톡톡 치면 탭 공격도 나갑니다.
- **스테이지**: 몬스터 10마리를 물리치면 보스가 나옵니다. 보스는 30초 안에 물리쳐야 하고, 놓치면 그 스테이지
  몬스터를 잡으며 힘을 기른 뒤 다시 도전합니다(자동 보스 도전을 켜 두면 알아서 다시 도전합니다).
- **네 개의 땅**: 초록 들판, 어둠 동굴, 눈꽃 설원, 불꽃 화산이 10스테이지마다 바뀌고, 한 바퀴 돌 때마다
  몬스터 색이 달라집니다. 땅마다 몬스터 3종과 보스(말랑대왕, 뼈다귀 감독, 서리 여왕, 용암 골렘)가 있고,
  40스테이지마다 잿빛 왕 그레이가 나옵니다.
- **강화**: 공격력, 탭 공격, 공격 속도, 치명타 확률, 치명타 피해, 골드 획득. 25레벨마다 효과가 두 배가 됩니다.
  x1, x10, x100, 최대로 한 번에 여러 레벨을 올릴 수 있습니다.
- **동료**: 견습 기사 도트 곁으로 궁수 리나, 마법사 모모, 도적 쥐똥, 사제 세라(모든 피해 증가), 용기사 레드가
  스테이지를 진행하면 차례로 합류합니다.
- **스킬**: 회오리 베기(공격력 20배), 분노(공격 속도 2배), 황금비(골드 3배), 집중(모두 치명타).
  자동 스킬을 켜 두면 알아서 씁니다.
- **환생**: 스테이지 50부터 처음으로 돌아가는 대신 영혼석을 받습니다. 영혼석 1개마다 모든 피해와 골드가
  10%씩 늘어납니다.
- **방치 보상**: 게임을 꺼 둔 동안에도 최대 8시간까지 골드를 모읍니다.
- **다이아**: 새 재화입니다(아직 쓰는 곳은 없습니다). 정보 탭의 쿠폰 입력에서 테스트용 쿠폰을 쓰면 골드와
  다이아가 무한이 되고, 같은 쿠폰을 다시 넣으면 꺼집니다.
- 진행 상황은 기기에 저장되고, 안드로이드에서는 새 버전이 나오면 앱 안에서 업데이트할 수 있습니다.

## 만들기

- 캐릭터와 몬스터는 `art/sprites/<이름>/`의 스프라이트입니다. 동작마다 가로로 이어 붙인 PNG(idle, run,
  walk, fly, attack, skill, special, hurt, death, defeat)와 64×64 초상화(portrait.png)가 있고,
  `game/sprites.gd`가 읽어 애니메이션으로 만듭니다. 동료·몬스터는 48×48, 보스는 96×96입니다.
- 스테이지 배경은 `art/backgrounds/<보스>.png`로, 땅마다 그 땅 보스의 무대를 그린 그림입니다(40스테이지마다
  잿빛 왕의 왕좌). 전투 화면 뒤에 원래 해상도로 깔고, 전투는 투명한 화면에 그려 위에 겹칩니다.
- 메뉴는 `game/ui.gd`의 둥근 카드와 버튼, 주아·검은고딕 글꼴로 그립니다. 강화·스킬·탭 아이콘은
  `art/icons/`(Ninja Adventure 팩), 동전·다이아·화살 같은 작은 그림과 효과는 `game/art.gd`에 글자로 그린
  픽셀아트(한 글자가 한 픽셀)입니다. 효과음은 `game/sfx.gd`에서 만들어 냅니다.
- 전투는 135×100 칸 위에서 계산하고 270×200 픽셀로 그린 뒤(캐릭터 그림 한 픽셀이 한 픽셀) 2배로 키워 보여 줍니다.
- 테스트: `godot --headless --fixed-fps 60 --script tests/smoke.gd`
- 스크린샷: `godot --path . --resolution 540x960 --script res://ci/screenshots.gd -- docs/images`
- 아이콘: `godot --headless --path . --script res://ci/make_icon.gd`
- GitHub Actions가 푸시마다 테스트하고 APK와 웹 빌드를 만들며, main에 올라가면 웹 빌드를 GitHub Pages에 올립니다.
  수동 실행(workflow_dispatch)이나 커밋 메시지가 `Release `로 시작하는 푸시는 `release-version.txt`의 버전으로
  릴리스를 올립니다(저장소 비밀 `ANDROID_SIGNING` 필요). 릴리스는 하나뿐이고, 새 버전이 나오면 그 릴리스의
  태그를 `pixelhero-v<버전>`으로 옮기고 파일을 새 것으로 바꿉니다.

## 글꼴과 그림

- 글꼴: [주아](https://fonts.google.com/specimen/Jua), [Black Han Sans](https://github.com/zesstype/Black-Han-Sans),
  [갈무리](https://github.com/quiple/galmuri) (모두 SIL Open Font License 1.1, `art/fonts/OFL*.txt`, `art/fonts/OFL.md`)
- 아이콘: [Ninja Adventure](https://pixel-boy.itch.io/ninja-adventure-asset-pack) by Pixel-boy & AAA (CC0 1.0, `art/icons/LICENSE.txt`)

# 심연의 원정대 — Godot 버전

웹판(index.html)을 Godot 4로 다시 만드는 프로젝트예요. 멀티플레이는 빼고 혼자 하는 원정부터 옮겨요.

## 여는 법
1. [Godot 4.5](https://godotengine.org/download) 표준판(Standard)을 받아요. .NET판은 필요 없어요.
2. Godot 프로젝트 매니저에서 **가져오기(Import)** → 이 폴더의 `project.godot` 선택.
3. 처음 열 때 그림 파일을 가져오느라 몇 초 걸려요. 끝나면 **F5**(실행).

## 조작
| 키 | 동작 |
|---|---|
| 왼쪽 클릭 (누르고 있기) | 이동 · 적을 누르면 자동 공격 |
| 방향키 | 직접 이동 |
| Q W E R | 스킬 (마우스 쪽으로) · E는 Lv3, R은 Lv5에 해금 |
| D / F | 회복 / 점멸 |
| 1 / 2 | 체력 / 마나 물약 |
| G | 보스 처치 뒤 다음 막 |
| Esc | 일시정지 |

## 1단계에 들어간 것
- 영웅 10명 선택, 에피소드 1~5, 난이도 3단계 (막 수·몬스터 배율은 웹판 데이터 그대로)
- 방 9개짜리 던전 자동 생성, 쿼터뷰 벽 앞면, 어둠과 횃불 빛, 미니맵(지나간 곳만)
- 클릭 이동 길찾기(AStarGrid2D), 자동 평타, 레벨업(Lv15, 웹판 경험치 표)
- 막마다 일반 몬스터·둥지(소환)·중간 보스·막 보스, 보스 처치 → 포털 → 다음 막
- 웹판 영웅 스프라이트(H2)와 몬스터 8방향 시트를 그대로 사용
- **검투사 스킬 4개는 웹판대로**, 다른 영웅 스킬은 임시 공통 동작

## 폴더
```
project.godot
scenes/   title.tscn, world.tscn
scripts/  db.gd(데이터) game.gd(런 상태·입력) dungeon.gd(던전 생성)
          world.gd(한 막) player.gd enemy.gd projectile.gd fx.gd hud.gd title.gd
          hero_sprite.gd(웹판 drawH2 이식) enemy_sprite.gd
data/     웹판에서 뽑은 데이터 JSON (영웅·스킬·증강·몬스터·아이템·룬 등 38종)
art/      heroes/(H2 시트+fx) enemies/(8방향) portraits/ lobby_bg.jpg
fonts/    Pretendard (OFL)
tools/    autoplay.gd(자동 플레이 검사) export_data.py(데이터 다시 뽑기)
```

## 자동 검사
```
godot --headless --path . --fixed-fps 60 --script res://tools/autoplay.gd -- glad 600
```
가까운 적을 공격하며 막을 넘어가는지 기록을 찍어요.

## 다음 단계 (예정)
1. 마을·대장간 상점, 아이템·인벤토리
2. 영웅별 스킬을 웹판대로 하나씩 이식 + 스킬 증강·빌드
3. 엘리트 접두사, 보물상자·축복 제단, 보스 패턴
4. 룬·칭호 같은 메타 성장, 저장/불러오기
5. 용병·소환수
6. 새 스프라이트 시트 적용 (claude/sprite-sheet-spec.md)
7. Windows/모바일 내보내기

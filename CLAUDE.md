# 인수인계서 — 《심연의 원정대》 Godot 버전

> 이 파일은 claude.ai 쪽 Claude가 PC의 Claude Code에 넘기는 인수인계서예요.
> Claude Code는 이 폴더에서 시작할 때마다 이 파일을 먼저 읽어요. 작업하면서 바뀐 사실은 이 파일도 같이 고쳐 주세요.

## 1. 게임 한 줄 요약
스타크래프트 유즈맵 '던전의세계'를 참고한 **쿼터뷰 픽셀아트 로그라이크 던전크롤러 RPG**.
영웅을 골라 에피소드(1~5)·난이도(쉬움/보통/어려움)를 정하고, 막(액트)마다 자동 생성 던전을 돌며 보스를 잡고 다음 막으로 가요.
원작은 웹판(HTML/JS 한 파일)이고, 지금 Godot 4로 **혼자 하는 원정만** 다시 만드는 중이에요. 멀티플레이(방 연결)는 나중에 생각하기로 하고 뺐어요.

## 2. 사용자와 일하는 방식 (중요)
- **항상 한국어로**, 쉬운 말로 설명해요. 사용자는 개발자가 아니에요. 용어를 쓰면 짧게 풀어 줘요.
- 사용자는 문제를 **스크린샷**으로 보여 주는 경우가 많아요. 화면에 보이는 것 기준으로 원인과 해결을 설명해요.
- 사용자가 "바로 실행하지 말고", "확인해서 알려줘", "가능한지 체크해줘"라고 하면 **코드를 고치기 전에** 원인·계획·패치 노트를 먼저 보여 주고 허락을 받아요. 그냥 "해줘", "업뎃해줘"는 바로 진행해도 돼요.
- 큰 수치 변경(밸런스) 전에는 현재 값을 표로 보여 주고 바꿀 값을 확인받아요.
- **먼저 찾아보고 만들어요** (사용자 지시, 2026-12-24): 소리·모션·이펙트·화면 같은 것을 만들거나 고칠 때는 유튜브 영상, 커뮤니티, 개발자가 직접 쓴 글에서 잘된 예를 찾아 숫자(길이·박자·높낮이)로 재고, 만든 것도 같은 방법으로 재서 비교해요. 출처를 답에 적고, 남의 소리·그림은 가져다 쓰지 않아요.
- **영웅 동작은 자세 그림으로만 만들어요** (사용자 지시, 2026-12-24): 사용자가 동작 설명을 보내면 그림 요청문(프롬프트)을 만들어 달라는 뜻이에요. 서 있는 그림 한 장을 돌리거나 기울여서 동작을 흉내 내지 않아요. 자세 그림을 받아 검투사처럼(h2meta v2.act) 넣어요. 요청문은 `docs/영웅_모션/모션_요청문.html`.
- 고친 뒤에는 **직접 실행해서 확인**하고(아래 7번), 무엇이 바뀌었는지 짧게 보고해요.
- 웹판은 따로 운영 중이에요(멀티플레이판 claude.ai 아티팩트, 싱글 웹판, exe판, GitHub Pages). 이 Godot 프로젝트 작업 때문에 웹판을 건드리지 않아요.

## 3. 환경
- Windows, Godot **4.7.2** (`D:\Godot_v4.7.2-stable_win64.exe`). 프로젝트는 4.5.1로 만들었고 4.7에서 열면 자동 변환돼요.
- 렌더러: GL Compatibility (모바일·저사양까지 고려).
- Godot MCP(`@coding-solo/godot-mcp`)가 연결돼 있어요: 에디터 실행, 프로젝트 실행, 디버그 출력 읽기.
- GitHub: `spm-songpyeon/AbyssExpedition` 저장소의 **`godot` 브랜치**에 이 프로젝트가 올라가 있어요. `main` 브랜치는 웹판이고 GitHub Pages로 배포 중이라 **절대 `main`에 Godot 파일을 올리지 않아요.** 커밋·푸시는 사용자가 원할 때만 해요.

## 4. 현재 상태 (1단계 완료, 2026-12-08)
된 것:
- 타이틀: 영웅 10명, 에피소드 1~5, 난이도 3단계
- 던전 자동 생성(방 9개 + 복도), 쿼터뷰 벽 앞면, 어둠(CanvasModulate) + 횃불 빛(PointLight2D), 미니맵(지나간 곳만)
  ⚠️ 이 던전 방식(`dungeon.gd`: 네모 방 + 좁은 복도 + 단색 바닥)은 **사용자가 싫어하는 옛날 방식이에요.** 웹판의 "열린 필드" 방식으로 바꿔야 해요 → **`docs/map-generation.md`**
- 왼쪽 클릭 이동(누르고 있으면 계속)·적 클릭 자동 평타, 방향키 이동, AStarGrid2D 길찾기
- Q W E R 스킬(E는 Lv3, R은 Lv5 해금), D 회복, F 점멸, 1·2 물약, G 다음 막, Esc 일시정지
- 레벨업 Lv15(웹판 XPN 표), 처치 보상: 골드 × rewNorm, 경험치 × XPM(0.605) × rewNorm
- 막 구성: 일반 몬스터(액트 pool), 둥지류 소환 건물(spawner), 중간 보스(mid), 막 보스 → 처치하면 포털 → 다음 막. 에피소드 막 수(EPIS.acts) 다 깨면 "원정 성공"
- 몬스터 배율 EPD[에피소드][난이도] = [체력, 공격력, 방어력], 1막 보정(일반 몹 경험치 ÷1.3, 골드 ×2.5, EP1 쉬움 ×2.8)
- 방어력 공식: 피해 × 100 / (100 + 방어력) (마법은 방어력 절반)
- 그림: 웹판 H2 영웅 시트(glad, trk, sni, pri, nec, ele + 소환수) + 몬스터 8방향 시트 그대로 사용

임시이거나 아직 없는 것:
- **검투사 스킬 4개만 웹판대로**. 나머지 9명은 `player.gd`의 `_generic_skill`(범위 공격/투사체/회복+공속 버프) 임시 동작.
- 바바리안·건슬링거·성기사·바드는 그림이 없어서 도형으로 그림(`hero_sprite.gd`의 `_draw_placeholder`).
- (2026-12-08, `feature/town` 브랜치, 커밋 f651a6b) 마을 1차: 원정은 마을에서 시작 → 북문 포털 → 막 → 보스 처치 → 정산 창(완수 보상금·생존 보상금·마법의 돌 +1, 휘장 점수 Game.badge) → 포털 "마을로" → 마을 → 다음 막. 훈련장 짚인형 3개(죽지 않음, 머리 위 DPS 표시). 대장장이 클릭 시 "곧 문을 연다" 안내만. 웹판 코드처럼 마을에서도 스킬 사용 가능(짚인형 때문, 9-1의 "Q·E·R 불가"와 다름 — 웹판 castRaw는 S.dummyAt이 있으면 허용). Game.act는 보스 처치 순간 +1(웹판 actClear와 같음), world.act_i가 그 장면의 막 번호. 마을 그림 2차(2026-12-08): 바닥·숲·목책·울타리·화톳불 받침은 `art/town/gen/town_ground.png` 한 장(웹판 좌표 0~1800을 2배, `tools/town_tiles.gd`가 구움 — 풀·흙·돌 색과 질감은 원본 대장간 그림 `art/town/src/smithy_original.webp`에서 뽑음). 건물·소품은 제미나이로 만든 그림(`art/town/src/*.webp`, 분홍 배경)을 `tools/cut_town_art.gd`로 배경 지우고 0.43배로 줄여 `art/town/gen/*.png`에 저장, world.gd `_build_town`이 발밑 기준 Sprite2D로 세움(y정렬). 충돌 자리는 dungeon.gd `TOWN_BLOCKS`(두 곳 좌표를 같이 고쳐야 해요). 마을 어둠 0.05, 플레이어 빛 0.1. 시작 위치 웹판 (900,1080). 그림을 바꾸면: cut_town_art → town_tiles → `--import` 순서로 실행.
- (2026-12-09, 작업 중) 웹판 열린 필드 연결: `world.gd` `FIELD_DECORS`(지금 "cave" = 1막만)에 든 막은 `field.gd`(웹판 genRooms/openShapes/openMask 이식)로 맵을 만들고, 바닥·절벽·지붕은 `shaders/field.gdshader`(웹판 fChunk 이식 + 막 특징 uniform)가 그려요. 길찾기는 48px 칸(dungeon.gd `make_field`), 걷기 판정·벽은 8px 마스크. 몬스터는 웹판 방별 예산(rm.sp). 1막 특징(4차 시안: 회색 재 바닥, 벽 거미줄 커튼, 고치·큰 거미줄·알·버섯·보라 수정, 바닥 거미줄 가닥) 소품 그림은 `tools/export_field_props.gd` → `art/field/cave/`. 시안 도구: `tools/field_tiles3.gd`(3차·4차 시안, 웹 비교판).
- (2026-12-09) 빌드 2차: 영웅 10명 × 빌드 2개 = 20개, 스킬 80칸 전부 구현 (설계 docs/build-design.md, 숫자 data/builds.json ← tools/gen_builds.js). 스킬 동작 scripts/skills.gd(id로 찾음), 패시브는 player.gd(calc·평타·피격)와 skills.gd(_after_cast). 공통 부품: zone.gd(장판), summon.gd(해골·밴시·정령·포탑), projectile 유도·hit_fn·on_end, FX.line/beam. 타이틀 → 원정 시작 → 빌드 고르기(카드 2장 + ▶ 미리보기). 캐릭터 창 C / 스킬 창 K(info_win.gd, 패시브 칸·실제 피해·미리보기). 미리보기 skill_preview.gd(진짜 Player 코드를 작은 무대에서). 시험: tools/skill_test.gd(빌드별 스킬 피해 표), tools/shot_builds.gd. 아직: 증강(다음 단계), 용병(성직자 유성 보호막은 용병 생기면), 신규 빌드 전용 아이콘 없음(기본 아이콘 씀).
- (2026-12-09) 대장간·축복 1차: 하단 칸 아이콘(art/icons). 대장간 상점 `scripts/shop.gd`(탭 공격·주문력·방어·유틸·스킬, 아이템 60종 사기·강화·팔기 60%, 장화·스탯 강화·물약·스킬 연마, 마을에서 NPC 클릭/S키, 배경 shop_bg.jpg). 원정 상태는 Game(inv·boots·sup·sk_up·myth·boons·rerolls), 효과는 player.calc(아이템·장화·축복) + 흡혈(평타)·가시·엘리트/보스 피해·스킬 가속. 축복 18종 고르기 창(hud.show_boons, 배경 altar_bg.jpg), 받는 곳: 막 돌파 후·축복의 제단(막다른 방, G)·축복의 정수(중간 보스, G). 보스방 관문(중간 보스 처치 시 열림 + 카메라 연출). 아직: 신화 고유 효과, 야영지 대장간·모닥불 기도, 보물상자, 칭호 탭, 용병 탭. 벽 충돌은 매끈한 선분(field.wall_segments), 물리 보간 켬, 다음 막 맵은 마을에서 미리 만듦(Game.preload_act). 2막(castle)도 새 맵.
- **아래 시스템은 Godot에 없어요(만든 적 없음, 마을은 위 1차만 있음):** 마을의 대장간 기능, 대장간(상호작용·상점·스킬 연마·모닥불 기도), 아이템·인벤토리, 막 완수 정산(1차 창만 있음: 완수·생존 보상금·마법의 돌), 빌드(갈림길) 선택, 스킬 증강, 축복, 축복의 정수(중간 보스), 축복의 제단, 스킬 강화 제단, 보물상자·미믹, 엘리트, 보스 패턴, 영구 휘장·휘장 강화, 룬, 칭호, 주문 선택, 저장 슬롯, 용병, 사운드.
  → 사양서: `docs/town-smith-meta.md`, `docs/run-progression.md` (수치표 `docs/meta-systems.md`)
- 1단계 `player.gd`는 빌드를 영웅의 첫 번째 빌드로 고정해 둔 상태예요(선택 화면 없음).
- 웹판의 방 단위 진행(문·잠긴 방·방 클리어), 안개(fog), 난이도 속도 DSP(적 투사체/이동/공격 속도 배율) 미적용.
- 방 하나당 일반 몹 수는 임시(3~6마리). 웹판 `spawnRoom`/`genRooms` 기준으로 다시 맞춰야 해요.
- 소환 건물(둥지 등) 체력이 지금은 enemy.json 값(둥지 33) × EPD 배율이에요. 웹판 스냅샷은 둥지 325 등 별도 값이라 `spawnE(`·`spawn` 처리 확인 후 맞춰야 해요.

## 5. 폴더 구조
```
project.godot            autoload: DB(scripts/db.gd), Game(scripts/game.gd)
scenes/title.tscn        타이틀 (scripts/title.gd, 노드는 코드로 생성)
scenes/world.tscn        한 막 (scripts/world.gd, 노드는 코드로 생성)
scripts/
  db.gd          data/*.json 읽기, 텍스처 캐시, 배율·방어력 공식, 상수(A1_MOB, XPM, MOB_X, MOB_SPD)
  game.gd        런 상태(영웅·난이도·에피소드·막·다음 막으로 넘길 carry), 입력 액션 등록(코드로)
  dungeon.gd     격자 던전 생성, AStarGrid2D, 시야(line_clear), 바닥 그림 생성(12px 타일을 4배 확대)
  world.gd       막 조립: 레이어(바닥/엔티티 y정렬/투사체/이펙트), 벽 충돌, 몬스터 배치, 보상, 포털, 입력
  player.gd      영웅: 스탯 계산(calc), 이동·평타·스킬·주문·물약, 피해, 경험치
  enemy.gd       몬스터: 어그로(360px+시야), 추적(직선/길찾기), 근접·원거리 공격, 소환 건물
  projectile.gd  투사체(땅 위치로 충돌 판정, 그림만 16px 띄움)
  fx.gd          떠오르는 숫자, 원형 파동, 파편, 베기 궤적
  hud.gd         상단 정보·골드·시간·미니맵·보스 체력, 하단 바(초상화·막대·스킬 8칸), 기록, 알림, 일시정지·결과 창
  hero_sprite.gd 웹판 drawH2 이식 (data/h2meta.json 프레임: [x,y,w,h,기준x,기준y,(뒤집힘)])
  enemy_sprite.gd 8방향 몬스터 시트 (가로 8칸, 0=오른쪽부터 시계방향, data/enemy_sprites.json)
data/      웹판에서 뽑은 데이터 JSON 38종 (heroes, aug, branch, enemy, acts, epd, it, items, runes, titles, ...)
           JS 함수였던 값은 {"__fn": 소스, "v": [Lv1,Lv2,Lv3 결과]} 형태
art/       heroes/(H2 시트 + fx.png) enemies/(*8.png 8방향, *1.png 건물) portraits/ town/(대장간·제단) runes/(룬 아이콘) icons/(웹판 아이콘 PNG 221개) field/(막별 필드 소품) lobby_bg.jpg
fonts/     Pretendard Regular/Bold (OFL) — 한글 표시용. 기본 폰트는 한글이 안 나와요
tools/     autoplay.gd(자동 플레이 검사), shot_title.gd, export_data.py(웹판→JSON 재추출)
reference/web/index.html   웹판 싱글 버전 원본 (이식 기준. .gdignore로 Godot이 무시함)
docs/sprite-sheet-spec.md  새 캐릭터 스프라이트 시트 규격 (사용자가 이 규격으로 새 그림을 줄 예정)
docs/meta-systems.md       룬·핵심 룬·영구 강화·칭호·주문 수치표
docs/map-generation.md     ★ 웹판 맵 생성·그리기 방식 (레이아웃·마스크·절벽·바닥 질감·장식·안개, Godot 이식 방법)
docs/map-ref/act1~5.png    웹판 실제 맵 화면 (목표 모습)
docs/town-smith-meta.md    ★ 마을·대장간(상호작용·상점)·막 완수 정산·영구 휘장·휘장 강화·칭호·룬·저장 — 새로 만들 사양서
docs/run-progression.md    ★ 빌드·스킬 증강(영웅별 목록)·축복·축복의 정수·스킬 강화 제단·보물상자 — 새로 만들 사양서
docs/heroes.md             ★ 영웅 10명: 능력치·패시브·빌드 고르는 과정(원정 준비 화면)·빌드별 스킬 전체
reference/web/skill-code.js 웹판 스킬·패시브·빌드·평타·소환수 코드 발췌 (약 3900줄)
docs/remaining-systems.md  ★ 웹판 기능 전체 목록(어느 문서에 있는지) + 피해 공식·상태 이상·엘리트·보스·진화 보스·소환수·용병·신화 효과·사망·UI·소리
docs/icons.md              아이콘 안내 — art/icons/(스킬·주문·아이템·장화·스탯·물약 PNG, 웹판과 동일), art/runes/(룬), art/town/(대장간)
reference/web/map-code.js  웹판 맵 관련 함수만 뽑아 줄바꿈한 코드 (약 3500줄)
```

## 6. 웹판에서 옮겨 올 때 찾아볼 곳 (`reference/web/index.html`)
한 줄이 매우 긴 압축형 코드예요. 함수 이름으로 검색해서 앞뒤를 읽어요.
- 스탯: `function calc(` / 받는 피해: `function hurtP(` / 주는 피해: `function hitEnemy(` / `armorMul=`
- 스킬 사용: `function cast(`, `function castRaw(`, `function castRaw0(` (영웅별 분기 `h==='glad'` 등)
- 레벨·증강: `function gainXP(`, `function offerAug(`, `augAuto`, `AUG=`, `BRANCH=`, `UNL=[1,1,3,5]`
- 몬스터: `function spawnE(`, `function updE(`, `function bossAI(`, `makeElite(`, `ELITE=`, `AFFIX`, `DSP=`
- 맵·진행: **`reference/web/map-code.js`를 먼저 보세요**(읽기 쉬운 발췌본). `genRooms`, `buildScene`, `openShapes`, `openMask`, `buildField`, `fChunk`, `FTH`, `fieldDecor`, `drawDecor*`, `walk`, `buildNav`, `initFog`, `spawnRoom`, `bossGo`, `placeChests`, `buildHaz`, `function enter(`
- 보상: `function rewardKill(`, `rewNorm=`, `XPM=`, `BOONS=`, `offerBoons(`
- 상점·아이템: `function buy(`, `openShop`, `IT=`, `ITEMS=`, 용병 `mercHire(`, `MERC_COST`
- 마을·메타: `TOWN=`, `drawTown2`, `actClear(`, `runEnd(`, `offerRunes(`, `CORECH=`, `SLOTC=`, `badgeMul=`, `UPG=`, `MCAT=`, `renderMeta(`, `metaClick(`, `RUNES=`, `CORES=`, `coreV=`, `TITLES=`, `renderSTitle(`, `SPL=`, `SPLC=`, `MODC=`, `renderSkUp(`, `epOpen=`, `META_DEF=`, 저장 `saveMeta`, `saveRun`/`loadRun`
- 그림: `drawH2`, `h2Sk`, `H2SKD`(스킬 동작 시간), `FXM`(fx.png 프레임), `B8=`(몬스터 시트 설정)
데이터가 바뀌면 `python tools/export_data.py reference/web/index.html` 로 data/*.json 을 다시 뽑을 수 있어요(playwright 필요).

## 7. 확인하는 법
- 실행: Godot MCP로 프로젝트 실행하거나 에디터에서 F5. 오류는 디버그 출력에서 확인.
- 자동 플레이(화면 없이, 빠르게):
  `D:\Godot_v4.7.2-stable_win64.exe --headless --path . --fixed-fps 60 --script res://tools/autoplay.gd -- glad 900`
  인자: 영웅 키, 게임 시간(초). 10초마다 레벨·골드·남은 적·막을 찍고, "막 N 시작" 줄로 막 넘어감을 확인해요.
  검사용으로 체력이 50% 아래로 안 떨어지게 해 둬서 사망 테스트는 안 돼요.
- 1단계 기준 결과: 검투사가 약 600~700초(게임 시간)에 1막 보스를 잡고 2막으로 넘어감. 10명 모두 오류 없음.
- 마을 추가 후: "마을 도착" → "막 1 시작" → "정산" → "마을 도착" → "막 2 시작" 순서로 찍혀요(정산 창은 검사 스크립트가 자동으로 넘김).
- 스크린샷: `--headless` 없이 `--script res://tools/shot_world.gd -- town 저장.png` (town 대신 막 번호 1~5도 가능).
- 새 그림을 넣었으면 먼저 `--headless --path . --import` 로 가져오기를 해야 해요(안 하면 그림이 안 뜸).
- GDScript 주의: Dictionary 값처럼 타입이 없는 값에 `:=` 를 쓰면 "Cannot infer the type" 오류가 나요. `var x: String = d.get(...)` 처럼 타입을 적어요. 해제된 노드는 `is_instance_valid()`로 먼저 확인해요.

## 8. 다음 단계 (사용자와 합의한 순서 제안 — 시작 전에 사용자에게 확인)
0. **맵을 웹판 열린 필드 방식으로 교체** (`docs/map-generation.md`, 목표 그림 `docs/map-ref/`). 사용자가 지금 맵 모양에 불만이 있어서 가장 먼저 할 일이에요. 막마다 웹판 그림과 나란히 비교해서 보여 주세요.
1. 마을·대장간·막 완수 정산·저장 — `docs/town-smith-meta.md` I단계 1~4
1-2. 빌드 선택·스킬 증강·축복·축복의 정수·제단·보물상자 — `docs/run-progression.md` 8번
2. 영웅별 패시브·빌드 선택 화면·스킬을 웹판대로 이식 (`docs/heroes.md`, 코드 `reference/web/skill-code.js`) + 스킬 피해 공식(×1.15 등, remaining-systems 2절)
   - 증강은 Lv 1·3·5·7·9·11·13·15마다 선택 창이 자동으로 떠요(전투 중이면 끝난 뒤, G로도 열기).
   - 증강은 빌드 전용(br)인 것이 있어요: 추적자 증강은 전부 '속사 궁수', 성기사는 전부 '수호 서약' 전용.
     현재 추적자 '사냥꾼의 기술', 성기사 '마법 망치', 성직자·강령술사·원소술사·건슬링거·바드는 증강이 없어요(웹판도 동일, 설계 필요).
3. 엘리트 접두사(makeElite), 보물상자, 축복 제단(BOONS), 보스 패턴(bossAI), 방 단위 진행
4. 영구 휘장 정산, 휘장 강화 화면, 칭호, 룬, 주문 선택, 에피소드 해금 — `docs/town-smith-meta.md` I단계 5~8
5. 용병(최대 3명, 60G씩, 마을에서만 고용)·소환수
6. 새 스프라이트 시트 적용 (docs/sprite-sheet-spec.md 규격, 128×128 칸, 5방향)
7. Windows 내보내기 (export_presets.cfg 있음, 내보내기 템플릿 설치 필요), 이후 모바일

## 9. 마을 · 영구 휘장 · 룬 · 칭호 (웹판 규칙 — 아직 Godot에 없음)
상세 표(룬 33종, 영구 강화 31종, 칭호 6종, 주문 6종의 수치·가격)는 **`docs/meta-systems.md`** 에 있어요. 여기는 흐름과 규칙만 적어요.

### 9-1. 원정 흐름 (마을이 막 사이의 거점)
```
타이틀(에피소드·난이도·영웅, 영구 강화 화면) → 마을에서 시작 → 북문 포털 → 1막
→ 막 보스 처치 = 막 완수 정산(아래) → 축복(BOONS) 고르기 → 포털 "마을로" → 마을에서 정비 → 다음 막 …
→ 마지막 막 완수 → 룬 보상(offerRunes) → 원정 성공(runEnd) → 휘장 정산
```
- 지금 Godot은 막 → 막으로 바로 넘어가요. **마을을 막 사이에 끼워 넣어야 해요.** (웹판 `actClear(`, `enter(`, `function start(` 참고)
- 막 완수 정산(`actClear`): 완수 보상금(ACTS[i].reward: 110/160/220…), 생존 보상금 80G(체력 50% 이상), 엘리트 처치 25G×마리×eliteNorm, 칭호 '노련한 항해사' +80G, **마법의 돌 +1**, 인벤토리 칸 +1(6칸 + 막마다 1, 최대 10칸).
- 마을 안에서는 Q·E·R 공격 스킬 사용 불가(W와 D/F 주문은 가능), 몬스터 없음.

### 9-2. 마을 「여명의 쉼터」 (TOWN)
- 밝은 안전 지대(어둠 0.12), 1400×1400 한 공간. 건물·소품은 웹판 `drawTown2`, 마을 꾸미기 코드 참고(그림: `art/town/`(대장간 smithy_town.png, 대장장이 smith.jpg, 상점 배경 shop_bg.jpg, 제단 altar_*), 룬 아이콘 `art/runes/<id>.png`).
- **대장간(NPC)**: 다가가거나 클릭하면 상점 창. 탭: 아이템(공격·방어·유틸 등, 하위 아이템을 올려 상위 아이템으로 조합 `buy(`, `lineOf`), **스킬 연마**(골드+마법의 돌로 스킬 재사용 대기 감소, Q·W·E는 단계당 -0.5초, R은 -1초, 최대 3단계. 비용 MODC: 골드 [250,450,700] / R [400,650,900], 돌 [1,1,2] / R [1,2,3]), **칭호**, **용병**, **모닥불 기도**(야영지 대장간에서만, 마법의 돌 2개 → 축복 1개, 막마다 1번).
- **훈련장**: 짚인형 3개(dummy, 체력 10000)로 DPS 측정. 피해 집계 창과 연동.
- **북문 포털**: 다음 막으로.
- 마법의 돌 얻는 곳: 막 완수 +1, 중간 보스·보물상자·소환 건물(stoneP 확률) 등.

### 9-3. 영구 휘장 (META.badges) — 계정에 남는 화폐
- 원정 중 `G.badge`가 쌓여요: 엘리트 처치 +0.3, 중간 보스 +4, 막 완수 +10, 원정 성공 +20.
- 원정이 끝나면(성공·실패 모두) **휘장 = max(1, 내림(G.badge × badgeMul))** 를 받아요. 마을에서 아무것도 안 하고 끝내면 0.
  - badgeMul = DMUL[난이도] × (1 + 0.2 × 에피소드번호(0부터)), DMUL = [1, 1.2, 1.45]
- 쓰는 곳: **영구 강화(UPG)**(타이틀의 "휘장 강화" 화면, 공격/방어/스킬/유틸 4탭, 선행 조건 req, 고친 뒤 "저장" 눌러야 확정), **칭호 구매**, **룬 슬롯 추가**(SLOTC [40, 90]), 주문 해금(SPLC, 현재 웹판은 전부 열림).
- 영구 강화 효과는 `upR('id')`(구매 단계 수)로 읽어요. 대표: 공격력/주문력 %, 체력 %, 방어력, 불사의 각인(원정당 1번 부활), 선견지명(시작 시 증강 1개), 깨달음(Lv5 증강 +1), 증강 통찰(선택지 +1장), 운명 바꾸기(축복 새로고침), 상인의 인맥(가격 -5%/단계) 등.

### 9-4. 룬 (META.runes, META.req, META.core, META.shards)
- **일반 룬 16종**(최대 Lv3): 계열 정밀·마법·지배·결의·영감. 장착 칸 = 2 + 구매한 슬롯(최대 2개 추가 → 4칸). 장착 목록 `META.req`.
- **핵심 룬 17종**(최대 Lv5): 1개만 장착(`META.core`). 공격·방어·처치·유틸·직업 전용(해당 영웅일 때만 효과).
- 얻는 법: **원정 성공 시** `offerRunes`
  - 개수: 쉬움·보통 1개, 어려움 2개, 보통·어려움은 30% 확률로 +1개.
  - 핵심 룬 확률 CORECH[에피소드][난이도]: EP1·EP2 0%, EP3 10/13/15%, EP4 18/22/25%, EP5 29/33/35%.
  - 이미 가진 룬이면 레벨 +1, 이미 최대면 **룬 파편** 10+5×에피소드+5×난이도. 보통·어려움 클리어는 파편을 같은 양 추가로 받아요.
  - **핵심 룬 파편**(Godot판, `meta.gd` CSHARD, 130개 = 핵심 룬 하나) [쉬움 50% 확률 / 보통 / 어려움]: EP2 3/5/8, EP3 3/5/8, EP4 4/6/9, EP5 5/7/10 (2026-12-26).
  - 처음 얻은 일반 룬은 빈 칸이 있으면 자동 장착, 핵심 룬은 장착된 게 없으면 자동 장착.
- **룬 파편 100개** → 아직 없는 일반 룬 하나를 Lv1로 얻기.
- 효과: 일반 룬은 calc()에서 각 룬의 f(s, 값)로 스탯에 더하고, 핵심 룬은 `coreV('c_xxx')`로 전투 코드 곳곳에서 읽어요.
- ⚠️ 확인 필요: 웹판 원정 준비 화면 문구는 "보상: ○째 줄 일반 N단계 80% / 핵심 M단계 20%"(EPR·ROWS 표)라고 써 있는데, 실제 지급 코드(offerRunes)는 위처럼 무작위예요. **어느 쪽이 맞는 설계인지 사용자에게 물어보고** 옮겨요.
- 에피소드 해금: 이전 에피소드를 **어려움**으로 클리어해야 다음 에피소드가 열려요(`epOpen`, `META.epClr`).

### 9-5. 칭호 (TITLES, 6종)
- 휘장으로 사서 **1개만 장착**(`META.eq`). 대장간 칭호 탭에서 구매·교체.
- 노련한 항해사(막 완수 +80G, 30), 보급관(막 시작 시 체력 물약 +1, 30), 떠돌이 학자(경험치 +15%, 45), 현상금 사냥꾼(엘리트 골드 +50%, 45), 역전의 용사(최대 체력 +8%, 60), 축복받은 자(축복 선택지 4개, 80).

### 9-6. 저장 (META와 원정 저장)
- 웹판은 **저장 슬롯 3개**, 슬롯마다 META(영구 정보)와 진행 중 원정(run)을 따로 저장(`saveMeta`, `saveRun`/`loadRun`, 이어하기 버튼). 클라우드 동기화·우편함은 웹판 전용이라 Godot에선 빼요(사용자가 원하면 나중에).
- Godot에서는 `user://slot{N}_meta.json`, `user://slot{N}_run.json` 처럼 나누는 걸 추천.
- META 구조: `{shards, badges, titles:{id:1}, eq, up:{id:단계}, runs, wins, best, runes:{id:레벨}, req:[장착 일반룬], slots, core, spl:[D,F 주문], epClr:{에피소드:최고난이도+1}}`
- 웹판의 gift1~5, reset002는 테스트·초기화용 지급 코드라 옮기지 않아요(필요하면 사용자에게 확인).

## 10. 밸런스 메모 (웹판 기준, 2026-12-04 스냅샷)
- EPD [체력/공격력/방어력]: EP1 쉬움 1.5/1.5/1.5, 보통 3/1.65/1.8, 어려움 4.5/1.8/2.1 … EP5 어려움 13.5/2.7/3.9 (data/epd.json)
- 난이도 속도 DSP (적 투사체/이동/공격 속도): 쉬움 1.5/1.0/1.0, 보통 1.8/1.6/1.3, 어려움 2.0/1.8/1.7 — **아직 미적용**
- 1막: 방마다 일반 몹 +30%, 처치 골드 ×2.5(EP1 쉬움 ×2.8), 일반 몹 경험치 ÷1.3
- rewNorm = min(1, b / min(15, b + 난이도 + 에피소드)), b = 6 (3막부터 7), 보스는 1
- 보물상자: 쉬움 2개, 보통 3~4개, 어려움 5~6개
- 소환 건물 체력: 둥지 325, 무덤 450, 관문 750, 웜홀 850, 불탑 1050
- 엘리트는 이후 웹판에서 원래 값으로 되돌렸어요(막 배율 [1.7, 2.1, 2.5, 2.8], 공격력 ×1.3, 방어력 +5, 강철 접두어 방어력 +40·1막 허용). 정확한 값은 reference의 `makeElite(` 기준.

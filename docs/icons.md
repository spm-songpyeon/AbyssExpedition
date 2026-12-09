# 아이콘 인수인계

웹판 아이콘은 그림 파일이 아니라 **코드로 그린 SVG**였어요(`icoURL(모양, 색1, 색2, 등급)`: 둥근 사각형 + 방사형 그라데이션 + 등급 테두리 + 흰 기호).
Godot에서 바로 쓰도록 웹판과 똑같이 **PNG(96×96)로 뽑아** 두었어요. 같은 이름의 `.svg` 원본도 같이 있어요.

## 폴더 (`art/icons/`)
| 폴더 | 개수 | 파일 이름 | 쓰는 곳 |
|---|---|---|---|
| `skill/` | 50 | `<영웅>_<q·w·e·r>.png`, 빌드 전용은 `<영웅>_<빌드>_<칸>.png` (예: `trk_shot_w.png`) | 하단 스킬 칸, 증강 카드, 스킬 연마 탭 |
| `spell/` | 6 | `heal, flash, clar, barr, dance, ghost` | D/F 칸, 주문 선택 |
| `item/` | 60 | 아이템 id (`sword.png` …). 테두리 색 = 등급(갈색 기본·은 강화·금 전설·주황 신화) | 상점, 인벤토리, 툴팁 |
| `boots/` | 4 | `swift, mobi, zeph, sorc` | 유틸 탭 장화 |
| `stat/` | 3 | `ad, ap, hp` | 유틸 탭 스탯 강화 |
| `util/` | 2 | `pot_hp, pot_mp` | 물약(하단 1·2 칸, 유틸 탭) |
| `glyph/` | 96 | 기호 이름 (`star, shield, drop` …) 회갈색 기본판 | 새 아이콘이 필요할 때 기본 재료 |

- `art/icons/icons.json`: 아이콘 목록(카테고리·id·파일 경로·영웅·빌드·칸), **기호 SVG 원본(`glyphs`)**, 스킬 키 색(`skill_key_colors`: Q `#ffb36b` · W `#8fe3ff` · E `#9fe7a8` · R `#ff7ab0`).
  - 다른 색으로 새 아이콘이 필요하면 glyphs의 기호를 웹판 icoURL과 같은 틀(48×48 viewBox)에 넣어 만들면 돼요.
- **룬 아이콘**: `art/runes/<룬 id>.png` (일반 룬 16 + 핵심 룬 17 + `shard.png` 룬 파편). 이건 원래부터 그림 파일이에요.
- 마을·대장간 그림: `art/town/` (smithy_town.png 대장간 건물, smith.jpg 대장장이, shop_bg.jpg 상점 배경, altar_* 제단).

## Godot에서 쓰는 법
- `TextureRect`/`Button.icon`에 `load("res://art/icons/skill/glad_q.png")`.
- 스킬 칸 아이콘: 영웅에 빌드가 있고 `art/icons/skill/<영웅>_<빌드>_<칸>.png`가 있으면 그걸, 없으면 `<영웅>_<칸>.png` (웹판 `skIco` 규칙).
- 아이템 등급 테두리는 이미 그려져 있어요. 잠김/부족 상태는 `modulate`로 어둡게.
- 작게 쓸 땐 텍스처 필터를 Linear로(아이콘은 픽셀아트가 아니라 매끈한 그림이라서).
- `.svg`는 Godot이 불러올 수 있지만 그림자 효과(filter)가 빠질 수 있어요 → PNG 사용 추천.

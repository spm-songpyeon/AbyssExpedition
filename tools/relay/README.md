# 멀티 중계 서버 (Cloudflare, 무료)

GitHub Pages 웹판의 멀티(방 코드 · 방 목록)가 이 서버로 모여요.
아티팩트 웹판은 지금처럼 Claude 방을 써요.

## 올리기 (처음 한 번, 코드를 바꿨을 때마다 2번만)

PowerShell 에서:

1. `cd D:\AbyssExpedition-Godot\tools\relay; npx wrangler login`
   - 처음이면 wrangler(Cloudflare 공식 도구)를 받을지 물어요 → `y`
   - 브라우저가 열리면 **Allow** 를 눌러요
2. `cd D:\AbyssExpedition-Godot\tools\relay; npx wrangler deploy`
   - 끝나면 `https://abyss-relay.abyss-game.workers.dev` 같은 주소가 나와요

## 잘 올라갔는지

브라우저에서 `https://abyss-relay.abyss-game.workers.dev` 를 열어 `abyss relay ok (auto, ns)` 가 보이면 돼요.

## 주소가 다르면

게임의 기본 주소는 `tools/artifact/abyss_boot.js` 의 `RELAY` 에 적혀 있어요.
시험할 때는 웹판 주소 끝에 `?relay=다른주소` 를 붙이면 그 서버로 가요. `?local=1` 이면 같은 브라우저 탭끼리만.

## 무료 한도

- 하루 요청 10만 건 (받는 메시지는 20개를 1건으로 셈) → 4인 방 기준 하루 합계 약 7시간
- 넘으면 돈이 나가지 않고 그날은 연결이 거절돼요

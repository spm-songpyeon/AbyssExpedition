# 멀티 중계 · 아이디 저장 서버 (Cloudflare, 무료)

GitHub Pages 웹판의 멀티(방 코드 · 방 목록)가 이 서버로 모여요.
아티팩트 웹판은 지금처럼 Claude 방을 써요.
아이디 저장(아이디마다 슬롯 3칸)도 이 서버에 있어요 (`src/account.js`).

## 올리기 (자동)

이 폴더를 `AbyssExpedition-Godot-Web` 저장소의 `relay/` 폴더에 그대로 올리면(main 에 푸시) Cloudflare 가 알아서 서버를 바꿔요.
Cloudflare → Workers & Pages → abyss-relay → **Deployments** 에서 기록을 볼 수 있어요.
웹판 빌드를 올릴 때도 `relay/` 는 늘 지금 코드로 같이 올려요 (옛 코드를 올리면 서버도 옛것으로 돌아가요).

## 잘 올라갔는지

브라우저에서 `https://abyss-relay.abyss-game.workers.dev` 를 열어 `abyss relay ok (auto, ns, id)` 가 보이면 돼요.
끝에 `id` 가 없으면 아직 옛 서버예요 (아이디 화면에 "아직 준비 중"이라고 나와요).

**순서: 서버를 먼저 올리고, 그다음 게임 빌드를 올려요.**

## 저장 백업 (하루 한 번, 깃허브 비공개 저장소로)

서버가 매일 새벽 4시에 바뀐 저장만 `abyss-save-backup` 저장소에 올려요. 비밀번호 정보는 안 올려요.
열쇠를 안 넣으면 백업만 쉬고 나머지는 그대로 돼요.

1. 깃허브 → Settings → Developer settings → Fine-grained tokens → **Generate new token**
   - Repository access: **Only select repositories** → `abyss-save-backup` 하나만
   - Permissions → Contents: **Read and write** (나머지는 그대로)
   - 만료일이 지나면 백업이 멈추니, 새로 만들어 2번을 다시 해요
2. Cloudflare → Workers & Pages → abyss-relay → **Settings** → **Variables and Secrets** → **Add**
   - 종류 **Secret**, 이름 `BACKUP_TOKEN`, 값에 만든 열쇠를 붙여 넣고 저장해요. **열쇠는 채팅·코드·다른 파일에 적지 마세요**
3. 다음 날 저장소에 `saves/첫글자/아이디.json` 이 생기면 된 거예요

### 저장 되살리기

저장소에서 `saves/첫글자/아이디.json` 을 열어 (예전 것은 History 에서) `code` 의 `AE1-…` 를 통째로 복사 →
게임 슬롯 화면의 **저장 코드로 불러오기**에 붙여 넣어요.

## 주소가 다르면

게임의 기본 주소는 `tools/artifact/abyss_boot.js` 의 `RELAY` 에 적혀 있어요.
시험할 때는 웹판 주소 끝에 `?relay=다른주소` 를 붙이면 그 서버로 가요. `?local=1` 이면 같은 브라우저 탭끼리만.

## 무료 한도

- 하루 요청 10만 건 (받는 메시지는 20개를 1건으로 셈) → 4인 방 기준 하루 합계 약 7시간
- 넘으면 돈이 나가지 않고 그날은 연결이 거절돼요

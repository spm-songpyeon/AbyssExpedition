// 심연의 원정대 웹판 — 맵 생성·그리기 관련 코드 발췌 (reference/web/index.html 에서 자동 추출, 읽기 쉽게 줄바꿈)
// 이식 기준 자료예요. 실행용이 아니에요.

const OCS = 1500,
  OHF = 750;

const FTH = {
  cave: {
    moss: [70, 84, 44],
    soil: [92, 52, 40],
    fl: [
      [58, 46, 40],
      [76, 60, 50]
    ],
    cob: 13,
    face: [
      [92, 80, 74],
      [52, 46, 46]
    ],
    vein: [255, 120, 40],
    top: [48, 40, 40],
    rim: [110, 94, 82],
    spk: [255, 150, 70],
    bfl: [
      [60, 50, 70],
      [80, 66, 94]
    ],
    bspk: [210, 110, 255]
  },
  castle: {
    moss: [66, 78, 52],
    soil: [78, 64, 52],
    fl: [
      [78, 80, 90],
      [96, 98, 108]
    ],
    tile: 32,
    face: [
      [110, 92, 78],
      [66, 56, 52]
    ],
    top: [40, 40, 46],
    cobT: 1,
    rim: [120, 112, 104]
  },
  hell: {
    fl: [
      [58, 36, 32],
      [74, 46, 38]
    ],
    lava: 1,
    face: [
      [78, 46, 36],
      [44, 26, 22]
    ],
    vein: [255, 110, 30],
    top: [52, 18, 8],
    voidc: 1,
    rim: [130, 76, 52]
  },
  desert: {
    fl: [
      [200, 154, 100],
      [216, 172, 118]
    ],
    dune: 1,
    face: [
      [176, 126, 80],
      [140, 98, 60]
    ],
    top: [120, 80, 52],
    rim: [226, 186, 134]
  },
  ice: {
    moss: [104, 116, 136],
    soil: [214, 226, 240],
    fl: [
      [150, 166, 188],
      [178, 194, 214]
    ],
    face: [
      [130, 180, 214],
      [50, 82, 122]
    ],
    top: [24, 32, 52],
    rim: [226, 242, 255]
  }
};

const FC = 8,
  FWH = 64,
  FCH = 512;

const fh = (x, y) => {
  let h = (x | 0) * 374761393 + (y | 0) * 668265263;
  h = (h ^ (h >>> 13)) * 1274126177;
  return ((h ^ (h >>> 16)) >>> 0) / 4294967296
};

const fmAt = (m, i, j) => i < 0 || j < 0 || i >= m.cw || j >= m.ch ? 0 : m.a[j * m.cw + i];

const FOGC = 32,
  FOGR = 660;

function seeded(s) {
  s = s | 0;
  return () => {
    s = s + 0x6D2B79F5 | 0;
    let t = Math.imul(s ^ s >>> 15, 1 | s);
    t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t;
    return ((t ^ t >>> 14) >>> 0) / 4294967296
  }
}

function genRooms(ai) {
  const rnd = MP.on ? seeded(MP.seed * 31 + ai * 7919 + 1) : Math.random,
    Rs = (x, y) => x + rnd() * (y - x),
    ri = n => (rnd() * n) | 0;
  const a = ACTS[ai];
  const K = Math.max(4, Math.min(14, 6 + (G.diff || 0) + (G.ep || 0) + (ai >= 2 ? 1 : 0) + ri(3) - 1)),
    CWd = 1500,
    CH = 1500,
    D4 = [
      [1, 0],
      [-1, 0],
      [0, 1],
      [0, -1]
    ];
  const cells = [
      [0, 0]
    ],
    idx = new Map([
      ['0,0', 0]
    ]),
    adj = [
      []
    ],
    free = (x, y) => !idx.has(x + ',' + y);
  let guard = 0;
  while (cells.length < K && guard++ < 2000) {
    const c = ri(cells.length),
      [cx, cy] = cells[c];
    if (adj[c].length >= 3 && rnd() < .8) continue;
    const ds = D4.filter(([dx, dy]) => free(cx + dx, cy + dy));
    if (!ds.length) continue;
    const [dx, dy] = ds[ri(ds.length)];
    const n = cells.length;
    cells.push([cx + dx, cy + dy]);
    idx.set((cx + dx) + ',' + (cy + dy), n);
    adj.push([c]);
    adj[c].push(n)
  }
  const leaves = cells.map((_, i) => i).filter(i => adj[i].length === 1),
    st = leaves.length ? leaves[ri(leaves.length)] : 0;
  const dist = cells.map(() => -1),
    par = cells.map(() => -1);
  dist[st] = 0;
  const q = [st];
  while (q.length) {
    const u = q.shift();
    for (const v of adj[u])
      if (dist[v] < 0) {
        dist[v] = dist[u] + 1;
        par[v] = u;
        q.push(v)
      }
  }
  const order = cells.map((_, i) => i).sort((x, y) => dist[y] - dist[x]);
  let F = -1,
    camp = null,
    boss = null;
  for (const c of order) {
    if (c === st && cells.length > 1) continue;
    const [cx, cy] = cells[c];
    for (const [dx, dy] of D4) {
      const n1 = [cx + dx, cy + dy];
      if (!free(...n1)) continue;
      const ds = D4.filter(([ex, ey]) => free(n1[0] + ex, n1[1] + ey) && !(n1[0] + ex === cx && n1[1] + ey === cy));
      if (!ds.length) continue;
      const [ex, ey] = ds[ri(ds.length)];
      F = c;
      camp = n1;
      boss = [n1[0] + ex, n1[1] + ey];
      break
    }
    if (F >= 0) break
  }
  const path = [];
  for (let u = F; u >= 0; u = par[u]) path.unshift(u);
  const midC = path.length > 2 ? path[Math.floor(path.length / 2)] : path[path.length - 1] === st ? -1 : path[path.length - 1];
  const maxd = Math.max(1, dist[F]);
  // 방 배열: 시작, 광장들…, 야영지, 보스
  const ids = [st, ...cells.map((_, i) => i).filter(i => i !== st)],
    map = new Map(ids.map((c, k) => [c, k]));
  const rooms = ids.map(c => {
    const [gx, gy] = cells[c], isS = c === st, isM = c === midC;
    const w = isS ? 560 : isM ? 760 : Math.round(Rs(640, 860)),
      h = isS ? 480 : isM ? 700 : Math.round(Rs(560, 760));
    return {
      x: Math.round(gx * CWd + Rs(-40, 40) - w / 2),
      y: Math.round(gy * CH + Rs(-50, 50) - h / 2),
      w,
      h,
      safe: isS ? 1 : 0,
      midb: isM ? 1 : 0,
      dd: dist[c] / maxd,
      deg: adj[c].length
    }
  });
  const mk = (g, w, h, o) => Object.assign({
    x: Math.round(g[0] * CWd - w / 2),
    y: Math.round(g[1] * CH - h / 2),
    w,
    h,
    dd: 1,
    deg: 1
  }, o);
  rooms.push(mk(camp, 720, 560, {
    safe: 1,
    camp: 1
  }), mk(boss, 980, 900, {
    boss: 1
  }));
  const edges = [];
  cells.forEach((_, u) => adj[u].forEach(v => {
    if (u < v) edges.push([map.get(u), map.get(v)])
  }));
  const ci = rooms.length - 2,
    bi = rooms.length - 1;
  edges.push([map.get(F), ci], [ci, bi]);
  rooms.forEach((rm, i) => {
    if (rm.safe || rm.boss) return;
    const sp = {};
    if (rm.midb) {
      sp[a.mid] = 1;
      rm.sp = sp;
      return
    }
    let bud = 5 + rm.dd * 7 + ai * 2.5;
    if (rm.dd > .45 && rnd() < .55) {
      sp[a.spawner] = 1 + (rnd() < .35 ? 1 : 0);
      bud -= 3 * sp[a.spawner]
    }
    if (ai === 0) bud *= A1_MOB;
    const types = [...a.pool].sort(() => rnd() - .5).slice(0, 2 + (rnd() < .4 ? 1 : 0));
    while (bud > 0) {
      const [k, c] = types[ri(types.length)];
      sp[k] = (sp[k] || 0) + 1;
      bud -= c
    }
    rm.sp = sp
  });
  rooms[bi].sp = {
    [a.boss]: 1
  };
  const alt = rooms.map((r, i) => i).filter(i => i > 0 && !rooms[i].midb && !rooms[i].safe && !rooms[i].boss && rooms[i].deg === 1).sort(() => rnd() - .5).slice(0, ri(3));
  alt.forEach(i => rooms[i].altar = 1);
  {
    const occ = new Map();
    const pos = [...ids.map(c => cells[c]), camp, boss];
    pos.forEach((g, k) => occ.set(g[0] + ',' + g[1], k));
    let x0 = 1e9,
      x1 = -1e9,
      y0 = 1e9,
      y1 = -1e9;
    for (const g of pos) {
      x0 = Math.min(x0, g[0]);
      x1 = Math.max(x1, g[0]);
      y0 = Math.min(y0, g[1]);
      y1 = Math.max(y1, g[1])
    }
    const fill = [];
    for (let gy = y0; gy <= y1; gy++)
      for (let gx = x0; gx <= x1; gx++)
        if (!occ.has(gx + ',' + gy)) {
          const sp = {},
            types = [...a.pool].sort(() => rnd() - .5).slice(0, 2);
          let bud = 3 + ai * 1.5 + rnd() * 3;
          while (bud > 0) {
            const [k, c] = types[ri(types.length)];
            sp[k] = (sp[k] || 0) + 1;
            bud -= c
          }
          fill.push(mk([gx, gy], 800, 800, {
            dd: .5,
            filler: 1,
            sp,
            gpos: [gx, gy]
          }))
        }
    const ins = rooms.length - 2,
      nF = fill.length;
    for (const e of edges)
      for (let q = 0; q < 2; q++)
        if (e[q] >= ins) e[q] += nF;
    rooms.splice(ins, 0, ...fill);
    const gp = rooms.map((r, k) => k < ins ? pos[k] : k < ins + nF ? fill[k - ins].gpos : pos[k - nF]),
      key = new Map(gp.map((g, k) => [g[0] + ',' + g[1], k])),
      has = new Set(edges.map(([u, v]) => Math.min(u, v) + '-' + Math.max(u, v)));
    rooms.forEach((r, k) => {
      if (r.midb || r.boss) return;
      const g = gp[k];
      for (const [dx, dy] of [
          [1, 0],
          [0, 1]
        ]) {
        const o = key.get((g[0] + dx) + ',' + (g[1] + dy));
        if (o === undefined) continue;
        const ro = rooms[o];
        if (ro.midb || ro.boss) continue;
        const kk = Math.min(k, o) + '-' + Math.max(k, o);
        if (!has.has(kk)) {
          has.add(kk);
          edges.push([k, o, 1])
        }
      }
    })
  }
  rooms.edges = edges;
  return rooms
}

function buildScene(key) {
  const def = key === 'town' ? TOWN : ACTS[key];
  const CW = 150;
  const src = key === 'town' ? TOWN.rooms : genRooms(key);
  const s = {
    key,
    def,
    altars: [],
    rooms: src.map((r, i) => Object.assign({}, r, {
      i,
      entered: false,
      cleared: false,
      ens: []
    })),
    cors: [],
    doors: [],
    enemies: [],
    decor: [],
    portals: [],
    chain: []
  };
  if (src.edges) openShapes(s, src.edges);
  else
    for (let i = 0; i < s.rooms.length - 1; i++) {
      const a = s.rooms[i],
        b = s.rooms[i + 1];
      let c, door = null,
        ex = null;
      const xo = Math.min(a.x + a.w, b.x + b.w) - Math.max(a.x, b.x);
      if (xo < CW) {
        const L = a.x < b.x ? a : b,
          Rr = a.x < b.x ? b : a,
          my = (Math.max(a.y, b.y) + Math.min(a.y + a.h, b.y + b.h)) / 2;
        c = {
          x: L.x + L.w - 60,
          y: my - CW / 2,
          w: Rr.x - (L.x + L.w) + 120,
          h: CW
        };
        if (key !== 'town' && !b.safe && !b.camp) door = b === Rr ? {
          x: Rr.x - 40,
          y: c.y,
          w: 24,
          h: CW
        } : {
          x: L.x + L.w + 16,
          y: c.y,
          w: 24,
          h: CW
        };
        ex = a === L ? {
          x: L.x + L.w + 16,
          y: c.y,
          w: 24,
          h: CW
        } : {
          x: Rr.x - 40,
          y: c.y,
          w: 24,
          h: CW
        };
      } else {
        const Tt = a.y < b.y ? a : b,
          B = a.y < b.y ? b : a,
          mx = (Math.max(a.x, b.x) + Math.min(a.x + a.w, b.x + b.w)) / 2;
        c = {
          x: mx - CW / 2,
          y: Tt.y + Tt.h - 60,
          w: CW,
          h: B.y - (Tt.y + Tt.h) + 120
        };
        if (key !== 'town' && !b.safe && !b.camp) door = b === B ? {
          x: c.x,
          y: B.y - 40,
          w: CW,
          h: 24
        } : {
          x: c.x,
          y: Tt.y + Tt.h + 16,
          w: CW,
          h: 24
        };
        ex = a === Tt ? {
          x: c.x,
          y: Tt.y + Tt.h + 16,
          w: CW,
          h: 24
        } : {
          x: c.x,
          y: B.y - 40,
          w: CW,
          h: 24
        };
      }
      s.cors.push(c);
      if (key !== 'town' && !a.safe && !a.camp) {
        ex.locked = false;
        s.doors.push(ex);
        a.exit = ex
      }
      if (door) {
        door.locked = false;
        s.doors.push(door);
        b.door = door
      }
      s.chain.push(a, c)
    }
  if (!src.edges) {
    s.chain.push(s.rooms[s.rooms.length - 1]);
    s.rects = [...s.rooms, ...s.cors]
  }
  for (const rm of s.rooms)
    if (rm.altar) s.altars.push({
      x: rm.x + rm.w / 2,
      y: rm.y + rm.h / 2,
      used: false,
      t0: -99
    });
  if (key !== 'town') {
    const cp = s.rooms.find(r => r.camp),
      cand = s.rooms.filter((r, i) => i > 0 && !r.boss && !r.camp && !r.midb && !r.safe && !r.altar);
    const srn = seeded(sBase() * 31 + (typeof key === 'number' ? key : 0) * 977 + (G.ep | 0) * 53 + 12345);
    const rm = cand.length ? cand[Math.floor(srn() * cand.length)] : null;
    if (rm) {
      const cx = rm.cx != null ? rm.cx : rm.x + rm.w / 2,
        cy = rm.cy != null ? rm.cy : rm.y + rm.h / 2;
      s.altars.push({
        x: cx,
        y: cy,
        used: false,
        t0: -99,
        sk: 1
      });
      if (s.decor) s.decor = s.decor.filter(o => Math.hypot(o.x - cx, o.y - cy) > 110)
    }
  }
  if (!s.shapes) {
    let x0 = 1e9,
      y0 = 1e9,
      x1 = -1e9,
      y1 = -1e9;
    for (const r of s.rects) {
      x0 = Math.min(x0, r.x);
      y0 = Math.min(y0, r.y);
      x1 = Math.max(x1, r.x + r.w);
      y1 = Math.max(y1, r.y + r.h)
    }
    s.bounds = {
      x0,
      y0,
      x1,
      y1
    }
  }
  s.pat = makePat(def.floor[0], def.floor[1], key === 'town');
  if (key !== 'town') buildField(s);
  if (def.sand) {
    s.sands = [];
    for (const rm of s.rooms) {
      if (rm.safe || rm.boss || rm.camp) continue;
      const rnd = seeded(Math.abs(rm.x * 13 + rm.y * 7 + key * 101) + 1);
      const n = 1 + ((rnd() * 2.4) | 0);
      for (let j = 0; j < n; j++) s.sands.push({
        x: rm.x + 90 + rnd() * (rm.w - 180),
        y: rm.y + 90 + rnd() * (rm.h - 180),
        r: 60 + rnd() * 45
      })
    }
  }
  if (s.fm) s.decor = fieldDecor(s);
  else
    for (const rm of s.rooms) {
      const n = Math.round(rm.w * rm.h / 38000);
      for (let i = 0; i < n; i++) {
        const kinds = def.decor === 'cave' ? ['rock', 'rock', 'web', 'shroom', 'bones'] : def.decor === 'castle' ? ['pillar', 'bones', 'candle', 'rubble', 'candle'] : def.decor === 'hell' ? ['lava', 'lava', 'rock', 'brazier', 'spike'] : def.decor === 'desert' ? ['dune', 'dune', 'ruin', 'bones', 'rock', 'pillar'] : ['crate', 'barrel', 'lamp', 'bush'];
        const k = kinds[(Math.random() * kinds.length) | 0];
        let x, y;
        if (def.decor === 'town') {
          const e = Math.random() < .5;
          x = e ? R(30, 1270) : (Math.random() < .5 ? R(30, 90) : R(1210, 1270));
          y = e ? (Math.random() < .5 ? R(30, 80) : R(750, 800)) : R(30, 800)
        } else {
          x = R(rm.x + 30, rm.x + rm.w - 30);
          y = R(rm.y + 30, rm.y + rm.h - 30)
        }
        s.decor.push({
          k,
          x,
          y,
          s: R(.7, 1.3),
          a: R(0, 6.28)
        })
      }
    }
  if (key !== 'town' && s.fm) {
    buildHearths(s);
    buildHaz(s)
  }
  if (key === 'town') {
    s.decor = [];
    buildTown(s);
    s.start = {
      x: TC,
      y: 1470
    };
    s.npc = {
      x: 560,
      y: 560
    };
    s.fire = {
      x: TC,
      y: TC
    };
    if (G.act < epActs()) s.portals.push({
      x: TC,
      y: 300,
      to: G.act,
      label: ACTS[G.act].n,
      col: ACTS[G.act].portal,
      lock: () => false
    })
  } else {
    const r0 = s.rooms[0];
    s.start = {
      x: r0.x + r0.w / 2,
      y: r0.y + r0.h / 2
    };
    const cp = s.rooms.find(r => r.camp);
    if (cp && s.shapes) {
      const ax = cp.cx,
        ay = cp.cy - 60;
      s.npc = {
        x: ax + 80,
        y: ay + 30
      };
      s.fire = {
        x: ax - 10,
        y: ay + 250
      };
      s.props = [{
        tw: 1,
        x: ax,
        y: ay,
        img: SMTI,
        ox: 264,
        oy: 285
      }];
      s.decor = s.decor.filter(o => Math.hypot(o.x - cp.cx, o.y - cp.cy) > 460)
    } else if (cp) {
      s.npc = {
        x: cp.x + cp.w / 2 - 150,
        y: cp.y + cp.h / 2 - 20
      };
      s.fire = {
        x: cp.x + cp.w / 2 + 160,
        y: cp.y + cp.h / 2 + 30
      };
      s.decor = s.decor.filter(o => !(o.x > cp.x && o.x < cp.x + cp.w && o.y > cp.y && o.y < cp.y + cp.h))
    }
  }
  return s
}

function openShapes(s, edges) {
  const R = s.rooms;
  s.doors = [];
  const cell = new Map(),
    link = new Set(),
    key = (a, b) => a + ',' + b;
  R.forEach(rm => {
    const cx = rm.x + rm.w / 2,
      cy = rm.y + rm.h / 2;
    rm.gx = Math.round(cx / OCS);
    rm.gy = Math.round(cy / OCS);
    rm.cx = rm.gx * OCS;
    rm.cy = rm.gy * OCS;
    cell.set(key(rm.gx, rm.gy), rm);
    rm.R = rm.boss ? 540 : rm.midb ? 430 : 600;
    if ((rm.boss || rm.midb) && (s.def.decor === 'castle' || s.def.decor === 'ice')) {
      rm.sq = 1;
      rm.R = rm.boss ? 560 : 450
    }
    const h = rm.boss || rm.midb ? rm.R * .72 : 560;
    Object.assign(rm, {
      x: rm.cx - h,
      y: rm.cy - h,
      w: h * 2,
      h: h * 2
    });
    const rnd = seeded(Math.abs((rm.gx * 977 + rm.gy * 131) | 0) + (MP.on ? MP.seed : (Math.random() * 1e6 | 0)));
    rm.holes = [];
    if (s.def.decor === 'ice' && !rm.safe && !rm.boss && !rm.midb) {
      const n = 3 + ((rnd() * 3) | 0);
      for (let k = 0; k < n; k++) {
        const hor = rnd() < .5,
          L = 360 + rnd() * 380,
          Tk = 100 + rnd() * 50,
          off = (rnd() < .5 ? -1 : 1) * (240 + rnd() * 260),
          al = (rnd() - .5) * 500;
        rm.holes.push({
          rect: 1,
          x: hor ? rm.cx + al - L / 2 : rm.cx + off - Tk / 2,
          y: hor ? rm.cy + off - Tk / 2 : rm.cy + al - L / 2,
          w: hor ? L : Tk,
          h: hor ? Tk : L
        })
      }
    } else if (!rm.safe && !rm.boss && !rm.midb) {
      const hl = s.def.decor === 'hell',
        n = (hl ? 1 : 2) + ((rnd() * 3) | 0);
      for (let k = 0; k < n; k++) {
        const a = rnd() * 6.28,
          d = 220 + rnd() * 330;
        rm.holes.push({
          x: rm.cx + Math.cos(a) * d,
          y: rm.cy + Math.sin(a) * d,
          r: (hl ? 90 : 60) + rnd() * (hl ? 130 : 90)
        })
      }
    } else if (rm.safe && !rm.camp) {
      const a = rnd() * 6.28;
      rm.holes.push({
        x: rm.cx + Math.cos(a) * 480,
        y: rm.cy + Math.sin(a) * 480,
        r: 90
      })
    }
  });
  const ops = new Map();
  for (const [i, j, wide] of edges) {
    const a = R[i],
      b = R[j],
      k1 = key(a.gx, a.gy) + '|' + key(b.gx, b.gy),
      k2 = key(b.gx, b.gy) + '|' + key(a.gx, a.gy),
      ar = a.boss || a.midb || b.boss || b.midb;
    const rr = seeded(i * 131 + j * 17 + 3);
    const hl = s.def.decor === 'hell',
      ds = s.def.decor === 'desert',
      o = {
        w: wide ? (hl ? 480 + rr() * 260 : 900 + rr() * 400) : hl ? (ar ? 380 : 340 + rr() * 200) : ar ? 620 : ds ? 900 + rr() * 420 : 620 + rr() * 560,
        c: ar ? 0 : (rr() - .5) * (hl ? 500 : 300)
      };
    if (s.def.decor === 'ice' && !ar) {
      o.w = wide ? 620 + rr() * 200 : 360 + rr() * 160;
      o.c = (rr() - .5) * 600
    }
    ops.set(k1, o);
    ops.set(k2, o);
    {
      const cp = a.camp ? a : b.camp ? b : null,
        ot = cp === a ? b : a;
      if (cp && !ot.boss) {
        const dx = Math.sign(ot.gx - cp.gx),
          dy = Math.sign(ot.gy - cp.gy),
          T = 110,
          L = o.w + 520,
          d = dx ? {
            x: cp.cx + dx * OHF - T / 2,
            y: cp.cy + o.c - L / 2,
            w: T,
            h: L
          } : {
            x: cp.cx + o.c - L / 2,
            y: cp.cy + dy * OHF - T / 2,
            w: L,
            h: T
          };
        d.locked = true;
        d.gate = 1;
        d.dx = dx;
        d.dy = dy;
        s.doors.push(d)
      }
    }
    for (const rm of [a, b])
      if (rm.midb || rm.boss) {
        const ot = rm === a ? b : a,
          dx = Math.sign(ot.gx - rm.gx),
          dy = Math.sign(ot.gy - rm.gy),
          T = 110,
          GW = 250,
          c = rm.R + T / 2;
        const d = dx ? {
          x: rm.cx + dx * c - T / 2 - 6,
          y: rm.cy - GW / 2 - 10,
          w: T + 12,
          h: GW + 20
        } : {
          x: rm.cx - GW / 2 - 10,
          y: rm.cy + dy * c - T / 2 - 6,
          w: GW + 20,
          h: T + 12
        };
        d.locked = !!rm.boss;
        d.dx = dx;
        d.dy = dy;
        s.doors.push(d);
        (rm.doors = rm.doors || []).push(d);
        if (rm.boss) {
          rm.door = d;
          const f0 = rm.R + T,
            f1 = OHF;
          rm.gcor = dx ? {
            x: dx > 0 ? rm.cx + f0 : rm.cx - f1,
            y: rm.cy - 380,
            w: f1 - f0,
            h: 760
          } : {
            x: rm.cx - 380,
            y: dy > 0 ? rm.cy + f0 : rm.cy - f1,
            w: 760,
            h: f1 - f0
          }
        }
      }
  }
  s.ocell = cell;
  s.oops = ops;
  s.shapes = 1;
  let x0 = 1e9,
    y0 = 1e9,
    x1 = -1e9,
    y1 = -1e9;
  for (const rm of R) {
    x0 = Math.min(x0, rm.cx - OHF);
    x1 = Math.max(x1, rm.cx + OHF);
    y0 = Math.min(y0, rm.cy - OHF);
    y1 = Math.max(y1, rm.cy + OHF)
  }
  s.bounds = {
    x0: x0 - 300,
    y0: y0 - 300,
    x1: x1 + 300,
    y1: y1 + 300
  };
  s.rects = R;
  s.chain = [...R];
  s.cors = [];
  s.adj = null
}

function openMask(s, x0, y0, cw, ch, a) {
  const cell = s.ocell,
    ops = s.oops,
    key = (a, b) => a + ',' + b,
    TW = s.def.decor === 'hell' ? 230 : 120,
    ICE = s.def.decor === 'ice',
    WA = ICE ? 60 : 360,
    WB = ICE ? 10 : 70;
  for (let j = 0; j < ch; j++) {
    const y = y0 + j * FC + FC / 2;
    for (let i = 0; i < cw; i++) {
      const x = x0 + i * FC + FC / 2;
      const wx = x + (fvn(x, y, 340) - .5) * WA + (fvn(x + 500, y, 90) - .5) * WB,
        wy = y + (fvn(x + 977, y + 311, 340) - .5) * WA + (fvn(x, y + 500, 90) - .5) * WB;
      const gx = Math.round(wx / OCS),
        gy = Math.round(wy / OCS),
        rm = cell.get(key(gx, gy));
      if (!rm) continue;
      const lx = wx - gx * OCS,
        ly = wy - gy * OCS;
      let ok = 1;
      const side = (dx, dy, l, t) => {
        const n = cell.get(key(gx + dx, gy + dy)),
          o = n && ops.get(key(gx, gy) + '|' + key(gx + dx, gy + dy));
        if (!o) return 0;
        return Math.abs(t - o.c) < o.w / 2 ? 1 : 0
      };
      if (lx > OHF - TW && !side(1, 0, lx, ly)) ok = 0;
      else if (lx < -OHF + TW && !side(-1, 0, lx, ly)) ok = 0;
      if (ok && ly > OHF - TW && !side(0, 1, ly, lx)) ok = 0;
      else if (ok && ly < -OHF + TW && !side(0, -1, ly, lx)) ok = 0;
      if (ok && (rm.boss || rm.midb)) {
        const d = rm.sq ? Math.max(Math.abs(x - rm.cx), Math.abs(y - rm.cy)) : Math.hypot(x - rm.cx, y - rm.cy),
          rr = rm.sq ? rm.R : rm.R * (.98 + .04 * fvn(x, y, 40));
        if (d > rr) {
          let gap = 0;
          for (const dd of rm.doors) {
            if (dd.dx ? (Math.sign(x - rm.cx) === dd.dx && Math.abs(y - rm.cy) < 125) : (Math.sign(y - rm.cy) === dd.dy && Math.abs(x - rm.cx) < 125)) gap = 1
          }
          if (!gap) ok = 0
        }
      }
      if (ok)
        for (const h of rm.holes)
          if (h.rect ? (x > h.x && x < h.x + h.w && y > h.y && y < h.y + h.h) : Math.hypot(x - h.x, (y - h.y) * 1.2) < h.r * (.75 + .5 * fvn(x, y, 35))) {
            ok = 0;
            break
          }
      if (ok) a[j * cw + i] = 1
    }
  } {
    const r0 = s.rooms[0],
      si = Math.floor((r0.cx - x0) / FC),
      sj = Math.floor((r0.cy - y0) / FC),
      seen = new Uint8Array(cw * ch),
      st = [sj * cw + si];
    if (a[st[0]]) {
      seen[st[0]] = 1;
      while (st.length) {
        const k = st.pop(),
          i = k % cw,
          j = (k / cw) | 0;
        for (const q of [k - 1, k + 1, k - cw, k + cw]) {
          if (q < 0 || q >= cw * ch || seen[q] || !a[q]) continue;
          if ((q === k - 1 && i === 0) || (q === k + 1 && i === cw - 1)) continue;
          seen[q] = 1;
          st.push(q)
        }
      }
      for (let k = 0; k < cw * ch; k++)
        if (a[k] && !seen[k]) a[k] = 0
    }
  }
  const cp = s.rooms.find(r => r.camp);
  if (cp) {
    const fx0 = cp.cx - 196,
      fy0 = cp.cy - 60 - 112,
      fx1 = cp.cx + 196,
      fy1 = cp.cy - 60;
    for (let j = Math.max(0, Math.floor((fy0 - y0) / FC)); j <= Math.min(ch - 1, Math.floor((fy1 - y0) / FC)); j++)
      for (let i = Math.max(0, Math.floor((fx0 - x0) / FC)); i <= Math.min(cw - 1, Math.floor((fx1 - x0) / FC)); i++) a[j * cw + i] = 0
  }
}

function fvn(x, y, s) {
  x /= s;
  y /= s;
  const xi = Math.floor(x),
    yi = Math.floor(y),
    xf = x - xi,
    yf = y - yi,
    u = xf * xf * (3 - 2 * xf),
    v = yf * yf * (3 - 2 * yf);
  const a = fh(xi, yi),
    b = fh(xi + 1, yi),
    c = fh(xi, yi + 1),
    d = fh(xi + 1, yi + 1);
  return a + (b - a) * u + (c - a) * v + (a - b - c + d) * u * v
}

function fCob(x, y, sz) {
  const ix = Math.floor(x / sz),
    iy = Math.floor(y / sz);
  let f1 = 1e9,
    f2 = 1e9,
    id = 0;
  for (let j = -1; j <= 1; j++)
    for (let i = -1; i <= 1; i++) {
      const cx = ix + i,
        cy = iy + j,
        px = (cx + .2 + fh(cx, cy) * .6) * sz,
        py = (cy + .2 + fh(cy, cx + 7) * .6) * sz,
        d = Math.hypot(x - px, y - py);
      if (d < f1) {
        f2 = f1;
        f1 = d;
        id = fh(cx * 3, cy * 5)
      } else if (d < f2) f2 = d
    }
  return [f2 - f1, id, f1 / sz]
}

function buildField(s) {
  const th = FTH[s.def.decor];
  if (!th) return;
  const b = s.bounds,
    M = 200,
    x0 = Math.floor((b.x0 - M) / FC) * FC,
    y0 = Math.floor((b.y0 - M) / FC) * FC,
    cw = Math.ceil((b.x1 - b.x0 + 2 * M) / FC),
    ch = Math.ceil((b.y1 - b.y0 + 2 * M) / FC);
  const a = new Uint8Array(cw * ch);
  if (s.shapes) openMask(s, x0, y0, cw, ch, a);
  else
    for (const q of s.rects) {
      const room = s.rooms.includes(q),
        EX = room ? 44 : 14;
      const ax = Math.max(0, Math.floor((q.x - EX - x0) / FC)),
        ay = Math.max(0, Math.floor((q.y - EX - y0) / FC)),
        bx = Math.min(cw - 1, Math.ceil((q.x + q.w + EX - x0) / FC)),
        by = Math.min(ch - 1, Math.ceil((q.y + q.h + EX - y0) / FC));
      for (let j = ay; j <= by; j++)
        for (let i = ax; i <= bx; i++) {
          const px = x0 + i * FC + FC / 2,
            py = y0 + j * FC + FC / 2,
            dx = Math.max(q.x - px, 0, px - (q.x + q.w)),
            dy = Math.max(q.y - py, 0, py - (q.y + q.h)),
            d = Math.hypot(dx, dy);
          if (d === 0 || d < fvn(px, py, room ? 90 : 50) * EX * (room ? 1.2 : 1) - (room ? 6 : 4)) a[j * cw + i] = 1
        }
    }
  const br = s.rooms.find(r => r.boss);
  s.fm = {
    open: !!s.shapes,
    x0,
    y0,
    cw,
    ch,
    a,
    th,
    cache: new Map(),
    br: br ? (s.shapes ? {
      cx: br.cx,
      cy: br.cy,
      R: br.R,
      sq: br.sq
    } : {
      x: br.x - 60,
      y: br.y - 60,
      w: br.w + 120,
      h: br.h + 120
    }) : null
  };
  if (s.shapes) {
    buildNav(s);
    initFog(s)
  }
}

function fChunk(m, cx, cy, lazy) {
  const key = cx + ',' + cy;
  let c = m.cache.get(key);
  if (c) {
    m.cache.delete(key);
    m.cache.set(key, c);
    return c
  }
  if (lazy) {
    if (m.bud <= 0) return null;
    m.bud--
  }
  const R2 = FCH / 2,
    cv = document.createElement('canvas');
  cv.width = cv.height = R2;
  const g = cv.getContext('2d'),
    im = g.createImageData(R2, R2),
    D = im.data,
    th = m.th,
    wx0 = cx * FCH,
    wy0 = cy * FCH;
  for (let py = 0; py < R2; py++)
    for (let px = 0; px < R2; px++) {
      const x = wx0 + px * 2,
        y = wy0 + py * 2,
        i = Math.floor((x - m.x0) / FC),
        j = Math.floor((y - m.y0) / FC);
      let r, gg, bb;
      if (fmAt(m, i, j)) {
        const n = fvn(x, y, 46),
          t = n,
          inB = th.bfl && m.br && (m.br.R ? (m.br.sq ? Math.max(Math.abs(x - m.br.cx), Math.abs(y - m.br.cy)) < m.br.R : Math.hypot(x - m.br.cx, y - m.br.cy) < m.br.R * (.9 + .1 * fvn(x, y, 50))) : x > m.br.x && x < m.br.x + m.br.w && y > m.br.y && y < m.br.y + m.br.h),
          fl = inB ? th.bfl : th.fl;
        r = fl[0][0] + (fl[1][0] - fl[0][0]) * t;
        gg = fl[0][1] + (fl[1][1] - fl[0][1]) * t;
        bb = fl[0][2] + (fl[1][2] - fl[0][2]) * t;
        if (th.tile && m.open) {
          const tx = Math.floor(x / 32),
            ty = Math.floor(y / 32);
          if (fh(tx + 31, ty * 7 + 5) < .025 || (fvn(x, y, 260) < .18 && fh(tx, ty + 9) < .35)) {
            const nn = fh(x >> 2, y >> 2);
            r = 70 + nn * 14;
            gg = 60 + nn * 10;
            bb = 50 + nn * 8
          }
        }
        if (th.moss && m.open) {
          const mn = fvn(x + 3000, y, 150) + (fvn(x, y, 40) - .5) * .35;
          if (mn > .6) {
            const p = Math.min(.75, (mn - .6) * 4);
            r += (th.moss[0] - r) * p;
            gg += (th.moss[1] - gg) * p;
            bb += (th.moss[2] - bb) * p
          }
          const sn = fvn(x, y + 4000, 190);
          if (sn < .24) {
            const p = Math.min(.5, (.24 - sn) * 4);
            r += (th.soil[0] - r) * p;
            gg += (th.soil[1] - gg) * p;
            bb += (th.soil[2] - bb) * p
          }
        }
        const hn = fh(x >> 2, y >> 2);
        if (hn < .06) {
          r *= .8;
          gg *= .8;
          bb *= .8
        } else if (hn > .97) {
          r *= 1.15;
          gg *= 1.15;
          bb *= 1.15
        }
        if (th.tile) {
          const tx = ((x % 32) + 32) % 32,
            ty = ((y % 32) + 32) % 32;
          if (tx < 2 || ty < 2) {
            const q = m.open ? .8 : .62;
            r *= q;
            gg *= q;
            bb *= q + .03
          } else {
            const tt = (fh(Math.floor(x / 32), Math.floor(y / 32)) * .22 - .11) * (m.open ? .45 : 1);
            r *= 1 + tt;
            gg *= 1 + tt;
            bb *= 1 + tt
          }
        }
        const cr = Math.abs(fvn(x, y, th.tile ? 60 : th.lava && m.open ? 58 : 34) - .5) + (th.lava && m.open && fvn(x + 311, y, 140) < .42 ? 1 : 0) + (th.dune && m.open ? 1 : 0) + (m.open && !th.lava && fvn(x + 77, y, 160) < (th.tile ? .75 : .55) ? 1 : 0);
        if (cr < .018) {
          if (th.lava) {
            const p = 1 - cr / .018;
            r = r + (255 - r) * p;
            gg = gg + (110 - gg) * p * .9;
            bb = bb * (1 - p) + 30 * p
          } else {
            r *= .55;
            gg *= .55;
            bb *= .55
          }
        }
        if (th.dune) {
          const w = Math.sin(y * .09 + fvn(x, y, 80) * 9);
          if (w > .85) {
            r *= 1.07;
            gg *= 1.07;
            bb *= 1.05
          } else if (w < -.8) {
            r *= .9;
            gg *= .9;
            bb *= .9
          }
        }
        if (th.spk && fh(x >> 1, y >> 1) < .004) {
          const sp = inB ? th.bspk : th.spk;
          r = sp[0];
          gg = sp[1];
          bb = sp[2]
        }
        let sh = 0;
        for (let k = 1; k <= 3; k++)
          if (!fmAt(m, i, j - k)) {
            sh = (4 - k) / 3;
            break
          } if (!sh) {
          if (!fmAt(m, i - 1, j) || !fmAt(m, i + 1, j)) sh = .35
        }
        const f = 1 - .42 * sh;
        r *= f;
        gg *= f;
        bb *= f
      } else {
        let k = 0;
        for (let q = 1; q <= FWH / FC; q++)
          if (fmAt(m, i, j + q)) {
            k = (m.y0 + (j + q) * FC) - y;
            break
          }
        if (k > 0 && k <= FWH) {
          const kk = k / FWH,
            row = Math.floor(y / (th.tile ? 10 : 9)),
            off = (row % 2) * (th.tile ? 11 : 7),
            bw = th.tile ? 22 : 15,
            bx = (((x + off + fh(row, 3) * 6) % bw) + bw) % bw,
            by = ((y % (th.tile ? 10 : 9)) + (th.tile ? 10 : 9)) % (th.tile ? 10 : 9);
          const st = fh(Math.floor((x + off) / bw), row),
            base = th.face[0],
            dk = th.face[1],
            t = .25 + kk * .6;
          r = base[0] + (dk[0] - base[0]) * t;
          gg = base[1] + (dk[1] - base[1]) * t;
          bb = base[2] + (dk[2] - base[2]) * t;
          const v = .85 + st * .3;
          r *= v;
          gg *= v;
          bb *= v;
          if (th.cob) {
            const [e, id, cd] = fCob(x, y, th.cob);
            r = base[0] + (dk[0] - base[0]) * t;
            gg = base[1] + (dk[1] - base[1]) * t;
            bb = base[2] + (dk[2] - base[2]) * t;
            const v = .75 + id * .5 - cd * .25;
            r *= v;
            gg *= v;
            bb *= v;
            if (e < 2.2) {
              r *= .35;
              gg *= .35;
              bb *= .35
            }
            if (th.vein && id > (m.open && !th.lava ? .97 : .86)) {
              r = r + (th.vein[0] - r) * .75;
              gg = gg + (th.vein[1] - gg) * .75;
              bb = bb + (th.vein[2] - bb) * .75
            }
          } else if (bx < 2 || by < 2) {
            r *= .55;
            gg *= .55;
            bb *= .55
          }
          if (th.vein && !(m.open && !th.lava) && Math.abs(fvn(x, y, 26) - .5) < .03 && fh(x >> 3, y >> 3) < .6) {
            const p = th.lava ? .95 : .7;
            r = r + (th.vein[0] - r) * p;
            gg = gg + (th.vein[1] - gg) * p;
            bb = bb + (th.vein[2] - bb) * p
          }
          if (k > FWH - 4) {
            r = th.rim[0];
            gg = th.rim[1];
            bb = th.rim[2]
          }
          if (k < 5) {
            r *= .7;
            gg *= .7;
            bb *= .7
          }
        } else if (m.open && !th.voidc) {
          const n = fvn(x, y, 46),
            fl = th.fl;
          r = (fl[0][0] + (fl[1][0] - fl[0][0]) * n) * .78;
          gg = (fl[0][1] + (fl[1][1] - fl[0][1]) * n) * .78;
          bb = (fl[0][2] + (fl[1][2] - fl[0][2]) * n) * .78;
          if (th.moss) {
            const mn = fvn(x + 3000, y, 110) + (fvn(x, y, 30) - .5) * .4;
            if (mn > .55) {
              const p = Math.min(.85, (mn - .55) * 4);
              r += (th.moss[0] * .8 - r) * p;
              gg += (th.moss[1] * .8 - gg) * p;
              bb += (th.moss[2] * .8 - bb) * p
            }
          }
          if (th.dune) {
            const w = Math.sin(x * .016 + y * .03 + fvn(x, y, 140) * 7);
            r = th.top[0] * 1.62 + w * 16;
            gg = th.top[1] * 1.75 + w * 12;
            bb = th.top[2] * 1.7 + w * 9
          }
          const bump = th.dune ? .5 : fvn(x, y, 22);
          if (bump > .7) {
            r *= 1.18;
            gg *= 1.18;
            bb *= 1.15
          } else if (bump < .25) {
            r *= .72;
            gg *= .72;
            bb *= .74
          }
          if (th.cob) {
            const [e] = fCob(x, y, th.cob * 2.2);
            if (e < 2) {
              r *= .6;
              gg *= .6;
              bb *= .6
            }
          }
          let rim = 0;
          for (const [dx, dy] of [
              [-1, 0],
              [1, 0],
              [0, -1]
            ])
            if (fmAt(m, i + dx, j + dy)) {
              rim = 1;
              break
            } if (rim) {
            r = th.rim[0] * .85;
            gg = th.rim[1] * .85;
            bb = th.rim[2] * .85
          }
        } else {
          const n = fvn(x, y, 70);
          if (th.voidc) {
            const c = fvn(x + T0F, y, 160);
            r = th.top[0] + c * 90;
            gg = th.top[1] + c * 34;
            bb = th.top[2] + c * 8
          } else if (th.dune) {
            const w = Math.sin(x * .012 + y * .02 + fvn(x, y, 120) * 6);
            r = th.top[0] + w * 14;
            gg = th.top[1] + w * 10;
            bb = th.top[2] + w * 7
          } else if (th.cob) {
            const [e, id, cd] = fCob(x, y, th.cob * 1.3), v = .7 + id * .6 - cd * .3;
            r = th.top[0] * v;
            gg = th.top[1] * v;
            bb = th.top[2] * v;
            if (e < 2.2) {
              r *= .4;
              gg *= .4;
              bb *= .4
            }
            if (th.vein && id > .965) {
              r = r * .4 + th.vein[0] * .45;
              gg = gg * .4 + th.vein[1] * .35;
              bb = bb * .4 + th.vein[2] * .2
            }
          } else {
            r = th.top[0] + n * 14;
            gg = th.top[1] + n * 10;
            bb = th.top[2] + n * 10
          }
          let rim = 0;
          for (const [dx, dy] of [
              [-1, 0],
              [1, 0],
              [0, -1]
            ])
            if (fmAt(m, i + dx, j + dy)) {
              rim = 1;
              break
            } if (rim && !th.voidc) {
            r = th.rim[0] * .8;
            gg = th.rim[1] * .8;
            bb = th.rim[2] * .8
          }
          if (th.voidc && fh(x >> 2, y >> 2) < .003) {
            r = 255;
            gg = 170;
            bb = 80
          }
        }
      }
      const o = (py * R2 + px) * 4;
      D[o] = r;
      D[o + 1] = gg;
      D[o + 2] = bb;
      D[o + 3] = 255
    }
  g.putImageData(im, 0, 0);
  m.cache.set(key, cv);
  if (m.cache.size > 110) m.cache.delete(m.cache.keys().next().value);
  return cv
}

function drawField() {
  const m = S.fm,
    vw = W / Z / 2 + FCH,
    vh = H / Z / 2 + FCH,
    ax = Math.floor((cam.x - vw) / FCH),
    bx = Math.floor((cam.x + vw) / FCH),
    ay = Math.floor((cam.y - vh) / FCH),
    by = Math.floor((cam.y + vh) / FCH);
  m.bud = 3;
  const out = (x, y) => x + FCH < m.x0 || y + FCH < m.y0 || x > m.x0 + m.cw * FC || y > m.y0 + m.ch * FC;
  ctx.imageSmoothingEnabled = false;
  for (let cy = ay; cy <= by; cy++)
    for (let cx = ax; cx <= bx; cx++) {
      const x = cx * FCH,
        y = cy * FCH;
      if (out(x, y)) continue;
      const c = fChunk(m, cx, cy, 1);
      if (c) ctx.drawImage(c, x, y, FCH + .5, FCH + .5)
    }
  ctx.imageSmoothingEnabled = true;
  if (m.bud > 0)
    for (let cy = ay - 1; cy <= by + 1 && m.bud > 0; cy++)
      for (let cx = ax - 1; cx <= bx + 1 && m.bud > 0; cx++) {
        if (!out(cx * FCH, cy * FCH)) fChunk(m, cx, cy, 1)
      }
}

function fFaceY(m, x, y) {
  let j = Math.floor((y - m.y0) / FC),
    i = Math.floor((x - m.x0) / FC);
  for (let k = 0; k < 12; k++) {
    if (!fmAt(m, i, j - 1)) return m.y0 + j * FC;
    j--
  }
  return null
}

function fWalk(x, y) {
  const m = S.fm;
  const i = Math.floor((x - m.x0) / FC),
    j = Math.floor((y - m.y0) / FC);
  return fmAt(m, i, j) === 1
}

function walk(x, y, r) {
  if (S.shapes && S.fm) {
    const k = r * .7;
    if (!fWalk(x, y) || !fWalk(x - k, y) || !fWalk(x + k, y) || !fWalk(x, y - k) || !fWalk(x, y + k)) return false;
    for (const d of S.doors)
      if (d.locked && x > d.x - r && x < d.x + d.w + r && y > d.y - r && y < d.y + d.h + r) return false;
    return true
  }
  let ok = false;
  for (const q of S.rects) {
    if (x >= q.x + r && x <= q.x + q.w - r && y >= q.y + r && y <= q.y + q.h - r) {
      ok = true;
      break
    }
  }
  if (!ok) return false;
  if (S.tmap) {
    const dx = (x - TC) / (TWALK - r),
      dy = (y - TC) / ((TWALK - r) * .92);
    if (dx * dx + dy * dy > 1 && !(Math.abs(x - TC) < 50 && y < TC && y > 230)) return false;
    if (Math.hypot(x - S.fire.x, (y - S.fire.y) * 1.6) < S.fireR + r) return false;
    for (const b of S.blocks)
      if (b.w ? (x > b.x - r && x < b.x + b.w + r && y > b.y - r && y < b.y + b.h + r) : Math.hypot(x - b.x, y - b.y) < b.r + r) return false
  }
  for (const d of S.doors)
    if (d.locked && x > d.x - r && x < d.x + d.w + r && y > d.y - r && y < d.y + d.h + r) return false;
  return true
}

function buildNav(s) {
  const m = s.fm,
    C = 40,
    nw = Math.ceil(m.cw * FC / C),
    nh = Math.ceil(m.ch * FC / C),
    g = new Uint8Array(nw * nh);
  const ok = (x, y) => {
    const i = Math.floor((x - m.x0) / FC),
      j = Math.floor((y - m.y0) / FC);
    return fmAt(m, i, j) === 1
  };
  for (let j = 0; j < nh; j++)
    for (let i = 0; i < nw; i++) {
      const x = m.x0 + i * C + C / 2,
        y = m.y0 + j * C + C / 2;
      g[j * nw + i] = ok(x, y) && ok(x - 16, y) && ok(x + 16, y) && ok(x, y - 16) && ok(x, y + 16) ? 1 : 0
    }
  s.nav = {
    C,
    nw,
    nh,
    g
  }
}

function navPath(x0, y0, x1, y1) {
  const N = S.nav,
    m = S.fm,
    C = N.C,
    ci = x => Math.floor((x - m.x0) / C),
    cj = y => Math.floor((y - m.y0) / C),
    id = (i, j) => j * N.nw + i,
    ok = (i, j) => i >= 0 && j >= 0 && i < N.nw && j < N.nh && N.g[id(i, j)];
  const near = (i, j) => {
    if (ok(i, j)) return [i, j];
    for (let r = 1; r < 40; r++)
      for (let dj = -r; dj <= r; dj++)
        for (let di = -r; di <= r; di++)
          if (Math.max(Math.abs(di), Math.abs(dj)) === r && ok(i + di, j + dj)) return [i + di, j + dj];
    return null
  };
  const s0 = near(ci(x0), cj(y0)),
    s1 = near(ci(x1), cj(y1));
  if (!s0 || !s1) return null;
  const S0 = id(...s0),
    S1 = id(...s1);
  if (S0 === S1) return [];
  const gS = new Map([
      [S0, 0]
    ]),
    prev = new Map(),
    open = [
      [0, S0]
    ],
    H = k => {
      const i = k % N.nw,
        j = (k / N.nw) | 0;
      return Math.hypot(i - s1[0], j - s1[1])
    };
  let it = 0;
  while (open.length && it++ < 40000) {
    let bi = 0;
    for (let k = 1; k < open.length; k++)
      if (open[k][0] < open[bi][0]) bi = k;
    const [, u] = open.splice(bi, 1)[0];
    if (u === S1) break;
    const ui = u % N.nw,
      uj = (u / N.nw) | 0,
      gu = gS.get(u);
    for (let dj = -1; dj <= 1; dj++)
      for (let di = -1; di <= 1; di++) {
        if (!di && !dj) continue;
        const vi = ui + di,
          vj = uj + dj;
        if (!ok(vi, vj) || (di && dj && (!ok(ui + di, uj) || !ok(ui, uj + dj)))) continue;
        const v = id(vi, vj),
          gv = gu + (di && dj ? 1.414 : 1);
        if (gv < (gS.has(v) ? gS.get(v) : 1e9)) {
          gS.set(v, gv);
          prev.set(v, u);
          open.push([gv + H(v), v])
        }
      }
  }
  if (!prev.has(S1)) return null;
  const cells = [];
  for (let v = S1; v !== S0; v = prev.get(v)) cells.unshift(v);
  const pts = cells.map(v => ({
    x: m.x0 + (v % N.nw) * C + C / 2,
    y: m.y0 + ((v / N.nw) | 0) * C + C / 2
  }));
  const los = (a, b) => {
      const d = Math.hypot(b.x - a.x, b.y - a.y),
        n = Math.ceil(d / 14);
      for (let k = 1; k <= n; k++) {
        const x = a.x + (b.x - a.x) * k / n,
          y = a.y + (b.y - a.y) * k / n;
        if (!ok(x, y) || !ok(x - 12, y) || !ok(x + 12, y) || !ok(x, y - 12) || !ok(x, y + 12)) return false
      }
      return true
    },
    ok2 = ok;

  function okw(x, y) {
    const i = Math.floor((x - m.x0) / FC),
      j = Math.floor((y - m.y0) / FC);
    return fmAt(m, i, j) === 1
  }
  const out = [];
  let cur = {
      x: x0,
      y: y0
    },
    k = 0;
  const L = (a, b) => {
    const d = Math.hypot(b.x - a.x, b.y - a.y),
      n = Math.ceil(d / 14);
    for (let q = 1; q <= n; q++) {
      const x = a.x + (b.x - a.x) * q / n,
        y = a.y + (b.y - a.y) * q / n;
      if (!okw(x, y) || !okw(x - 12, y) || !okw(x + 12, y) || !okw(x, y - 12) || !okw(x, y + 12)) return false
    }
    return true
  };
  while (k < pts.length) {
    let far = k;
    for (let q = pts.length - 1; q > k; q--)
      if (L(cur, pts[q])) {
        far = q;
        break
      } out.push(pts[far]);
    cur = pts[far];
    k = far + 1
  }
  return out
}

function bfsPath(A, B) {
  if (!S.adj) return null;
  const tgt = new Set(B),
    prev = new Map(),
    q = [...A];
  A.forEach(a => prev.set(a, -1));
  while (q.length) {
    const u = q.shift();
    if (tgt.has(u)) {
      const p = [];
      for (let v = u; v >= 0; v = prev.get(v)) p.unshift(v);
      return p
    }
    for (const v of S.adj[u] || [])
      if (!prev.has(v)) {
        prev.set(v, u);
        q.push(v)
      }
  }
  return null
}

function pathTo(x, y, o) {
  o = o || P;
  if (S.nav) {
    const p = navPath(o.x, o.y, x, y);
    return p && p.length ? p : [{
      x,
      y
    }]
  }
  if (regionOf(x, y) < 0) {
    const n = nearestWalk(x, y);
    x = n.x;
    y = n.y
  }
  const A = regionsOf(o.x, o.y),
    B = regionsOf(x, y);
  if (!A.length || !B.length) return [{
    x,
    y
  }];
  if (S.adj) {
    const pp = bfsPath(A, B);
    if (!pp || pp.length < 2) return [{
      x,
      y
    }];
    const pts = [];
    for (let k = 0; k < pp.length - 1; k++) {
      const p = S.chain[pp[k]],
        q = S.chain[pp[k + 1]];
      pts.push({
        x: (Math.max(p.x, q.x) + Math.min(p.x + p.w, q.x + q.w)) / 2,
        y: (Math.max(p.y, q.y) + Math.min(p.y + p.h, q.y + q.h)) / 2
      })
    }
    pts.push({
      x,
      y
    });
    return pts
  }
  let a = A[0],
    b = B[0],
    bd = 1e9;
  for (const i of A)
    for (const j of B)
      if (Math.abs(i - j) < bd) {
        bd = Math.abs(i - j);
        a = i;
        b = j
      } if (a === b) return [{
    x,
    y
  }];
  const pts = [],
    st = a < b ? 1 : -1;
  for (let i = a; i !== b; i += st) {
    const p = S.chain[i],
      q = S.chain[i + st];
    pts.push({
      x: (Math.max(p.x, q.x) + Math.min(p.x + p.w, q.x + q.w)) / 2,
      y: (Math.max(p.y, q.y) + Math.min(p.y + p.h, q.y + q.h)) / 2
    })
  }
  pts.push({
    x,
    y
  });
  return pts
}

function initFog(s) {
  if (!s.shapes || !s.fm) return;
  const m = s.fm,
    w = Math.ceil(m.cw * FC / FOGC),
    h = Math.ceil(m.ch * FC / FOGC),
    cv = document.createElement('canvas');
  cv.width = w;
  cv.height = h;
  const g = cv.getContext('2d'),
    im = g.createImageData(w, h);
  for (let k = 0; k < w * h; k++) {
    im.data[k * 4 + 3] = 246
  }
  s.fog = {
    w,
    h,
    cv,
    g,
    im,
    seen: new Uint8Array(w * h),
    vis: []
  }
}

function updFog() {
  const f = S.fog;
  if (!f) return;
  const m = S.fm,
    D = f.im.data;
  for (const k of f.vis) D[k * 4 + 3] = f.seen[k] ? 150 : 246;
  f.vis = [];
  const R = FOGR / FOGC,
    cur = new Map();
  for (const o of fogViewers()) {
    const R = (o.vr || FOGR) / FOGC,
      ci = (o.x - m.x0) / FOGC,
      cj = (o.y - m.y0) / FOGC;
    for (let j = Math.max(0, Math.floor(cj - R)); j <= Math.min(f.h - 1, Math.ceil(cj + R)); j++)
      for (let i = Math.max(0, Math.floor(ci - R)); i <= Math.min(f.w - 1, Math.ceil(ci + R)); i++) {
        const d = Math.hypot(i + .5 - ci, (j + .5 - cj) * 1.15) / R;
        if (d > 1) continue;
        const k = j * f.w + i;
        f.seen[k] = 1;
        const a = d < .6 ? 0 : 150 * ((d - .6) / .4) ** 1.5;
        cur.set(k, Math.min(cur.has(k) ? cur.get(k) : 999, a))
      }
  }
  for (const [k, a] of cur) {
    D[k * 4 + 3] = a;
    f.vis.push(k)
  }
  f.g.putImageData(f.im, 0, 0)
}

function drawFog() {
  const f = S.fog;
  if (!f) return;
  const m = S.fm;
  ctx.imageSmoothingEnabled = true;
  ctx.imageSmoothingQuality = 'high';
  ctx.drawImage(f.cv, m.x0, m.y0, f.w * FOGC, f.h * FOGC)
}

function fogSeen(x, y, vis) {
  const f = S.fog;
  if (!f) return true;
  const m = S.fm,
    i = Math.floor((x - m.x0) / FOGC),
    j = Math.floor((y - m.y0) / FOGC);
  if (i < 0 || j < 0 || i >= f.w || j >= f.h) return false;
  const k = j * f.w + i;
  return vis ? f.im.data[k * 4 + 3] < 110 : !!f.seen[k]
}

function fieldDecor(s) {
  const m = s.fm,
    th = s.def.decor,
    out = [],
    rnd = Math.random,
    P2 = (k, x, y, o = {}) => out.push(Object.assign({
      k,
      x,
      y,
      s: R(.8, 1.2),
      a: R(0, 6.28)
    }, o));
  const okAt = (x, y) => fmAt(m, Math.floor((x - m.x0) / FC), Math.floor((y - m.y0) / FC));
  s.rooms.forEach((rm, ri) => {
    const area = rm.w * rm.h,
      cx = rm.x + rm.w / 2,
      cy = rm.y + rm.h / 2,
      edge = () => {
        const sd = (rnd() * 4) | 0;
        return sd === 0 ? {
          x: R(rm.x + 30, rm.x + rm.w - 30),
          y: R(rm.y + 10, rm.y + 50)
        } : sd === 1 ? {
          x: R(rm.x + 30, rm.x + rm.w - 30),
          y: R(rm.y + rm.h - 50, rm.y + rm.h - 10)
        } : sd === 2 ? {
          x: R(rm.x + 10, rm.x + 50),
          y: R(rm.y + 30, rm.y + rm.h - 30)
        } : {
          x: R(rm.x + rm.w - 50, rm.x + rm.w - 10),
          y: R(rm.y + 30, rm.y + rm.h - 30)
        }
      };
    const wall = n => {
      for (let k = 0; k < n; k++) {
        const x = R(rm.x + 50, rm.x + rm.w - 50),
          fy = fFaceY(m, x, rm.y + 20);
        if (fy != null) return {
          x,
          y: fy
        };
      }
      return null
    };
    const ne = Math.round(area / 90000);
    if (th === 'cave') {
      for (let k = 0; k < ne + 2; k++) {
        const p = edge();
        P2(rnd() < .5 ? 'gshroom' : 'ember', p.x, p.y)
      }
      for (let k = 0; k < ne / 2; k++) {
        const p = edge();
        P2('eggs', p.x, p.y)
      }
      if (!rm.safe && rnd() < .7) P2('vent', R(rm.x + 120, rm.x + rm.w - 120), R(rm.y + 120, rm.y + rm.h - 120));
      for (let k = 0; k < ne; k++) {
        const p = edge();
        P2('rock', p.x, p.y)
      }
      for (let k = 0; k < 3; k++) {
        const w = wall(6);
        if (w) P2(rnd() < .5 ? 'ember' : 'gshroom', w.x, w.y + 8)
      }
      if (rm.boss) {
        for (let k = 0; k < 14; k++) {
          const p = edge();
          P2('web', p.x, p.y, {
            s: R(1.2, 2)
          })
        }
        for (let k = 0; k < 6; k++) {
          const p = edge();
          P2('pcrys', p.x, p.y)
        }
        P2('webfloor', cx, cy, {
          s: rm.w / 260
        })
      }
    } else if (th === 'castle' && !s.shapes) {
      for (let k = 0; k < Math.max(2, rm.w / 260); k++) {
        const w = wall(8);
        if (w) P2(k % 2 ? 'torch' : 'banner', w.x, w.y, {
          c: rnd() < .5 ? '#2c3f78' : '#7a2228'
        })
      }
      for (let k = 0; k < ne + 1; k++) {
        const p = edge();
        P2(['rubble', 'candle', 'statue', 'shelf'][(rnd() * 4) | 0], p.x, p.y)
      }
      if (!rm.safe && rm.w > 600) {
        const dx = rm.w * .3,
          dy = rm.h * .3;
        for (const [sx, sy] of [
            [-1, -1],
            [1, -1],
            [-1, 1],
            [1, 1]
          ]) P2('pillar3', cx + sx * dx, cy + sy * dy)
      }
    } else if (th === 'hell' && !s.shapes) {
      for (let k = 0; k < ne + 1; k++) {
        const p = edge();
        P2(rnd() < .6 ? 'brazier' : 'spike', p.x, p.y)
      }
      for (let k = 0; k < Math.max(1, ne - 1); k++) P2('lava', R(rm.x + 80, rm.x + rm.w - 80), R(rm.y + 80, rm.y + rm.h - 80));
      if (!rm.safe) P2('circle', cx, cy, {
        s: Math.min(rm.w, rm.h) / 300,
        c: '#ff7a2a'
      });
      for (let k = 0; k < 2; k++) {
        const w = wall(6);
        if (w) P2('hbanner', w.x, w.y)
      }
    } else if (th === 'desert' && !s.shapes) {
      for (let k = 0; k < ne + 2; k++) {
        const p = edge();
        P2(rnd() < .55 ? 'dpillar' : rnd() < .5 ? 'brazier' : 'bones', p.x, p.y)
      }
      if (!rm.safe) {
        P2('circle', cx, cy, {
          s: Math.min(rm.w, rm.h) / 280,
          c: '#7fdcff'
        });
        for (let k = 0; k < 4; k++) {
          const g = k * 1.571 + .785,
            rr = Math.min(rm.w, rm.h) * .3;
          P2('glyph', cx + Math.cos(g) * rr, cy + Math.sin(g) * rr)
        }
      }
      for (let k = 0; k < ne; k++) P2('dune', R(rm.x + 60, rm.x + rm.w - 60), R(rm.y + 60, rm.y + rm.h - 60))
    }
  });
  if (s.shapes) {
    if (th === 'castle') castleDecor(s, out, P2, okAt);
    else if (th === 'hell') hellDecor(s, out, P2, okAt);
    else if (th === 'desert') desertDecor(s, out, P2, okAt);
    else if (th === 'ice') iceDecor(s, out, P2, okAt);
    else openDecor(s, out, P2, okAt)
  }
  return out.filter(o => o.under || o.hg || o.k === 'circle' || o.k === 'webfloor' || okAt(o.x, o.y))
}

function openDecor(s, out, P2, okAt) {
  const th = s.def.decor,
    rnd = Math.random,
    b = s.bounds,
    K = {
      cave: [
        ['rock', 4],
        ['gshroom', 3],
        ['ember', 1],
        ['eggs', 1],
        ['pcrys', 1.2],
        ['bones', 0]
      ],
      castle: [
        ['rubble', 4],
        ['candle', 1],
        ['statue', .6],
        ['pillar3', .6]
      ],
      hell: [
        ['spike', 3],
        ['brazier', 1],
        ['lava', .8]
      ],
      desert: [
        ['bones', 2],
        ['dpillar', 1],
        ['dune', 2],
        ['brazier', .6]
      ]
    } [th] || [];
  const tot = K.reduce((a, k) => a + k[1], 0),
    pick = () => {
      let v = rnd() * tot;
      for (const [k, w] of K) {
        if ((v -= w) < 0) return k
      }
      return K[0][0]
    };
  const near = (x, y) => s.rooms.some(r => (r.safe || r.boss || r.midb) && Math.hypot(x - r.cx, y - r.cy) < (r.R || 500) + 120);
  for (let y = b.y0; y < b.y1; y += 170)
    for (let x = b.x0; x < b.x1; x += 170) {
      const px = x + rnd() * 150,
        py = y + rnd() * 150,
        w = okAt(px, py);
      if (w) {
        if (near(px, py) || rnd() > .45) continue;
        P2(pick(), px, py)
      } else {
        let e = 0;
        for (const [dx, dy] of [
            [60, 0],
            [-60, 0],
            [0, 60],
            [0, -60]
          ])
          if (okAt(px + dx, py + dy)) e = 1;
        if (e && rnd() < .55 && !near(px, py)) {
          const k = th === 'cave' ? (rnd() < .45 ? 'pcrys' : rnd() < .5 ? 'gshroom' : 'rock') : pick();
          P2(k, px, py, {
            hg: 1,
            s: R(1, 1.4)
          })
        }
      }
    }
}

function castleDecor(s, out, P2, okAt) {
  const rnd = Math.random,
    ZT = ['plaza', 'garden', 'grave', 'library', 'barracks'],
    L = {
      plaza: [
        ['pillar3', 1],
        ['statue', 1],
        ['rubble', 3],
        ['tile2', 2]
      ],
      garden: [
        ['bush', 3],
        ['rubble', 1],
        ['tile2', 1]
      ],
      grave: [
        ['grave', 4],
        ['bones', 1],
        ['candle', 1]
      ],
      library: [
        ['shelf', 2],
        ['books', 3],
        ['candela', 1],
        ['rubble', 1]
      ],
      barracks: [
        ['wrack', 2],
        ['armor', 2],
        ['rubble', 1],
        ['crate', 1]
      ]
    };
  const pick = l => {
    const t = l.reduce((a, q) => a + q[1], 0);
    let v = rnd() * t;
    for (const [k, w] of l)
      if ((v -= w) < 0) return k;
    return l[0][0]
  };
  for (const rm of s.rooms) {
    const cx = rm.cx,
      cy = rm.cy;
    if (rm.boss) {
      const R0 = rm.R;
      P2('carpet', cx, cy - R0 + 100, {
        under: 1,
        len: R0 * 1.6
      });
      P2('throne', cx, cy - R0 + 110);
      for (const sx of [-1, 1])
        for (let yy = cy - R0 + 180; yy < cy + R0 - 100; yy += 210) P2('pillar3', cx + sx * R0 * .62, yy);
      for (const sx of [-1, 1]) P2('candela', cx + sx * 130, cy - R0 + 120);
      continue
    }
    if (rm.midb) {
      const R0 = rm.R;
      for (let k = 0; k < 6; k++) {
        const a = k * 1.047 + .5;
        P2(k % 2 ? 'wrack' : 'armor', cx + Math.cos(a) * R0 * .82, cy + Math.sin(a) * R0 * .82)
      }
      for (let k = 0; k < 3; k++) P2('tdummy', cx + R(-R0 * .5, R0 * .5), cy + R(-R0 * .5, R0 * .5));
      continue
    }
    if (rm.camp) {
      P2('brazier2', cx - 180, cy + 120);
      P2('brazier2', cx + 180, cy + 120);
      continue
    }
    if (rm.safe) {
      P2('brazier2', cx + 60, cy - 40);
      for (let k = 0; k < 4; k++) P2('rubble', cx + R(-400, 400), cy + R(-400, 400));
      continue
    }
    rm.zt = ZT[(rnd() * ZT.length) | 0];
    const l = L[rm.zt];
    if (rm.zt === 'garden') P2('fount', cx + R(-80, 80), cy + R(-80, 80), {
      s: 1.2
    });
    if (rm.zt === 'plaza') P2('statue', cx, cy);
    for (let k = 0; k < 16; k++) {
      const x = cx + R(-640, 640),
        y = cy + R(-640, 640);
      if (!okAt(x, y) || Math.hypot(x - cx, y - cy) < 120) continue;
      P2(pick(l), x, y)
    }
  }
  // 벽면 횃불·깃발
  const b = s.bounds;
  let n = 0;
  for (let t = 0; t < 4000 && n < s.rooms.length * 7; t++) {
    const x = R(b.x0, b.x1),
      y = R(b.y0, b.y1);
    if (!okAt(x, y) || okAt(x, y - 16)) continue;
    let fy = y;
    for (let q = 0; q < 6 && okAt(x, fy - 8); q++) fy -= 8;
    if (!okAt(x - 40, y) || !okAt(x + 40, y) || okAt(x - 40, y - 16) || okAt(x + 40, y - 16)) continue;
    P2(rnd() < .5 ? 'torch' : 'banner', x, y - 2, {
      c: rnd() < .5 ? '#2c3f78' : '#7a2228'
    });
    n++
  }
  for (let y = b.y0; y < b.y1; y += 170)
    for (let x = b.x0; x < b.x1; x += 170) {
      const px = x + rnd() * 150,
        py = y + rnd() * 150;
      if (okAt(px, py)) continue;
      let e = 0;
      for (const [dx, dy] of [
          [60, 0],
          [-60, 0],
          [0, 60],
          [0, -60]
        ])
        if (okAt(px + dx, py + dy)) e = 1;
      if (e && rnd() < .4) P2(rnd() < .6 ? 'rubble' : 'bush', px, py, {
        hg: 1,
        s: R(1, 1.5)
      })
    }
}

function hellDecor(s, out, P2, okAt) {
  const rnd = Math.random,
    L = [
      ['cinder', 3],
      ['lava', 1.2],
      ['grate', .6],
      ['bpillar', .6],
      ['spike', 1.5],
      ['brazier', .8]
    ],
    pick = () => {
      const t = L.reduce((a, q) => a + q[1], 0);
      let v = rnd() * t;
      for (const [k, w] of L)
        if ((v -= w) < 0) return k;
      return L[0][0]
    };
  for (const rm of s.rooms) {
    const cx = rm.cx,
      cy = rm.cy;
    if (rm.boss || rm.midb) {
      const R0 = rm.R;
      P2('rune', cx, cy, {
        under: 1,
        r: R0 * .62
      });
      for (let k = 0; k < (rm.boss ? 8 : 6); k++) {
        const a = k * 6.283 / (rm.boss ? 8 : 6) + .39;
        P2(k % 2 ? 'brazier2' : 'bpillar', cx + Math.cos(a) * R0 * .86, cy + Math.sin(a) * R0 * .86)
      }
      if (rm.boss)
        for (let k = 0; k < 4; k++) {
          const a = k * 1.571 + .785;
          P2('grate', cx + Math.cos(a) * R0 * .45, cy + Math.sin(a) * R0 * .45)
        }
      continue
    }
    if (rm.camp) continue;
    if (rm.safe) {
      P2('brazier2', cx + 60, cy - 40);
      P2('bpillar', cx - 160, cy - 140);
      continue
    }
    for (let k = 0; k < 18; k++) {
      const x = cx + R(-640, 640),
        y = cy + R(-640, 640);
      if (!okAt(x, y) || Math.hypot(x - cx, y - cy) < 110) continue;
      P2(pick(), x, y)
    }
  }
  // 낭떠러지 가장자리 철책
  const b = s.bounds;
  let n = 0;
  for (let t = 0; t < 5000 && n < s.rooms.length * 10; t++) {
    const x = R(b.x0, b.x1),
      y = R(b.y0, b.y1);
    if (!okAt(x, y) || okAt(x, y - 24) || !okAt(x - 50, y) || !okAt(x + 50, y) || okAt(x - 50, y - 24) || okAt(x + 50, y - 24)) continue;
    if (s.rooms.some(r => (r.boss || r.midb) && Math.hypot(x - r.cx, y - r.cy) < r.R + 160)) continue;
    P2('fence', x, y + 6, {
      w: 80 + rnd() * 40
    });
    n++
  }
}

function desertDecor(s, out, P2, okAt) {
  const rnd = Math.random,
    L = [
      ['dpillar', 1.2],
      ['fpillar', 1],
      ['bones', 1.4],
      ['urn', .8],
      ['sglyph', .5],
      ['brazier', .5],
      ['skull', .8]
    ],
    pick = () => {
      const t = L.reduce((a, q) => a + q[1], 0);
      let v = rnd() * t;
      for (const [k, w] of L)
        if ((v -= w) < 0) return k;
      return L[0][0]
    };
  for (const rm of s.rooms) {
    const cx = rm.cx,
      cy = rm.cy;
    if (rm.boss || rm.midb) {
      const R0 = rm.R,
        n = rm.boss ? 10 : 8;
      P2('circle', cx, cy, {
        under: 1,
        s: R0 / 200,
        c: '#7fdcff'
      });
      for (let k = 0; k < 6; k++) {
        const a = k * 1.047;
        P2('sglyph', cx + Math.cos(a) * R0 * .45, cy + Math.sin(a) * R0 * .45 * .8, {
          under: 1
        })
      }
      for (let k = 0; k < n; k++) {
        const a = k * 6.283 / n + .3;
        P2(k % 2 ? 'brazier' : (rm.boss && k % 4 === 0 ? 'sbanner' : 'dpillar'), cx + Math.cos(a) * R0 * .86, cy + Math.sin(a) * R0 * .86, {
          s: 1.2
        })
      }
      continue
    }
    if (rm.camp) continue;
    if (rm.safe) {
      P2('brazier2', cx + 60, cy - 40);
      P2('sbanner', cx - 180, cy - 160);
      P2('fpillar', cx + 200, cy + 120);
      continue
    }
    if (rnd() < .5) {
      const n = 5 + ((rnd() * 3) | 0),
        rr = 220 + rnd() * 120;
      for (let k = 0; k < n; k++) {
        const a = k * 6.283 / n;
        P2(rnd() < .3 ? 'fpillar' : 'dpillar', cx + Math.cos(a) * rr, cy + Math.sin(a) * rr * .8, {
          s: 1.1
        })
      }
    }
    for (let k = 0; k < 14; k++) {
      const x = cx + R(-640, 640),
        y = cy + R(-640, 640);
      if (!okAt(x, y) || Math.hypot(x - cx, y - cy) < 100) continue;
      P2(pick(), x, y)
    }
  }
  const b = s.bounds;
  for (let y = b.y0; y < b.y1; y += 190)
    for (let x = b.x0; x < b.x1; x += 190) {
      const px = x + rnd() * 160,
        py = y + rnd() * 160;
      if (okAt(px, py)) continue;
      let e = 0;
      for (const [dx, dy] of [
          [60, 0],
          [-60, 0],
          [0, 60],
          [0, -60]
        ])
        if (okAt(px + dx, py + dy)) e = 1;
      if (e && rnd() < .25) P2(rnd() < .5 ? 'bones' : 'dpillar', px, py, {
        hg: 1
      })
    }
}

function iceDecor(s, out, P2, okAt) {
  const rnd = Math.random,
    L = [
      ['ispike', 3],
      ['irune', 1],
      ['srock', 2],
      ['bones', 1],
      ['icic', 1]
    ],
    pick = () => {
      const t = L.reduce((a, q) => a + q[1], 0);
      let v = rnd() * t;
      for (const [k, w] of L)
        if ((v -= w) < 0) return k;
      return L[0][0]
    };
  for (const rm of s.rooms) {
    const cx = rm.cx,
      cy = rm.cy;
    if (rm.boss || rm.midb) {
      const R0 = rm.R,
        n = rm.boss ? 10 : 8;
      P2('circle', cx, cy, {
        under: 1,
        s: R0 / 200,
        c: '#9fe6ff'
      });
      for (let k = 0; k < n; k++) {
        const a = k * 6.283 / n + .3;
        P2(k % 2 ? 'irune' : 'icic', cx + Math.cos(a) * R0 * .86, cy + Math.sin(a) * R0 * .86, {
          s: 1.2
        })
      }
      continue
    }
    if (rm.camp) continue;
    if (rm.safe) {
      P2('irune', cx - 180, cy - 150);
      continue
    }
    for (let k = 0; k < 16; k++) {
      const x = cx + R(-640, 640),
        y = cy + R(-640, 640);
      if (!okAt(x, y) || Math.hypot(x - cx, y - cy) < 160) continue;
      P2(pick(), x, y)
    }
  }
  const b = s.bounds;
  for (let y = b.y0; y < b.y1; y += 150)
    for (let x = b.x0; x < b.x1; x += 150) {
      const px = x + rnd() * 130,
        py = y + rnd() * 130;
      if (okAt(px, py)) continue;
      let e = 0;
      for (const [dx, dy] of [
          [60, 0],
          [-60, 0],
          [0, 60],
          [0, -60]
        ])
        if (okAt(px + dx, py + dy)) e = 1;
      if (e && rnd() < .4) P2(rnd() < .6 ? 'icic' : 'ispike', px, py, {
        hg: 1,
        s: R(1, 1.5)
      })
    }
}

function buildHearths(s) {
  if (!s.def.cold) return;
  s.hearths = [];
  const okAt = (x, y) => !s.fm || fmAt(s.fm, Math.floor((x - s.fm.x0) / FC), Math.floor((y - s.fm.y0) / FC));
  const rs = s.rooms.filter(r => !r.boss && !r.midb && !r.camp);
  const pick = [rs[0], ...rs.slice(1).sort(() => Math.random() - .5)].filter(Boolean).slice(0, 5);
  for (const rm of pick) {
    const cx = rm.cx != null ? rm.cx : rm.x + rm.w / 2,
      cy = rm.cy != null ? rm.cy : rm.y + rm.h / 2;
    let p = {
      x: cx + (rm === rs[0] ? 140 : 0),
      y: cy
    };
    if (!okAt(p.x, p.y)) p = {
      x: cx,
      y: cy
    };
    s.hearths.push({
      x: p.x,
      y: p.y,
      lit: 0
    })
  }
  const br = s.rooms.find(r => r.boss);
  if (br && br.cx != null)
    for (const sx of [-1, 1]) s.hearths.push({
      x: br.cx + sx * br.R * .55,
      y: br.cy + br.R * .25,
      lit: 0
    });
  s.decor = s.decor.filter(o => !s.hearths.some(h => Math.hypot(o.x - h.x, o.y - h.y) < 150))
}

function buildHaz(s) {
  const base = {
    cave: 'web',
    castle: 'trap',
    hell: 'lava',
    desert: 'storm',
    ice: 'bliz'
  } [s.def.decor];
  s.haz = [];
  if (!base || !s.fm) return;
  const ep5 = (G.ep | 0) === 4,
    others = ['web', 'trap', 'lava', 'storm'].filter(k => k !== base),
    extra = others[(Math.abs(((s.key | 0) * 7 + (MP.on ? MP.seed : 0))) | 0) % others.length];
  for (const kind of ep5 ? [base, base, extra] : [base]) buildHaz1(s, kind);
  {
    let n = 0;
    s.haz = s.haz.filter(h => h.k !== 'mimic' || ++n <= 3)
  }
  s.haz.forEach((h, i) => h.i = i)
}

function buildHaz1(s, kind) {
  const m = s.fm,
    okAt = (x, y) => fmAt(m, Math.floor((x - m.x0) / FC), Math.floor((y - m.y0) / FC));
  s.rooms.forEach((rm, ri) => {
    if (ri === 0 || rm.safe || rm.boss || rm.midb || rm.camp) return;
    const rnd = seeded(Math.abs((rm.cx | 0) * 13 + (rm.cy | 0) * 7 + (s.key | 0) * 101) + (MP.on ? MP.seed : 0) + 7 + kind.length * 991 + s.haz.length * 31);
    const cx = rm.cx,
      cy = rm.cy;
    const spot = (minD) => {
      for (let t = 0; t < 30; t++) {
        const a = rnd() * 6.28,
          d = minD + rnd() * (560 - minD),
          x = cx + Math.cos(a) * d,
          y = cy + Math.sin(a) * d;
        if (okAt(x, y) && okAt(x + 40, y) && okAt(x - 40, y) && !(s.hearths || []).some(h => Math.hypot(h.x - x, h.y - y) < 230)) return {
          x,
          y
        }
      }
      return null
    };
    if (rnd() < .35) return;
    if (kind === 'web') {
      const n = 1 + ((rnd() * 1.8) | 0);
      for (let j = 0; j < n; j++) {
        const p = spot(200);
        if (p) s.haz.push({
          k: 'web',
          x: p.x,
          y: p.y,
          r: 75 + rnd() * 40,
          a: rnd() * 6
        })
      }
    } else if (kind === 'lava') {
      const n = 1 + ((rnd() * 1.6) | 0);
      for (let j = 0; j < n; j++) {
        const p = spot(200);
        if (p) s.haz.push({
          k: 'lava',
          x: p.x,
          y: p.y,
          r: 70 + rnd() * 50,
          a: rnd() * 6
        })
      }
    } else if (kind === 'trap') {
      const n = 1 + ((rnd() * 2) | 0);
      for (let j = 0; j < n; j++) {
        const p = spot(180);
        if (p) s.haz.push({
          k: 'bars',
          x: p.x,
          y: p.y,
          r: 44,
          arm: 1,
          ft: -99
        })
      }
      if (rnd() < .3) {
        spot(220)
      }
    } else {
      const n = rnd() < .6 ? 1 : 0;
      for (let j = 0; j < n; j++) {
        const p = spot(150);
        if (p) s.haz.push({
          k: kind,
          x: p.x,
          y: p.y,
          hx: p.x,
          hy: p.y,
          r: kind === 'bliz' ? 150 : 160,
          ph: rnd() * 6.28
        })
      }
    }
  })
}

function placeChests() {
  const k = typeof S.key === 'number' ? S.key : 0,
    rnd = seeded(sBase() * 131 + k * 7919 + (G.ep | 0) * 101 + (G.diff | 0) * 17 + 4242),
    d = G.diff | 0,
    n = d === 0 ? 2 : d === 1 ? 3 + (rnd() < .5 ? 1 : 0) : 5 + (rnd() < .5 ? 1 : 0);
  const cand = S.rooms.filter((r, i) => i > 0 && !r.boss && !r.camp && !r.midb && !r.safe);
  S.chests = [];
  let tries = 0;
  while (S.chests.length < n && tries++ < 600 && cand.length) {
    const rm = cand[Math.floor(rnd() * cand.length)],
      cx = rm.cx != null ? rm.cx : rm.x + rm.w / 2,
      cy = rm.cy != null ? rm.cy : rm.y + rm.h / 2,
      a = rnd() * 6.28,
      rr = 40 + rnd() * Math.min(rm.w, rm.h) * .32,
      x = cx + Math.cos(a) * rr,
      y = cy + Math.sin(a) * rr,
      roll = rnd(),
      g = 100 + Math.floor(rnd() * 101);
    if (!walk(x, y, 30)) continue;
    if (S.chests.some(c => Math.hypot(c.x - x, c.y - y) < 260)) continue;
    if ((S.altars || []).some(c => Math.hypot(c.x - x, c.y - y) < 130)) continue;
    S.chests.push({
      i: S.chests.length,
      x,
      y,
      st: 0,
      roll,
      g
    });
    if (S.decor) S.decor = S.decor.filter(o => Math.hypot(o.x - x, o.y - y) > 70)
  }
}

function spawnRoom(rm) {
  mercRoomRevive();
  for (const k in rm.sp)
    for (let i = 0; i < rm.sp[k]; i++) {
      const d = ENEMY[k];
      let x, y;
      if (d.boss) {
        x = rm.x + rm.w * .6;
        y = rm.y + rm.h / 2;
        if (rm.cx != null) {
          x = rm.cx;
          y = rm.cy
        }
      } else {
        let n = 0;
        do {
          x = R(rm.x + 70, rm.x + rm.w - 70);
          y = R(rm.y + 70, rm.y + rm.h - 70)
        } while ((Math.hypot(x - P.x, y - P.y) < 240 || (S.shapes && !walk(x, y, Math.max(18, d.r + (d.spawn ? 40 : 12))))) && n++ < 40)
      }
      const e = spawnE(k, x, y, rm);
      if (d.boss) {
        e.aggro = 1;
        log(e.evo ? EVO[k].l : d.line, '#ffb38a')
      }
    }
  const cfg = ELITE[Math.min(3, G.diff + ((G.ep | 0) === 4 ? 1 : 0))],
    pool = rm.ens.filter(e => !e.boss && !e.def.spawn).sort(() => Math.random() - .5);
  let n = Math.random() < cfg.p ? cfg.n : 0;
  for (const e of pool) {
    if (n > 0) {
      makeElite(e, cfg.aff);
      n--
    } else if (Math.random() < cfg.extra) makeElite(e, 1)
  }
  if (rm.shrine) log('이 구역 어딘가에서 축복의 기운이 느껴집니다…', '#cdb4ff')
}

function bossGo() {
  const br = S.rooms.find(r => r.boss);
  if (!br || br.entered) return;
  br.entered = true;
  arenaPull(br, '보스방에 들어섰습니다! 보스를 쓰러뜨리기 전에는 나갈 수 없습니다.');
  spawnRoom(br);
  S.forceOk = false;
  $('#bforce').hidden = true
}

function arenaPull(rm, msg) {
  const cx = rm.x + rm.w / 2,
    cy = rm.y + rm.h / 2,
    put = (o, k) => {
      const a = k * 1.3;
      o.x = cx + Math.cos(a) * 90;
      o.y = cy + rm.h * .28 + Math.sin(a) * 40;
      o.path = [];
      if (o.tgt !== undefined && o.merc) o.tgt = null
    };
  put(P, 0);
  P.dash = null;
  mercs.forEach((m, k) => put(m, k + 1));
  pets.forEach((q, k) => put(q, k + 4));
  cam.x = P.x;
  cam.y = P.y;
  if (MP.on && MP.host) mpSend(['tp', Math.round(cx), Math.round(cy + rm.h * .28)]);
  banner(msg.split('!')[0] + '!', '');
  log(msg, '#ff8a7a');
  shake = Math.max(shake, 6)
}

function drawDecor(o, lights) {
  if (S.fm && (drawDecor6(o, lights) || drawDecor5(o, lights) || drawDecor4(o, lights) || drawDecor3(o, lights) || drawDecor2(o, lights))) return;
  const {
    x,
    y,
    s
  } = o;
  switch (o.k) {
    case 'rock':
      shadow(x, y, 14 * s);
      circ(x, y, 14 * s, rg(x, y, 14 * s, '#6b625a', '#2a2420'));
      break;
    case 'web':
      ctx.strokeStyle = 'rgba(220,215,230,.22)';
      ctx.lineWidth = 1;
      for (let i = 0; i < 8; i++) {
        const a = o.a + i * .785;
        ctx.beginPath();
        ctx.moveTo(x, y);
        ctx.lineTo(x + Math.cos(a) * 40 * s, y + Math.sin(a) * 40 * s);
        ctx.stroke()
      }
      for (let k = 1; k < 4; k++) {
        ctx.beginPath();
        ctx.arc(x, y, k * 11 * s, 0, 6.3);
        ctx.stroke()
      }
      break;
    case 'shroom':
      for (let i = 0; i < 3; i++) {
        circ(x + i * 8 - 8, y + (i % 2) * 6, 5 * s, '#5ee0d0')
      }
      lights.push([x, y, 70, 'rgba(94,224,208,.35)']);
      break;
    case 'bones':
      line(x - 10 * s, y - 4, x + 10 * s, y + 4, '#cfc8b4', 3);
      line(x - 8 * s, y + 6, x + 6 * s, y - 6, '#cfc8b4', 3);
      circ(x + 12 * s, y - 2, 4 * s, '#e2dccb');
      break;
    case 'pillar':
      shadow(x, y, 22 * s);
      circ(x, y, 22 * s, rg(x, y, 22 * s, '#7d8290', '#2c2f38'));
      circ(x, y, 14 * s, '#5a5f6b');
      break;
    case 'candle':
      ctx.fillStyle = '#e9e2c8';
      ctx.fillRect(x - 3, y - 10, 6, 12);
      circ(x, y - 13, 3.5 + Math.sin(T * 10 + o.a) * .8, '#ffcf6b');
      lights.push([x, y - 12, 90, 'rgba(255,190,100,.38)']);
      break;
    case 'rubble':
      for (let i = 0; i < 4; i++) circ(x + Math.cos(o.a + i) * 12 * s, y + Math.sin(o.a + i * 2) * 8 * s, 6 * s, '#4a4e58');
      break;
    case 'crate':
      shadow(x, y, 14);
      ctx.fillStyle = '#8a6034';
      ctx.fillRect(x - 14, y - 14, 28, 28);
      ctx.strokeStyle = '#4e3418';
      ctx.lineWidth = 2;
      ctx.strokeRect(x - 14, y - 14, 28, 28);
      line(x - 14, y - 14, x + 14, y + 14, '#4e3418', 2);
      break;
    case 'barrel':
      shadow(x, y, 13);
      circ(x, y, 13, rg(x, y, 13, '#a8743e', '#4e3418'));
      ctx.strokeStyle = '#2a1c0e';
      ctx.lineWidth = 2;
      ctx.beginPath();
      ctx.arc(x, y, 9, 0, 6.3);
      ctx.stroke();
      break;
    case 'lamp':
      circ(x, y, 5, '#2a2020');
      circ(x, y - 2, 6, '#ffd27a');
      lights.push([x, y, 120, 'rgba(255,200,120,.35)']);
      break;
    case 'dune': {
      ctx.fillStyle = 'rgba(210,170,100,.35)';
      ctx.beginPath();
      ctx.ellipse(x, y, 46 * s, 16 * s, o.a * .3, 0, 6.3);
      ctx.fill();
      ctx.fillStyle = 'rgba(255,220,150,.18)';
      ctx.beginPath();
      ctx.ellipse(x - 6, y - 4, 30 * s, 8 * s, o.a * .3, 0, 6.3);
      ctx.fill();
      break
    }
    case 'ruin':
      shadow(x, y, 14);
      ctx.fillStyle = '#8a7350';
      ctx.fillRect(x - 12 * s, y - 20 * s, 24 * s, 30 * s);
      ctx.fillStyle = '#a88e62';
      ctx.fillRect(x - 14 * s, y - 24 * s, 28 * s, 6 * s);
      break;
    case 'bush':
      circ(x, y, 20 * s, rg(x, y, 20 * s, '#4f7a3a', '#1f3318'));
      break;
    case 'lava': {
      ctx.save();
      ctx.translate(x, y);
      ctx.rotate(o.a);
      const pu = .65 + Math.sin(T * 2 + o.a * 3) * .2;
      ctx.fillStyle = 'rgba(255,' + (90 + Math.round(pu * 60)) + ',30,' + pu + ')';
      ctx.beginPath();
      ctx.ellipse(0, 0, 34 * s, 9 * s, 0, 0, 6.3);
      ctx.fill();
      ctx.fillStyle = 'rgba(255,220,120,.6)';
      ctx.beginPath();
      ctx.ellipse(0, 0, 18 * s, 3 * s, 0, 0, 6.3);
      ctx.fill();
      ctx.restore();
      lights.push([x, y, 90 * s, 'rgba(255,110,40,.35)']);
      break
    }
    case 'brazier':
      shadow(x, y, 12);
      ctx.fillStyle = '#2a2226';
      ctx.fillRect(x - 9, y - 6, 18, 14);
      for (let i = 0; i < 3; i++) {
        const h = 16 + Math.sin(T * 10 + i + o.a) * 5;
        ctx.fillStyle = ['#ff5a2a', '#ffb347', '#ffe08a'][i];
        ctx.beginPath();
        ctx.moveTo(x - 7 + i * 5, y - 6);
        ctx.quadraticCurveTo(x - 5 + i * 4, y - 6 - h, x - 1 + i * 3, y - 6);
        ctx.fill()
      }
      lights.push([x, y - 10, 150, 'rgba(255,140,60,.4)']);
      break;
    case 'spike':
      ctx.fillStyle = '#1a1214';
      for (let i = 0; i < 3; i++) {
        const ax = x + (i - 1) * 11 * s;
        ctx.beginPath();
        ctx.moveTo(ax - 6 * s, y + 6);
        ctx.lineTo(ax, y - 16 * s);
        ctx.lineTo(ax + 6 * s, y + 6);
        ctx.fill()
      }
      break
  }
}

function drawDecor2(o, lights) {
  const {
    x,
    y,
    s
  } = o;
  switch (o.k) {
    case 'gshroom':
      for (let i = 0; i < 4; i++) {
        const ox = x + (i - 1.5) * 9 * s,
          h = (10 + ((i * 7) % 9)) * s;
        pxr(ox - 1.5, y - h, 3, h, '#bfe9e0');
        ctx.fillStyle = '#5ff0dc';
        ctx.beginPath();
        ctx.ellipse(ox, y - h, 6 * s, 4 * s, 0, Math.PI, 0);
        ctx.fill();
        pxr(ox - 3 * s, y - h - 1, 6 * s, 2, '#d8fff8')
      }
      lights.push([x, y - 10, 90, 'rgba(90,240,220,.42)']);
      return 1;
    case 'ember':
      for (let i = 0; i < 3; i++) {
        const ox = x + (i - 1) * 8 * s,
          h = (12 + i * 5) * s;
        ctx.fillStyle = i === 1 ? '#ffb347' : '#ff6a2a';
        ctx.beginPath();
        ctx.moveTo(ox - 4 * s, y);
        ctx.lineTo(ox, y - h);
        ctx.lineTo(ox + 4 * s, y);
        ctx.fill()
      }
      lights.push([x, y - 8, 80, 'rgba(255,130,50,.4)']);
      return 1;
    case 'eggs':
      for (let i = 0; i < 7; i++) {
        const a = i * .9 + o.a,
          ex = x + Math.cos(a) * 14 * s * (i % 3 ? 1 : .3),
          ey = y + Math.sin(a) * 8 * s * (i % 3 ? 1 : .3) - (i % 3 ? 0 : 8);
        circ(ex, ey, 8 * s, rg(ex - 2, ey - 3, 9 * s, '#f2e4d0', '#9a8a7a'))
      }
      return 1;
    case 'vent': {
      shadow(x, y, 34 * s);
      ctx.fillStyle = '#2a2220';
      ctx.beginPath();
      ctx.ellipse(x, y, 32 * s, 16 * s, 0, 0, 6.3);
      ctx.fill();
      ctx.fillStyle = '#4a3a32';
      ctx.beginPath();
      ctx.ellipse(x, y - 4, 22 * s, 10 * s, 0, 0, 6.3);
      ctx.fill();
      const pu = .7 + Math.sin(T * 3 + o.a) * .3;
      ctx.fillStyle = 'rgba(255,' + (110 + pu * 60 | 0) + ',40,' + pu + ')';
      ctx.beginPath();
      ctx.ellipse(x, y - 5, 11 * s, 5 * s, 0, 0, 6.3);
      ctx.fill();
      for (let i = 0; i < 4; i++) {
        const t = (T * .5 + i / 4 + o.a) % 1;
        ctx.fillStyle = 'rgba(150,140,130,' + (.25 * (1 - t)) + ')';
        circ(x + Math.sin(t * 6 + i) * 8, y - 10 - t * 70, 6 + t * 14, ctx.fillStyle)
      }
      lights.push([x, y - 6, 120, 'rgba(255,120,40,.45)']);
      return 1
    }
    case 'pcrys':
      for (let i = 0; i < 3; i++) {
        const ox = x + (i - 1) * 9 * s,
          h = (16 + i * 7) * s;
        ctx.fillStyle = i === 1 ? '#e08aff' : '#a040e0';
        ctx.beginPath();
        ctx.moveTo(ox - 5 * s, y);
        ctx.lineTo(ox, y - h);
        ctx.lineTo(ox + 5 * s, y);
        ctx.fill()
      }
      lights.push([x, y - 10, 100, 'rgba(200,90,255,.45)']);
      return 1;
    case 'webfloor': {
      ctx.strokeStyle = 'rgba(210,200,230,.16)';
      ctx.lineWidth = 2;
      const r0 = 110 * s;
      for (let i = 0; i < 12; i++) {
        const a = i * .5236;
        ctx.beginPath();
        ctx.moveTo(x, y);
        ctx.lineTo(x + Math.cos(a) * r0, y + Math.sin(a) * r0 * .7);
        ctx.stroke()
      }
      for (let k = 1; k < 6; k++) {
        ctx.beginPath();
        for (let i = 0; i <= 12; i++) {
          const a = i * .5236,
            rr = r0 * k / 6;
          const X = x + Math.cos(a) * rr,
            Y = y + Math.sin(a) * rr * .7;
          i ? ctx.lineTo(X, Y) : ctx.moveTo(X, Y)
        }
        ctx.stroke()
      }
      return 1
    }
    case 'banner': {
      pxr(x - 14, y - 40, 28, 4, '#3a2e22');
      pxr(x - 11, y - 36, 22, 34, o.c || '#2c3f78');
      ctx.fillStyle = o.c || '#2c3f78';
      ctx.beginPath();
      ctx.moveTo(x - 11, y - 2);
      ctx.lineTo(x, y + 8);
      ctx.lineTo(x + 11, y - 2);
      ctx.fill();
      pxr(x - 4, y - 26, 8, 10, '#d9a94a');
      pxr(x - 7, y - 22, 14, 3, '#d9a94a');
      return 1
    }
    case 'torch': {
      pxr(x - 3, y - 30, 6, 14, '#5a4030');
      const f = Math.sin(T * 12 + o.a) * 2;
      ctx.fillStyle = '#ff8a2a';
      ctx.beginPath();
      ctx.ellipse(x, y - 36, 5, 9 + f, 0, 0, 6.3);
      ctx.fill();
      ctx.fillStyle = '#ffe08a';
      ctx.beginPath();
      ctx.ellipse(x, y - 34, 2.5, 5, 0, 0, 6.3);
      ctx.fill();
      lights.push([x, y - 30, 170, 'rgba(255,160,70,.45)']);
      return 1
    }
    case 'hbanner': {
      pxr(x - 12, y - 44, 24, 4, '#2a1a14');
      pxr(x - 9, y - 40, 18, 34, '#7a1e18');
      pxr(x - 5, y - 28, 10, 10, '#e0a040');
      return 1
    }
    case 'pillar3': {
      shadow(x, y + 4, 26 * s);
      pxr(x - 18 * s, y - 8, 36 * s, 14, '#4a4c56');
      pxr(x - 14 * s, y - 84 * s, 28 * s, 80 * s, '#6c6f7c');
      pxr(x - 14 * s, y - 84 * s, 8 * s, 80 * s, '#80838f');
      pxr(x + 8 * s, y - 84 * s, 6 * s, 80 * s, '#4e505a');
      pxr(x - 18 * s, y - 92 * s, 36 * s, 10, '#5a5c66');
      return 1
    }
    case 'statue': {
      shadow(x, y, 18);
      pxr(x - 14, y - 8, 28, 10, '#4a4c56');
      pxr(x - 9, y - 46, 18, 38, '#6a7a6a');
      circ(x, y - 52, 8, '#7a8a7a');
      pxr(x - 14, y - 40, 6, 22, '#5a6a5a');
      pxr(x + 8, y - 40, 6, 22, '#5a6a5a');
      return 1
    }
    case 'shelf': {
      pxr(x - 22, y - 40, 44, 42, '#4a2e1e');
      for (let k = 0; k < 3; k++) {
        pxr(x - 19, y - 37 + k * 13, 38, 9, '#2a1a10');
        for (let b = 0; b < 6; b++) pxr(x - 18 + b * 6, y - 36 + k * 13, 4, 8, ['#7a2228', '#2c3f78', '#5a6a3a', '#8a6a3a'][(b + k) % 4])
      }
      return 1
    }
    case 'dpillar': {
      shadow(x, y + 2, 20 * s);
      pxr(x - 16 * s, y - 6, 32 * s, 10, '#b08858');
      const h = (50 + o.a * 12) * s;
      pxr(x - 12 * s, y - h, 24 * s, h, '#d8b47c');
      pxr(x - 12 * s, y - h, 6 * s, h, '#ecca94');
      pxr(x + 6 * s, y - h, 6 * s, h, '#b08858');
      ctx.fillStyle = '#d8b47c';
      ctx.beginPath();
      ctx.moveTo(x - 12 * s, y - h);
      ctx.lineTo(x - 4 * s, y - h - 10 * s);
      ctx.lineTo(x + 4 * s, y - h - 3 * s);
      ctx.lineTo(x + 12 * s, y - h - 8 * s);
      ctx.lineTo(x + 12 * s, y - h);
      ctx.fill();
      return 1
    }
    case 'circle': {
      ctx.strokeStyle = o.c + '55';
      ctx.lineWidth = 3;
      ctx.beginPath();
      ctx.ellipse(x, y, 150 * s, 105 * s, 0, 0, 6.3);
      ctx.stroke();
      ctx.lineWidth = 1.5;
      ctx.beginPath();
      ctx.ellipse(x, y, 60 * s, 42 * s, 0, 0, 6.3);
      ctx.stroke();
      return 1
    }
    case 'glyph': {
      const pu = .4 + Math.sin(T * 2 + o.a) * .2;
      ctx.strokeStyle = 'rgba(127,220,255,' + pu + ')';
      ctx.lineWidth = 2;
      ctx.beginPath();
      ctx.ellipse(x, y, 26, 16, 0, 0, 6.3);
      ctx.stroke();
      ctx.beginPath();
      ctx.arc(x, y, 7, 0, 6.3);
      ctx.stroke();
      lights.push([x, y, 60, 'rgba(127,220,255,.25)']);
      return 1
    }
    case 'gate': {
      const c = S.def.decor === 'castle' ? '#5a5c66' : S.def.decor === 'desert' ? '#b08858' : '#3a3230';
      pxr(x - 90, y - 120, 26, 120, c);
      pxr(x + 64, y - 120, 26, 120, c);
      ctx.strokeStyle = c;
      ctx.lineWidth = 22;
      ctx.beginPath();
      ctx.arc(x, y - 110, 77, Math.PI, 0);
      ctx.stroke();
      ctx.font = '700 13px "Noto Sans KR",sans-serif';
      ctx.textAlign = 'center';
      ctx.fillStyle = '#000a';
      ctx.fillText('입구', x + 1, y - 189);
      ctx.fillStyle = '#e8dcc0';
      ctx.fillText('입구', x, y - 190);
      return 1
    }
  }
  return 0
}

function drawDecor3(o, lights) {
  const {
    x,
    y,
    s
  } = o;
  switch (o.k) {
    case 'grave':
      shadow(x, y + 2, 14);
      pxr(x - 11, y - 30, 22, 30, '#6a6c74');
      pxr(x - 11, y - 30, 22, 4, '#8a8c94');
      ctx.fillStyle = '#6a6c74';
      ctx.beginPath();
      ctx.arc(x, y - 30, 11, Math.PI, 0);
      ctx.fill();
      pxr(x - 1.5, y - 26, 3, 14, '#3a3c44');
      pxr(x - 6, y - 21, 12, 3, '#3a3c44');
      pxr(x - 14, y - 2, 28, 5, '#3e3428');
      return 1;
    case 'fount': {
      ctx.fillStyle = '#5a5c64';
      ctx.beginPath();
      ctx.ellipse(x, y, 56 * s, 26 * s, 0, 0, 6.3);
      ctx.fill();
      ctx.fillStyle = '#2a2c30';
      ctx.beginPath();
      ctx.ellipse(x, y - 4, 46 * s, 19 * s, 0, 0, 6.3);
      ctx.fill();
      ctx.fillStyle = '#3e4a3a';
      ctx.beginPath();
      ctx.ellipse(x, y - 2, 40 * s, 15 * s, 0, 0, 6.3);
      ctx.fill();
      pxr(x - 7 * s, y - 46 * s, 14 * s, 44 * s, '#6a6c74');
      pxr(x - 7 * s, y - 46 * s, 4 * s, 44 * s, '#82848c');
      ctx.fillStyle = '#6a6c74';
      ctx.beginPath();
      ctx.ellipse(x, y - 46 * s, 20 * s, 8 * s, 0, 0, 6.3);
      ctx.fill();
      pxr(x - 12 * s, y - 20 * s, 24 * s, 6 * s, '#4a4c54');
      return 1
    }
    case 'wrack':
      shadow(x, y, 22);
      pxr(x - 24, y - 34, 4, 34, '#5a3a22');
      pxr(x + 20, y - 34, 4, 34, '#5a3a22');
      pxr(x - 24, y - 34, 48, 4, '#6b4a2a');
      for (let i = 0; i < 4; i++) {
        pxr(x - 15 + i * 10, y - 46 + (i % 2) * 6, 3, 42 - (i % 2) * 6, '#b8bcc6');
        pxr(x - 17 + i * 10, y - 14, 7, 4, '#6b4a2a')
      }
      return 1;
    case 'armor':
      shadow(x, y, 12);
      pxr(x - 2, y - 40, 4, 40, '#5a3a22');
      pxr(x - 11, y - 36, 22, 20, '#7a7e88');
      pxr(x - 11, y - 36, 22, 4, '#9a9ea8');
      circ(x, y - 42, 7, '#8a8e98');
      pxr(x - 14, y - 36, 4, 12, '#6a6e78');
      pxr(x + 10, y - 36, 4, 12, '#6a6e78');
      return 1;
    case 'books':
      for (let i = 0; i < 5; i++) {
        const a = o.a + i * 1.3,
          bx = x + Math.cos(a) * 14 * s,
          by = y + Math.sin(a) * 7 * s;
        pxr(bx - 5, by - 3, 10, 6, ['#6a2a2a', '#2a3a6a', '#4a5a2a', '#7a5a2a'][i % 4]);
        pxr(bx - 5, by - 3, 10, 1.5, '#e8e0c8')
      }
      return 1;
    case 'candela': {
      shadow(x, y, 10);
      pxr(x - 1.5, y - 38, 3, 38, '#b8943a');
      pxr(x - 12, y - 30, 24, 3, '#b8943a');
      for (const ox of [-11, 0, 11]) {
        pxr(x + ox - 2, y - (ox ? 38 : 46), 4, 8, '#ece4c8');
        circ(x + ox, y - (ox ? 41 : 49), 2.5 + Math.sin(T * 10 + o.a + ox) * .6, '#ffcf6b')
      }
      lights.push([x, y - 40, 150, 'rgba(255,190,110,.5)']);
      return 1
    }
    case 'tdummy':
      shadow(x, y + 2, 14);
      pxr(x - 2, y - 42, 4, 44, '#5a3a22');
      pxr(x - 12, y - 38, 24, 24, '#b8944a');
      pxr(x - 18, y - 34, 36, 4, '#8a6a2a');
      circ(x, y - 46, 8, '#c8a45a');
      return 1;
    case 'throne': {
      shadow(x, y + 6, 52);
      pxr(x - 44, y - 8, 88, 12, '#3a3c44');
      pxr(x - 36, y - 20, 72, 14, '#4a4c56');
      pxr(x - 28, y - 96, 56, 80, '#5a3a2a');
      pxr(x - 22, y - 90, 44, 60, '#7a1e24');
      pxr(x - 28, y - 104, 56, 10, '#b8943a');
      pxr(x - 34, y - 40, 10, 26, '#5a3a2a');
      pxr(x + 24, y - 40, 10, 26, '#5a3a2a');
      pxr(x - 24, y - 34, 48, 10, '#7a1e24');
      pxr(x - 6, y - 112, 12, 10, '#d9b45a');
      lights.push([x, y - 50, 200, 'rgba(255,90,70,.3)']);
      return 1
    }
    case 'carpet': {
      ctx.fillStyle = '#5a161c';
      ctx.fillRect(x - 40, y, 80, o.len);
      ctx.fillStyle = '#b8943a';
      ctx.fillRect(x - 40, y, 4, o.len);
      ctx.fillRect(x + 36, y, 4, o.len);
      return 1
    }
    case 'tile2': {
      ctx.fillStyle = 'rgba(30,24,20,.5)';
      for (let i = 0; i < 5; i++) ctx.fillRect(x + Math.cos(o.a + i) * 20 * s - 10, y + Math.sin(o.a * 2 + i) * 12 * s - 6, 18, 12);
      return 1
    }
    case 'brazier2': {
      shadow(x, y, 16);
      pxr(x - 3, y - 26, 6, 26, '#3a3a40');
      ctx.fillStyle = '#4a4a52';
      ctx.beginPath();
      ctx.moveTo(x - 16, y - 34);
      ctx.lineTo(x + 16, y - 34);
      ctx.lineTo(x + 10, y - 24);
      ctx.lineTo(x - 10, y - 24);
      ctx.fill();
      const f = Math.sin(T * 12 + o.a) * 3;
      ctx.fillStyle = '#ff8a2a';
      ctx.beginPath();
      ctx.moveTo(x - 12, y - 34);
      ctx.quadraticCurveTo(x, y - 62 - f, x + 12, y - 34);
      ctx.fill();
      ctx.fillStyle = '#ffd06a';
      ctx.beginPath();
      ctx.moveTo(x - 6, y - 34);
      ctx.quadraticCurveTo(x, y - 50 - f, x + 6, y - 34);
      ctx.fill();
      lights.push([x, y - 40, 240, 'rgba(255,150,70,.5)']);
      return 1
    }
  }
  return 0
}

function drawDecor4(o, lights) {
  const {
    x,
    y,
    s
  } = o;
  switch (o.k) {
    case 'bpillar': {
      shadow(x, y + 4, 22 * s);
      pxr(x - 18 * s, y - 10, 36 * s, 14, '#2a1e1c');
      pxr(x - 13 * s, y - 96 * s, 26 * s, 88 * s, '#3e2e2a');
      pxr(x - 13 * s, y - 96 * s, 7 * s, 88 * s, '#54403a');
      ctx.fillStyle = '#3e2e2a';
      ctx.beginPath();
      ctx.moveTo(x - 13 * s, y - 96 * s);
      ctx.lineTo(x - 6 * s, y - 108 * s);
      ctx.lineTo(x + 2 * s, y - 99 * s);
      ctx.lineTo(x + 13 * s, y - 112 * s);
      ctx.lineTo(x + 13 * s, y - 96 * s);
      ctx.fill();
      pxr(x - 10 * s, y - 84 * s, 20 * s, 40 * s, '#7a1e18');
      ctx.fillStyle = '#7a1e18';
      ctx.beginPath();
      ctx.moveTo(x - 10 * s, y - 44 * s);
      ctx.lineTo(x - 4 * s, y - 36 * s);
      ctx.lineTo(x, y - 44 * s);
      ctx.lineTo(x + 5 * s, y - 34 * s);
      ctx.lineTo(x + 10 * s, y - 44 * s);
      ctx.fill();
      circ(x, y - 66 * s, 5 * s, '#e0a040');
      pxr(x - 1 * s, y - 40, 2, 30, 'rgba(255,120,40,.6)');
      lights.push([x, y - 40, 90, 'rgba(255,110,40,.25)']);
      return 1
    }
    case 'grate': {
      const pu = .7 + Math.sin(T * 3 + o.a) * .2;
      ctx.fillStyle = '#1a1214';
      ctx.fillRect(x - 26, y - 14, 52, 28);
      ctx.fillStyle = `rgba(255,${100+pu*60|0},30,${pu})`;
      for (let i = 0; i < 5; i++) ctx.fillRect(x - 22 + i * 10, y - 10, 6, 20);
      ctx.strokeStyle = '#3a2a26';
      ctx.lineWidth = 3;
      ctx.strokeRect(x - 26, y - 14, 52, 28);
      const f = Math.sin(T * 9 + o.a) * 6;
      ctx.fillStyle = 'rgba(255,140,40,.75)';
      ctx.beginPath();
      ctx.moveTo(x - 14, y);
      ctx.quadraticCurveTo(x - 4, y - 60 - f, x + 2, y - 80 - f);
      ctx.quadraticCurveTo(x + 10, y - 40, x + 14, y);
      ctx.fill();
      ctx.fillStyle = 'rgba(255,220,120,.8)';
      ctx.beginPath();
      ctx.moveTo(x - 6, y);
      ctx.quadraticCurveTo(x, y - 36 - f, x + 3, y - 46 - f);
      ctx.quadraticCurveTo(x + 6, y - 20, x + 6, y);
      ctx.fill();
      lights.push([x, y - 30, 200, 'rgba(255,120,40,.5)']);
      return 1
    }
    case 'fence': {
      const w = o.w || 90;
      ctx.strokeStyle = '#241a1a';
      ctx.lineWidth = 3;
      ctx.beginPath();
      ctx.moveTo(x - w / 2, y - 26);
      ctx.lineTo(x + w / 2, y - 26);
      ctx.moveTo(x - w / 2, y - 12);
      ctx.lineTo(x + w / 2, y - 12);
      ctx.stroke();
      ctx.fillStyle = '#241a1a';
      for (let i = -w / 2; i <= w / 2; i += 10) {
        ctx.fillRect(x + i - 1.5, y - 36, 3, 36);
        ctx.beginPath();
        ctx.moveTo(x + i - 3, y - 36);
        ctx.lineTo(x + i, y - 43);
        ctx.lineTo(x + i + 3, y - 36);
        ctx.fill()
      }
      return 1
    }
    case 'cinder':
      for (let i = 0; i < 6; i++) {
        const a = o.a + i * 1.1,
          bx = x + Math.cos(a) * 16 * s,
          by = y + Math.sin(a) * 8 * s,
          pu = .5 + Math.sin(T * 4 + i + o.a) * .3;
        circ(bx, by, 5 * s, '#2a1c18');
        circ(bx, by - 1, 2.5 * s, `rgba(255,${90+pu*80|0},30,${pu})`)
      }
      lights.push([x, y, 70, 'rgba(255,100,30,.25)']);
      return 1;
    case 'rune': {
      const pu = .45 + Math.sin(T * 1.6) * .15;
      ctx.save();
      ctx.strokeStyle = `rgba(255,110,40,${pu})`;
      ctx.lineWidth = 4;
      ctx.beginPath();
      ctx.ellipse(x, y, o.r, o.r * .8, 0, 0, 6.3);
      ctx.stroke();
      ctx.lineWidth = 2;
      ctx.beginPath();
      ctx.ellipse(x, y, o.r * .55, o.r * .44, 0, 0, 6.3);
      ctx.stroke();
      for (let i = 0; i < 8; i++) {
        const a = i * .785 + T * .1;
        ctx.beginPath();
        ctx.moveTo(x + Math.cos(a) * o.r * .55, y + Math.sin(a) * o.r * .44);
        ctx.lineTo(x + Math.cos(a + .4) * o.r, y + Math.sin(a + .4) * o.r * .8);
        ctx.stroke()
      }
      ctx.restore();
      lights.push([x, y, o.r * .8, 'rgba(255,90,30,.22)']);
      return 1
    }
  }
  return 0
}

function drawDecor5(o, lights) {
  const {
    x,
    y,
    s
  } = o;
  switch (o.k) {
    case 'fpillar': {
      ctx.save();
      ctx.translate(x, y);
      ctx.rotate(o.a * .3 - .15);
      ctx.fillStyle = 'rgba(60,36,16,.25)';
      ctx.beginPath();
      ctx.ellipse(0, 9 * s, 50 * s, 7 * s, 0, 0, 6.3);
      ctx.fill();
      pxr(-46 * s, -12 * s, 92 * s, 20 * s, '#c8a070');
      pxr(-46 * s, -12 * s, 92 * s, 6 * s, '#e0bc88');
      for (let i = -40; i < 40; i += 16) pxr(i * s, -12 * s, 2, 20 * s, '#a07c50');
      ctx.fillStyle = '#b88e5e';
      ctx.beginPath();
      ctx.ellipse(46 * s, -2 * s, 7 * s, 10 * s, 0, 0, 6.3);
      ctx.fill();
      ctx.restore();
      return 1
    }
    case 'urn':
      shadow(x, y + 2, 10);
      ctx.fillStyle = '#a8683a';
      ctx.beginPath();
      ctx.ellipse(x, y - 12, 11, 14, 0, 0, 6.3);
      ctx.fill();
      pxr(x - 6, y - 28, 12, 5, '#8a5430');
      pxr(x - 11, y - 14, 22, 3, '#e0b070');
      return 1;
    case 'sglyph': {
      const pu = .35 + Math.sin(T * 1.8 + o.a) * .18;
      ctx.save();
      ctx.strokeStyle = `rgba(127,220,255,${pu})`;
      ctx.lineWidth = 2;
      ctx.translate(x, y);
      ctx.scale(1, .62);
      for (let i = 0; i < 3; i++) {
        ctx.beginPath();
        ctx.arc(0, 0, 14 + i * 12, o.a + i, o.a + i + 4.2);
        ctx.stroke()
      }
      ctx.beginPath();
      ctx.moveTo(-40, 0);
      ctx.quadraticCurveTo(0, -30, 40, 0);
      ctx.quadraticCurveTo(0, 30, -40, 0);
      ctx.stroke();
      ctx.restore();
      lights.push([x, y, 70, 'rgba(127,220,255,.22)']);
      return 1
    }
    case 'sbanner': {
      shadow(x, y + 4, 20 * s);
      pxr(x - 15 * s, y - 8, 30 * s, 12, '#b08458');
      pxr(x - 11 * s, y - 110 * s, 22 * s, 104 * s, '#d8b07c');
      pxr(x - 11 * s, y - 110 * s, 6 * s, 104 * s, '#ecc896');
      pxr(x - 14 * s, y - 118 * s, 28 * s, 10 * s, '#c09466');
      pxr(x - 8 * s, y - 96 * s, 16 * s, 46 * s, '#8a2a22');
      circ(x, y - 78 * s, 4 * s, '#f0c050');
      return 1
    }
    case 'skull':
      pxr(x - 8, y - 12, 16, 12, '#e8dcc0');
      pxr(x - 5, y - 8, 3, 3, '#3a2a1a');
      pxr(x + 2, y - 8, 3, 3, '#3a2a1a');
      pxr(x - 5, y - 1, 10, 3, '#d0c4a8');
      return 1;
  }
  return 0
}

function drawDecor6(o, lights) {
  const {
    x,
    y,
    s
  } = o;
  switch (o.k) {
    case 'ispike':
      for (let i = 0; i < 4; i++) {
        const ox = x + (i - 1.5) * 9 * s,
          h = (14 + ((i * 11) % 13)) * s;
        ctx.fillStyle = i % 2 ? '#bfe8ff' : '#7fc8f0';
        ctx.beginPath();
        ctx.moveTo(ox - 5 * s, y);
        ctx.lineTo(ox + (i - 1.5) * 1.5, y - h);
        ctx.lineTo(ox + 5 * s, y);
        ctx.fill();
        ctx.fillStyle = 'rgba(255,255,255,.6)';
        ctx.beginPath();
        ctx.moveTo(ox - 1, y - 2);
        ctx.lineTo(ox + (i - 1.5) * 1.5, y - h + 3);
        ctx.lineTo(ox + 1.5, y - 2);
        ctx.fill()
      }
      lights.push([x, y - 10, 70, 'rgba(140,210,255,.25)']);
      return 1;
    case 'icic': {
      shadow(x, y + 3, 20 * s);
      ctx.fillStyle = '#6fb4e0';
      ctx.beginPath();
      ctx.moveTo(x - 16 * s, y);
      ctx.lineTo(x - 4 * s, y - 80 * s);
      ctx.lineTo(x + 3 * s, y - 96 * s);
      ctx.lineTo(x + 14 * s, y);
      ctx.fill();
      ctx.fillStyle = '#bfe8ff';
      ctx.beginPath();
      ctx.moveTo(x - 6 * s, y);
      ctx.lineTo(x - 1 * s, y - 82 * s);
      ctx.lineTo(x + 3 * s, y - 96 * s);
      ctx.lineTo(x + 2 * s, y);
      ctx.fill();
      ctx.fillStyle = '#e8f6ff';
      pxr(x - 16 * s, y - 6, 30 * s, 6, '#e8f6ff');
      return 1
    }
    case 'irune': {
      shadow(x, y + 4, 22 * s);
      pxr(x - 15 * s, y - 70 * s, 30 * s, 72 * s, '#4a5262');
      pxr(x - 15 * s, y - 70 * s, 8 * s, 72 * s, '#5e687a');
      pxr(x - 17 * s, y - 74 * s, 34 * s, 8 * s, '#e8f2fa');
      const pu = .5 + Math.sin(T * 2 + o.a) * .3;
      ctx.strokeStyle = `rgba(120,230,255,${pu+.2})`;
      ctx.lineWidth = 2.5;
      ctx.beginPath();
      ctx.moveTo(x - 6 * s, y - 58 * s);
      ctx.lineTo(x + 5 * s, y - 48 * s);
      ctx.lineTo(x - 5 * s, y - 36 * s);
      ctx.lineTo(x + 6 * s, y - 22 * s);
      ctx.moveTo(x - 2 * s, y - 60 * s);
      ctx.lineTo(x - 2 * s, y - 14 * s);
      ctx.stroke();
      lights.push([x, y - 40 * s, 110, `rgba(100,220,255,${pu*.5})`]);
      return 1
    }
    case 'srock':
      shadow(x, y + 3, 20 * s);
      ctx.fillStyle = '#4e5868';
      ctx.beginPath();
      ctx.ellipse(x, y - 8 * s, 20 * s, 13 * s, 0, 0, 6.3);
      ctx.fill();
      ctx.fillStyle = '#eef6fc';
      ctx.beginPath();
      ctx.ellipse(x - 2 * s, y - 15 * s, 15 * s, 7 * s, 0, 0, 6.3);
      ctx.fill();
      return 1;
  }
  return 0
}

function drawHazFloor(lights) {
  for (const h of S.hearths || []) {
    shadow(h.x, h.y + 4, 40);
    for (let k = 0; k < 10; k++) {
      const a = k * .628;
      circ(h.x + Math.cos(a) * 44, h.y + Math.sin(a) * 44 * .5, 9, k % 2 ? '#7a8494' : '#5e6878')
    }
    ctx.save();
    ctx.translate(h.x, h.y);
    ctx.scale(1, .5);
    ctx.strokeStyle = 'rgba(140,220,255,' + (.25 + Math.sin(T * 2) * .1) + ')';
    ctx.lineWidth = 3;
    ctx.beginPath();
    ctx.arc(0, 0, 62, 0, 6.3);
    ctx.stroke();
    ctx.restore();
    if (h.lit) {
      ctx.save();
      ctx.translate(h.x, h.y);
      ctx.scale(1, .5);
      ctx.fillStyle = 'rgba(255,150,60,.08)';
      ctx.beginPath();
      ctx.arc(0, 0, 200, 0, 6.3);
      ctx.fill();
      ctx.restore();
      pxr(h.x - 18, h.y - 6, 36, 8, '#5a3a22');
      for (let i = 0; i < 3; i++) {
        const f = Math.sin(T * 12 + i * 2) * 4;
        ctx.fillStyle = i === 1 ? '#ffe08a' : '#ff7a2a';
        ctx.beginPath();
        ctx.moveTo(h.x - 12 + i * 12 - 8, h.y - 4);
        ctx.quadraticCurveTo(h.x - 12 + i * 12, h.y - 34 - f - (i === 1 ? 10 : 0), h.x - 12 + i * 12 + 8, h.y - 4);
        ctx.fill()
      }
      lights.push([h.x, h.y - 14, 230, 'rgba(255,140,50,.55)']);
      if (Math.random() < .4) fx.push({
        k: 'p',
        x: h.x + R(-10, 10),
        y: h.y - 20,
        vx: R(-15, 15),
        vy: R(-90, -50),
        life: .6,
        ml: .6,
        col: '#ffb347',
        s: R(1.5, 3)
      })
    } else {
      pxr(h.x - 16, h.y - 5, 32, 7, '#4a3a2e');
      pxr(h.x - 10, h.y - 9, 20, 5, '#5a4636');
      if (h.lock) {
        ctx.save();
        ctx.translate(h.x, h.y);
        ctx.scale(1, .5);
        ctx.fillStyle = 'rgba(200,235,255,.55)';
        ctx.beginPath();
        ctx.arc(0, 0, 52, 0, 6.3);
        ctx.fill();
        ctx.restore()
      }
      if (h.ember) {
        const pu = .5 + Math.sin(T * 5) * .3;
        circ(h.x, h.y - 8, 5, 'rgba(255,140,60,' + pu + ')')
      }
    }
  }
  for (const h of S.haz || []) {
    const {
      x,
      y,
      r
    } = h;
    if (h.k === 'web') {
      ctx.save();
      ctx.translate(x, y);
      ctx.scale(1, .8);
      ctx.fillStyle = 'rgba(220,220,230,.06)';
      ctx.beginPath();
      ctx.arc(0, 0, r, 0, 6.3);
      ctx.fill();
      ctx.strokeStyle = 'rgba(230,230,240,.45)';
      ctx.lineWidth = 1.5;
      for (let i = 0; i < 8; i++) {
        const a = h.a + i * .785;
        ctx.beginPath();
        ctx.moveTo(0, 0);
        ctx.lineTo(Math.cos(a) * r, Math.sin(a) * r);
        ctx.stroke()
      }
      for (let k = 1; k <= 4; k++) {
        ctx.beginPath();
        for (let i = 0; i <= 8; i++) {
          const a = h.a + i * .785,
            rr = r * k / 4.3;
          i ? ctx.lineTo(Math.cos(a) * rr, Math.sin(a) * rr) : ctx.moveTo(Math.cos(a) * rr, Math.sin(a) * rr)
        }
        ctx.stroke()
      }
      ctx.restore()
    } else if (h.k === 'lava') {
      ctx.save();
      ctx.translate(x, y);
      ctx.scale(1, .8);
      const g = ctx.createRadialGradient(0, 0, 0, 0, 0, r);
      g.addColorStop(0, '#ffd27a');
      g.addColorStop(.45, '#ff6a1a');
      g.addColorStop(.85, '#a81e0a');
      g.addColorStop(1, 'rgba(60,10,6,.9)');
      ctx.fillStyle = g;
      ctx.beginPath();
      for (let i = 0; i <= 20; i++) {
        const a = i * .314,
          rr = r * (.9 + .1 * Math.sin(a * 3 + h.a));
        i ? ctx.lineTo(Math.cos(a) * rr, Math.sin(a) * rr) : ctx.moveTo(Math.cos(a) * rr, Math.sin(a) * rr)
      }
      ctx.fill();
      for (let i = 0; i < 3; i++) {
        const t = (T * .8 + i / 3 + h.a) % 1;
        ctx.fillStyle = 'rgba(255,230,150,' + (1 - t) + ')';
        circ(Math.cos(i * 2 + h.a) * r * .4, Math.sin(i * 2 + h.a) * r * .4, 3 + t * 7, ctx.fillStyle)
      }
      ctx.restore();
      lights.push([x, y, r * 1.6, 'rgba(255,110,40,.5)'])
    } else if (h.k === 'bars') {
      const up = h.arm ? 0 : Math.max(0, 1 - Math.max(0, T - h.ft - 1) / 0.4);
      ctx.fillStyle = '#2a2a30';
      ctx.fillRect(x - 30, y - 14, 60, 28);
      ctx.strokeStyle = '#55555e';
      ctx.lineWidth = 2;
      for (let i = -24; i <= 24; i += 8) {
        ctx.beginPath();
        ctx.moveTo(x + i, y - 12);
        ctx.lineTo(x + i, y + 12);
        ctx.stroke()
      }
      if (up > 0) {
        const H = 60 * Math.min(1, up * 3);
        for (let i = -28; i <= 28; i += 8) {
          pxr(x + i - 2, y + 10 - H, 4, H, '#8a8a96');
          pxr(x + i - 2, y + 10 - H, 4, 4, '#c0c0cc')
        }
        pxr(x - 30, y + 6 - H, 60, 5, '#6a6a74')
      }
    } else if (h.k === 'mimic' && !h.used) {
      shadow(x, y + 4, 24);
      pxr(x - 22, y - 26, 44, 28, '#6a4424');
      pxr(x - 24, y - 34, 48, 12, '#8a5a2e');
      pxr(x - 24, y - 24, 48, 3, '#c9a24a');
      pxr(x - 4, y - 26, 8, 8, '#f2c14e');
      pxr(x - 22, y - 2, 44, 3, '#4a2e18');
      if (Math.sin(T * 1.3 + x) > .97) pxr(x - 18, y - 24, 36, 2, '#ffeedd')
    }
  }
}

function miniField(ox, oy, sc) {
  const f = S.fog,
    m = S.fm;
  if (!m.mini) {
    const cv = document.createElement('canvas');
    cv.width = f.w;
    cv.height = f.h;
    m.mini = cv;
    m.mg = cv.getContext('2d');
    m.mim = m.mg.createImageData(f.w, f.h);
    m.mt = 0
  }
  if (T - m.mt > .5 || !m.mt) {
    m.mt = T;
    const D = m.mim.data,
      r = FOGC / FC;
    for (let j = 0; j < f.h; j++)
      for (let i = 0; i < f.w; i++) {
        const k = j * f.w + i,
          o = k * 4;
        if (!f.seen[k]) {
          D[o + 3] = 0;
          continue
        }
        const w = fmAt(m, Math.floor(i * r + r / 2), Math.floor(j * r + r / 2));
        D[o] = w ? 92 : 34;
        D[o + 1] = w ? 78 : 28;
        D[o + 2] = w ? 60 : 26;
        D[o + 3] = 255
      }
    m.mg.putImageData(m.mim, 0, 0)
  }
  mc.imageSmoothingEnabled = false;
  mc.drawImage(m.mini, ox + m.x0 * sc, oy + m.y0 * sc, f.w * FOGC * sc, f.h * FOGC * sc);
  for (const q of S.rooms)
    if (q.boss && fogSeen(q.cx, q.cy)) {
      mc.fillStyle = '#ff3a2a';
      mc.fillRect(ox + q.cx * sc - 4, oy + q.cy * sc - 4, 8, 8)
    }
}

function drawBigMap() {
  const o = $('#bigmap');
  if (!o || o.hidden) return;
  const cv = $('#bmc'),
    W2 = Math.min(innerWidth * .92, 1400),
    H2 = Math.min(innerHeight * .82, 900);
  cv.width = W2 * DPR;
  cv.height = H2 * DPR;
  cv.style.width = W2 + 'px';
  cv.style.height = H2 + 'px';
  const g = cv.getContext('2d');
  g.setTransform(DPR, 0, 0, DPR, 0, 0);
  g.clearRect(0, 0, W2, H2);
  const b = S.bounds,
    sc = Math.min((W2 - 30) / (b.x1 - b.x0), (H2 - 30) / (b.y1 - b.y0)),
    ox = (W2 - (b.x1 - b.x0) * sc) / 2 - b.x0 * sc,
    oy = (H2 - (b.y1 - b.y0) * sc) / 2 - b.y0 * sc,
    X = x => ox + x * sc,
    Y = y => oy + y * sc;
  if (S.fog) {
    const m = S.fm;
    if (!m.mini) miniField(0, 0, 1);
    g.imageSmoothingEnabled = false;
    g.drawImage(m.mini, X(m.x0), Y(m.y0), S.fog.w * FOGC * sc, S.fog.h * FOGC * sc)
  }
  const left = S.rooms.filter(r => !r.boss && !r.camp && !r.safe && !r.entered);
  g.textAlign = 'center';
  g.font = '800 13px "Noto Sans KR",sans-serif';

  for (const r of S.rooms) {
    if (r.camp && fogSeen(r.cx, r.cy)) {
      g.fillStyle = '#f2c14e';
      g.fillRect(X(r.cx) - 5, Y(r.cy) - 5, 10, 10);
      g.fillText('대장간', X(r.cx), Y(r.cy) - 10)
    }
    if (r.boss && fogSeen(r.cx, r.cy)) {
      g.fillStyle = '#ff3a2a';
      g.fillRect(X(r.cx) - 6, Y(r.cy) - 6, 12, 12);
      g.fillText('보스', X(r.cx), Y(r.cy) - 12)
    }
    if (r.midb && fogSeen(r.cx, r.cy)) {
      g.fillStyle = '#ff9a4a';
      g.beginPath();
      g.arc(X(r.cx), Y(r.cy), 6, 0, 6.3);
      g.fill()
    }
  }
  for (const a of S.altars || [])
    if (!a.used && fogSeen(a.x, a.y)) {
      g.fillStyle = a.sk ? '#8fe3ff' : '#cdb4ff';
      g.fillRect(X(a.x) - 4, Y(a.y) - 4, 8, 8)
    }
  for (const m of mercs)
    if (!m.dead) {
      g.fillStyle = '#8fe3ff';
      g.beginPath();
      g.arc(X(m.x), Y(m.y), 4, 0, 6.3);
      g.fill()
    }
  if (MP.on)
    for (const q of MP.peers.values())
      if (q.inG && q.sc === S.key) {
        g.fillStyle = '#8fe3ff';
        g.beginPath();
        g.arc(X(q.x), Y(q.y), 5, 0, 6.3);
        g.fill()
      }
  if (P) {
    g.fillStyle = '#fff';
    g.beginPath();
    g.arc(X(P.x), Y(P.y), 6, 0, 6.3);
    g.fill();
    g.strokeStyle = '#000';
    g.lineWidth = 2;
    g.stroke()
  }
  $('#bmt').textContent = ACTS[S.key] ? ACTS[S.key].n : '';
  requestAnimationFrame(drawBigMap)
}
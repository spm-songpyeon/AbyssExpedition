// 심연의 원정대 웹판 — 영웅 스킬·패시브·빌드·평타·소환수 코드 발췌 (reference/web/index.html 에서 자동 추출)
// 이식 기준 자료예요. 실행용이 아니에요.

const BRANCH = {
  trk: [
    ['skill', '사냥꾼의 기술', '스킬 빌드 · 지금 구성 그대로: 관통 사격과 강화 관통 사격(집중 사격) 중심'],
    ['shot', '속사 궁수', '평타 빌드 · W가 구르기로, R이 집중 사격(6초간 기본 공격에 공격력 35% 추가타)으로 바뀝니다. 패시브: 치명타 확률 +15%, 치명타 피해 +7.5%']
  ],
  gun: [
    ['cannon', '핸드 캐논', '강타 빌드 · 두 권총을 합쳐 한 번에 크게 쏩니다: 공격 속도 -45%, 기본 공격 피해 +130%, 맞은 자리에 작은 폭발(반경 70)'],
    ['twin', '쌍발 사격', '연타 빌드 · 기본 공격이 두 번 적중합니다 (각 60% 피해, 적중 시 효과도 두 번)']
  ],
  pal: [
    ['hammer', '마법 망치', '마법 빌드 · 프레일이 마법 망치로 바뀝니다: 기본 공격이 마법 피해, Q가 관통 망치 투척, 도발에 피해와 보호막, 심판이 지속 피해 장판'],
    ['guard', '수호 서약', '탱커 빌드 · 최대 체력 +20%, 방어력 +20. 도발이 짧고 자주(재사용 4초), 방패 돌진이 파티원에게 보호막']
  ],
  bard: [
    ['dis', '불협화음', '공격 빌드 · 선율·화음·대합창이 버프 대신 주변(반경 260) 적에게 마법 피해를 줍니다'],
    ['harm', '조화', '지원 빌드 · 버프·보호막 효과 +50%, 선율 지속 +2초. E가 6초간 아군 공격에 둔화를 부여하는 선율로 바뀝니다']
  ],
  nec: [
    ['magic', '어둠불꽃 횃불', '마법 빌드 · Q가 유도 화염구 3발로 바뀌고, 부패의 손길을 쓸 때도 화염구가 함께 나갑니다'],
    ['summon', '망자의 숨결', '소환 빌드 · W가 자신·주변 아군·소환물의 체력 전체 회복으로 바뀝니다']
  ],
  sni: [
    ['flag', '지휘관의 깃발', '소환 빌드 · Q가 포격기 설치로 바뀝니다 (주문력 기반 연사 · 최대 1대 · 10초 · 무적)'],
    ['rifle', '정밀 총열', '저격 빌드 · 치명타 피해 +30%, 정조준 사격 피해 +15%']
  ]
};

const TRK_SHOT = [null, {
  n: '구르기',
  d: '구르는 동안 무적이며 적이 노리지 못합니다. 3초 안에 하는 다음 기본 공격 1번에 화살이 1발 더 나갑니다 (60% 피해)',
  cd: 8,
  mp: 25
}, null, {
  n: '집중 사격',
  d: '6초 동안 기본 공격에 공격력 35% 추가타',
  cd: 30,
  mp: 40
}];

const PALK = {
  guard: [{
    n: '프레일 강타',
    d: '전방(반경 130)을 내려쳐 마법 피해와 1초 기절',
    cd: 7,
    mp: 30,
    b: .2,
    sc: .5,
    st: 'ap',
    m: 1
  }, {
    n: '도발의 함성',
    d: '주변(반경 154) 적을 2초간 도발하고, 받는 피해 30% 감소',
    cd: 7,
    mp: 25
  }, {
    n: '방패 돌진',
    d: '돌진하며 경로의 적에게 피해와 0.8초 기절. 자신을 제외한 파티원(용병 포함)에게 성기사 최대 체력 15%만큼 보호막',
    cd: 10,
    mp: 35,
    b: .3,
    sc: .8,
    st: 'ap',
    m: 1
  }, {
    n: '신성한 심판',
    d: '주변(반경 220)에 큰 피해와 1.5초 기절, 자신과 주변 아군 체력 15% 회복',
    cd: 45,
    mp: 100,
    b: 1.1,
    sc: 1.2,
    st: 'ap',
    m: 1
  }],
  hammer: [{
    n: '마법 망치 투척',
    d: '꿰뚫는 마법 망치를 던져 마법 피해와 짧은 기절',
    cd: 6,
    mp: 30,
    b: .4,
    sc: 1,
    st: 'ap',
    m: 1
  }, {
    n: '도발의 함성',
    d: '주변(반경 280) 적에게 마법 피해를 주고 3초간 도발, 최대 체력 15% 보호막',
    cd: 12,
    mp: 40,
    b: .2,
    sc: .6,
    st: 'ap',
    m: 1
  }, {
    n: '방패 돌진',
    d: '돌진하며 경로의 적에게 피해와 0.8초 기절, 최대 체력 7% 보호막',
    cd: 10,
    mp: 35,
    b: .3,
    sc: .8,
    st: 'ap',
    m: 1
  }, {
    n: '신성한 심판',
    d: '주변(반경 220)에 큰 마법 피해 후 4초간 빛의 장판이 남아 지속 피해, 자신과 주변 아군 체력 15% 회복 (기절 없음)',
    cd: 45,
    mp: 100,
    b: 1.1,
    sc: 1.2,
    st: 'ap',
    m: 1
  }]
};

const SNI_FLAG = {
  n: '지휘관의 깃발',
  d: '포격기를 설치합니다 (주문력 기반 연사 · 최대 1대 · 10초 · 무적)',
  cd: 4,
  mp: 30
};

const NEC_TORCH = {
    n: '어둠불꽃 횃불',
    d: '가까운 적에게 유도 화염구 3발 (마법 피해). 부패의 손길을 쓸 때도 함께 나갑니다',
    cd: 2.5,
    mp: 30,
    b: 34,
    sc: .5,
    st: 'ap',
    m: 1,
    hits: 3
  },
  NEC_BREATH = {
    n: '망자의 숨결',
    d: '자신과 주변 아군, 소환물의 체력을 모두 회복합니다',
    cd: 24,
    mp: 70,
    heal: 1
  };

// (없음) const NEC_BREATH=

const BARD_SLOW = {
  n: '느림의 선율',
  d: '6초 동안 자신과 근처 아군(용병·소환수 포함)이 피해를 줄 때마다 적을 1초간 30% 둔화',
  cd: 10,
  mp: 35
};

const SKD = i => {
  if (P && P.h === 'trk' && G.nbr === 'shot' && TRK_SHOT[i]) return TRK_SHOT[i];
  if (P && P.h === 'bard' && i === 2 && G.nbr === 'harm') return BARD_SLOW;
  if (P && P.h === 'pal' && i < 4) return PALK[G.nbr === 'hammer' ? 'hammer' : 'guard'][i];
  if (P && P.h === 'sni' && i === 0 && G.nbr === 'flag') return SNI_FLAG;
  if (P && P.h === 'nec') {
    if (i === 0 && G.nbr === 'magic') return NEC_TORCH;
    if (i === 1 && G.nbr === 'summon') return NEC_BREATH
  }
  return HEROES[P.h].sk[i]
};

const mpc = i => P && P.h === 'trk' && i === 1 && P.buff && P.buff.focus > 0 ? 0 : Math.round(SKD(i).mp * (1 - .03 * upR('mana'))),
  skL = i => (G.skl || [])[i] || 0,
  skS = i => (G.sks || [])[i] || 0,
  SKSV = [0, .03, .06, .1],
  skX = i => 0,
  modR = (h, i) => 0;

const skCd2 = i => {
  if (P.h === 'trk' && i === 1 && P.buff.focus > 0) return SKD(1).cd * .05;
  let c = SKD(i).cd * (1 - P.st.ha) * Math.max(.6, 1 - .08 * augX(i));
  if (P.h === 'pri') {
    if (i === 0) c *= 1 - coreV('c_pri');
    if (i === 3 && has('r_fast')) c *= aV('r_fast', [.65, .55, .45])
  }
  c = Math.max(.5, c - skS(i) * (i === 3 ? 1 : .5));
  return c
};

const SKB = 1.15,
  skD = i => {
    const k = SKD(i);
    return (k.b + k.sc * P.st[k.st]) * (1 + P.st.skd) * (1 + .2 * augX(i)) * (1 + ((G.salt && G.salt.sk) ? G.salt.sk[i] || 0 : 0)) * SKB
  };

const PHYS = {
    glad: 1,
    trk: 1,
    sni: 1,
    barb: 1,
    gun: 1,
    pal: 1
  },
  castSpd = () => (coldMap() ? .85 : 1) * (P && P.buff && P.buff.bsong > 0 ? 1 + (P.bsV || .25) * .8 : 1) * (P ? Math.min(2, PHYS[P.h] ? 1 + Math.max(0, P.st.as || 0) : 1 + (P.st.cs || 0)) : 1);

const AUGV = {
  gl_aoe: ['확률', '15%', '20%', '25%'],
  gl_wave: ['확률', '15%', '20%', '25%'],
  gl_qls: ['회복', '3%', '4%', '5%'],
  gl_qr: ['범위', '+15%', '+30%', '+45%'],
  gl_qd: ['피해', '+15%', '+17%', '+20%'],
  gl_wd: ['지속', '+1초', '+1.5초', '+2초'],
  gl_wcd: ['재사용 대기', '-1초', '-2초', '-3초'],
  gl_ea: ['반경', '+20%', '+40%', '+60%'],
  gl_rw: ['선딜레이', '-20%', '-35%', '-50%'],
  pl_qs: ['보호막', '10', '15', '20'],
  pl_qar: ['방어력 감소', '5', '10', '15'],
  pl_wdr: ['피해 감소', '35%', '40%', '45%'],
  pl_ws: ['보호막', '4', '7', '10'],
  pl_ec: ['보호막', '18%', '21%', '24%'],
  pl_rr: ['반경', '+15%', '+30%', '+45%'],
  pl_rh: ['회복', '20%', '25%', '30%'],
  br_as: ['확률', '30%', '35%', '40%'],
  br_wcd: ['쿨감', '-0.33초', '-0.66초', '-1초'],
  br_p1: ['배율', '×1.25', '×1.5', '×1.75'],
  br_pad: ['최대 공격력', '+10%', '+15%', '+20%'],
  br_qls: ['회복', '10%', '15%', '20%'],
  br_qst: ['기절', '0.5초', '0.75초', '1초'],
  br_wd: ['지속', '+1초', '+1.5초', '+2초'],
  br_wad: ['공격력', '+10%', '+15%', '+20%'],
  br_waoe: ['반경 · 피해', '100 · 20%', '120 · 25%', '140 · 30%'],
  br_ea: ['범위', '+20%', '+40%', '+60%'],
  br_er: ['여진 피해', '60%', '80%', '100%'],
  br_rd: ['지속', '+1초', '+2초', '+3초'],
  tr_pierce: ['관통 피해', '50%', '70%', '90%'],
  tr_as: ['공격 속도', '+20%', '+30%', '+40%'],
  tr_qsl: ['둔화', '20%', '30%', '40%'],
  tr_qas: ['공격 속도', '+15%', '+25%', '+35%'],
  tr_qar: ['방어력 감소', '4', '7', '10'],
  tr_wd: ['추가 화살', '80%', '100%', '120%'],
  tr_wcd: ['재사용 대기', '-1초', '-1.5초', '-2초'],
  tr_ez: ['장판 피해', '20%/초', '30%/초', '40%/초'],
  tr_ed: ['피해', '+20%', '+40%', '+60%'],
  tr_rm: ['추가 화살 · 피해', '1발 · 30%', '2발 · 40%', '3발 · 50%'],
  tr_rp: ['공속 · 공격력', '+10% · +1+3%', '+15% · +2+6%', '+20% · +3+9%'],
  sn_rng: ['사거리', '+40', '+80', '+120'],
  sn_p1: ['구간 보너스', '+5%p', '+10%p', '+15%p'],
  sn_qcr: ['치명타 확률', '+10%', '+20%', '+30%'],
  sn_qcd: ['치명타 피해', '+20%', '+40%', '+60%'],
  sn_qcool: ['재사용 대기', '-1초', '-1.5초', '-2초'],
  sn_wd: ['지속', '+0.5초', '+0.75초', '+1초'],
  sn_wcd: ['재사용 대기', '-1초', '-2초', '-3초'],
  sn_ea: ['범위', '+20%', '+40%', '+60%'],
  sn_ech: ['충전', '+1', '+2', '+3'],
  sn_rp: ['패시브 배율', '1.7배', '1.9배', '2.1배'],
  sn_rq: ['Q 피해', '×1.2', '×1.4', '×1.6'],
  sn_rd: ['지속', '+1초', '+2초', '+3초'],
  r_multi: ['추가 화살 · 피해', '1발 · 20%', '2발 · 30%', '3발 · 40%'],
  r_power: ['공격력', '+1 · +3%', '+2 · +6%', '+3 · +9%'],
  w_quick: ['재사용 대기', '-2초', '-3초', '-4초'],
  q_splash: ['범위 · 피해', '50 · 30%', '75 · 35%', '100 · 40%'],
  w_ambush: ['피해', '+50%', '+75%', '+100%'],
  q_bleed: ['출혈 피해', '60%', '90%', '120%'],
  w_roar: ['기절', '1초', '1.4초', '1.8초'],
  e_quake: ['기절', '1초', '1.4초', '1.8초'],
  r_pull: ['끌어당김', '약함', '보통', '강함'],
  q_slug: ['관통 피해', '100%', '115%', '130%'],
  w_reload: ['초기화', '난사', '난사 · 마나 +20', '난사 · 마나 +40'],
  e_burn: ['불길 피해', '100%', '150%', '200%'],
  r_big: ['피해', '300%', '450%', '600%'],
  q_quake: ['범위', '+40%', '+60%', '+80%'],
  w_thorns: ['반사', '50%', '75%', '100%'],
  e_wall: ['피해 감소', '30%', '40%', '50%'],
  r_wrath: ['추가 심판', '60%', '80%', '100%'],
  q_tempo: ['이동 속도', '+20%', '+30%', '+40%'],
  w_heal: ['회복', '5%', '8%', '11%'],
  e_echo: ['메아리 피해', '60%', '80%', '100%'],
  r_finale: ['피날레 피해', '100%', '150%', '200%'],
  q_armor: ['강령술사 방어력 추가', '40%', '70%', '100%'],
  a_cleave: ['주변 피해', '60%', '80%', '100%'],
  a_wave: ['검기', '3타마다', '2타마다', '2타마다 · 피해 150%'],
  q_twice: ['추가 회전/유성', '1번 (유성 2개)', '2번 (유성 3개)', '3번 (유성 4개)'],
  q_pull: ['끌어당김 범위', '300', '380', '460'],
  w_thorn: ['반사', '80%', '120%', '160%'],
  w_burst: ['폭발', '100%', '150% · 범위 200', '200% · 범위 230'],
  e_shock: ['충격파 피해', '120%', '160%', '200%'],
  e_stun: ['기절', '1초', '1.4초', '1.8초'],
  r_triple: ['추가 내리찍기', '2번', '3번', '4번'],
  r_fissure: ['균열', '4초 · 12%', '6초 · 16%', '8초 · 20%'],
  a_split: ['옆 투사체 피해', '50%', '65%', '80%'],
  a_ricochet: ['도탄', '1번 · 70%', '1번 · 85%', '2번 · 100%'],
  a_chain: ['튕김', '2번', '3번', '4번'],
  r_tri: ['추가 화살', '2발', '4발', '6발'],
  r_return: ['귀환 피해', '70%', '90%', '110%'],
  r_home: ['추적 범위', '240', '320', '400'],
  w_double: ['추가 발사', '1발', '2발', '3발'],
  w_volley: ['유도 화살', '12발', '16발 · 130%', '20발 · 160%'],
  e_wide: ['범위', '+30%', '+45%', '+60%'],
  e_bind: ['속박', '1.8초', '2.4초', '3초'],
  e_twin: ['강화', '60% 피해 / 밴시 2', '80% 피해 / 밴시 3', '100% 피해 / 밴시 4'],
  q_follow: ['화살비 피해', '100%', '115%', '130%'],
  q_finale: ['유도 화살', '5발', '7발', '9발'],
  q_nova: ['파동 피해', '50%', '75%', '100%'],
  w_big: ['흡수량', '+50%', '+75%', '+100%'],
  w_haste: ['질주', '2초', '3초', '4초'],
  e_long: ['무적 추가', '1초', '1.5초', '2초'],
  e_smite: ['기절', '1.5초', '2초', '2.5초'],
  r_wrath: ['천벌 피해', '100%', '150%', '200%'],
  r_fast: ['재사용 대기', '-35%', '-45%', '-55%'],
  q_army: ['추가 소환', '2', '3', '4'],
  q_bone: ['폭발 피해', '100%', '150%', '200%'],
  w_pool: ['웅덩이', '2초', '3초', '4초'],
  w_pierce: ['포자 피해', '100%', '115%', '130%'],
  w_rally: ['함성', '6초', '8초', '10초'],
  e_wail: ['기절', '1.5초', '2초', '2.5초'],
  r_inferno: ['범위·피해', '150% · 2배', '175% · 2.5배', '200% · 3배'],
  r_nova: ['폭발 피해', '100%', '150%', '200%'],
  q_burn: ['불길 피해', '100%', '150%', '200%'],
  q_cluster: ['파편', '4개', '6개', '8개'],
  q_home: ['추적 범위', '240', '320', '400'],
  w_shard: ['얼음 파편', '8발', '12발', '16발'],
  w_freeze: ['빙결', '1.2초', '1.6초', '2초'],
  e_overload: ['폭발 피해', '80%', '110%', '140%'],
  e_static: ['기절', '0.4초', '0.6초', '0.8초'],
  r_multi: ['추가 운석', '2개', '3개', '4개'],
  r_lava: ['용암', '4초', '6초', '8초'],
  q_head: ['확률', '20%', '30%', '40%'],
  q_focus: ['추가 탄환', '3번째 2발', '3번째 3발', '2번째 3발'],
  q_arty: ['폭발', '4번째마다', '3번째마다', '2번째마다'],
  w_cluster: ['작은 폭발', '3번', '5번', '7번'],
  w_snare: ['추가 기절', '+0.5초', '+1초', '+1.5초'],
  e_shell: ['범위', '+50%', '+75%', '+100%'],
  e_rapid: ['공격 속도', '+50%', '+75%', '+100%'],
  r_carpet: ['폭격 간격', '0.25초', '0.18초', '0.12초'],
  r_long: ['지속', '+2초', '+3초', '+4초'],
  a_pierce: ['관통 피해', '100%', '110%', '120%']
};

const BRICON = {
  trk: {
    shot: {
      1: ['roll', '#70b0e0', '#0e223a'],
      3: ['target', '#e0b040', '#3a2c08']
    }
  },
  pal: {
    hammer: {
      0: ['slam', '#b08ae0', '#24143c'],
      1: ['shieldS', '#8a6ad0', '#1e1438'],
      2: ['shield', '#9a7ae0', '#1e1438'],
      3: ['halo', '#d8b0ff', '#38204e']
    }
  },
  bard: {
    harm: {
      2: ['pulse', '#c06ae0', '#2a0e3a']
    }
  },
  sni: {
    flag: {
      0: ['barrel', '#c9a24a', '#2a200a']
    }
  },
  nec: {
    magic: {
      0: ['flame', '#a06aff', '#1e0f3a']
    },
    summon: {
      1: ['skull', '#62b048', '#10280c']
    }
  }
};

const PET = {
  skel: {
    n: '해골 궁수',
    hp: 150,
    hl: 18,
    ar: 4,
    b: 6,
    dm: .5,
    as: .9,
    rng: 230,
    spd: 205,
    r: 12,
    col: '#e8e1c6',
    shot: '#f3ead9'
  },
  slay: {
    n: '추적 도살자',
    hp: 260,
    hl: 28,
    ar: 8,
    b: 10,
    dm: .75,
    as: 1,
    rng: 250,
    spd: 215,
    r: 14,
    col: '#c43a3a',
    shot: '#ff9a7a'
  },
  devo: {
    n: '공허 포식귀',
    hp: 420,
    hl: 42,
    ar: 14,
    b: 16,
    dm: 1.05,
    as: 1.05,
    rng: 270,
    spd: 220,
    r: 16,
    col: '#7a4ac0',
    shot: '#cdb4ff'
  },
  bans: {
    n: '밴시',
    inv: 1,
    hp: 300,
    hl: 30,
    ar: 6,
    b: 10,
    dm: .8,
    as: 1.1,
    rng: 210,
    spd: 250,
    r: 13,
    col: '#9fd8ff',
    shot: '#cfefff',
    fly: 1
  },
  tank: {
    n: '공성 전차',
    inv: 1,
    hp: 220,
    hl: 18,
    ar: 6,
    b: 18,
    dm: 1,
    stat: 'ap',
    as: .5,
    rng: 440,
    spd: 0,
    r: 18,
    col: '#7d8a5c',
    splash: 85
  },
  tank2: {
    n: '섬멸 전차',
    inv: 1,
    hp: 340,
    hl: 28,
    ar: 10,
    b: 26,
    dm: 1.4,
    stat: 'ap',
    as: .6,
    rng: 470,
    spd: 0,
    r: 20,
    col: '#5c6f8a',
    splash: 100
  },
  arty: {
    n: '포격기',
    inv: 1,
    hp: 280,
    hl: 30,
    ar: 10,
    b: 8,
    dm: .55,
    stat: 'ap',
    as: 1.6,
    rng: 420,
    spd: 0,
    r: 13,
    col: '#c9a24a',
    shot: '#ffe08a'
  },
  arty2: {
    n: '강화 포격기',
    inv: 1,
    hp: 420,
    hl: 45,
    ar: 14,
    b: 12,
    dm: .8,
    stat: 'ap',
    as: 2,
    rng: 450,
    spd: 0,
    r: 15,
    col: '#e0b84a',
    shot: '#fff0a0'
  },
  hell: {
    n: '지옥불 정령',
    hp: 520,
    hl: 60,
    ar: 12,
    b: 20,
    dm: 1.1,
    as: .8,
    rng: 95,
    spd: 200,
    r: 22,
    col: '#ff7a2a',
    melee: 1
  }
};

const PSK = {
  skel: 0,
  slay: 0,
  devo: 0,
  arty: 0,
  arty2: 0,
  bans: 2,
  tank: 2,
  tank2: 2,
  hell: 3
};

function SKDB(h, br, i) {
  if (h === 'trk' && br === 'shot' && TRK_SHOT[i]) return TRK_SHOT[i];
  if (h === 'bard' && i === 2 && br === 'harm') return BARD_SLOW;
  if (h === 'pal' && i < 4) return PALK[br === 'hammer' ? 'hammer' : 'guard'][i];
  if (h === 'sni' && i === 0 && br === 'flag') return SNI_FLAG;
  if (h === 'nec') {
    if (i === 0 && br === 'magic') return NEC_TORCH;
    if (i === 1 && br === 'summon') return NEC_BREATH
  }
  return HEROES[h].sk[i]
}

function calc() {
  const H0 = HEROES[P.h],
    L = P.lv - 1;
  const s = {
    hp: H0.hp + H0.hpL * L,
    mp: H0.mp + H0.mpL * L,
    ad: H0.ad + H0.adL * L,
    ap: H0.ap + H0.apL * L,
    ar: H0.ar + H0.arL * L,
    as: 0,
    cr: P.h === 'trk' || P.h === 'sni' || P.h === 'gun' ? .1 : 0,
    cdm: 0,
    ls: 0,
    th: 0,
    ha: 0,
    mr: 1.4 + L * .2,
    rg: .15 + L * .035,
    apm: 0,
    adp: 0,
    app: 0,
    ms: 0,
    gm: 0,
    kh: 0,
    bd: 0,
    bas: 0,
    skd: 0,
    pet: 0,
    ally: 0,
    mag: 0,
    cs: 0,
    healp: 0,
    buffp: 0,
    shp: 0,
    xpm: 0
  };
  for (const id of P.inv) {
    const it = IT[id];
    for (const k in it.s) s[k] += it.s[k]
  }
  for (const id of META.req || []) {
    const r = RUNES.find(x => x.id === id),
      lv = runeLv(id);
    if (r && lv) r.f(s, r.v[lv - 1])
  }
  s.app += s.apm;
  for (const id of G.boons) {
    const b = BOONS.find(x => x.id === id);
    if (b && b.f) b.f(s)
  }
  s.bd += .05 * (upR('hunt') + upR('hunt2'));
  s.cs += .03 * (upR('cast') + upR('cast2'));
  s.ha += .02 * (upR('haste') + upR('haste2'));
  s.ms += .02 * (upR('ms') + upR('ms2'));
  s.ar += 2 * upR('armor');
  s.bas += .15 * augX('atk') + ((G.salt && G.salt.atk) || 0);
  if (G.salt && G.salt.heal) {
    s.healp = (s.healp || 0) + G.salt.heal;
    s.shp = (s.shp || 0) + G.salt.heal
  }
  if (P.h === 'sni' && G.nbr === 'rifle') {
    s.cdm += .2;
    s.mag += 4
  }
  if (P.h === 'glad') {
    if (has('gl_p1')) {
      s.adp -= .2;
      s.as += .3
    }
    if (has('gl_p2')) {
      s.as -= .2;
      s.adp += .3
    }
  }
  if (P.h === 'trk' && G.nbr === 'shot') {
    s.cr += .15 * (1 + ((G.salt && G.salt.pas) || 0));
    s.as += AV('tr_as', [.2, .3, .4])
  }
  if (P.h === 'barb' && has('br_wad') && P.buff && P.buff.bthirst > 0) s.adp += aV('br_wad', [.1, .15, .2]);
  {
    const pb = G.pbuff || {},
      su = G.sup || {};
    s.hp += 6 * (pb.oath || 0);
    s.rg += .25 * (pb.nature || 0);
    s.ad += 1 * (pb.fang || 0);
    s.ap += 1 * (pb.fang || 0);
    s.mr += 1.5 * (pb.lamp || 0);
    s.ad += .6 * (su.ad || 0);
    s.ap += .8 * (su.ap || 0);
    s.hp += 5 * (su.hp || 0)
  } {
    const bt = BOOTS.find(b => b.id === G.boots);
    if (bt) bt.f(s)
  }
  if (P.buff && P.buff.dance > 0) {
    s.adp += .2;
    s.app += .2
  }
  if (P.buff && P.buff.cens > 0 && P.censV) {
    s.ad += P.censV;
    s.ap += P.censV
  }
  if (P.buff && P.buff.bans > 0) {
    const bv = 1 + .5 * modR('nec', 2);
    s.ad += bv;
    s.ap += bv
  } {
    const hv = coreV('c_holy');
    if (hv) {
      s.healp += hv;
      s.buffp += hv;
      s.shp += hv
    }
  }
  if (P.h === 'trk' && P.buff && P.buff.focus2 > 0) {
    s.as += .15 * modR('trk', 3);
    if (has('tr_rp')) {
      s.as += aV('tr_rp', [.1, .15, .2]);
      s.ad += aV('tr_rp', [1, 2, 3]);
      s.adp += aV('tr_rp', [.03, .06, .09])
    }
  }
  if (P.h === 'barb' && P.buff && P.buff.bthirst > 0) {
    if (!has('br_wad')) s.as += .4 + .1 * modR('barb', 1);
    s.ls += .15
  }
  if (P.h === 'pal' && G.nbr === 'guard') {
    s.ar += 20;
    s.hp *= 1.2
  }
  if (P.buff && P.buff.btempo > 0) s.ms += aV('q_tempo', [.2, .3, .4]);
  s.adp += .01 * upR('atk') + .03 * upR('atk2');
  s.app += .01 * upR('mag') + .03 * upR('mag2');
  s.ad += .2 * upR('wsmith') + upR('wsmith2');
  s.ap += .2 * upR('msmith') + upR('msmith2');
  s.ad *= 1 + s.adp;
  s.ap *= 1 + s.app;
  s.hp *= 1 + .05 * upR('hp') + (hasT('vet') ? .08 : 0);
  if (myOn('titan')) s.ad += s.hp * .01;
  if (P.h === 'trk' && G.nbr === 'shot') {
    let ac = .075 * (1 + ((G.salt && G.salt.pas) || 0));
    if (has('tr_heavy')) ac += .8 * Math.max(0, s.as);
    s.cdm += Math.min(1.75, ac)
  }
  s.ad = Math.round(s.ad * 10) / 10;
  s.ap = Math.round(s.ap * 10) / 10;
  s.hp = Math.round(s.hp);
  s.mp = Math.round(s.mp);
  s.ha = Math.min(.45, s.ha);
  s.cr = Math.min(1, s.cr);
  s.cs = Math.min(.6, s.cs);
  const oh = P.st.hp || s.hp,
    om = P.st.mp || s.mp;
  P.st = s;
  P.hp = Math.min(s.hp, P.hp + Math.max(0, s.hp - oh));
  P.mp = Math.min(s.mp, P.mp + Math.max(0, s.mp - om))
}

function cast(i) {
  CASTING = i < 4 ? 1 : 0;
  try {
    return cast0(i)
  } finally {
    CASTING = 0
  }
}

function cast0(i) {
  if (P && i < 4 && isMoveSk(i)) {
    if (!TOUCH && G.inMode !== 'key') return castRaw(i);
    const a = P.mvA != null ? P.mvA : P.face,
      ox = mouse.x,
      oy = mouse.y;
    mouse.x = P.x + Math.cos(a) * 400;
    mouse.y = P.y + Math.sin(a) * 400;
    try {
      return castRaw(i)
    } finally {
      mouse.x = ox;
      mouse.y = oy
    }
  }
  if (!P || i >= 4 || (S.key === 'town' && !S.dummyAt) || (NOAUTO[P.h] || []).includes(i)) return castRaw(i);
  const e = autoTgt();
  if (!e) return castRaw(i);
  const ox = mouse.x,
    oy = mouse.y;
  mouse.x = e.x;
  mouse.y = e.y;
  try {
    return castRaw(i)
  } finally {
    mouse.x = ox;
    mouse.y = oy
  }
}

function castRaw(i) {
  const sb = G.salt && G.salt.buff && P ? Object.assign({}, P.buff) : null;
  const r = castRaw0(i);
  if (sb && P)
    for (const k in P.buff) {
      if (k === 'inv' || k === 'stealth') continue;
      if ((P.buff[k] || 0) > (sb[k] || 0) + .05) P.buff[k] += G.salt.buff
    }
  return r
}

function castRaw0(i) {
  const mch = P && P.h === 'sni' && i === 2 ? 1 : 0;
  if (!P || P.dead || P.stun > 0 || G.state !== 'play' || (P.cd[i] > 0 && !(mch && (P.mch || 0) > 0)) || (mch && ((P.mch || 0) <= 0 || T < (P.mineLock || 0)))) return;
  const H0 = HEROES[P.h];
  const s = P.st;
  if (H2ON.has(P.h) && i < 4 && P.mp >= (SKD(i).mp || 0) && (P.cd[i] || 0) <= 0 && P.lv >= UNL[i]) P.anim = {
    k: 'qwer' [i],
    t0: T,
    dur: (P.h === 'glad' && i === 3 ? 1 - .35 * AV('gl_rw', [.2, .35, .5]) : H2SKD[P.h][i]) / castSpd()
  };
  if (i < 4 && P.lv < UNL[i]) {
    log(josa(SKD(i).n, '은', '는') + ' Lv ' + UNL[i] + '에 해금됩니다.', '#a89a86');
    return
  }
  if (i < 4 && P.mp < mpc(i)) {
    log('마나가 부족합니다.', '#8fb4ff');
    return
  }
  if (S.key === 'town' && !S.dummyAt && i !== 4 && i !== 5 && i !== 1) {
    log('마을에서는 공격 스킬을 쓸 수 없습니다.', '#a89a86');
    return
  }
  const a = AN(P, mouse);
  P.face = a;
  if (P.recall > 0) {
    P.recall = 0
  }
  const h = P.h;
  if (i >= 4) {
    const id = SPELLS[i - 4].id;
    if (id === 'heal') {
      healP(15 + s.hp * .1);
      ringFx(P.x, P.y, 60, '#7dff9a', .5);
      burst(P.x, P.y, '#7dff9a', 16, 90);
      snd(660, .25, 'sine', .05, 1.5)
    } else if (id === 'flash') {
      blink(230);
      snd(900, .15, 'sine', .04, .4)
    } else if (id === 'clar') {
      P.buff.clar = 10;
      txt(P.x, P.y - 34, '총명: 마나 재생 +10/초', '#8fb4ff', 14);
      ringFx(P.x, P.y, 50, '#8fb4ff', .5);
      snd(720, .25, 'sine', .05, 1.4)
    } else if (id === 'barr') {
      if (P.barrS) P.shield = Math.max(0, (P.shield || 0) - P.barrS);
      P.barrS = s.hp * .4;
      P.shield = (P.shield || 0) + P.barrS;
      P.buff.barr = 6;
      ringFx(P.x, P.y, 40, '#bfe3ff', .6);
      snd(500, .3, 'triangle', .05, 1.3)
    } else if (id === 'dance') {
      P.buff.dance = 8;
      P.danceOn = 1;
      calc();
      ringFx(P.x, P.y, 50, '#ff9a7a', .6);
      burst(P.x, P.y, '#ff9a7a', 20, 180);
      snd(400, .3, 'sawtooth', .04, 1.6)
    } else if (id === 'ghost') {
      P.buff.ghost = 8;
      ringFx(P.x, P.y, 40, '#cfefff', .5);
      snd(1000, .3, 'sine', .03, .5)
    }
  } else if (h === 'glad') {
    if (i === 0) {
      const QR = 120 * (1 + AV('gl_qr', [.15, .3, .45])),
        qm = 1 + AV('gl_qd', [.15, .17, .2]),
        qls = AV('gl_qls', [.03, .04, .05]);
      const spin = (m = 1) => {
        const cg = coreV('c_glad');
        for (const e of S.enemies)
          if (!e.dead && D(e, P) < QR + e.r) {
            hitEnemy(e, skD(0) * m * qm, 'p', {
              crit: 1,
              ls: 1,
              src: 'Q',
              lsX: qls
            });
            if (cg) healP(s.hp * cg)
          } ringFx(P.x, P.y, QR, '#ffd6a0', .3);
        P.atk = .25;
        snd(240, .15, 'sawtooth', .04, .5)
      };
      if (has('q_pull')) {
        const PR = aV('q_pull', [300, 380, 460]);
        ringFx(P.x, P.y, PR, '#ffd6a0', .45);
        for (const e of S.enemies)
          if (!e.dead && !e.boss && e.spd && D(e, P) < PR + e.r) {
            const g = AN(e, P),
              dd = Math.max(0, D(e, P) - 50);
            mv(e, Math.cos(g) * dd * .85, Math.sin(g) * dd * .85)
          }
      }
      spin();
      const qt = has('q_twice') ? aV('q_twice', [1, 2, 3]) : 0;
      for (let k = 1; k <= qt; k++) after(.35 * k, () => spin());
      const xr = modR('glad', 0),
        b0 = .35 * qt;
      for (let k = 1; k <= xr; k++) after(b0 + .32 * k, () => spin(.6))
    }
    if (i === 1) {
      P.buff.iron = 3 + modR('glad', 1) + AV('gl_wd', [1, 1.5, 2]);
      ringFx(P.x, P.y, 40, '#9fc3ff', .6);
      snd(300, .3, 'triangle', .05, 1.6);
      if (has('w_burst')) {
        const BR = aV('w_burst', [170, 200, 230]);
        zone({
          k: 'circle',
          owner: 'p',
          followP: 1,
          x: P.x,
          y: P.y,
          r: BR,
          delay: 3,
          dmg: (6 + 1.2 * s.ad) * (1 + s.skd) * aV('w_burst', [1, 1.5, 2]),
          sk: 'W',
          col: '#9fc3ff',
          onFire: z => {
            ringFx(z.x, z.y, BR, '#cfe0ff', .5);
            burst(z.x, z.y, '#cfe0ff', 24, 260);
            snd(200, .3, 'sawtooth', .05, .5)
          }
        })
      }
    }
    if (i === 2) {
      const cs = castSpd(),
        ER = 130 * (1 + AV('gl_ea', [.2, .4, .6]));
      P.dash = {
        vx: Math.cos(a) * 920 * cs,
        vy: Math.sin(a) * 920 * cs,
        t: .28 / cs * (has('gl_er') ? 1.3 : 1),
        hit: new Set(),
        dmg: skD(2),
        stun: 0,
        end: () => zone({
          k: 'circle',
          owner: 'p',
          x: P.x,
          y: P.y,
          r: ER,
          delay: .01,
          dmg: skD(2) * .8,
          stun: has('gl_es') ? 1 : 0,
          sk: 'E',
          col: '#ffd6a0',
          onFire: z => {
            ringFx(z.x, z.y, ER, '#ffe0b0', .4);
            burst(z.x, z.y, '#c9a27a', 20, 240);
            shake = 5
          }
        })
      };
      P.path = [];
      if (modR('glad', 2)) P.buff.rush = 3.3;
      snd(200, .2, 'sawtooth', .04, 2)
    }
    if (i === 3) {
      const wu = 1 - AV('gl_rw', [.2, .35, .5]),
        rm = (has('gl_rf') ? .6 : 1) * (has('gl_rs') ? 1.5 : 1);
      P.busy = .35 * wu / castSpd();
      const RR = 320 * (1 + .15 * modR('glad', 3)),
        ST = 0;
      const slam = k => zone({
        k: 'circle',
        owner: 'p',
        followP: 1,
        x: P.x,
        y: P.y,
        r: RR,
        delay: .35 * wu,
        dmg: skD(3) * (k ? .6 : 1) * rm,
        sk: 'R',
        stun: k ? 0 : ST,
        col: '#ff9a4a',
        onFire: z => {
          ringFx(z.x, z.y, RR, '#ffb36b', .6);
          burst(z.x, z.y, '#c9a27a', 40, 300);
          shake = 10;
          snd(90, .5, 'sawtooth', .07, .4);
          if (has('r_fissure')) zone({
            k: 'circle',
            owner: 'p',
            x: z.x,
            y: z.y,
            r: 190,
            delay: .01,
            dmg: skD(3) * aV('r_fissure', [.12, .16, .2]),
            dur: aV('r_fissure', [4, 6, 8]),
            tick: .5,
            tickMul: 1,
            sk: 'R',
            col: '#ff7a2a'
          })
        }
      });
      slam(0);
      if (has('r_triple')) {
        const nx = aV('r_triple', [2, 3, 4]);
        for (let k = 1; k <= nx; k++) after(.6 * k, () => slam(1))
      }
    }
  } else if (h === 'trk' && G.nbr === 'shot' && (i === 1 || i === 3)) {
    if (i === 1) {
      const sp = 980;
      P.dash = {
        vx: Math.cos(a) * sp,
        vy: Math.sin(a) * sp,
        t: .19
      };
      P.buff.troll = 3;
      P.buff.inv = Math.max(P.buff.inv || 0, .35);
      P.buff.stealth = Math.max(P.buff.stealth || 0, .35);
      if (has('tr_wst') && P.buff.focus2 > 0) {
        P.buff.stealth = Math.max(P.buff.stealth || 0, 1);
        txt(P.x, P.y - 44, '은신', '#cfe0ff', 14)
      }
      P.path = [];
      snd(500, .1, 'triangle', .03, 1.4)
    }
    if (i === 3) {
      const fd = 6;
      P.buff.focus2 = fd;
      calc();
      after(fd + .05, () => {
        if (P) calc()
      });
      txt(P.x, P.y - 44, '집중 사격', '#ffe08a', 15);
      ringFx(P.x, P.y, 40, '#c9ff9a', .5);
      snd(500, .2, 'triangle', .04, 1.8)
    }
  } else if (h === 'trk') {
    if (i === 1) {
      const fo = P.buff.focus > 0,
        wd = skD(1) * (fo ? (1 + s.ha) * (1 + .15 * modR('trk', 3)) : 1);
      if (fo) {
        burst(P.x, P.y, '#ffe08a', 8, 140)
      }
      const fire = (ang, home) => shoot({
        x: P.x,
        y: P.y,
        vx: Math.cos(ang) * 1050,
        vy: Math.sin(ang) * 1050,
        spd: 1050,
        home,
        owner: 'p',
        dmg: wd,
        sk: 'W',
        r: fo ? 16 : 12,
        pierce: true,
        life: home ? 1.1 : .8,
        kind: 'big',
        col: fo ? '#ffe08a' : '#c9ff9a',
        crit: 1,
        onHit: coreV('c_trk') ? t => {
          t.markT = T + 4;
          t.markV = coreV('c_trk')
        } : null,
        onEnd: has('r_return') ? p => shoot({
          x: p.x,
          y: p.y,
          vx: -p.vx,
          vy: -p.vy,
          owner: 'p',
          dmg: skD(1) * aV('r_return', [.7, .9, 1.1]),
          sk: 'W',
          r: 12,
          pierce: true,
          life: .8,
          kind: 'big',
          col: '#e8ffc8',
          crit: 1
        }) : null
      });
      fire(a, has('r_home') ? nearestE(mouse.x, mouse.y, aV('r_home', [240, 320, 400])) : null);
      if (has('r_tri'))
        for (let k = 1; k <= aV('r_tri', [1, 2, 3]); k++) {
          fire(a - .22 * k, null);
          fire(a + .22 * k, null)
        } {
          const xr = modR('trk', 1),
            off = [.12, -.12, .36, -.36, .5];
          for (let k = 0; k < xr; k++) fire(a + off[k] + (has('r_tri') ? .11 : 0), null)
        }
      shake = Math.max(shake, 4);
      snd(700, .12, 'triangle', .04, .5)
    }
    if (i === 3) {
      const fd = 6 + modR('trk', 3);
      P.buff.focus = fd;
      P.cd[1] = 0;
      calc();
      after(fd + .05, () => {
        if (P) calc()
      });
      txt(P.x, P.y - 44, '집중 사격: 관통 사격 강화', '#ffe08a', 15);
      ringFx(P.x, P.y, 40, '#c9ff9a', .5);
      snd(500, .2, 'triangle', .04, 1.8);
      if (has('w_volley')) homingAt(P.x, P.y, nearList(P.x, P.y, 480, aV('w_volley', [12, 16, 20])), s.ad * (1 + s.bas) * aV('w_volley', [1, 1.3, 1.6]), 'p', 'R', '#c9ff9a')
    }
    if (i === 2) {
      const p = aimPt(520),
        RR = 140 * (1 + .1 * modR('trk', 2)),
        dm = skD(2) * (1 + .15 * modR('trk', 2)) * (1 + AV('tr_ed', [.2, .4, .6])),
        eb = has('tr_eb'),
        snare = z => {
          if (has('tr_ez')) {
            const zm = aV('tr_ez', [.1, .15, .2]);
            zone({
              k: 'circle',
              owner: 'p',
              x: z.x,
              y: z.y,
              r: RR,
              delay: .5,
              dmg: dm * zm,
              type: 'm',
              dur: 2.5,
              tick: .5,
              tickMul: 1,
              sk: 'E',
              col: '#7dbf3a'
            })
          }
          for (const e of S.enemies)
            if (!e.dead && Math.hypot(e.x - z.x, e.y - z.y) < RR + e.r) {
              if (e.boss && eb) bossInterrupt(e);
              for (let k = 1; k <= (eb ? 4 : 8); k++) afterRaw(k * .5, () => {
                if (!e.dead) hitEnemy(e, dm * .1, 'm', {
                  src: 'E'
                })
              })
            } ringFx(z.x, z.y, RR, '#b6ff7a', .45);
          for (let k = 0; k < 12; k++) {
            const q = k * .5236;
            fx.push({
              k: 'p',
              x: z.x + Math.cos(q) * RR * .9,
              y: z.y + Math.sin(q) * RR * .9,
              vx: -Math.cos(q) * 120,
              vy: -Math.sin(q) * 120,
              life: .3,
              ml: .3,
              col: '#d8ffb0',
              s: 3
            })
          }
          snd(260, .2, 'sawtooth', .04, .7)
        };
      shoot({
        x: P.x,
        y: P.y,
        vx: Math.cos(AN(P, p)) * 900,
        vy: Math.sin(AN(P, p)) * 900,
        owner: 'g',
        dmg: 0,
        r: 6,
        life: Math.max(.05, D(P, p) / 900),
        kind: 'orb',
        col: '#b6ff7a'
      });
      zone({
        k: 'circle',
        owner: 'p',
        x: p.x,
        y: p.y,
        r: RR,
        delay: Math.max(.12, D(P, p) / 900),
        dmg: dm,
        type: 'm',
        sk: 'E',
        stun: 1,
        col: '#9fe75a',
        onFire: snare
      });
      if (has('e_twin')) zone({
        k: 'circle',
        owner: 'p',
        x: p.x,
        y: p.y,
        r: RR,
        delay: Math.max(.12, D(P, p) / 900) + .6,
        dmg: dm * aV('e_twin', [.6, .8, 1]),
        type: 'm',
        sk: 'E',
        col: '#9fe75a',
        onFire: snare
      })
    }
    if (i === 0) {
      const p = aimPt(650),
        c = {
          x: p.x,
          y: p.y
        },
        NW = 4 + modR('trk', 0),
        RW = 150 * (1 + .15 * modR('trk', 0)),
        qsl = AV('tr_qsl', [.2, .3, .4]),
        qar = AV('tr_qar', [4, 7, 10]);
      if (has('q_follow')) movers.push({
        c,
        t: .6 + NW * .32
      });
      P.qz = {
        x: p.x,
        y: p.y,
        r: RW,
        t: T + .5 + NW * .3
      };
      for (let k = 0; k < NW; k++) zone({
        k: 'circle',
        owner: 'p',
        x: p.x,
        y: p.y,
        follow: has('q_follow') ? c : null,
        r: RW,
        delay: .2 + k * .3,
        dmg: skD(0) * (has('q_follow') ? aV('q_follow', [1, 1.15, 1.3]) : 1),
        slow: qsl || undefined,
        shred: qar || undefined,
        sk: 'Q',
        col: '#c9ff9a',
        onFire: z => {
          for (let j = 0; j < 9; j++) {
            const q = R(0, 6.28),
              rr = R(0, RW - 10);
            fx.push({
              k: 'arrow',
              x: z.x + Math.cos(q) * rr,
              y: z.y + Math.sin(q) * rr,
              life: .25,
              ml: .25
            })
          }
          snd(600, .06, 'square', .02, .5);
          if (k === NW - 1 && has('q_finale')) {
            const FN = aV('q_finale', [5, 7, 9]),
              ts = nearList(z.x, z.y, 450, FN);
            if (ts.length) homingAt(z.x, z.y, Array.from({
              length: FN
            }, (_, j) => ts[j % ts.length]), skD(0), 'p', 'Q', '#e8ffc8')
          }
        }
      })
    }
  } else if (h === 'sni') {
    if (!sniCast(i, s, a)) return
  } else if (h === 'pri') {
    const am = (1 + .1 * modR('pri', 3)) * (1 + s.ally),
      near = (r) => MP.on && MP.inGame ? [...MP.peers.values()].filter(o => o.inG && o.sc === S.key && (r ? D(o, P) < r : true)) : [];
    if (i === 0) {
      P.mp = Math.min(s.mp, P.mp + s.mp * .15);
      const cv = 1 * modR('pri', 0);
      let tg = P,
        tr = P.hp / s.hp;
      for (const o of near(0))
        if (!o.dead && o.mhp > 0 && o.hp / o.mhp < tr) {
          tg = o;
          tr = o.hp / o.mhp
        } for (const m of mercs)
        if (!m.dead && m.hp / m.mhp < tr) {
          tg = m;
          tr = m.hp / m.mhp
        }
      let hv;
      if (tg === P) {
        hv = (s.hp * .25 + .8 * s.ap) * am;
        healP(hv);
        if (cv) {
          P.buff.cens = 4;
          P.censV = cv;
          calc()
        }
      } else if (tg.merc) {
        hv = (tg.mhp * .25 + .8 * s.ap) * am;
        const h = Math.min(hv, tg.mhp - tg.hp);
        tg.hp += h;
        if (h >= 1) txt(tg.x, tg.y - 34, '+' + Math.round(h), '#7dff9a', 13)
      } else {
        hv = ((tg.mhp || s.hp) * .25 + .8 * s.ap) * am;
        mpSend(['hl', tg.peer, .25 * am, Math.round(.8 * s.ap * am), .15]);
        if (cv) mpSend(['bf', tg.peer, 4, cv])
      }
      if (tg !== P) {
        fx.push({
          k: 'bolt',
          x: P.x,
          y: P.y - 20,
          x2: tg.x,
          y2: tg.y - 20,
          life: .35,
          ml: .35
        });
        burst(P.x, P.y, '#fff2b0', 10, 120)
      }
      if (has('q_nova'))
        for (const e of S.enemies)
          if (!e.dead && D(e, tg) < 320 + e.r) hitEnemy(e, hv * aV('q_nova', [.5, .75, 1]), 'm', {
            src: 'Q'
          });
      ringFx(tg.x, tg.y, tg === P ? 120 : 90, '#fff2b0', .5);
      burst(tg.x, tg.y, '#fff2b0', 26, 200);
      snd(760, .35, 'sine', .05, 1.5)
    }
    if (i === 1) {
      const sv = (s.hp * .15 + s.ap) * am * (1 + .2 * modR('pri', 1)) * (has('w_big') ? aV('w_big', [1.5, 1.75, 2]) : 1),
        hf = .1 * modR('pri', 1);
      P.shield = Math.min(s.hp * .6, (P.shield || 0) + sv);
      if (hf) healP(s.hp * hf);
      if (has('w_haste')) P.buff.haste = aV('w_haste', [2, 3, 4]);
      for (const o of near(400))
        if (!o.dead) mpSend(['sh', o.peer, Math.round(sv), hf]);
      ringFx(P.x, P.y, 400, '#bfe3ff', .5);
      snd(620, .3, 'triangle', .05, 1.3)
    }
    if (i === 2) {
      const inv = 1 + .5 * modR('pri', 2) + (has('e_long') ? aV('e_long', [1, 1.5, 2]) : 0);
      P.buff.inv = Math.max(P.buff.inv || 0, inv);
      healP(s.hp);
      for (const o of near(0))
        if (!o.dead) mpSend(['sv', o.peer, inv]);
      if (has('e_smite')) {
        for (const e of S.enemies)
          if (!e.dead && D(e, P) < 260 + e.r) hitEnemy(e, 1, 'm', {
            stun: aV('e_smite', [1.5, 2, 2.5]),
            src: 'E'
          });
        ringFx(P.x, P.y, 260, '#ffe9a0', .5)
      }
      ringFx(P.x, P.y, 70, '#ffe9a0', .7);
      burst(P.x, P.y, '#ffe9a0', 36, 260);
      snd(980, .5, 'sine', .05, .6)
    }
    if (i === 3) {
      const inv = 1.5 + .5 * modR('pri', 3),
        ps = near(0);
      for (const o of ps) mpSend(['rv', o.peer, inv]);
      if (!ps.length) {
        P.buff.inv = Math.max(P.buff.inv || 0, 3 + .5 * modR('pri', 3));
        healP(s.hp)
      } else P.buff.inv = Math.max(P.buff.inv || 0, inv);
      if (has('r_wrath')) zone({
        k: 'circle',
        owner: 'p',
        x: P.x,
        y: P.y,
        r: 320,
        delay: .3,
        dmg: (8 + 2.2 * s.ap) * aV('r_wrath', [1, 1.5, 2]),
        type: 'm',
        sk: 'R',
        col: '#ffe9a0',
        onFire: z => {
          ringFx(z.x, z.y, 320, '#fff6c8', .6);
          burst(z.x, z.y, '#ffe9a0', 50, 340);
          shake = 10
        }
      });
      ringFx(P.x, P.y, 140, '#fff6c8', .8);
      burst(P.x, P.y, '#fff6c8', 50, 300);
      snd(520, .8, 'sine', .06, 2)
    }
    if (partyN() === 1) priMeteor()
  } else if (h === 'nec') {
    if (i === 0) {
      if (G.nbr === 'magic') necTorch(0);
      else {
        const cap = petCap(),
          cur = pets.filter(q => !q.dead && !q.mo && SKEL.includes(q.k)).length;
        if (cur >= cap) {
          log('소환 가능 수를 넘었습니다. (최대 ' + cap + '마리)', '#ff8a7a');
          return
        }
        const n = Math.min(has('q_army') ? aV('q_army', [2, 3, 4]) : 1, cap - cur);
        for (let k = 0; k < n; k++) {
          const p = aimPt(110);
          addPet(skelK(), p.x + R(-18, 18), p.y + R(-18, 18))
        }
        snd(240, .3, 'sawtooth', .04, .5)
      }
    }
    if (i === 1) {
      if (G.nbr === 'summon') {
        healP(s.hp);
        for (const q of pets)
          if (!q.dead) q.hp = q.mhp;
        for (const m of mercs)
          if (!m.dead && D(m, P) < 420) {
            m.hp = m.mhp;
            ringFx(m.x, m.y, 30, '#9bff7a', .5)
          } if (MP.on && MP.inGame)
          for (const o of MP.peers.values())
            if (o.inG && o.sc === S.key && !o.dead && D(o, P) < 420) mpSend(['hl', o.peer, 1, 0, 0]);
        ringFx(P.x, P.y, 260, '#9bff7a', .6);
        burst(P.x, P.y, '#9bff7a', 30, 220);
        snd(520, .4, 'sine', .05, 1.4);
        if (has('w_rally')) P.buff.rally = aV('w_rally', [6, 8, 10]);
        if (MP.on && MP.inGame)
          for (const o of MP.peers.values())
            if (o.inG && o.sc === S.key && !o.dead && D(o, P) < 260) mpSend(['hl', o.peer, 1])
      } else {
        necSpores();
        if (G.nbr === 'magic') necTorch(1)
      }
    }
    if (i === 2) {
      for (const q of pets)
        if (q.k === 'bans') q.dead = true;
      pets = pets.filter(q => !q.dead);
      const life = 40 + 10 * modR('nec', 2);
      for (let k = 0; k < (has('e_twin') ? aV('e_twin', [2, 3, 4]) : 1); k++) addPet('bans', P.x + R(-30, 30), P.y + R(-30, 30), life);
      P.buff.bans = life;
      calc();
      ringFx(P.x, P.y, 90, '#9fd8ff', .6);
      snd(880, .5, 'sine', .04, .4);
      if (has('e_wail')) {
        for (const e of S.enemies)
          if (!e.dead && D(e, P) < 230 + e.r) hitEnemy(e, 1, 'm', {
            stun: aV('e_wail', [1.5, 2, 2.5]),
            src: 'E'
          });
        ringFx(P.x, P.y, 230, '#cfefff', .5)
      }
    }
    if (i === 3) {
      for (const q of pets)
        if (q.k === 'hell') q.dead = true;
      pets = pets.filter(q => !q.dead);
      const p = aimPt(220),
        q = addPet('hell', p.x, p.y, 0);
      if (!walk(q.x, q.y, q.r)) {
        q.x = P.x;
        q.y = P.y
      }
      q.sh = 20 + 10 * modR('nec', 3) + 2 * (P.lv - 1);
      shake = 8;
      ringFx(q.x, q.y, 120, '#ff7a2a', .6);
      snd(90, .6, 'sawtooth', .07, .5);
      if (has('r_nova')) zone({
        k: 'circle',
        owner: 'p',
        x: q.x,
        y: q.y,
        r: 210,
        delay: .1,
        dmg: (6 + 2 * s.ad) * aV('r_nova', [1, 1.5, 2]),
        sk: 'R',
        col: '#ff6b3a',
        onFire: z => {
          ringFx(z.x, z.y, 210, '#ffb36b', .6);
          burst(z.x, z.y, '#ff8a3a', 40, 320);
          shake = 10
        }
      })
    }
  } else if (h === 'barb') {
    if (i === 0) {
      const L2 = 170 * (1 + .15 * modR('barb', 0)),
        dm = skD(0) * (1 + .1 * modR('barb', 0)),
        q3 = has('br_q360'),
        qst = AV('br_qst', [.5, .75, 1]),
        qls = AV('br_qls', [.1, .15, .2]);
      if (q3) {
        for (const e of S.enemies)
          if (!e.dead && D(e, P) < L2 + e.r) hitEnemy(e, dm, 'p', {
            src: 'Q',
            stun: qst,
            lsX: qls
          });
        ringFx(P.x, P.y, L2, '#ffd0a0', .35);
        shake = Math.max(shake, 3)
      } else zone({
        k: 'cone',
        owner: 'p',
        x: P.x,
        y: P.y,
        a,
        len: L2,
        h: .75,
        delay: .05,
        dmg: 0,
        sk: 'Q',
        col: '#ff8a5a',
        onFire: z => {
          arcFx(P.x, P.y, a, L2 * .7, '#ffd0a0');
          shake = Math.max(shake, 3);
          for (const e of S.enemies)
            if (!e.dead && inZone(z, e)) hitEnemy(e, dm, 'p', {
              src: 'Q',
              stun: qst,
              lsX: qls
            })
        }
      });
      P.atk = .25;
      snd(180, .15, 'sawtooth', .05, .6)
    }
    if (i === 1) {
      P.buff.bthirst = 5 + modR('barb', 1) + AV('br_wd', [1, 1.5, 2]);
      calc();
      after(P.buff.bthirst + .05, () => {
        if (P) calc()
      });
      ringFx(P.x, P.y, 40, '#ff5a4a', .5);
      if (has('br_waoe')) {
        const WR = aV('br_waoe', [100, 120, 140]),
          wm = aV('br_waoe', [.2, .25, .3]);
        for (let k = 1; k <= Math.floor(P.buff.bthirst); k++) afterRaw(k, () => {
          if (!P || P.dead || !(P.buff.bthirst > 0)) return;
          for (const e of S.enemies)
            if (!e.dead && D(e, P) < WR + e.r) hitEnemy(e, P.st.ad * wm * (1 + P.st.skd), 'p', {
              src: 'W',
              lsX: P.st.ls + .1 * barbPas()
            });
          ringFx(P.x, P.y, WR, '#ff5a4a', .3)
        })
      }
      snd(140, .3, 'sawtooth', .05, .8)
    }
    if (i === 2) {
      const p = aimPt(320),
        d = Math.max(40, D(P, p)),
        g = AN(P, p),
        RR = 140 * (1 + .15 * modR('barb', 2)) * (1 + AV('br_ea', [.2, .4, .6])),
        sp = 900,
        est = has('br_est'),
        land = m => zone({
          k: 'circle',
          owner: 'p',
          x: P.x,
          y: P.y,
          r: RR,
          delay: .01,
          dmg: skD(2) * m,
          slow: est ? 0 : .4,
          stun: est ? .5 : 0,
          sk: 'E',
          col: '#ffb36b',
          onFire: z => {
            ringFx(z.x, z.y, RR, '#ffd0a0', .4);
            burst(z.x, z.y, '#c9a27a', 26, 260);
            shake = 6
          }
        });
      P.dash = {
        vx: Math.cos(g) * sp,
        vy: Math.sin(g) * sp,
        t: d / sp,
        end: () => {
          land(1);
          if (has('br_er')) {
            const ex = P.x,
              ey = P.y,
              em = aV('br_er', [.6, .8, 1]);
            after(.5, () => zone({
              k: 'circle',
              owner: 'p',
              x: ex,
              y: ey,
              r: RR,
              delay: .01,
              dmg: skD(2) * em,
              slow: est ? 0 : .4,
              stun: est ? .5 : 0,
              sk: 'E',
              col: '#ffb36b',
              onFire: z => {
                ringFx(z.x, z.y, RR, '#ffd0a0', .4);
                shake = 4
              }
            }))
          }
        }
      };
      P.path = [];
      snd(220, .2, 'sawtooth', .04, 1.5)
    }
    if (i === 3) {
      const dur = 4 + modR('barb', 3) + AV('br_rd', [1, 2, 3]),
        iv = has('br_rt') ? .3 : .4,
        n = Math.round(dur / iv),
        dm = skD(3) * (1 + .15 * modR('barb', 3));
      P.buff.bwhirl = dur;
      for (let k = 0; k < n; k++) afterRaw(k * iv, () => {
        if (!P || P.dead) return;
        if (has('r_pull')) {
          const pw = aV('r_pull', [.15, .25, .35]);
          for (const e of S.enemies)
            if (!e.dead && !e.boss && e.spd && D(e, P) < 300) {
              const g = AN(e, P),
                dd = Math.max(0, D(e, P) - 50);
              mv(e, Math.cos(g) * dd * pw, Math.sin(g) * dd * pw)
            }
        } {
          const hs = S.enemies.filter(e => !e.dead && D(e, P) < 150 + e.r),
            mm = hs.length === 1 ? 1.5 : 1;
          for (const e of hs) hitEnemy(e, dm * mm, 'p', {
            crit: 1,
            src: 'R',
            lsX: has('br_rls') ? .1 : 0
          })
        }
        ringFx(P.x, P.y, 150, '#ffd0a0', .25);
        P.atk = .25;
        snd(200, .08, 'sawtooth', .03, .6)
      })
    }
  } else if (h === 'gun') {
    if (i === 0) {
      const N = 6 + 2 * modR('gun', 0);
      for (let k = 0; k < N; k++) {
        const g = a + (k - (N - 1) / 2) * .11 + R(-.03, .03);
        shoot({
          x: P.x + Math.cos(g) * 14,
          y: P.y + Math.sin(g) * 14,
          vx: Math.cos(g) * 1100,
          vy: Math.sin(g) * 1100,
          owner: 'p',
          dmg: skD(0) * (has('q_slug') ? aV('q_slug', [1, 1.15, 1.3]) : 1),
          type: 'p',
          crit: 1,
          sk: 'Q',
          r: 6,
          life: .38,
          kind: 'shard',
          col: '#ffe08a',
          pierce: has('q_slug')
        })
      }
      shake = Math.max(shake, 3);
      snd(900, .08, 'square', .04, .4)
    }
    if (i === 1) {
      const sp = 980;
      P.dash = {
        vx: Math.cos(a) * sp,
        vy: Math.sin(a) * sp,
        t: .19
      };
      P.buff.groll = 3 + modR('gun', 1);
      P.path = [];
      if (has('w_reload')) {
        P.cd[0] = 0;
        P.mp = Math.min(s.mp, P.mp + [0, 0, 20, 40][augR('w_reload')])
      }
      snd(500, .1, 'triangle', .03, 1.4)
    }
    if (i === 2) {
      const p = aimPt(520),
        RR = 120 * (1 + .15 * modR('gun', 2));
      shoot({
        x: P.x,
        y: P.y,
        vx: Math.cos(AN(P, p)) * 800,
        vy: Math.sin(AN(P, p)) * 800,
        owner: 'g',
        dmg: 0,
        r: 6,
        life: Math.max(.05, D(P, p) / 800),
        kind: 'orb',
        col: '#fff6c8'
      });
      zone({
        k: 'circle',
        owner: 'p',
        x: p.x,
        y: p.y,
        r: RR,
        delay: Math.max(.1, D(P, p) / 800),
        dmg: skD(2),
        stun: .8 + .2 * modR('gun', 2),
        sk: 'E',
        col: '#fff6c8',
        onFire: z => {
          ringFx(z.x, z.y, RR, '#ffffff', .4);
          burst(z.x, z.y, '#fff6c8', 30, 300);
          if (has('e_burn')) zone({
            k: 'circle',
            owner: 'p',
            x: z.x,
            y: z.y,
            r: RR,
            delay: .01,
            dmg: skD(2) * .15 * aV('e_burn', [1, 1.5, 2]),
            dur: 3,
            tick: .5,
            tickMul: 1,
            sk: 'E',
            col: '#ff8a3a'
          })
        }
      })
    }
    if (i === 3) {
      const dur = 3 + modR('gun', 3),
        rate = 8 + 2 * modR('gun', 3),
        n = Math.round(dur * rate);
      P.buff.barrage = dur;
      for (let k = 0; k < n; k++) afterRaw(k / rate, () => {
        if (!P || P.dead) return;
        const ts = nearList(P.x, P.y, 520, 4);
        if (!ts.length) return;
        const t = ts[(Math.random() * ts.length) | 0],
          g = AN(P, t);
        shoot({
          x: P.x + Math.cos(g) * 14,
          y: P.y + Math.sin(g) * 14,
          vx: Math.cos(g) * 1200,
          vy: Math.sin(g) * 1200,
          spd: 1200,
          home: t,
          owner: 'p',
          dmg: skD(3),
          type: 'p',
          crit: 1,
          sk: 'R',
          r: 6,
          life: .6,
          kind: 'shard',
          col: '#ffe08a'
        });
        P.atk = .15;
        if (k % 2) snd(1100, .04, 'square', .02, .3)
      });
      if (has('r_big')) after(dur, () => {
        if (!P || P.dead) return;
        const t = nearestE(P.x, P.y, 600);
        if (t) {
          const g = AN(P, t);
          shoot({
            x: P.x,
            y: P.y,
            vx: Math.cos(g) * 1400,
            vy: Math.sin(g) * 1400,
            spd: 1400,
            home: t,
            owner: 'p',
            dmg: s.ad * aV('r_big', [3, 4.5, 6]) * (1 + s.skd),
            type: 'p',
            crit: 1,
            sk: 'R',
            r: 12,
            life: .8,
            kind: 'big',
            col: '#ffd27a'
          });
          shake = 6;
          snd(120, .3, 'sawtooth', .06, .5)
        }
      })
    }
  } else if (h === 'pal') {
    const hm = G.nbr === 'hammer',
      pd = i => skD(i),
      ty = 'm';
    if (i === 0) {
      const st = 1 + .3 * modR('pal', 0) + (!hm && has('pl_qst') ? .5 : 0),
        dm = pd(0) * (1 + .15 * modR('pal', 0));
      let hit = 0;
      if (hm) {
        const fire = g => shoot({
          x: P.x,
          y: P.y,
          vx: Math.cos(g) * 850,
          vy: Math.sin(g) * 850,
          owner: 'p',
          dmg: dm,
          type: 'm',
          sk: 'Q',
          r: 16,
          pierce: true,
          life: .7,
          kind: 'big',
          col: '#bfe3ff',
          onHit: t => {
            if (!t.dead) hitEnemy(t, 1, 'm', {
              src: 'Q',
              stun: st * .6
            })
          }
        });
        fire(a);
        snd(500, .15, 'triangle', .04, 1.2)
      } else {
        const RR = 130,
          cx = P.x + Math.cos(a) * 60,
          cy = P.y + Math.sin(a) * 60,
          shr = AV('pl_qar', [5, 10, 15]);
        for (const e of S.enemies)
          if (!e.dead && Math.hypot(e.x - cx, e.y - cy) < RR + e.r) {
            hitEnemy(e, dm, ty, {
              crit: 1,
              src: 'Q',
              stun: st,
              shred: shr
            });
            hit++
          } if (has('pl_qs')) {
          const v = aV('pl_qs', [10, 15, 20]);
          for (const o of allyList(220, P.x, P.y, 0)) giveSh(o, v)
        }
        ringFx(cx, cy, RR, '#ffe08a', .35);
        burst(cx, cy, '#c9a27a', 20, 220);
        shake = Math.max(shake, 4);
        P.atk = .25;
        snd(160, .2, 'sawtooth', .05, .6)
      } {
        const cv = coreV('c_pal');
        if (cv && (hit || hm)) {
          P.shield = Math.min(s.hp * .5, (P.shield || 0) + s.hp * cv);
          ringFx(P.x, P.y, 26, '#ffe08a', .4)
        }
      }
    }
    if (i === 1) {
      const RR = hm ? 280 : 154,
        dur = (hm ? 3 : 2) + modR('pal', 1) + (!hm && has('pl_wd') ? 1 : 0);
      if (!hm && has('pl_ws')) {
        const v = aV('pl_ws', [4, 7, 10]);
        for (const o of allyList(RR, P.x, P.y, 0)) giveSh(o, v)
      }
      for (const e of S.enemies)
        if (!e.dead && D(e, P) < RR + e.r) {
          e.tauntP = T + dur;
          e.aggro = 1;
          if (hm) hitEnemy(e, pd(1), 'm', {
            src: 'W'
          })
        } P.buff.guard = dur;
      if (hm) P.shield = Math.min(s.hp * .6, (P.shield || 0) + s.hp * .15);
      ringFx(P.x, P.y, RR, '#ffd86b', .5);
      txt(P.x, P.y - 44, '도발!', '#ffd86b', 16);
      snd(260, .3, 'square', .05, .8)
    }
    if (i === 2) {
      const sp = 900 * (1 + .15 * modR('pal', 2));
      P.dash = {
        vx: Math.cos(a) * sp,
        vy: Math.sin(a) * sp,
        t: .26,
        hit: new Set(),
        dmg: pd(2),
        type: 'm',
        stun: hm ? .8 : (has('pl_est') ? .5 : 0),
        end: () => {
          const r = modR('pal', 2);
          if (r) P.shield = Math.min(s.hp * .5, (P.shield || 0) + s.hp * .04 * r);
          if (has('e_wall')) P.buff.pwall = 2;
          if (hm) {
            P.shield = Math.min(s.hp * .6, (P.shield || 0) + s.hp * .07);
            ringFx(P.x, P.y, 26, '#bfe3ff', .4)
          } else {
            const sv = s.hp * (has('pl_ec') ? aV('pl_ec', [.18, .21, .24]) : .15) * (1 + s.ally) * (1 + (s.shp || 0));
            for (const m of mercs)
              if (!m.dead) m.sh = Math.min(m.mhp * .6, (m.sh || 0) + sv);
            if (MP.on && MP.inGame)
              for (const o of MP.peers.values())
                if (o.inG && o.sc === S.key && !o.dead) mpSend(['sh', o.peer, Math.round(sv), 0]);
            if (has('pl_eself')) P.shield = Math.min(s.hp * .6, (P.shield || 0) + sv);
            ringFx(P.x, P.y, 60, '#ffe08a', .4)
          }
        }
      };
      P.path = [];
      snd(220, .2, 'sawtooth', .04, 1.8)
    }
    if (i === 3) {
      const RR = 220 * (1 + .15 * modR('pal', 3)) * (hm ? 1 : 1 + AV('pl_rr', [.15, .3, .45])),
        hv = (!hm && has('pl_rh') ? aV('pl_rh', [.2, .25, .3]) : .15) + .05 * modR('pal', 3);
      if (!hm && has('pl_rs'))
        for (const o of allyList(RR + 100, P.x, P.y, 0)) giveSh(o, s.hp * .1);
      const judge = m => {
        for (const e of S.enemies)
          if (!e.dead && D(e, P) < RR + e.r) hitEnemy(e, pd(3) * m, ty, {
            src: 'R',
            stun: !hm && m === 1 ? 1.5 : 0
          });
        if (hm) zone({
          k: 'circle',
          owner: 'p',
          x: P.x,
          y: P.y,
          r: RR,
          delay: .01,
          dmg: pd(3) * .1 * m,
          type: 'm',
          dur: 4,
          tick: .5,
          tickMul: 1,
          sk: 'R',
          col: '#bfe3ff'
        });
        ringFx(P.x, P.y, RR, '#fff2b0', .6);
        burst(P.x, P.y, '#fff2b0', 40, 300);
        shake = 8;
        snd(110, .5, 'sawtooth', .06, .5)
      };
      judge(1);
      healP(s.hp * hv);
      for (const m of mercs)
        if (!m.dead && D(m, P) < RR + 100) m.hp = Math.min(m.mhp, m.hp + m.mhp * hv);
      if (MP.on && MP.inGame)
        for (const o of MP.peers.values())
          if (o.inG && o.sc === S.key && !o.dead && D(o, P) < RR + 100) mpSend(['hl', o.peer, hv, 0, 0]);
      if (has('r_wrath')) after(.6, () => {
        if (P && !P.dead) judge(aV('r_wrath', [.6, .8, 1]))
      })
    }
  } else if (h === 'bard') {
    const dis = G.nbr === 'dis',
      hb = (G.nbr === 'harm' ? 1.5 : 1),
      near = r => MP.on && MP.inGame ? [...MP.peers.values()].filter(o => o.inG && o.sc === S.key && !o.dead && D(o, P) < r) : [];
    const song = (m = 1) => {
      if (dis) {
        for (const e of S.enemies)
          if (!e.dead && D(e, P) < 260 + e.r) hitEnemy(e, (60 + .9 * s.ap) * (1 + s.skd) * SKB * m, 'm', {
            src: i === 3 ? 'R' : 'Q'
          });
        ringFx(P.x, P.y, 260, '#ff9ad0', .45);
        return
      }
      const dur = (6 + modR('bard', 0) + (G.nbr === 'harm' ? 2 : 0)) * (m < 1 ? .5 : 1);
      P.buff.bsong = Math.max(P.buff.bsong || 0, dur);
      P.bsV = (.25 + .05 * modR('bard', 0)) * hb * (m < 1 ? .5 : 1) * (1 + (s.buffp || 0));
      if (has('q_tempo')) P.buff.btempo = dur;
      for (const mm of mercs)
        if (!mm.dead) {
          mm.bsT = T + dur;
          mm.bsV = P.bsV
        } bardPets(dur, P.bsV, 0);
      for (const o of near(400)) mpSend(['bs', o.peer, +dur.toFixed(2), +P.bsV.toFixed(3)]);
      calc();
      after(dur + .05, () => {
        if (P) calc()
      });
      ringFx(P.x, P.y, 90, '#9fe7a8', .5)
    };
    const chord = (m = 1) => {
      if (dis) {
        for (const e of S.enemies)
          if (!e.dead && D(e, P) < 260 + e.r) hitEnemy(e, (45 + .7 * s.ap) * (1 + s.skd) * SKB * m * (1 + .2 * modR('bard', 1)), 'm', {
            src: i === 3 ? 'R' : 'W',
            slow: .4
          });
        ringFx(P.x, P.y, 260, '#c89aff', .45);
        return
      }
      const sv = (s.hp * .12 + .8 * s.ap) * (1 + s.ally) * hb * (1 + .2 * modR('bard', 1)) * m * (1 + (s.shp || 0));
      P.shield = Math.min(s.hp * .6, (P.shield || 0) + sv);
      if (has('w_heal')) healP(s.hp * aV('w_heal', [.05, .08, .11]) * m);
      for (const mm of mercs)
        if (!mm.dead) {
          mm.sh = Math.min(mm.mhp * .6, (mm.sh || 0) + sv)
        } bardPets(0, 0, sv);
      for (const o of near(400)) mpSend(['sh', o.peer, Math.round(sv), 0]);
      ringFx(P.x, P.y, 90, '#bfe3ff', .5)
    };
    if (i === 0) {
      song();
      snd(660, .3, 'sine', .05, 1.5)
    }
    if (i === 1) {
      chord();
      snd(520, .3, 'triangle', .05, 1.3)
    }
    const eplay = (m = 1) => {
      if (G.nbr === 'harm') {
        const d = 6 * (m < 1 ? .5 : 1);
        P.buff.bslow = Math.max(P.buff.bslow || 0, d);
        ringFx(P.x, P.y, 90, '#a8d8ff', .4);
        return
      }
      const wave = (g, mm) => shoot({
        x: P.x,
        y: P.y,
        vx: Math.cos(g) * 760,
        vy: Math.sin(g) * 760,
        owner: 'p',
        dmg: skD(2) * mm,
        type: 'm',
        sk: i === 3 ? 'R' : 'E',
        r: 16,
        pierce: true,
        life: .75,
        kind: 'wave',
        col: '#e8d0ff',
        onHit: t => {
          if (!t.dead) {
            t.slowT = 1.5;
            t.slowA = .3
          }
        }
      });
      const xr = modR('bard', 2);
      for (let k = -xr; k <= xr; k++) wave(a + k * .25, m);
      if (has('e_echo')) after(.5, () => {
        if (P) wave(a, aV('e_echo', [.6, .8, 1]) * m)
      })
    };
    if (i === 2) {
      eplay();
      snd(880, .15, 'sine', .04, .6)
    }
    if (i === 3) {
      const dur = 6 + 2 * modR('bard', 3),
        n = Math.floor(dur / 2);
      P.buff.bchoir = dur;
      for (let k = 0; k < n; k++) afterRaw(k * 2, () => {
        if (!P || P.dead) return;
        song(.5);
        chord(.5);
        eplay(.5)
      });
      if (has('r_finale')) after(dur, () => {
        if (!P || P.dead) return;
        for (const e of S.enemies)
          if (!e.dead && D(e, P) < 300 + e.r) hitEnemy(e, (120 + 1.5 * s.ap) * (1 + s.skd) * aV('r_finale', [1, 1.5, 2]), 'm', {
            src: 'R'
          });
        ringFx(P.x, P.y, 300, '#ffd27a', .6);
        shake = 6
      });
      snd(440, .5, 'sine', .05, 2)
    }
  } else if (h === 'ele') {
    if (i === 0) {
      const p = aimPt(700),
        hm = has('q_home') ? nearestE(mouse.x, mouse.y, aV('q_home', [240, 320, 400])) : null;
      const fb = (ang, home) => shoot({
        x: P.x,
        y: P.y,
        vx: Math.cos(ang) * 680,
        vy: Math.sin(ang) * 680,
        spd: 680,
        home,
        owner: 'p',
        dmg: 0,
        r: 11,
        life: home ? 1.6 : D(P, p) / 680 + .02,
        kind: 'fire',
        col: '#ff9a4a',
        ex: {
          r: 95,
          dmg: skD(0),
          type: 'm',
          src: 'Q',
          burn: has('q_burn') ? aV('q_burn', [1, 1.5, 2]) : 0,
          cluster: has('q_cluster') ? aV('q_cluster', [4, 6, 8]) : 0
        }
      });
      fb(a, hm);
      {
        const off = [.2, -.2, .4];
        for (let k = 0; k < modR('ele', 0); k++) fb(a + off[k], null)
      }
      snd(400, .18, 'sawtooth', .03, .6)
    }
    if (i === 1) {
      for (const e of S.enemies)
        if (!e.dead && D(e, P) < 170 + e.r) hitEnemy(e, skD(1), 'm', has('w_freeze') ? {
          stun: aV('w_freeze', [1.2, 1.6, 2]),
          src: 'W'
        } : {
          slow: .4,
          src: 'W'
        });
      fx.push({
        k: 'frost',
        x: P.x,
        y: P.y,
        r: 170,
        life: .75,
        ml: .75,
        sd: Math.random() * 6
      });
      ringFx(P.x, P.y, 170, '#a8e6ff', .35);
      burst(P.x, P.y, '#d8f5ff', 18, 260);
      snd(1000, .3, 'sine', .04, .4);
      if (has('w_shard')) {
        const SN = aV('w_shard', [8, 12, 16]);
        for (let k = 0; k < SN; k++) {
          const g = k * 6.283 / SN;
          shoot({
            x: P.x,
            y: P.y,
            vx: Math.cos(g) * 760,
            vy: Math.sin(g) * 760,
            owner: 'p',
            dmg: skD(1) * .6,
            type: 'm',
            sk: 'W',
            r: 8,
            pierce: true,
            life: .6,
            kind: 'shard',
            col: '#d8f5ff'
          })
        }
      }
    }
    if (i === 2) {
      const p = aimPt(650);
      let cur = nearestE(p.x, p.y, 260) || autoTgt();
      if (!cur) {
        log('번개를 떨어뜨릴 대상이 없습니다.', '#a89a86');
        return
      }
      const J = 4 + modR('ele', 2),
        hit = new Set();
      let dm = skD(2) * (1 + .15 * modR('ele', 2)),
        px = P.x,
        py = P.y - 30,
        last = cur;
      for (let k = 0; k <= J && cur; k++) {
        const c = cur,
          x0 = px,
          y0 = py,
          d = dm;
        after(k * .09, () => {
          fx.push({
            k: 'bolt',
            x: x0,
            y: y0,
            x2: c.x,
            y2: c.y - 10,
            life: .25,
            ml: .25
          });
          if (!c.dead) hitEnemy(c, d, 'm', {
            src: 'E',
            stun: has('e_static') ? aV('e_static', [.4, .6, .8]) : 0
          });
          burst(c.x, c.y, '#cdb4ff', 8, 140)
        });
        hit.add(c);
        last = c;
        px = c.x;
        py = c.y - 10;
        dm *= .85;
        let nx = null,
          bd = 260;
        for (const o of S.enemies) {
          if (o.dead || hit.has(o)) continue;
          const dd = D(o, c);
          if (dd < bd) {
            bd = dd;
            nx = o
          }
        }
        cur = nx
      }
      if (has('e_overload')) {
        const L2 = last;
        after((J + 1) * .09, () => zone({
          k: 'circle',
          owner: 'p',
          x: L2.x,
          y: L2.y,
          r: 130,
          delay: .05,
          dmg: skD(2) * aV('e_overload', [.8, 1.1, 1.4]),
          type: 'm',
          sk: 'E',
          col: '#cdb4ff',
          onFire: z => {
            ringFx(z.x, z.y, 130, '#e6d9ff', .4);
            burst(z.x, z.y, '#cdb4ff', 20, 240)
          }
        }))
      }
      snd(1400, .15, 'sawtooth', .04, .3)
    }
    if (i === 3) {
      const p = aimPt(700);
      const met = (x, y, dl, m) => zone({
        k: 'circle',
        owner: 'p',
        x,
        y,
        r: 190,
        delay: dl,
        dmg: skD(3) * m,
        sk: 'R',
        type: 'm',
        col: '#ff6b3a',
        meteor: 1,
        onFire: z => {
          ringFx(z.x, z.y, 190, '#ffb36b', .6);
          burst(z.x, z.y, '#ff8a3a', 50, 340);
          shake = 12;
          snd(70, .6, 'sawtooth', .08, .4);
          if (has('r_lava')) zone({
            k: 'circle',
            owner: 'p',
            x: z.x,
            y: z.y,
            r: 170,
            delay: .01,
            dmg: skD(3) * .1,
            dur: aV('r_lava', [4, 6, 8]),
            tick: .5,
            tickMul: 1,
            type: 'm',
            sk: 'R',
            col: '#ff5a2a'
          });
          {
            const fr = modR('ele', 3);
            if (fr) zone({
              k: 'circle',
              owner: 'p',
              x: z.x,
              y: z.y,
              r: 160,
              delay: .01,
              dmg: skD(3) * .1,
              dur: fr + 1,
              tick: .5,
              tickMul: 1,
              type: 'm',
              sk: 'R',
              col: '#ff7a2a'
            })
          }
        }
      });
      met(p.x, p.y, .85, 1);
      if (has('r_multi'))
        for (let k = 0; k < aV('r_multi', [2, 3, 4]); k++) {
          const q = R(0, 6.28),
            rr = R(110, 190);
          met(p.x + Math.cos(q) * rr, p.y + Math.sin(q) * rr, 1.15 + k * .3, .6)
        }
    }
  }
  if (i < 4) {
    {
      const ov = coreV('c_overload');
      if (ov && T >= (P.ovlT || -99)) {
        P.ovlT = T + 3;
        after(1, () => {
          if (!P || P.dead) return;
          const t = nearestE(P.x, P.y, 420),
            x = t ? t.x : P.x,
            y = t ? t.y : P.y;
          zone({
            k: 'circle',
            owner: 'p',
            x,
            y,
            r: 110,
            delay: .01,
            dmg: (P.st.ad + P.st.ap) * ov,
            type: 'm',
            sk: 'core',
            col: '#cdb4ff',
            onFire: z => {
              ringFx(z.x, z.y, 110, '#e6d9ff', .4);
              burst(z.x, z.y, '#cdb4ff', 18, 240)
            }
          })
        })
      }
    }
    if (P.h === 'ele' && Math.random() < coreV('c_ele')) {
      const ii = i;
      after(.3, () => {
        if (!P || P.dead) return;
        const m0 = P.mp,
          c0 = P.cd[ii];
        P.mp = 9999;
        try {
          castRaw(ii)
        } catch (e) {}
        P.mp = m0;
        P.cd[ii] = c0;
        txt(P.x, P.y - 48, '원소 공명!', '#cdb4ff', 14)
      })
    } {
      const av = coreV('c_aegis');
      if (av && T >= (P.aegT || -99)) {
        P.aegT = T + 10;
        const add = Math.max(0, Math.min(P.st.hp * .3, (P.shield || 0) + P.st.hp * av) - (P.shield || 0));
        P.shield = (P.shield || 0) + add;
        ringFx(P.x, P.y, 26, '#bfe3ff', .4);
        after(3, () => {
          if (P) P.shield = Math.max(0, (P.shield || 0) - add)
        })
      }
    }
    if (coreV('c_swift')) P.buff.swift = 2
  }
  if (i < 4) {
    const mc = mpc(i);
    P.mp -= mc;
    if (P.h === 'sni' && i === 2) {
      P.mch = (P.mch || 0) - 1;
      P.mineLock = T + .5;
      if (P.cd[2] <= 0) P.cd[2] = skCd(2)
    } else P.cd[i] = skCd(i);
    if (myOn('sanct') && mc > 0) healP(mc * .1);
    if (myOn('infst') && Math.random() < .15) {
      P.cd[i] = 0;
      txt(P.x, P.y - 46, '무한: 재사용 초기화', '#ffb48a', 14);
      ringFx(P.x, P.y, 36, '#ffb46a', .35)
    }
    if (myOn('sgrail') && P.h === 'pri' && (i === 1 || i === 2 || i === 3)) {
      P.buff.sgr = 3
    }
  } else P.cd[i] = SPELLS[i - 4].cd
}

function basicAtk(e) {
  const s = P.st;
  if (P.h === 'sni' && has('sn_wcrit') && P.buff.stealth > 0) {
    P.buff.stealth = 0;
    P.fcN = 1
  }
  let dmg = s.ad,
    type = 'p';
  if (P.h === 'pri') {
    dmg = s.ad + .5 * s.ap;
    type = 'm'
  } else if (P.h === 'bard') {
    dmg = s.ad + .45 * s.ap;
    type = 'm'
  } else if (P.h === 'pal' && G.nbr === 'hammer') {
    dmg = s.ad * .5 + .7 * s.ap;
    type = 'm'
  } else if (P.h === 'gun' && G.nbr === 'cannon') {
    dmg *= 2.3
  } else if (P.h === 'ele' || P.h === 'nec') {
    dmg = s.ad + .35 * s.ap;
    type = 'm'
  }
  dmg *= 1 + s.bas;
  if (P.buff.emp) {
    dmg *= 1.6 + .2 * modR('trk', 2);
    P.buff.emp = 0
  }
  P.atk = .25;
  P.face = AN(P, e);
  {
    const gap = P.lastSw ? T - P.lastSw : 1;
    P.lastSw = T;
    P.atkA = {
      t0: T,
      dur: Math.min(.85, Math.max(.28, gap * .85))
    }
  }
  P.cnt = (P.cnt || 0) + 1;
  {
    const tv = coreV('c_thunder');
    if (tv && P.cnt % 3 === 0) {
      for (const o of nearList(e.x, e.y, 320, 3)) {
        fx.push({
          k: 'bolt',
          x: e.x,
          y: e.y,
          x2: o.x,
          y2: o.y,
          life: .25,
          ml: .25
        });
        hitEnemy(o, dmg * tv, 'm', {
          src: 'core'
        })
      }
      snd(1400, .12, 'square', .03, .4)
    }
  }
  if (false) {
    const ov = 0;
    if (ov) zone({
      k: 'circle',
      owner: 'p',
      x: e.x,
      y: e.y,
      r: 110,
      delay: .12,
      dmg: dmg * ov,
      type,
      sk: 'core',
      col: '#cdb4ff',
      onFire: z => {
        ringFx(z.x, z.y, 110, '#e6d9ff', .4);
        burst(z.x, z.y, '#cdb4ff', 18, 240)
      }
    })
  }
  if (HEROES[P.h].melee) {
    const meleeHit = () => {
      if (!P || P.dead) return;
      if (!e.dead && D(P, e) < pRng() + e.r + P.r + 50) hitEnemy(e, dmg, type, {
        crit: 1,
        ls: 1,
        src: 'atk'
      });
      if (P.h !== 'glad') arcFx(P.x, P.y, P.face, 58, '#fff2d6');
      else slashFx(P.x, P.y, P.face);
      if (has('gl_aoe') && Math.random() < aV('gl_aoe', [.15, .2, .25])) {
        for (const o of S.enemies)
          if (!o.dead && o !== e && D(o, e) < 100 + o.r) hitEnemy(o, dmg * .6, type, {
            crit: 1,
            src: 'atk'
          });
        ringFx(e.x, e.y, 100, '#ffe0b0', .25);
        after(.04, () => {
          if (P) slashFx(P.x, P.y, P.face, 1)
        })
      }
      if (has('gl_wave') && Math.random() < aV('gl_wave', [.15, .2, .25])) {
        const f = P.face;
        shoot({
          x: P.x,
          y: P.y,
          vx: Math.cos(f) * 820,
          vy: Math.sin(f) * 820,
          owner: 'p',
          dmg: dmg * .8,
          sk: 'atk',
          r: 15,
          pierce: true,
          life: .55,
          kind: 'wave',
          col: '#fff2d6',
          crit: 1
        })
      }
      if (P.h === 'barb') {
        if (has('br_as') && Math.random() < aV('br_as', [.3, .35, .4])) {
          P.bstk = P.bstkT > T ? Math.min(5, (P.bstk || 0) + 1) : 1;
          P.bstkT = T + 2
        }
        if (has('br_wcd') && Math.random() < .25) P.cd[1] = Math.max(0, P.cd[1] - aV('br_wcd', [.33, .66, 1]))
      }
      if (P.h === 'pal' && G.nbr === 'guard') {
        if (has('pl_ah') && Math.random() < .3) {
          const al = allyList(null, 0, 0, 1);
          if (al.length) {
            const t = al.reduce((a, b) => hpFr(b) < hpFr(a) ? b : a);
            giveHeal(t, 5 + .3 * P.st.ap)
          }
        }
        if (has('pl_as') && Math.random() < .3) {
          const al = allyList(null, 0, 0, 1);
          if (al.length) {
            const t = al.reduce((a, b) => hpFr(b) < hpFr(a) ? b : a);
            giveSh(t, 3 + .05 * (t === P ? P.st.hp : (t.mhp || 0)))
          }
        }
      }
    };
    if (P.h === 'glad' && P.atkA) after(P.atkA.dur * .45, meleeHit);
    else meleeHit()
  } else if (P.h === 'gun') {
    const tw = G.nbr === 'twin';
    fireBasic(e, tw ? dmg * .6 : dmg, type);
    if (tw) after(.06, () => {
      if (!e.dead && P && !P.dead) fireBasic(e, dmg * .6, type, 1)
    });
    if (P.buff.groll > 0) after(.1, () => {
      if (!e.dead && P && !P.dead) fireBasic(e, dmg * .6, type, 1)
    });
    {
      const cg = coreV('c_gun');
      if (cg && P.cnt % 5 === 0)
        for (let k = 1; k <= cg; k++) after(.05 * k, () => {
          if (!e.dead && P && !P.dead) fireBasic(e, dmg * .6, type, 1)
        })
    }
  } else {
    fireBasic(e, dmg, type);
    if (P.h === 'trk' && P.buff.troll > 0) {
      P.buff.troll = 0;
      const tm = has('tr_wd') ? aV('tr_wd', [.8, 1, 1.2]) : .6;
      after(.1, () => {
        if (!e.dead && P && !P.dead) fireBasic(e, dmg * tm, type, 1)
      })
    }
    if (P.h === 'trk' && P.buff.focus > 0 && has('w_double'))
      for (let k = 1; k <= aV('w_double', [1, 2, 3]); k++) after(.12 * k, () => {
        if (!e.dead && !P.dead) fireBasic(e, dmg, type, 1)
      })
  }
}

function fireBasic(e, dmg, type, quiet) {
  const trk = P.h === 'trk' || P.h === 'sni' || P.h === 'gun',
    gn = P.h === 'gun',
    cn = gn && G.nbr === 'cannon',
    sp = trk ? 950 : 720,
    f = AN(P, e),
    col = P.h === 'sni' || gn ? '#ffe08a' : P.h === 'bard' ? '#e8d0ff' : trk ? '#f3ead9' : P.h === 'nec' ? '#9bff7a' : P.h === 'pri' ? '#fff2b0' : '#cdb4ff',
    kind = gn ? (cn ? 'big' : 'shard') : trk ? 'arrow' : 'bolt',
    ch = trk ? (has('a_ricochet') ? aV('a_ricochet', [1, 1, 2]) : 0) : (has('a_chain') ? aV('a_chain', [2, 3, 4]) : 0),
    cm = trk ? aV('a_ricochet', [.7, .85, 1]) : .6,
    wb = P.h === 'trk' && P.buff.focus2 > 0 ? 1 : 0;
  const fcN = P.fcN ? (P.fcN = 0, 1) : 0,
    tpi = P.h === 'trk' && has('tr_pierce'),
    mk = (ang, home, m) => shoot({
      x: P.x + Math.cos(ang) * 14,
      y: P.y + Math.sin(ang) * 14,
      vx: Math.cos(ang) * sp,
      vy: Math.sin(ang) * sp,
      spd: sp,
      home,
      owner: 'p',
      dmg: dmg * m,
      type,
      crit: 1,
      ls: 1,
      sk: 'atk',
      life: 1.4,
      kind,
      col,
      pierce: tpi,
      pAfter: tpi ? aV('tr_pierce', [.5, .7, .9]) : 0,
      rehome: P.h === 'trk' && has('tr_home'),
      fcrit: m === 1 ? fcN : 0,
      onHit: (ch || wb || cn) && m === 1 ? (t, p) => {
        if (cn) zone({
          k: 'circle',
          owner: 'p',
          x: t.x,
          y: t.y,
          r: 70,
          delay: .01,
          dmg: dmg * .5,
          type,
          sk: 'atk',
          col: '#ffb36b'
        });
        if (ch) chain(t, dmg * cm, type, 'atk', ch, col, p.hit, kind);
        if (wb && !t.dead) {
          hitEnemy(t, P.st.ad * .35, 'p', {
            src: 'R'
          });
          fx.push({
            k: 'arrow',
            x: t.x,
            y: t.y,
            life: .2,
            ml: .2
          })
        }
        if (wb && has('tr_rx')) {
          const f = Math.max(0, Math.min(1, 1 - D(P, t) / Math.max(1, pRng()))),
            xr = 50 + 20 * f,
            xm = .4 + .4 * f;
          for (const o of S.enemies)
            if (!o.dead && D(o, t) < xr + o.r) hitEnemy(o, dmg * xm, 'p', {
              src: 'R'
            });
          ringFx(t.x, t.y, xr, '#ffb36b', .25)
        }
      } : null
    });
  mk(f, e, 1);
  if (P.h === 'trk' && P.buff.focus2 > 0 && has('tr_rm')) {
    const nm = aV('tr_rm', [1, 2, 3]),
      dm = aV('tr_rm', [.3, .4, .5]);
    for (let k = 1; k <= nm; k++) {
      const off = (k % 2 ? 1 : -1) * Math.ceil(k / 2) * .26;
      mk(f + off, null, dm)
    }
  }
  if (!quiet) snd(trk ? 820 : 620, .05, 'triangle', .02, .6)
}

function shoot(o) {
  if (o.owner === 'e' && !o.remote && !o.fast0) {
    o.fast0 = 1;
    const k = dsp().pj;
    o.vx *= k;
    o.vy *= k;
    if (o.spd) o.spd *= k;
    if (o.life) o.life /= k
  }
  if (CURM && o.owner === 'p') {
    if (!o.mid) o.mid = CURM.id;
    if (o.sk === 'pet') o.sk = 'merc'
  }
  if (o.owner === 'p' && !o.remote && vfxOk()) mpSend(['vp', r1(o.x), r1(o.y), r1(o.vx), r1(o.vy), o.r || 6, String(o.col || ''), +(+(o.life || 2)).toFixed(2), o.kind || 'orb']);
  if (MP.on && MP.host && o.owner === 'e' && !o.remote) mpSend(['pj', r1(o.x), r1(o.y), r1(o.vx), r1(o.vy), r1(o.dmg), o.r || 6, o.col || '', o.slow || 0, +(o.life || 2).toFixed(2), o.burn ? 1 : 0, o.kind || 'orb']);
  if (!o.spr) {
    const sp = projSpr(o);
    if (sp) o.spr = sp
  }
  if (o.spr && P && !o.oy && Math.hypot(o.x - P.x, o.y - P.y) < 26) {
    const m = h2Muz(Math.atan2(o.vy, o.vx));
    if (m) {
      o.x = m.x;
      o.y = P.y;
      o.oy = m.oy
    }
  }
  proj.push(Object.assign({
    life: 2,
    r: 6,
    pierce: false,
    hit: new Set()
  }, o))
}

function pShot() {
  if (!P || P.acd > 0 || P.buff.bwhirl > 0 || (S.key === 'town' && !S.dummyAt)) return;
  const R0 = pRng() + P.r;
  const tt = P.tgt && !P.tgt.dead && S.enemies.includes(P.tgt) ? P.tgt : null;
  let b = null,
    bd = 1e9;
  for (const e of (tt && D(P, tt) - tt.r <= R0 && losOK(P, tt) ? [tt] : S.enemies)) {
    if (e.dead) continue;
    const d = D(P, e) - e.r;
    if (d <= R0 && d < bd && losOK(P, e)) {
      bd = d;
      b = e
    }
  }
  if (!b) return;
  P.acd = 1 / aspd();
  const mf = P.face;
  P.face = AN(P, b);
  basicAtk(b);
  P.shotF = T + .25
}

function after(t, fn) {
  if (CASTING && t <= 1.5) t /= castSpd();
  later.push({
    t,
    fn,
    cm: CURM
  })
}

function afterRaw(t, fn) {
  later.push({
    t,
    fn,
    cm: CURM
  })
}

function barbPas() {
  if (!P || P.h !== 'barb') return 0;
  const f = Math.max(0, Math.min(1, (1 - P.hp / Math.max(1, P.st.hp)) / .7));
  return f * (1 + (has('br_p1') ? aV('br_p1', [.25, .5, .75]) : 0)) * (1 + ((G.salt && G.salt.pas) || 0))
}

function sniPas(e) {
  if (!P || P.h !== 'sni' || !e) return 0;
  const sh = has('sn_p2') ? 50 : 0,
    bon = AV('sn_p1', [.05, .1, .15]),
    tier = [.15 + bon, .2 + bon, .25 + bon];
  let v;
  if (P.bombT > 0) v = tier[2];
  else {
    const d = D(P, e);
    v = d >= 500 - sh + 1 ? tier[2] : d >= 450 - sh + 1 ? tier[1] : d >= 400 - sh ? tier[0] : 0
  }
  if (P.bombT > 0) v *= has('sn_rp') ? aV('sn_rp', [1.7, 1.9, 2.1]) : 1.5;
  return v * (1 + ((G.salt && G.salt.pas) || 0))
}

function sniCast(i, s, a) {
  if (i === 0) {
    if (G.nbr === 'flag') {
      const cur = pets.filter(q => !q.dead && !q.mo && q.k.startsWith('arty'));
      if (cur.length >= artyCap()) cur[0].dead = true;
      pets = pets.filter(q => !q.dead);
      const p = aimPt(500);
      const q = addPet(skX(0) >= 2 ? 'arty2' : 'arty', p.x, p.y, 10);
      if (!walk(q.x, q.y, q.r)) {
        q.x = P.x;
        q.y = P.y
      }
      snd(400, .2, 'square', .04, .6);
      return true
    }
    P.shots = (P.shots || 0) + 1;
    let n = 1 + Math.min(2, Math.floor(Math.min(1, s.cr) / .25));
    let fc = 0;
    if (P.buff.stealth > 0 && has('sn_wcrit')) {
      fc = 1;
      P.buff.stealth = 0
    }
    const dmg = skD(0) * (1 + (G.nbr === 'rifle' ? .15 : 0)) * (P.bombT > 0 && has('sn_rq') ? aV('sn_rq', [1.2, 1.4, 1.6]) : 1);
    const rb = 0,
      spl = null,
      qcr = AV('sn_qcr', [.1, .2, .3]),
      qcd = AV('sn_qcd', [.2, .4, .6]);
    const a0 = AN(P, mouse);
    for (let k = 0; k < n; k++) after(k * .07, () => {
      if (!P || P.dead) return;
      const g = a0 + (k ? R(-.05, .05) : 0);
      shoot({
        x: P.x + Math.cos(g) * 18,
        y: P.y + Math.sin(g) * 18,
        vx: Math.cos(g) * 1700,
        vy: Math.sin(g) * 1700,
        owner: 'p',
        dmg: k ? dmg * .6 : dmg,
        type: 'p',
        sk: 'Q',
        r: 6,
        life: .42,
        kind: 'big',
        col: '#ffe08a',
        crit: 1,
        crX: qcr,
        cdX: qcd,
        fcrit: k ? 0 : fc,
        pierce: false,
        rngB: rb,
        sx: P.x,
        sy: P.y,
        onHit: spl ? (t, p) => {
          for (const o of S.enemies)
            if (!o.dead && o !== t && D(o, t) < spl[0] + o.r) hitEnemy(o, p.dmg * spl[1], 'p', {
              src: 'Q'
            });
          ringFx(t.x, t.y, spl[0], '#ffe08a', .25)
        } : null
      });
      snd(1500, .05, 'square', .035, .3)
    });
    shake = Math.max(shake, 1.5);
    return true
  }
  if (i === 1) {
    P.buff.stealth = 2 + .5 * skX(1) + AV('sn_wd', [.5, .75, 1]);
    txt(P.x, P.y - 44, '은폐', '#cfe0ff', 15);
    for (const e of S.enemies)
      if (e.tgtP === P) e.tgtP = null;
    burst(P.x, P.y, '#cfe0ff', 14, 140);
    snd(700, .2, 'sine', .03, .5);
    return true
  }
  if (i === 2) {
    if (mines.length >= mineCap()) mines.shift();
    const p = aimPt(650);
    mines.push({
      x: p.x,
      y: p.y,
      arm: .3,
      dmg: (6 + 1.1 * s.ap) * (1 + .15 * skX(2)) * (1 + s.pet)
    });
    snd(500, .1, 'square', .03, .5);
    return true
  }
  if (i === 3) {
    P.bombT = 6 + modR('sni', 3) + AV('sn_rd', [1, 2, 3]);
    P.bombCd = .15;
    log('전략 폭격 개시', '#8fd8ff');
    snd(70, 1, 'sawtooth', .06, .5);
    shake = 6;
    return true
  }
}

function sniReload() {
  return;
  if (!P || P.h !== 'sni' || G.nbr === 'flag' || P.dead) return;
  if (P.ammo === undefined) P.ammo = magCap();
  if (P.reload > 0 || P.ammo >= magCap()) return;
  P.reload = 1.4 * (G.nbr === 'rifle' ? .5 : 1);
  log('재장전 중…', '#ffe08a');
  snd(500, .1, 'square', .03, .6)
}

function sniTick(dt) {
  return;
  if (P.h !== 'sni') return;
  if (P.ammo === undefined) P.ammo = magCap();
  if (P.reload > 0) {
    P.reload -= dt;
    if (P.reload <= 0) {
      const need = magCap() - P.ammo,
        can = Math.min(need, Math.floor(P.mp / 8));
      if (can > 0) {
        P.ammo += can;
        P.mp -= can * 8;
        snd(1200, .08, 'square', .03, .8)
      } else {
        P.reload = 1;
        if (!P.rlMsg || T - P.rlMsg > 3) {
          P.rlMsg = T;
          log('마나가 부족해 재장전하지 못했습니다.', '#8fb4ff')
        }
      }
    }
  }
  for (const m of mines) {
    m.arm -= dt;
    if (m.arm > 0 || m.done) continue;
    const hit = S.enemies.find(e => !e.dead && D(e, m) < e.r + 40);
    if (hit) {
      m.done = 1;
      const R2 = 130 * (1 + AV('sn_ea', [.2, .4, .6])),
        dm = m.dmg;
      zone({
        k: 'circle',
        owner: 'p',
        x: m.x,
        y: m.y,
        r: R2,
        delay: .35,
        dmg: dm,
        type: 'm',
        sk: 'pet',
        stun: 1 + (has('sn_est') ? .5 : 0),
        col: '#ff9a4a',
        onFire: z => {
          ringFx(z.x, z.y, R2, '#ffcf8a', .5);
          burst(z.x, z.y, '#ff8a3a', 26, 260);
          shake = 4
        }
      });
      if (has('w_cluster')) {
        const CN = aV('w_cluster', [3, 5, 7]);
        for (let k = 0; k < CN; k++) {
          const g = k * 6.283 / CN + R(0, .5);
          zone({
            k: 'circle',
            owner: 'p',
            x: m.x + Math.cos(g) * 90,
            y: m.y + Math.sin(g) * 90,
            r: 70,
            delay: .3 + k * .12,
            dmg: dm * .4,
            type: 'm',
            sk: 'W',
            col: '#ffb36b',
            onFire: z => burst(z.x, z.y, '#ffb36b', 10, 180)
          })
        }
      }
      snd(90, .35, 'sawtooth', .06, .5)
    }
  }
  mines = mines.filter(m => !m.done);
  if (P.bombT > 0 && S.key !== 'town') {
    P.bombT -= dt;
    P.bombCd = (P.bombCd || 0) - dt;
    if (P.bombCd <= 0) {
      P.bombCd = has('r_carpet') ? aV('r_carpet', [.25, .18, .12]) : .5;
      const ts = nearList(P.x, P.y, 620, 8);
      if (ts.length) {
        const t = ts[(Math.random() * ts.length) | 0],
          x = t.x + R(-30, 30),
          y = t.y + R(-30, 30);
        zone({
          k: 'circle',
          owner: 'p',
          x,
          y,
          r: 95,
          delay: .275,
          dmg: (2.4 + .65 * P.st.ap) * (1 + .15 * modR('sni', 3)),
          type: 'm',
          sk: 'R',
          meteor: 1,
          col: '#8fd8ff',
          onFire: z => {
            ringFx(z.x, z.y, 95, '#cfefff', .4);
            burst(z.x, z.y, '#8fd8ff', 16, 220)
          }
        })
      }
    }
  }
}

function necSpores() {
  {
    const hv = coreV('c_harvest');
    if (hv && P.h === 'nec') {
      const k = Math.min(hv, Math.floor(G.kills / 30));
      if (k) {
        const ts = nearList(P.x, P.y, 520, k);
        if (ts.length) homingAt(P.x, P.y, Array.from({
          length: k
        }, (_, j) => ts[j % ts.length]), skD(1) * .9, 'm', 'core', '#ff7a2a', 'orb')
      }
    }
  }
  const n = 3 + (G.nbr === 'summon' ? 0 : modR('nec', 1)),
    dmg = skD(1) * (has('w_pierce') ? aV('w_pierce', [1, 1.15, 1.3]) : 1),
    pier = has('w_pierce');
  const a0 = AN(P, mouse);
  for (let k = 0; k < n; k++) after(k * .07, () => {
    if (!P || P.dead) return;
    const g = a0;
    shoot({
      x: P.x,
      y: P.y,
      vx: Math.cos(g) * 950,
      vy: Math.sin(g) * 950,
      owner: 'p',
      dmg,
      type: 'm',
      sk: 'W',
      r: 8,
      pierce: pier,
      life: .42,
      kind: 'orb',
      col: '#9be15d',
      onEnd: has('w_pool') ? p => zone({
        k: 'circle',
        owner: 'p',
        x: p.x,
        y: p.y,
        r: 70,
        delay: .01,
        dmg: dmg * .15,
        dur: aV('w_pool', [2, 3, 4]),
        tick: .5,
        tickMul: 1,
        type: 'm',
        sk: 'W',
        col: '#7dbf3a'
      }) : null
    })
  });
  snd(300, .15, 'triangle', .04, .6)
}

function necTorch(fromW) {
  const n = 3 + modR('nec', 0) + (has('q_army') ? aV('q_army', [2, 3, 4]) : 0),
    dmg = torchD(),
    ts = nearList(P.x, P.y, 560, n),
    src = fromW ? 'W' : 'Q';
  if (ts.length) homingAt(P.x, P.y, Array.from({
    length: n
  }, (_, j) => ts[j % ts.length]), dmg, 'm', src, '#ff8a3a', 'orb');
  else {
    const a0 = AN(P, mouse);
    for (let k = 0; k < n; k++) {
      const g = a0 + (k - (n - 1) / 2) * .15;
      shoot({
        x: P.x,
        y: P.y,
        vx: Math.cos(g) * 820,
        vy: Math.sin(g) * 820,
        owner: 'p',
        dmg,
        type: 'm',
        sk: src,
        r: 6,
        life: .6,
        kind: 'orb',
        col: '#ff8a3a'
      })
    }
  }
  if (!fromW) snd(420, .18, 'sawtooth', .03, .6)
}

function priMeteor() {
  const ts = nearList(P.x, P.y, 560, has('q_twice') ? aV('q_twice', [2, 3, 4]) : 1);
  for (const t of ts) zone({
    k: 'circle',
    owner: 'p',
    x: t.x,
    y: t.y,
    r: 90,
    delay: .5,
    dmg: (3 + .9 * P.st.ap) * (1 + P.st.skd),
    type: 'm',
    sk: 'met',
    meteor: 1,
    col: '#cfe0ff',
    onFire: z => {
      ringFx(z.x, z.y, 90, '#e6f0ff', .4);
      burst(z.x, z.y, '#cfe0ff', 20, 240)
    }
  })
}

function chain(from, dmg, type, src, n, col, hs, kind) {
  const t = nearestE(from.x, from.y, 320, hs);
  if (!t) return;
  const a = AN(from, t);
  shoot({
    x: from.x,
    y: from.y,
    vx: Math.cos(a) * 800,
    vy: Math.sin(a) * 800,
    spd: 800,
    home: t,
    owner: 'p',
    dmg,
    type,
    sk: src,
    r: 6,
    life: 1,
    kind: kind || 'bolt',
    col,
    hit: new Set(hs),
    onHit: n > 1 ? (e, p) => chain(e, dmg, type, src, n - 1, col, p.hit, kind) : null
  })
}

function blink(dist) {
  const a = AN(P, mouse),
    d = Math.min(dist, D(P, mouse));
  for (let s = d; s >= 0; s -= 8) {
    const x = P.x + Math.cos(a) * s,
      y = P.y + Math.sin(a) * s;
    if (walk(x, y, P.r)) {
      burst(P.x, P.y, '#cdb4ff', 14, 120);
      P.x = x;
      P.y = y;
      burst(x, y, '#cdb4ff', 14, 120);
      break
    }
  }
  P.path = [];
  P.face = a
}

function bardPets(dur, v, sv) {
  for (const q of pets) {
    if (q.dead) continue;
    const d = PET[q.k] || {};
    let fx = 0;
    if (dur > 0) {
      q.bsT = T + dur;
      q.bsV = v;
      fx = 1
    }
    if (sv > 0 && !d.inv && !q.k.startsWith('tank') && q.mhp) {
      q.sh = Math.min(q.mhp * .6, (q.sh || 0) + sv);
      fx = 1
    }
    if (fx) ringFx(q.x, q.y, 18, dur > 0 ? '#9fe7a8' : '#bfe3ff', .35)
  }
}

function addPet(k, x, y, life) {
  const q = {
    pet: 1,
    id: petId++,
    k,
    x,
    y,
    face: AN(P, mouse),
    acd: .4,
    life: life || 0,
    tgt: null,
    dead: false,
    atk: 0,
    hurt: 0,
    sh: 0,
    mhp: 0,
    hp: 0,
    ph: Math.random() * 6
  };
  petStats(q);
  q.hp = q.mhp;
  pets.push(q);
  burst(x, y, PET[k].col, 14, 140);
  return q
}

function petStats(q) {
  const d = PET[q.k],
    L = P.lv - 1,
    f = q.mhp ? q.hp / q.mhp : 1;
  q.mhp = q.k.startsWith('tank') ? 2 : Math.round(d.hp + d.hl * L);
  q.ar = d.ar + L * 1.2;
  q.r = d.r;
  q.hp = q.k.startsWith('tank') ? Math.min(2, Math.ceil(q.mhp * f)) : q.mhp * f
}

function petDmg(q) {
  const d = PET[q.k];
  if (q.mo) {
    const m = mercs.find(x => x.id === q.mo);
    return m ? (d.b + d.dm * (d.stat === 'ap' || m.h === 'nec' ? m.ap : m.ad)) * SKB : 0
  }
  let v = (d.b + d.dm * (d.stat === 'ap' ? P.st.ap : P.st.ad)) * (1 + P.st.pet) * (1 + .2 * augX(PSK[q.k]));
  if (q.k === 'hell') v *= 1 + .2 * modR('nec', 3);
  if (q.k.startsWith('tank') && P.h === 'sni' && skX(2) >= 1) v *= 1.2;
  return v
}

function petAr(q) {
  if (!q.mo && P && P.h === 'nec' && SKEL.includes(q.k)) return q.ar + P.st.ar * (.6 + (has('q_armor') ? aV('q_armor', [.4, .7, 1]) : 0));
  if (q.mo) {
    const m = mercs.find(x => x.id === q.mo);
    if (m && m.h === 'nec') return q.ar + m.ar * .6
  }
  return q.ar
}

function updPets(dt) {
  if (!P) return;
  petLockPull();
  if (P.poisT > 0 && !P.dead) {
    P.poisT -= dt;
    P.poisA = (P.poisA || 0) + dt;
    if (P.poisA >= .5) {
      P.poisA = 0;
      if (!(P.buff.inv > 0)) {
        P.hp -= P.poisD;
        txt(P.x, P.y - 30, dtx(P.poisD), '#9be15d', 12);
        if (P.hp <= 0) die()
      }
    }
  }
  if (P.barrS && !(P.buff.barr > 0)) {
    P.shield = Math.max(0, (P.shield || 0) - P.barrS);
    P.barrS = 0
  }
  if (P.danceOn && !(P.buff.dance > 0)) {
    P.danceOn = 0;
    calc()
  }
  sniTick(dt);
  if (!pets.length) return;
  const rally = P.buff.rally > 0 ? 1.6 : 1;
  pets.forEach((q, i) => {
    if (q.dead) return;
    CURM = q.mo ? mercs.find(x => x.id === q.mo) || null : null;
    if (q.mo && (!CURM || CURM.dead)) {
      q.dead = true;
      return
    }
    const d = PET[q.k];
    q.hurt -= dt;
    q.atk -= dt;
    q.acd -= dt;
    if (q.life) {
      q.life -= dt;
      if (q.life <= 0) {
        petDie(q);
        return
      }
    }
    if (q.k === 'hell' && S.key !== 'town') {
      q.au = (q.au || 0) - dt;
      if (q.au <= 0) {
        q.au = 1;
        const big = has('r_inferno'),
          R2 = 150 * (big ? aV('r_inferno', [1.5, 1.75, 2]) : 1),
          dm = (.4 + .05 * P.st.ap) * (big ? aV('r_inferno', [2, 2.5, 3]) : 1);
        for (const e of S.enemies)
          if (!e.dead && D(e, q) < R2 + e.r) hitEnemy(e, dm, 'm', {
            src: 'aura'
          })
      }
    }
    if (S.jail && !S.jail.dead && S.enemies.includes(S.jail) && d.spd !== 0) q.tgt = S.jail;
    const st = d.spd === 0;
    if (q.tgt && (q.tgt.dead || (st ? D(q.tgt, q) - q.tgt.r > d.rng + 40 : D(q.tgt, P) > 560) || !S.enemies.includes(q.tgt))) q.tgt = null;
    if (st && q.tgt && !losOK(q, q.tgt)) q.tgt = null;
    if (st && !q.tgt && (S.key !== 'town' || S.dummyAt)) {
      let b = null,
        bd = d.rng;
      for (const e of S.enemies) {
        if (e.dead || !losOK(q, e)) continue;
        const dd = D(e, q) - e.r;
        if (dd < bd) {
          bd = dd;
          b = e
        }
      }
      q.tgt = b
    }
    if (!st && !q.tgt && (S.key !== 'town' || S.dummyAt) && !P.dead) {
      q.id = q.id || ('p' + Math.random());
      const OW = q.mo ? (CURM || P) : P;
      let b = null,
        bd = 400;
      for (const e of S.enemies) {
        if (e.dead || D(e, OW) > 520) continue;
        const dd = D(e, q) - e.r + (losOK(q, e) ? 0 : 250);
        if (dd < bd && !d.fly && !reachOK(q, e)) continue;
        if (dd < bd) {
          bd = dd;
          b = e
        }
      }
      q.tgt = b
    }
    const go = (a, sp) => {
      if (d.fly) {
        q.x += Math.cos(a) * sp;
        q.y += Math.sin(a) * sp
      } else mv(q, Math.cos(a) * sp, Math.sin(a) * sp)
    };
    const fire = t => {
      q.fT = T;
      q.acd = 1 / (d.as * rally * (q.bsT > T ? 1 + (q.bsV || .25) : 1) * (myOn('marshal') && !q.mo && (q.k.startsWith('arty') || q.k.startsWith('tank')) ? 1.3 : 1) * (has('e_rapid') && q.k.startsWith('tank') ? aV('e_rapid', [1.5, 1.75, 2]) : 1));
      q.atk = .2;
      const dm = petDmg(q),
        ty = d.stat === 'ap' ? 'm' : 'p';
      q.n = (q.n || 0) + 1;
      if (d.splash) {
        const R2 = d.splash * (has('e_shell') ? aV('e_shell', [1.5, 1.75, 2]) : 1);
        fx.push({
          k: 'bolt',
          x: q.x,
          y: q.y,
          x2: t.x,
          y2: t.y,
          life: .15,
          ml: .15
        });
        zone({
          k: 'circle',
          owner: 'p',
          x: t.x,
          y: t.y,
          r: R2,
          delay: .25,
          dmg: dm,
          type: ty,
          sk: 'pet',
          col: '#ffb36b',
          onFire: z => {
            ringFx(z.x, z.y, R2, '#ffcf8a', .3);
            burst(z.x, z.y, '#ffb36b', 12, 200)
          }
        });
        snd(110, .2, 'sawtooth', .03, .5)
      } else if (q.k.startsWith('arty') && has('q_arty') && q.n % aV('q_arty', [4, 3, 2]) === 0) zone({
        k: 'circle',
        owner: 'p',
        x: t.x,
        y: t.y,
        r: 90,
        delay: .15,
        dmg: dm * 2.5,
        type: ty,
        sk: 'pet',
        col: '#ffe08a',
        onFire: z => ringFx(z.x, z.y, 90, '#fff0a0', .3)
      });
      if (d.melee) zone({
        k: 'circle',
        owner: 'p',
        x: t.x,
        y: t.y,
        r: 70,
        delay: .05,
        dmg: dm,
        sk: 'pet',
        col: '#ff7a2a',
        onFire: z => burst(z.x, z.y, '#ff9a4a', 10, 180)
      });
      else if (!d.splash) {
        const a = q.face;
        shoot({
          x: q.x + Math.cos(a) * q.r,
          y: q.y + Math.sin(a) * q.r,
          vx: Math.cos(a) * 760,
          vy: Math.sin(a) * 760,
          spd: 760,
          home: t,
          owner: 'p',
          dmg: dm,
          type: ty,
          sk: 'pet',
          r: 5,
          life: 1.2,
          kind: q.k === 'bans' ? 'orb' : 'arrow',
          col: d.shot
        })
      }
    };
    if (q.tgt) {
      const t = q.tgt,
        dist = D(q, t) - t.r;
      q.face = AN(q, t);
      if (dist > d.rng || (!d.fly && !st && !losOK(q, t))) {
        q.mv = 1;
        if (!st) {
          if (d.fly || losOK(q, t)) go(q.face, d.spd * dt);
          else {
            q.r = q.r || 12;
            mGo(q, t.x, t.y, d.spd * dt)
          }
        }
      } else {
        q.mv = 0;
        if (q.acd <= 0) fire(t)
      }
    } else if (!st) {
      const O = q.mo ? (CURM || P) : P,
        a = i * 1.25 + T * .15,
        rr = 58 + i * 7,
        tx = O.x + Math.cos(a) * rr,
        ty = O.y + Math.sin(a) * rr,
        dd = Math.hypot(tx - q.x, ty - q.y);
      q.mv = dd > 18 ? 1 : 0;
      if (D(q, O) > 380 && !d.fly) {
        petWarp(q, O)
      } else if (dd > 18) {
        const g = Math.atan2(ty - q.y, tx - q.x);
        q.face = g;
        if (d.fly || losOK(q, {
            x: tx,
            y: ty
          })) go(g, Math.min(dd * 3, d.spd * 1.25) * dt);
        else {
          q.r = q.r || 12;
          mGo(q, tx, ty, d.spd * 1.25 * dt)
        }
      }
    }
    if (!st && q.mv && q.acd <= 0 && !P.dead && (S.key !== 'town' || S.dummyAt)) {
      let b = null,
        bd = d.rng;
      for (const e of S.enemies) {
        if (e.dead) continue;
        const dd = D(e, q) - e.r;
        if (dd <= bd && (d.fly || losOK(q, e))) {
          bd = dd;
          b = e
        }
      }
      if (b) {
        q.face = AN(q, b);
        fire(b)
      }
    }
    if (!st && !d.fly && !walk(q.x, q.y, (q.r || 12) * .6)) {
      const sp = safeSpot(q.x, q.y, q.r || 12, null);
      q.x = sp.x;
      q.y = sp.y
    }
    if (!st && !d.fly) {
      const O = q.mo ? (CURM || P) : P;
      if (q.mv) {
        q.stk = (q.stk || 0) + dt;
        if (Math.hypot(q.x - (q.sx ?? q.x), q.y - (q.sy ?? q.y)) > 14) {
          q.stk = 0;
          q.sx = q.x;
          q.sy = q.y
        }
        if (q.stk > 1.4) {
          q.stk = 0;
          q.tgt = null;
          petWarp(q, O)
        }
      } else {
        q.stk = 0;
        q.sx = q.x;
        q.sy = q.y
      }
      if (q.tgt && D(q, O) > 700) {
        q.tgt = null;
        petWarp(q, O)
      }
    }
  });
  CURM = null;
  pets = pets.filter(q => !q.dead)
}

function evolvePets() {
  if (P.h === 'sni') {
    const ak = skX(0) >= 2 ? 'arty2' : 'arty',
      tk = skX(2) >= 2 ? 'tank2' : 'tank';
    for (const q of pets) {
      if (q.dead) continue;
      const nk = q.k.startsWith('arty') ? ak : q.k.startsWith('tank') ? tk : q.k;
      if (nk !== q.k) {
        q.k = nk;
        petStats(q);
        burst(q.x, q.y, PET[nk].col, 16, 160)
      }
    }
    return
  }
  const k = skelK();
  for (const q of pets)
    if (!q.dead && SKEL.includes(q.k) && q.k !== k) {
      q.k = k;
      petStats(q);
      burst(q.x, q.y, PET[k].col, 16, 160)
    }
}

function petsAfterEnter() {
  mines = [];
  if (P) P.bombT = 0;
  pets = pets.filter(q => !q.dead && PET[q.k].spd > 0);
  pets.forEach((q, i) => {
    const a = i * 1.3;
    q.x = P.x + Math.cos(a) * 50;
    q.y = P.y + Math.sin(a) * 50;
    if (!PET[q.k].fly && !walk(q.x, q.y, q.r)) {
      q.x = P.x;
      q.y = P.y
    }
    q.tgt = null
  })
}

function updP(dt) {
  if (P.dead) return;
  coldTick(dt);
  if (P.hp > hpCap()) P.hp = hpCap();
  {
    const sr = upR('shield');
    if (sr && S.key !== 'town' && T - (P.lhurt || -99) > 8) {
      const cap = P.st.hp * .02 * sr;
      if ((P.shield || 0) < cap) {
        P.shield = cap;
        if (!P.shT || T - P.shT > 8) {
          P.shT = T;
          ringFx(P.x, P.y, 24, '#bfe3ff', .3)
        }
      }
    }
  }
  if (P.jail) {
    if (P.jail.dead || !S.enemies.includes(P.jail)) P.jail = null;
    else {
      P.x = P.jail.x;
      P.y = P.jail.y;
      P.path = [];
      P.amove = null;
      P.tgt = P.jail
    }
  }
  const s = P.st;
  P.hp = Math.min(s.hp, P.hp + s.rg * dt);
  P.mp = Math.min(s.mp, P.mp + (s.mr + (P.buff.clar > 0 ? 10 : 0)) * dt);
  mythTick(dt);
  if (P.h === 'sni') {
    if (P.mch === undefined) P.mch = mineMax();
    if (P.mch >= mineMax()) P.cd[2] = 0;
    else if (P.cd[2] <= dt) {
      P.mch++;
      P.cd[2] = P.mch < mineMax() ? skCd(2) + dt : 0
    }
  }
  for (const k in P.buff) P.buff[k] -= dt;
  for (let i = 0; i < 6; i++) P.cd[i] = Math.max(0, P.cd[i] - dt);
  if (P.potCd) {
    P.potCd[0] = Math.max(0, P.potCd[0] - dt);
    P.potCd[1] = Math.max(0, P.potCd[1] - dt)
  }
  P.pcd -= dt;
  P.atk -= dt;
  P.acd -= dt;
  P.hurt -= dt;
  P.busy -= dt;
  if (S.fire && D(P, S.fire) < 150 && !P.dead) {
    P.fireIn = (P.fireIn || 0) + dt;
    if (P.fireIn >= 2 && !P.fireOn) {
      P.fireOn = 1;
      P.fireT = FIRE_IV;
      ringFx(S.fire.x, S.fire.y, 150, '#ffd27a', .8);
      txt(P.x, P.y - 56, '모닥불의 가호 — 무적', '#ffd27a', 15);
    }
    if (P.fireOn) P.buff.inv = Math.max(P.buff.inv || 0, .25)
  } else {
    P.fireIn = 0;
    if (P.fireOn) {
      P.fireOn = 0;
      txt(P.x, P.y - 50, '모닥불을 벗어났습니다', '#c9b48a', 12)
    }
  }
  if (S.fire && P.fireOn && D(P, S.fire) < 150) {
    const iv = FIRE_IV;
    P.fireT = (P.fireT || 0) + dt;
    if (P.h === 'sni' && P.ammo !== undefined && P.ammo < magCap() && !(G.nbr === 'flag')) {
      P.ammo = magCap();
      P.reload = 0;
      txt(P.x, P.y - 50, '탄창 가득', '#ffe08a', 13)
    }
    if (P.fireT >= iv) {
      P.fireT = 0;
      const need = P.hp < s.hp || P.mp < s.mp || mercs.some(m => !m.dead && m.hp < m.mhp);
      if (need) {
        P.hp = s.hp;
        P.mp = s.mp;
        for (const m of mercs)
          if (!m.dead) m.hp = m.mhp;
        ringFx(S.fire.x, S.fire.y, 150, '#ffb36b', .6);
        txt(P.x, P.y - 36, '모닥불: 체력·마나 회복', '#ffcf6a', 14)
      }
    }
  } else P.fireT = 0;
  if (P.recall > 0) {
    P.recall -= dt;
    if (P.recall <= 0) {
      enter('town', {
        x: 650,
        y: 520
      });
      log('마을로 귀환했습니다.', '#8fb4ff')
    }
    return
  }
  if (P.stun > 0) {
    P.stun -= dt;
    return
  }
  if (P.dash) {
    const d = P.dash,
      n = 4;
    for (let j = 0; j < n; j++) {
      mv(P, d.vx * dt / n, d.vy * dt / n);
      if (d.hit)
        for (const e of S.enemies)
          if (!e.dead && !d.hit.has(e) && D(e, P) < e.r + P.r + 26) {
            d.hit.add(e);
            hitEnemy(e, d.dmg, d.type || 'p', {
              crit: 1,
              src: 'E',
              stun: d.stun
            })
          }
    }
    if (Math.random() < .7) fx.push({
      k: 'p',
      x: P.x,
      y: P.y,
      vx: 0,
      vy: 0,
      life: .25,
      ml: .25,
      col: '#ffffff55',
      s: 10
    });
    d.t -= dt;
    if (d.t <= 0) {
      P.dash = null;
      if (d.end) d.end()
    }
    return
  }
  if (P.busy > 0) return;
  const spd = HEROES[P.h].spd * (1 + P.st.ms + (P.buff.swift > 0 ? coreV('c_swift') : 0) + (P.buff.haste > 0 ? .3 : 0) + (P.buff.ghost > 0 ? .6 : 0)) * dt * (P.slowT > 0 ? .6 : 1) * (sandAt(P.x, P.y) ? .5 : 1) * (coldMap() ? .85 : 1) * (G.boots === 'mobi' && S.key !== 'town' && !S.enemies.some(e => !e.dead && D(e, P) < 500) ? 1.25 : 1);
  let kx = (keys.ArrowRight ? 1 : 0) - (keys.ArrowLeft ? 1 : 0),
    ky = (keys.ArrowDown ? 1 : 0) - (keys.ArrowUp ? 1 : 0);
  if (JOY.on && Math.hypot(JOY.x, JOY.y) > .18) {
    kx = JOY.x;
    ky = JOY.y
  }
  if (kx || ky) {
    const l = Math.max(1, Math.hypot(kx, ky));
    P.path = [];
    P.tgt = null;
    P.amove = null;
    mv(P, kx / l * spd, ky / l * spd);
    P.face = Math.atan2(ky, kx);
    P.mvA = P.face;
    P.moving = 1;
    pShot();
    return
  }
  P.moving = 0;
  if (P.tgt && (P.tgt.dead || !S.enemies.includes(P.tgt))) {
    P.tgt = null;
    if (P.amove) P.path = pathTo(P.amove.x, P.amove.y)
  }
  if (P.amove && !P.tgt) {
    let best = null,
      bd = 1e9;
    for (const e of S.enemies) {
      if (e.dead) continue;
      const d = D(P, e);
      if (d <= pRng() + e.r + P.r + 8 && d < bd) {
        bd = d;
        best = e
      }
    }
    if (best) {
      P.tgt = best;
      P.autoT = null
    } else if (!P.path.length) P.amove = null
  }
  if (P.tgt) {
    const e = P.tgt,
      d = D(P, e),
      rng = pRng() + e.r + P.r;
    const see = losOK(P, e);
    if (d > rng || !see) {
      if (P.autoT === e && !see) {
        P.tgt = null;
        P.autoT = null;
        return
      }
      if (P.autoT === e && d > rng) {
        P.tgt = null;
        P.autoT = null;
        return
      }
      if (see && walk(P.x + Math.cos(AN(P, e)) * spd * 2, P.y + Math.sin(AN(P, e)) * spd * 2, P.r)) {
        const a = AN(P, e);
        mv(P, Math.cos(a) * spd, Math.sin(a) * spd);
        P.face = a;
        P.moving = 1
      } else {
        const sv = P.path;
        P.path = P.cpath || [];
        mGo(P, e.x, e.y, spd);
        P.cpath = P.path;
        P.path = sv
      }
      pShot()
    } else {
      P.cpath = [];
      P.face = AN(P, e);
      if (P.acd <= 0 && !(P.buff.bwhirl > 0)) {
        P.acd = 1 / aspd();
        basicAtk(e)
      }
    }
    return
  }
  if (P.path.length) {
    const q = P.path[0],
      d = Math.hypot(q.x - P.x, q.y - P.y);
    if (d < 6) {
      P.path.shift()
    } else {
      const a = Math.atan2(q.y - P.y, q.x - P.x),
        st = Math.min(spd, d);
      P.mvA = a;
      if (!mv(P, Math.cos(a) * st, Math.sin(a) * st)) {
        const l = P.path[P.path.length - 1];
        P.rpN = (P.rpN || 0) + 1;
        P.path = P.rpN < 4 && l ? pathTo(l.x, l.y) : [];
        if (P.rpN >= 4) P.rpN = 0
      } else P.rpN = 0;
      P.face = a;
      P.moving = 1
    }
    if (P.wantShop && D(P, S.npc) < 90) {
      P.wantShop = false;
      P.path = [];
      openShop()
    }
    pShot();
    return
  }
  if ((S.key !== 'town' || S.dummyAt) && P.acd <= 0) {
    let best = null,
      bd = 1e9;
    for (const e of S.enemies) {
      if (e.dead) continue;
      const d = D(P, e) - e.r;
      if (d < pRng() + P.r + 60 && d < bd) {
        bd = d;
        best = e
      }
    }
    if (best) {
      P.tgt = best;
      P.autoT = best
    }
  }
}

function hurtP(raw, src) {
  if (P.dead || P.buff.inv > 0 || (G.state !== 'play' && !(MP.on && G.state === 'pick'))) return;
  coldHit(src);
  P.lhurt = T;
  let d = raw * armorMul(P.st.ar, 'p');
  if (P.buff.guard > 0) {
    d *= (has('pl_wdr') ? 1 - aV('pl_wdr', [.35, .4, .45]) : .7) - .05 * modR('pal', 1);
    if (has('w_thorns') && src && src.hp && !src.dead) hitEnemy(src, raw * aV('w_thorns', [.5, .75, 1]), 'p', {
      src: 'th'
    })
  }
  if (P.buff.pwall > 0) d *= 1 - aV('e_wall', [.3, .4, .5]);
  if (myOn('titan')) d *= .9;
  mythHurt();
  if (P.buff.iron > 0) d *= has('gl_wdr') ? .65 : .8;
  d = Math.max(.1, Math.round(d * 10) / 10);
  if (P.shield > 0) {
    const ab = Math.min(P.shield, d);
    P.shield -= ab;
    d -= ab;
    if (d <= 0) {
      txt(P.x, P.y - 30, '흡수', '#bfe3ff', 13);
      return
    }
  }
  P.hp -= d;
  P.hurt = .15;
  if (P.recall > 0) {
    P.recall = 0;
    log('귀환이 취소되었습니다.', '#8fb4ff')
  }
  txt(P.x, P.y - 30, dtx(d), '#ff6b5b', 15);
  if (src && src.elite && !src.dead) {
    if (src.elite.includes('vamp')) {
      const h = Math.min(src.mhp - src.hp, d * .4);
      if (h > 0) {
        src.hp += h;
        txt(src.x, src.y - src.r - 8, '+' + Math.round(h), '#ff6b9a', 12)
      }
    }
    if (src.elite.includes('frost')) {
      P.slowT = 1.6;
      ringFx(P.x, P.y, 22, '#8fe3ff', .3)
    }
  }
  if (src && !src.dead && P.buff.iron > 0 && has('w_thorn') && D(src, P) < 220) hitEnemy(src, raw * aV('w_thorn', [.8, 1.2, 1.6]), 'p', {
    src: 'W'
  });
  if (src && src.def && src.def.poison) {
    P.poisT = 3;
    P.poisD = Math.max(.1, src.dmg * .12)
  }
  if (src && !src.dead && P.st.th && D(src, P) < 220) hitEnemy(src, d * P.st.th, 'p', {
    src: 'th'
  });
  if (P.hp <= 0) die()
}

function hitEnemy(e, raw, type = 'p', o = {}

  function killEnemy(e) {
    if (e.def.revive && !e.rev) {
      e.rev = 1;
      e.hp = e.mhp * .5;
      e.stun = 1.6;
      e.dead = false;
      txt(e.x, e.y - e.r - 14, '다시 일어남', '#d8c8a0', 13);
      burst(e.x, e.y, '#d8c8a0', 14, 120);
      return
    }
    e.dead = true;
    burst(e.x, e.y, e.def.c2, e.boss ? 50 : 12, e.boss ? 260 : 160);
    if (e.def.jail) jailFree(e);
    if (e.elite) {
      if (e.elite.includes('split'))
        for (let j = 0; j < 3; j++) {
          SUMMONING = 1;
          const c = spawnE(e.k, e.x + R(-30, 30), e.y + R(-30, 30), e.rm);
          c.mhp = Math.round(c.mhp * .4);
          c.hp = c.mhp;
          c.r = Math.max(10, Math.round(c.r * .75));
          SUMMONING = 0;
          if (!walk(c.x, c.y, c.r)) {
            c.x = e.x;
            c.y = e.y
          }
        }
      if (e.elite.includes('volatile')) zone({
        k: 'circle',
        owner: 'e',
        src: null,
        x: e.x,
        y: e.y,
        r: 120,
        delay: 1,
        dmg: e.def.dmg * EPM().hp * 1.5 * (1 + .05 * (partyN() - 1)),
        col: '#ffb347',
        onFire: z => {
          burst(z.x, z.y, '#ffb347', 30, 280);
          ringFx(z.x, z.y, 120, '#ffd27a');
          shake = 6;
          snd(80, .35, 'sawtooth', .06, .4)
        }
      })
    }
    if (e.parent) e.parent.kids--;
    const info = e.summ ? {
      k: e.k,
      x: Math.round(e.x),
      y: Math.round(e.y),
      r: e.r,
      el: 0,
      n: e.n,
      g: 0,
      xp: 0,
      st: 0
    } : {
      k: e.k,
      x: Math.round(e.x),
      y: Math.round(e.y),
      r: e.r,
      el: e.elite ? 1 : 0,
      n: e.n,
      g: e.g,
      xp: e.xp,
      st: (e.def.stones || 0) + ((e.def.stoneP && Math.random() < e.def.stoneP) ? 1 : 0) + (e.elite && Math.random() < .07 ? 1 : 0)
    };
    if (MP.on && MP.host) mpSend(['k', e.id, info.k, info.x, info.y, info.el, info.g, info.xp, info.st, info.n]);
    rewardKill(info)
  }

  function healP(v) {
    if (P.dead) return;
    if (CASTING) v *= 1 + (P.st.healp || 0);
    const h = Math.min(v, hpCap() - P.hp);
    if (h <= 0) return;
    P.hp += h;
    if (h >= 1) txt(P.x, P.y - 34, '+' + Math.round(h), '#7dff9a', 13)
  }

  function giveHeal(o, v) {
    v *= 1 + (P.st.healp || 0);
    if (o === P) healP(v);
    else if (mercs.includes(o)) {
      o.hp = Math.min(o.mhp, o.hp + v);
      txt(o.x, o.y - 30, '+' + Math.round(v), '#7dff9a', 12)
    } else if (o.peer) mpSend(['hl', o.peer, 0, Math.round(v), 0])
  }

  function giveSh(o, v) {
    v *= 1 + (P.st.shp || 0);
    if (o === P) P.shield = Math.min(P.st.hp * .6, (P.shield || 0) + v);
    else if (mercs.includes(o)) o.sh = Math.min(o.mhp * .6, (o.sh || 0) + v);
    else if (o.peer) mpSend(['sh', o.peer, Math.round(v), 0]);
    ringFx(o.x, o.y, 24, '#ffe08a', .35)
  }

  function skInfo0(i) {
    const k = SKD(i),
      s = P.st,
      cd = skCd(i),
      o = {
        k,
        cd
      };
    if (k.b !== undefined) {
      o.dmg = k.b + k.sc * s[k.st];
      o.hits = k.hits || 1;
      o.total = o.dmg * o.hits;
      o.dps = o.total * (k.crit ? critMul() : 1) / cd;
      o.form = '(' + k.b + ' + ' + (k.st === 'ad' ? '공격력' : '주문력') + ' ' + Math.round(k.sc * 100) + '%)' + (s.skd ? ' × ' + (1 + s.skd).toFixed(2) : '')
    }
    if (k.heal) o.heal = s.hp * k.heal;
    if (k.buf === 'as') {
      const b = basicInfo();
      o.extra = [fmt(b.dps), fmt(b.dmg * HEROES[P.h].as * (1 + s.as + .7) * critMul())]
    }
    if (P.h === 'trk' && i === 2) o.extra2 = fmt(basicInfo().dmg * 1.6);
    return o
  }

  function basicInfo0() {
    const s = P.st,
      dmg = (P.h === 'ele' ? s.ad + .35 * s.ap : s.ad) * (1 + s.bas),
      a = aspd();
    return {
      dmg,
      aspd: a,
      dps: dmg * a * critMul()
    }
  }

  function skBlock(i) {
    const H0 = HEROES[P.h];
    if (i < 4) {
      const o = skInfo(i),
        k = o.k;
      let kv = '';
      if (o.dmg !== undefined) kv += '<span>피해량</span><b class="hi">' + fmt(o.dmg) + (o.hits > 1 ? ' × ' + o.hits + '발' : '') + '</b><span>계산식</span><b>' + o.form + '</b><span>피해 유형</span><b>' + (k.m ? '마법 (방어력 절반만 적용)' : '물리') + (k.crit ? ' · 치명타 가능' : '') + '</b><span>스킬 DPS (1명 기준)</span><b class="hi">' + fmt(o.dps) + ' /초</b>';
      if (o.heal) kv += '<span>회복량</span><b class="hi">' + fmt(o.heal) + '</b>';
      if (o.extra) kv += '<span>기본 공격 DPS</span><b class="hi">' + o.extra[0] + ' → ' + o.extra[1] + '</b>';
      if (o.extra2) kv += '<span>강화된 다음 공격</span><b class="hi">' + o.extra2 + '</b>';
      kv += '<span>재사용 대기</span><b>' + o.cd.toFixed(1) + '초' + (Math.abs(o.cd - k.cd) > .05 ? ' (기본 ' + k.cd + '초)' : '') + '</b>' + '' + (skS(i) ? '<span>스킬 연마(대장간)</span><b class="hi">' + skS(i) + '단계 — 재사용 대기 -' + (+((i === 3 ? 1 : .5) * skS(i)).toFixed(1)) + '초</b>' : '') + (G.salt && G.salt.sk && G.salt.sk[i] ? '<span>스킬 강화 제단</span><b class="hi">피해 +' + Math.round(G.salt.sk[i] * 100) + '%</b>' : '') + '<span>마나</span><b>' + k.mp + '</b>';
      const ag = AUG[P.h].filter(a => a.s === i && has(a.id));
      return {
        t: '<span class="key" style="background:' + SKC[i] + '">' + 'QWER' [i] + '</span>' + k.n + (P.lv < UNL[i] ? ' <small>Lv ' + UNL[i] + ' 해금</small>' : ''),
        d: k.d + (ag.length ? '<br><b style="color:#ffd86b">증강: ' + ag.map(a => a.n + (augR(a.id) > 1 ? ' Lv ' + augR(a.id) : '') + ' — ' + a.d).join('<br>') + '</b>' : ''),
        kv
      }
    }
    if (i < 6) {
      const sp = SPELLS[i - 4];
      return {
        t: '<span class="key" style="background:#d9d0c0">' + sp.k + '</span>' + sp.n,
        d: sp.d,
        kv: (sp.id === 'heal' ? '<span>회복량</span><b class="hi">' + fmt(15 + P.st.hp * .1) + '</b>' : sp.id === 'barr' ? '<span>보호막</span><b class="hi">' + fmt(P.st.hp * .4) + '</b>' : sp.id === 'flash' ? '<span>거리</span><b>230</b>' : '') + '<span>재사용 대기</span><b>' + sp.cd + '초</b>'
      }
    }
    return {
      t: (i === 6 ? '체력' : '마나') + ' 물약',
      d: i === 6 ? '최대 체력의 40% 즉시 회복' : '최대 마나의 50% 즉시 회복',
      kv: '<span>회복량</span><b class="hi">' + fmt(i === 6 ? P.st.hp * .4 : P.st.mp * .5) + '</b><span>보유</span><b>' + P.pots[i - 6] + '개</b>'
    }
  }

  function renderChar() {
    renderCWho();
    const po = cwho && MP.peers.get(cwho);
    if (po && po.cp) {
      if (ctab === 'merc') ctab = 'st';
      $('#ctmerc').hidden = true;
      for (const x of $('#ctabs').children) x.classList.toggle('on', x.dataset.tab === ctab);
      $('#cbody').innerHTML = peerCharHtml(po);
      return
    }
    const s = P.st,
      H0 = HEROES[P.h],
      L = P.lv - 1,
      b = basicInfo();
    let h = '';
    const base = {
      ad: H0.ad + H0.adL * L,
      ap: H0.ap + H0.apL * L,
      hp: H0.hp + H0.hpL * L,
      ar: H0.ar + H0.arL * L
    };
    const bon = k => {
      const d = Math.round(s[k] - base[k]);
      return d > 0 ? '(기본 ' + Math.round(base[k]) + ' +' + d + ')' : ''
    };
    $('#ctmerc').hidden = MP.on || !mercs.length;
    if (ctab === 'merc' && (MP.on || !mercs.length)) ctab = 'st';
    if (ctab === 'merc') {
      h += mercCharHtml()
    } else if (ctab === 'st') {
      let sk = 0;
      for (let i = 0; i < 4; i++) {
        const o = skInfo(i);
        if (o.dps) sk += o.dps
      }
      h += '<h5>' + H0.name + ' · Lv ' + P.lv + '</h5><div class="kv">' + row('경험치', P.lv >= LVMAX ? '최고 레벨' : fmt(P.xp) + ' / ' + XPN[P.lv - 1]) + row('기본 공격 DPS', '<span style="color:var(--gold)">' + fmt(b.dps) + '</span>') + row('스킬 DPS 합계', '<span style="color:var(--gold)">' + fmt(sk) + '</span>', '재사용마다 쓸 때') + '</div>';
      h += '<h5>공격</h5><div class="kv">' + row('공격력', fmt(s.ad), bon('ad')) + row('주문력', fmt(s.ap), bon('ap')) + row('공격 속도', b.aspd.toFixed(2) + '회/초') + row('치명타 확률', pct(s.cr)) + row('치명타 피해', pct(1.75 + s.cdm)) + row('스킬 쿨타임 감소', pct(s.ha), 'QWER 재사용 대기 -' + pct(s.ha) + ' · 스펠 제외') + row('스킬 시전 속도', '+' + pct(castSpd() - 1), PHYS[P.h] ? '공격 속도만큼 스킬 동작이 빨라짐' : '캐스팅 속도만큼 스킬 동작이 빨라짐') + row('엘리트·보스 추가 피해', pct(s.bd)) + '</div>';
      h += '<h5>생존</h5><div class="kv">' + row('체력', fmt(P.hp) + ' / ' + fmt(s.hp), bon('hp')) + row('체력 재생', s.rg.toFixed(1) + '/초') + row('마나', fmt(P.mp) + ' / ' + fmt(s.mp)) + row('마나 재생', s.mr.toFixed(1) + '/초') + row('방어력', fmt(s.ar), '받는 피해 -' + pct(1 - 100 / (100 + s.ar))) + row('생명력 흡수', pct(s.ls)) + row('처치 시 회복', pct(s.kh)) + row('피해 반사', pct(s.th)) + row('이동 속도', fmt(H0.spd * (1 + s.ms))) + '</div>';
      h += '<h5>기타</h5><div class="kv">' + row('골드 획득', pct(1 + s.gm)) + row('칭호', META.eq ? TITLES.find(t => t.id === META.eq).n : '없음') + row('핵심 룬', META.core && runeLv(META.core) ? '<span class="rtip" data-rn="' + META.core + '">' + CORES.find(c => c.id === META.core).n + ' ' + runeLv(META.core) + '</span>' : '없음') + row('룬', (META.req || []).filter(runeLv).map(id => '<span class="rtip" data-rn="' + id + '">' + RUNES.find(r => r.id === id).n + ' ' + runeLv(id) + '</span>').join(', ') || '없음') + row('기본 공격 피해 보너스', pct(s.bas)) + row('스킬 피해 보너스', pct(s.skd)) + '</div>'
    } else if (ctab === 'sk') {
      const blocks = [basicBlock(), ...[0, 1, 2, 3, 4, 5].map(skBlock)];
      if (P.h === 'pri') {
        const solo = partyN() === 1,
          md = (3 + .9 * P.st.ap) * (1 + P.st.skd) * hdm(),
          nn = has('q_twice') ? aV('q_twice', [2, 3, 4]) : 1;
        blocks.splice(1, 0, {
          pas: 1,
          t: '패시브 · 신비로운 유성',
          d: '스킬을 쓸 때마다 가까운 적' + (nn > 1 ? ' ' + nn + '명' : '') + '에게 유성이 떨어져 반경 90에 마법 피해를 줍니다. <b>혼자 하는 원정에서만</b> 발동하며, 용병 성직자는 쓰지 않습니다.' + (solo ? '' : ' <b style="color:#ff8a7a">(지금은 파티 중이라 발동하지 않음)</b>'),
          kv: '<span>피해량</span><b class="hi">' + fmt(md) + (nn > 1 ? ' × ' + nn : '') + '</b><span>범위</span><b>반경 90</b><span>발동</span><b>' + (solo ? 'Q·W·E·R 사용 시' : '비활성') + '</b>'
        })
      }
      h += blocks.map((b, j) => {
        if (b.pas) return '<div class="sc"><h6><span><img class="gi" src="' + icoURL('star', '#cfe0ff', '#1c2433') + '">' + b.t + '</span></h6><p>' + b.d + '</p><div class="kv">' + b.kv + '</div></div>';
        if (P.h === 'pri' && j > 1) j--;
        return '<div class="sc"><h6><span><img class="gi" src="' + (j === 0 ? icoURL(HEROES[P.h].melee ? 'sword' : 'arrow', '#8a7a5a', '#2a2416') : j < 5 ? skIco(P.h, j - 1) : spIco(SPELLS[j - 5].id)) + '">' + b.t + '</span></h6><p>' + b.d + '</p><div class="kv">' + b.kv + '</div></div>'
      }).join('') + '<p style="color:var(--dim);font-size:12px;margin:4px 0 0">피해량은 적 방어력 적용 전 수치입니다. 스킬 DPS = 1회 총 피해(치명타 기대값 포함) ÷ 재사용 대기시간이며, 적 1명 기준입니다. 범위 스킬은 맞은 적 수만큼 늘어납니다.</p>'
    } else {
      h += '<h5>장비 (' + P.inv.length + ' / ' + invCap() + ')</h5>';
      for (let i = 0; i < invCap(); i++) {
        const id = P.inv[i];
        if (!id) {
          h += '<div class="ir slot" style="height:auto;display:flex;justify-content:flex-start;color:var(--dim)">빈 칸</div>';
          continue
        }
        const it = IT[id];
        h += '<div class="ir t' + it.t + '" data-it="' + id + '">' + itImg(id) + '<div><b>' + it.n + '</b><small>' + ['', '기본', '강화', '전설', '신화'][it.t] + ' · ' + statTxt(it.s) + '</small></div><em>판매 ' + Math.floor(spent(id) * .6) + 'G</em></div>'
      }
      h += '<h5>소지품</h5><div class="kv">' + row('골드', P.gold + 'G') + row('마법의 돌', P.stones) + row('체력 물약', P.pots[0]) + row('마나 물약', P.pots[1]) + '</div>';
      h += '<h5>스킬 증강 (' + G.aug.length + ')</h5>' + (G.aug.length ? G.aug.map(id => {
        const a = AUG[P.h].find(x => x.id === id);
        if (!a) return '';
        return '<div class="ir" style="background:#2a2010;border:1px solid #8a6a2a"><div><b style="color:#ffd86b">' + (a.s === 'atk' ? '평타' : a.s === 'pas' ? '패시브' : 'QWER' [a.s]) + ' · ' + a.n + '</b><small>' + a.d + (augLvTxt(id, 0, augR(id)) ? ' <b style="color:#9fe7a8">[' + augLvTxt(id, 0, augR(id)) + ']</b>' : '') + '</small></div></div>'
      }).join('') : (augOk() ? '<p style="color:var(--dim);margin:0">Lv 1·3·5·7·9·11·13·15마다 스킬 증강을 하나 고릅니다.</p>' : '<p style="color:var(--dim);margin:0">이 영웅의 스킬 증강은 준비 중입니다.</p>'));
      const cnt = {};
      for (const id of G.boons) cnt[id] = (cnt[id] || 0) + 1;
      h += '<h5>축복 (' + G.boons.length + ')</h5>' + (G.boons.length ? Object.entries(cnt).map(([id, n]) => {
        const bo = BOONS.find(x => x.id === id);
        return '<div class="ir" style="background:#221a30;border:1px solid #5b4a7a"><div><b style="color:#e6d9ff">' + bo.n + (n > 1 ? ' ×' + n : '') + '</b><small>' + bo.d + '</small></div></div>'
      }).join('') : '<p style="color:var(--dim);margin:0">아직 받은 축복이 없습니다.</p>') + '<p style="color:var(--dim);font-size:12px">아이템 판매는 마을의 대장간에서 할 수 있습니다.</p>'
    }
    $('#cbody').innerHTML = h
  }
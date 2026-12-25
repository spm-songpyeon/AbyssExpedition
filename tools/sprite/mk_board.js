// 현상수배 게시판 그림 만들기 (전부 코드로): art/menu/board.png 나무판 · paper.png 종이(9조각) · seal.png 밀랍 도장 · pin.png 압정
// 그리고 막 풍경(act_*.png)과 보스 한 자세(boss_*.png)를 모아요. node tools/sprite/mk_board.js
const png=require('./png.js'),fs=require('fs');process.chdir(__dirname+'/../..');
let sd=7;const rnd=()=>{sd=(sd*1664525+1013904223)>>>0;return sd/4294967296};
const lat=[];for(let i=0;i<65536;i++)lat.push(rnd());const h2=(x,y)=>lat[((x&255)<<8)|(y&255)];
const sm=t=>t*t*(3-2*t);const noise=(x,y)=>{const a=Math.floor(x),b=Math.floor(y),u=sm(x-a),v=sm(y-b);return (h2(a,b)*(1-u)+h2(a+1,b)*u)*(1-v)+(h2(a,b+1)*(1-u)+h2(a+1,b+1)*u)*v};
const fbm=(x,y)=>noise(x,y)*.55+noise(x*2.1+9,y*2.1+4)*.3+noise(x*4.3+3,y*4.3+7)*.15;
const up=(m,k)=>{const w=m.w*k,h=m.h*k,px=Buffer.alloc(w*h*4);for(let y=0;y<h;y++)for(let x=0;x<w;x++)m.px.copy(px,(y*w+x)*4,(((y/k)|0)*m.w+((x/k)|0))*4,(((y/k)|0)*m.w+((x/k)|0))*4+4);return{w,h,px}};
const mk=(w,h,f)=>{const px=Buffer.alloc(w*h*4);for(let y=0;y<h;y++)for(let x=0;x<w;x++){const c=f(x,y);if(c){const q=(y*w+x)*4;px[q]=c[0];px[q+1]=c[1];px[q+2]=c[2];px[q+3]=c[3]==null?255:c[3]}}return{w,h,px}};
const pal=(P,t)=>P[Math.max(0,Math.min(P.length-1,Math.floor(t*P.length)))];
// 나무판: 가로 널빤지, 이음매, 못
const W=[[27,17,11],[37,24,15],[46,30,18],[55,36,22],[64,43,26],[74,50,31]];
const PH=30,seam=[...Array(20)].map((_,i)=>[60+rnd()*180|0,300+rnd()*230|0]);
const board=mk(640,390,(x,y)=>{const r=y/PH|0,ly=y%PH,s=seam[r];const seg=x<s[0]?0:x<s[1]?1:2;if(ly==0)return[14,9,6];if(ly==PH-1)return[19,12,8];if(x==s[0]||x==s[1])return[14,9,6];
 const base=.42+h2(r*7,seg*13)*.22;const g=fbm(x*.018+seg*31+r*17,ly*.42+r*5);const vein=Math.abs(Math.sin((ly*.55+g*9+noise(x*.012+r*9,r)*7)));let t=base+(g-.5)*.55-(vein<.16?.16:0);
 const kx=(h2(r,seg+40)*200|0)+(seg?s[seg-1]:0),d=Math.hypot((x-kx)*.5,ly-PH/2);if(h2(r,seg+60)>.62&&d<6){t=d<2?.02:.22+Math.sin(d*2.2)*.1}
 if(ly==1)t+=.1;if(ly>PH-4)t-=.1;for(const nx of [s[0]-5,s[0]+5,s[1]-5,s[1]+5]){const e=Math.hypot(x-nx,ly-7);if(e<1.7)return e<1&&x<=nx?[112,104,96]:[34,30,30]}
 return pal(W,t)});
png.write('art/menu/board.png',board);
// 종이 9조각: 가장자리가 해지고 그을림
const N=96,K=2,PP=[[118,88,52],[150,117,74],[178,146,98],[199,169,120],[214,187,139],[224,200,154],[232,211,169]];
const wob=(i,k)=>1.2+noise((i%48)*.23+k*50,k*3)*2.6*(i%48<2||i%48>45?.6:1);
const paper=mk(N,N,(x,y)=>{const l=x-wob(y,1),r=N-1-x-wob(y,2),t=y-wob(x,3),b=N-1-y-wob(x,4);const d=Math.min(l,r,t,b);if(d<0)return null;if(d<1)return[70,46,26];let v=.72+(fbm(x*.13,y*.13)-.5)*.34;v-=Math.max(0,1-d/9)*.42;if(h2(x*3,y*5)>.985)v-=.2;return pal(PP,v)});
png.write('art/menu/paper.png',up(paper,K));
// 밀랍 도장 (흰 바탕 → 게임에서 색을 입혀요)
const S=52,C=S/2-.5;const seal=mk(S,S,(x,y)=>{const a=Math.atan2(y-C,x-C),d=Math.hypot(x-C,y-C),R=22.5+Math.sin(a*5+1)*1.1+Math.sin(a*9+2)*.9;if(d>R)return null;const l=(-(x-C)-(y-C))/R*.5;let v=.62+l*.22;if(d>R-1.2)v=.28;else if(d>R-4)v+=l*.35;else if(d<17.6&&d>16)v-=.24;else if(d<=16&&d>14.8)v+=.12;v=Math.round(v*9)/9;const g=Math.max(30,Math.min(255,v*255))|0;return[g,g,g]});
png.write('art/menu/seal.png',up(seal,2));
const pin=mk(11,12,(x,y)=>{const d=Math.hypot(x-5,y-5);if(d<4.6){const t=Math.hypot(x-3.5,y-3.2);return t<1.4?[255,190,160]:d>3.7?[88,18,14]:t<4?[206,54,38]:[156,34,26]}if(y>8&&Math.abs(x-6)<3)return[20,10,6,90];return null});png.write('art/menu/pin.png',up(pin,2));
// 막 풍경
const M={1:'0_h0',2:'1_h0',3:'2_h0',4:'3_h0',5:'4_h0','4b':'3_boss','5b':'4_boss'};
for(const k in M){const f=`tools/_shots/mo/th_${M[k]}.png`;if(!fs.existsSync(f))continue;const m=png.read(f),w=640,h=360,px=Buffer.alloc(w*h*4);for(let y=0;y<h;y++)for(let x=0;x<w;x++)for(let c=0;c<4;c++){let s=0;for(const [a,b] of [[0,0],[1,0],[0,1],[1,1]])s+=m.px[((y*2+b)*m.w+x*2+a)*4+c];px[(y*w+x)*4+c]=c==3?255:s>>2}png.write(`art/menu/act_${k}.png`,{w,h,px})}
// 보스 한 자세 (큰 시트를 통째로 부르면 휴대폰에 무거워서 따로)
const es=JSON.parse(fs.readFileSync('data/enemy_sprites.json'));for(const k of ["grak","silk","belmor","vold","ignar","mortax","kasim","nefer","harald","elq"]){const m=png.read('art/enemies/'+k+'8.png'),fw=m.w/8|0,fh=es[k].rows?es[k].rows[0][1]:m.h,c={mortax:1,nefer:2,elq:2}[k]??2;let a=1e9,b=0,t=1e9,d=0;for(let y=0;y<fh;y++)for(let x=0;x<fw;x++)if(m.px[(y*m.w+c*fw+x)*4+3]>40){a=Math.min(a,x);b=Math.max(b,x);t=Math.min(t,y);d=Math.max(d,y)}const w=b-a+3,h=d-t+3,px=Buffer.alloc(w*h*4);for(let y=0;y<h-2;y++)for(let x=0;x<w-2;x++)m.px.copy(px,((y+1)*w+x+1)*4,((y+t)*m.w+c*fw+a+x)*4,((y+t)*m.w+c*fw+a+x)*4+4);png.write(`art/menu/boss_${k}.png`,{w,h,px})}

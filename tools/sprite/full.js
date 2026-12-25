// 일러스트 원본 → 영웅 고르기 화면의 큰 전신 그림 (art/portraits/full/<id>.png, 배경 투명, 안 잘림)
// node tools/sprite/full.js [id…] : 배경 지우기는 cut.js(상자는 cut_box.json), 그다음 내용에 딱 맞게 줄여요. H=1400 OUT=폴더 로 크기·자리를 바꿀 수 있어요
const fs=require('fs'),png=require('./png.js'),cut=require('./cut.js');process.chdir(__dirname+'/../..');
const B='받은그림/1. 영웅/',G='/1. 기본 그림/';
const L={glad_great:'06. 검투사'+G+'검투사 대검 일러스트',glad_dual:'06. 검투사'+G+'검투사 쌍검 일러스트',pal:'02. 성기사'+G+'성기사 일러스트',barb:'05. 바바리안'+G+'바바리안 일러스트',trk:'10. 추적자'+G+'추적자 일러스트',sni:'09. 저격수'+G+'저격수 일러스트',gun_twin:'03. 건슬링거'+G+'건슬링거 쌍권총 일러스트',gun_cannon:'03. 건슬링거'+G+'건슬링거 핸드캐논 일러스트',ele:'08. 원소술사'+G+'원소술사 일러스트',nec:'01. 강령술사'+G+'강령술사 일러스트',pri:'07. 성직자'+G+'성직자 일러스트',bard:'04. 바드'+G+'바드 일러스트'};
const H=+(process.env.H||600),OUT=process.env.OUT||'art/portraits/full';fs.mkdirSync(OUT,{recursive:true});const only=process.argv.slice(2);
for(const id in L){if(only.length&&!only.includes(id))continue;const m=png.read(B+L[id]+'.png'),{w,h,px}=m;const n=w*h;
 const mx=i=>Math.max(px[i*4],px[i*4+1],px[i*4+2]),mn=i=>Math.min(px[i*4],px[i*4+1],px[i*4+2]);
 const info=cut(id,m);
 let a=w,b=0,c=h,d=0;for(let y=0;y<h;y++)for(let x=0;x<w;x++)if(px[(y*w+x)*4+3]>40){a=Math.min(a,x);b=Math.max(b,x);c=Math.min(c,y);d=Math.max(d,y)}
 const cw=b-a+1,ch=d-c+1,k=ch/(H-4),W=Math.ceil(cw/k)+4,o=Buffer.alloc(W*H*4);
 for(let y=0;y<H;y++)for(let x=0;x<W;x++){let r=0,g=0,bl=0,al=0,t=0;const y0=c+(y-2)*k,x0=a+(x-2)*k;for(let v=Math.floor(y0);v<y0+k;v++)for(let u=Math.floor(x0);u<x0+k;u++){const f=(Math.min(v+1,y0+k)-Math.max(v,y0))*(Math.min(u+1,x0+k)-Math.max(u,x0));if(f<=0)continue;t+=f;if(u<0||v<0||u>=w||v>=h)continue;const s=(v*w+u)*4,A=px[s+3]*f;r+=px[s]*A;g+=px[s+1]*A;bl+=px[s+2]*A;al+=A}
  const q=(y*W+x)*4;if(al>0){o[q]=r/al;o[q+1]=g/al;o[q+2]=bl/al;o[q+3]=Math.round(al/t)}}
 png.write(`${OUT}/${id}.png`,{w:W,h:H,px:o});const R=info.rep||[];console.log(id,W+'x'+H,'머리카락 사이 등 갇힌 배경',R.filter(z=>z.k).length+'곳','남긴 곳',R.filter(z=>!z.k).map(z=>z.n+'@'+(z.b[0]/w).toFixed(2)+','+(z.b[2]/h).toFixed(2)).join(' '))}

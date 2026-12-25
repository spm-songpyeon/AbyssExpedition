// 일러스트 배경 지우기 (full.js 가 씀). 진짜 배경은 아주 평평하고(검정 0~2 · 크림색), 검은 옷은 6~20 이라 그 차이로 갈라요.
// 1) 평평한 배경만 '핵심'으로 잡고(머리카락 사이 갇힌 틈도) 2) 핵심 둘레 몇 점만 부드럽게 비치게(색은 배경을 뺀 색으로) 3) 마법 빛은 상자 안에서만 빛의 세기만큼 비치게
const BOX=require('./cut_box.json');
module.exports=function cut(id,m){const{w,h,px}=m,n=w*h,cfg=BOX[id]||{};if(px[3]<10)return{};
 const bg=[0,1,2].map(c=>px[c]),white=Math.min(...bg)>230;let B=[0,0,0];
 if(white){const s=[0,0,0];let t=0;for(let y=4;y<60;y++)for(let x=4;x<60;x++){const i=(y*w+x)*4;for(let c=0;c<3;c++)s[c]+=px[i+c];t++}B=s.map(q=>q/t)}
 const v=new Float32Array(n);for(let i=0;i<n;i++){const j=i*4;v[i]=white?Math.max(...[0,1,2].map(c=>{const d=px[j+c]-B[c];return d>0?d*.35:-d})) /* 윤곽선 바깥의 '배경보다 더 흰 테'도 배경 */:Math.max(px[j],px[j+1],px[j+2])}
 const T0=white?5:2,T1=white?8:6,core=new Uint8Array(n);for(let i=0;i<n;i++)core[i]=v[i]<=T0?1:0;
 // clear: 검은 옷이 없는 자리(머리카락 등) - 두께와 상관없이 이 밝기까지는 모두 배경
 const free=new Uint16Array(n);for(const g of cfg.clear||[]){const t=g[4]||12,mi=g[5]||9;for(let y=Math.round(g[1]*h);y<Math.round(g[3]*h);y++)for(let x=Math.round(g[0]*w);x<Math.round(g[2]*w);x++){const i=y*w+x;free[i]=mi;if(v[i]<=t)core[i]=1}}
 const nb=(a,i)=>{const x=i%w;let k=0;for(let q=-1;q<2;q++)for(let r=-1;r<2;r++){if(!q&&!r)continue;const X=x+r,j=i+q*w+r;if(X<0||X>=w||j<0||j>=n){k++;continue}k+=a[j]}return k};
 for(let z=0;z<4;z++){const add=[];for(let i=0;i<n;i++)if(!core[i]&&v[i]<=T1&&nb(core,i)>=5)add.push(i);for(const i of add)core[i]=1}
 // 덩어리: 테두리에 닿으면 배경, 갇힌 것은 크기와 평평함을 보고
 const lab=new Int32Array(n),C=[];for(let i=0;i<n;i++){if(!core[i]||lab[i])continue;const id2=C.length+1,q=[i];lab[i]=id2;const c={n:0,out:false,s:0,b:[w,0,h,0],p:null,deep:0};const all=[];while(q.length){const j=q.pop(),x=j%w,y=(j-x)/w;all.push(j);c.n++;c.s+=v[j];if(nb(core,j)==8)c.deep++;if(!x||!y||x==w-1||y==h-1)c.out=true;c.b=[Math.min(c.b[0],x),Math.max(c.b[1],x),Math.min(c.b[2],y),Math.max(c.b[3],y)];for(const k of[x>0?j-1:-1,x<w-1?j+1:-1,j-w,j+w])if(k>=0&&k<n&&core[k]&&!lab[k]){lab[k]=id2;q.push(k)}}c.p=all;C.push(c)}
 const inB=(L,c)=>(L||[]).some(b=>{const x=(c.b[0]+c.b[1])/2/w,y=(c.b[2]+c.b[3])/2/h;return x>=b[0]&&x<=b[2]&&y>=b[1]&&y<=b[3]});
 const kill=new Uint8Array(n),rep=[];for(const c of C){let k=c.out||(free[c.p[0]]&&c.n>=free[c.p[0]])||(c.n>=(cfg.hole||(white?90:14))&&c.deep>=(white?40:1));if(!c.out&&inB(cfg.keep,c))k=false;if(white&&!c.out&&cfg.only){const x=(c.b[0]+c.b[1])/2,y=(c.b[2]+c.b[3])/2,o=cfg.only.find(b=>x>=b[0]*w&&x<=b[2]*w&&y>=b[1]*h&&y<=b[3]*h);k=!!o&&(o[4]?c.n>=o[4]:k)&&(!o[5]||c.s/c.n<=o[5])}if(k)for(const i of c.p)kill[i]=1;if(!c.out&&c.n>=14)rep.push({n:c.n,k,b:c.b})}
 // 마법 빛: 상자 안에서 배경과 이어진 어두운 점을 따라가며 빛의 세기만큼만
 const a=new Float32Array(n).fill(1);for(let i=0;i<n;i++)if(kill[i])a[i]=0;const glow=new Uint8Array(n);
 for(const g of cfg.glow||[]){const[x0,y0,x1,y1]=[g[0]*w,g[1]*h,g[2]*w,g[3]*h].map(Math.round),F=g[4]||150,lim=g[5]||90,q=[];for(let y=Math.max(0,y0);y<Math.min(h,y1);y++)for(let x=Math.max(0,x0);x<Math.min(w,x1);x++){const i=y*w+x;if(kill[i])q.push(i);else if(g[6]&&v[i]<g[6]){q.push(i);glow[i]=1;a[i]=0}}
  const seen=new Uint8Array(n);while(q.length){const j=q.pop(),x=j%w,y=(j-x)/w;for(const k of[j-1,j+1,j-w,j+w]){const X=k%w,Y=(k-X)/w;if(X<x0||X>=x1||Y<y0||Y>=y1||k<0||k>=n||seen[k]||kill[k])continue;seen[k]=1;if(v[k]<F){glow[k]=1;a[k]=Math.pow(Math.max(0,(v[k]-2)/(F-2)),.85);if(v[k]<lim)q.push(k)}}}}
 // 압축 얼룩: 배경과 맞닿은 '얇은' 어두운 점만 (두꺼운 어두운 곳 = 검은 옷이라 그대로)
 const DK=white?16:cfg.dark||27,RAD=cfg.rad||5;{const D=new Uint8Array(n);for(let i=0;i<n;i++)D[i]=!kill[i]&&!glow[i]&&v[i]<DK?1:0;
  const box=(src,r,mode)=>{let t=src;for(const ax of[1,w]){const o=new Uint8Array(n);const len=ax==1?w:h,oth=ax==1?h:w;for(let b=0;b<oth;b++){const st=ax==1?b*w:b;let c=0;const at=k=>k<0||k>=len?0:t[st+k*ax];for(let k=0;k<r;k++)c+=at(k);for(let k=0;k<len;k++){c+=at(k+r);const full=c;o[st+k*ax]=mode?(full>0?1:0):(full>=2*r+1?1:0);c-=at(k-r)}}t=o}return t};
  const er=box(D,RAD,0),th=box(er,RAD+2,1);let q=[];const dp=new Uint8Array(n);for(let i=0;i<n;i++)if(kill[i])q.push(i);const deep=cfg.deep||(white?2:11);
  for(let d=1;d<=deep;d++){const nx=[];for(const i of q){const x=i%w;for(const j of[x>0?i-1:-1,x<w-1?i+1:-1,i-w,i+w]){if(j<0||j>=n||dp[j]||kill[j]||!D[j]||th[j])continue;dp[j]=d;nx.push(j)}}q=nx}
  for(let i=0;i<n;i++)if(dp[i]&&v[i]<(white?10:15)){kill[i]=1;a[i]=0}}
 // 둘레 몇 점: 앞그림 밝기에 견줘 얼마나 섞였는지
 let ring=[];for(let i=0;i<n;i++)if(!kill[i]&&!glow[i]){const x=i%w;if((x>0&&kill[i-1])||(x<w-1&&kill[i+1])||(i>=w&&kill[i-w])||(i<n-w&&kill[i+w]))ring.push(i)}
 const done=new Uint8Array(n);for(let d=1;d<=5&&ring.length;d++){const nx=[];for(const i of ring){if(done[i])continue;done[i]=1;const x=i%w,y=(i-x)/w;let F=0;for(let q=-3;q<4;q++)for(let r=-3;r<4;r++){const X=x+r,Y=y+q;if(X<0||Y<0||X>=w||Y>=h)continue;F=Math.max(F,v[Y*w+X])}F=Math.min(F,white?60:100);
   let k=F<=24?(v[i]-1)/(F*.55):v[i]/(F*.92);if(d>=3&&v[i]>=10)k=Math.max(k,d==3?.6:.88);if(F<=24&&d>=3)k=1;k=Math.max(0,Math.min(1,k));a[i]=Math.min(a[i],k);if(k<.98)for(const j of[x>0?i-1:-1,x<w-1?i+1:-1,i-w,i+w])if(j>=0&&j<n&&!kill[j]&&!glow[j]&&!done[j])nx.push(j)}ring=nx}
 for(let i=0;i<n;i++){const k=a[i],j=i*4;if(k>=1)continue;if(k<.02){px[j+3]=0;continue}const q=Math.max(k,.12);for(let c=0;c<3;c++)px[j+c]=Math.max(0,Math.min(255,Math.round((px[j+c]-B[c]*(1-q))/q)));px[j+3]=Math.round(px[j+3]*k)}
 return{rep,white}};

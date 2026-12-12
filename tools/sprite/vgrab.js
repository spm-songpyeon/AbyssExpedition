// 영상 → 프레임 PNG (브라우저로 열어서 받아요). node tools/sprite/vgrab.js 그리고 http://127.0.0.1:8766/?v=walk.mp4&fps=24
// 프레임은 tools/_shots/vframes/<영상 이름>_<번호>.png 로 저장돼요
const http = require('http'), fs = require('fs'), path = require('path');
const dir = path.join(__dirname, '..', '_shots', 'vframes');
const page = `<!doctype html><meta charset=utf-8><body style="background:#222;color:#ddd;font:14px sans-serif">
<video id=v muted playsinline style="max-width:640px"></video><canvas id=c style="display:none"></canvas><div id=s>준비 중</div>
<script>
const q=new URLSearchParams(location.search),name=q.get('v'),fps=+(q.get('fps')||24),v=document.getElementById('v'),c=document.getElementById('c'),s=document.getElementById('s');
v.src='/'+name;
v.onloadedmetadata=async()=>{c.width=v.videoWidth;c.height=v.videoHeight;const x=c.getContext('2d');const n=Math.floor(v.duration*fps);
 s.textContent='크기 '+c.width+'x'+c.height+' 길이 '+v.duration.toFixed(2)+'초 프레임 '+n;window.info={w:c.width,h:c.height,dur:v.duration,n};
 for(let i=0;i<n;i++){await new Promise(r=>{v.onseeked=r;v.currentTime=(i+0.5)/fps;});x.drawImage(v,0,0);
  const b=await new Promise(r=>c.toBlob(r,'image/png'));await fetch('/save?f='+encodeURIComponent(name.replace(/\\.mp4$/,''))+'_'+String(i).padStart(3,'0')+'.png',{method:'POST',body:b});s.textContent='저장 '+(i+1)+'/'+n;}
 s.textContent+=' 끝';window.done=true;};
</script>`;
http.createServer((q, r) => {
  const u = new URL(q.url, 'http://x');
  if (q.method === 'POST' && u.pathname === '/save') {
    const f = path.join(dir, path.basename(u.searchParams.get('f')));
    const out = fs.createWriteStream(f); q.pipe(out); out.on('finish', () => { r.writeHead(200); r.end('ok'); }); return;
  }
  if (u.pathname === '/') { r.writeHead(200, { 'Content-Type': 'text/html; charset=utf-8' }); return r.end(page); }
  const f = path.join(dir, path.basename(decodeURIComponent(u.pathname)));
  if (!fs.existsSync(f)) { r.writeHead(404); return r.end(); }
  const size = fs.statSync(f).size, m = /bytes=(\d*)-(\d*)/.exec(q.headers.range || '');
  if (m) { const a = m[1] ? +m[1] : 0, b = m[2] ? +m[2] : size - 1; r.writeHead(206, { 'Content-Type': 'video/mp4', 'Accept-Ranges': 'bytes', 'Content-Range': 'bytes ' + a + '-' + b + '/' + size, 'Content-Length': b - a + 1 }); return fs.createReadStream(f, { start: a, end: b }).pipe(r); }
  r.writeHead(200, { 'Content-Type': 'video/mp4', 'Accept-Ranges': 'bytes', 'Content-Length': size }); fs.createReadStream(f).pipe(r);
}).listen(8766, '127.0.0.1');

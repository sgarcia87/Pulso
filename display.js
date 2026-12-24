(function(root){
'use strict';
const $=id=>document.getElementById(id);
const paths={
 mini:'M3 4h18v16H3z M12 11h7v6h-7z',
 history:'M3 11a9 9 0 1 1 2.4 7 M3 5v6h6 M12 7v5l3 2',
 help:'M22 12a10 10 0 1 1-20 0 10 10 0 1 1 20 0M9.3 9a2.8 2.8 0 1 1 4.5 2.3c-1.6 1-1.8 1.4-1.8 2.6M12 17h.01',
 settings:'M4 6h4m4 0h8M4 12h10m4 0h2M4 18h2m4 0h10 M12 6a2 2 0 1 1-4 0 2 2 0 1 1 4 0 M18 12a2 2 0 1 1-4 0 2 2 0 1 1 4 0 M10 18a2 2 0 1 1-4 0 2 2 0 1 1 4 0',
 video:'M4 5h10q2 0 2 2v10q0 2-2 2H4q-2 0-2-2V7q0-2 2-2 M16 10l6-4v12l-6-4',
 videoOff:'M2 2l20 20M7 5h7q2 0 2 2v5m0-2 6-4v12l-3-2M3 6q-1 .5-1 2v9q0 2 2 2h10q2 0 2-2',
 expand:'M4 9V4h5 M15 4h5v5M20 15v5h-5 M9 20H4v-5',
 collapse:'M9 4v5H4 M20 9h-5V4 M15 20v-5h5 M4 15h5v5',
 flip:'M3 9a9 9 0 0 1 16-3l1 2M20 3v5h-5 M21 15a9 9 0 0 1-16 3l-1-2M4 21v-5h5',
 face:'M3 8V5q0-2 2-2h3M16 3h3q2 0 2 2v3M21 16v3q0 2-2 2h-3M8 21H5q-2 0-2-2v-3 M8 9v1M16 9v1 M9 15q3 3 6 0 M12 9v3l-1 1',
 sun:'M17 12a5 5 0 1 1-10 0 5 5 0 0 1 10 0 M12 2v2 M12 20v2M2 12h2M20 12h2M5 5l1.5 1.5 M17.5 17.5 19 19M5 19l1.5-1.5M17.5 6.5 19 5',
 steady:'M3 8V5q0-2 2-2h3M16 3h3q2 0 2 2v3M21 16v3q0 2-2 2h-3M8 21H5q-2 0-2-2v-3M3 12h5l2-4 4 8 2-4h5',
 heart:'M12 20.5 4 13C-3 6 6 0 11.1 5.2L12 6l.9-.8C18 0 27 6 20 13Z',
 clock:'M12 7v5l3 2M22 12a10 10 0 1 1-20 0 10 10 0 1 1 20 0',
 lungs:'M12 2v8m0 0-4 4m4-4 4 4M9 6C5 6 1 14 2 19c.5 3 6 1 7 0 1-1 1-4 1-7V7q0-1-1-1ZM15 6c4 0 8 8 7 13-.5 3-6 1-7 0-1-1-1-4-1-7V7q0-1 1-1Z',
 wave:'M2 12h4l3-9 5 18 3-12 2 3h3',
 info:'M12 11v5m0-9v.1M22 12a10 10 0 1 1-20 0 10 10 0 1 1 20 0',
 play:'M8 5a1 1 0 0 1 1.5-.86l11 7a1 1 0 0 1 0 1.72l-11 7A1 1 0 0 1 8 19Z',
 chart:'M3 4v16h18 M6 14l4-5 4 3 6-7',
 shield:'M12 2q-4 3-8 3v7q0 6 8 10 8-4 8-10V5q-4 0-8-3 M8 12l3 3 5-6',
 x:'M6 6l12 12M6 18 18 6',stop:'M5 5h14v14H5Z',check:'M5 12l5 5L20 6'
};
const icon=k=>'<svg width="24" height="24" viewBox="0 0 24 24" fill="'+(k==='stop'?'currentColor':'none')+'" stroke="currentColor" stroke-width="1.85" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="'+paths[k]+'"/></svg>';
document.querySelectorAll('[data-i]').forEach(n=>n.innerHTML=icon(n.dataset.i));
const clock=t=>{let s=Math.max(0,Math.floor(t));return (s>=3600?Math.floor(s/3600)+':':'')+String(Math.floor(s/60)%60).padStart(2,'0')+':'+String(s%60).padStart(2,'0')};
function portrait(){
 const c=$('portrait'),g=c.getContext('2d');
 g.clearRect(0,0,c.width,c.height);g.save();
 const k=Math.min(c.height*.82,c.width*.76)/240;
 g.translate(c.width/2-120*k,c.height*.45-120*k);g.scale(k,k);
 g.lineCap='round';g.lineJoin='round';
 function draw(d,fill,stroke,width){
  const p=new Path2D(d);
  if(fill){g.fillStyle=fill;g.fill(p)}
  g.strokeStyle=stroke;g.lineWidth=width;g.stroke(p)
 }
 draw('M18 219 C22 198 47 192 76 181 C91 175 94 166 94 152 L146 152 C146 166 149 175 164 181 C193 192 218 198 222 219','#70CDBD1a','#8DE1CFd1',2.25);
 draw('M81 180 Q120 214 159 180',null,'#8DE1CFa6',2.1);
 draw('M65 92 C50 83 52 117 70 119 C74 142 99 167 120 167 C141 167 166 142 170 119 C188 117 190 83 175 92 L173 78 C170 39 150 30 120 30 C90 30 68 39 67 78 Z','#173E43ff','#ADEEDCff',2.4);
 draw('M65 92 C55 49 75 20 119 20 C159 20 186 41 175 92 C169 81 160 68 142 54 C127 71 93 75 75 74 Q71 83 65 92 Z','#38746Eff','#ADEEDCff',2.4);
 draw('M94 97 L94 103 M146 97 L146 103',null,'#BEF2E0ff',4.2);
 draw('M108 132 Q120 141 132 132',null,'#BEF2E0ff',2.45);
 draw('M36 47 L36 32 Q36 17 51 17 L66 17 M174 17 L189 17 Q204 17 204 32 L204 47 M36 136 L36 151 Q36 166 51 166 L66 166 M174 166 L189 166 Q204 166 204 151 L204 136',null,'#62EBBAcf',2.2);
 g.restore()
}
function canvas(c){
 const b=c.getBoundingClientRect(),d=Math.min(2,window.devicePixelRatio||1),w=b.width,h=b.height;
 if(!w||!h)return null;
 if(c.width!==Math.round(w*d)||c.height!==Math.round(h*d)){c.width=Math.round(w*d);c.height=Math.round(h*d)}
 const g=c.getContext('2d');g.setTransform(d,0,0,d,0,0);g.clearRect(0,0,w,h);return {g,w,h}
}
// La máscara sigue los centros de muestreo. Nunca se pinta sobre la captura.
const cheek=new Path2D('M-0.97 -0.05 C-0.89 -0.53 -0.42 -0.42 0.02 -0.56 C0.52 -0.72 0.8 -0.92 0.95 -0.68 C1.13 -0.39 0.77 0.36 0.38 0.68 C0.05 0.94 -0.34 0.82 -0.65 0.57 C-0.88 0.38 -1.03 0.17 -0.97 -0.05Z');
const brow=new Path2D('M-0.98 0.02 C-0.96 -0.68 -0.58 -0.93 0 -0.93 C0.58 -0.93 0.96 -0.68 0.98 0.02 C1 0.59 0.78 0.79 0.48 0.73 C0.25 0.68 0.18 0.8 0 0.8 C-0.18 0.8 -0.25 0.68 -0.48 0.73 C-0.78 0.79 -1 0.59 -0.98 0.02Z');
// La transición suave en el borde evita un contorno duro al subir el brillo.
const feather=[.12,.32,.58,.84,1,1,.84,.58,.32,.12];
const reduceMotion=window.matchMedia('(prefers-reduced-motion: reduce)');
function faceMask(g,view,zones,valid,light,demo){
 const {X,Y,W,H}=view;
 const angle=Math.atan2((zones[1].y-zones[0].y)*H,(zones[1].x-zones[0].x)*W);
 const mirror=X(1)<X(0)?-1:1;
 g.save();g.shadowBlur=0;g.shadowColor='transparent';
 for(const [i,r] of zones.entries()){
  const forehead=i===2,path=forehead?brow:cheek;
  const active=valid.includes(i),glow=active&&!reduceMotion.matches?light:0;
  // El dibujo de la prueba tiene el pelo y los ojos a otra altura.
  const y=demo?(forehead?92:119)/270:r.y;
  const rx=r.rx*W*(forehead?(demo?1.53:1.64):1.43),ry=r.ry*H*(forehead?(demo?1.0:1.64):(demo?1.12:1.45));
  g.save();g.translate(X(r.x),Y(y));g.scale(mirror,1);g.rotate(angle);
  g.scale(i===0?-rx:rx,ry);
  g.fillStyle=active?'#ef2547':'#c3d6d5';
  const opacity=active ? .049+.084*glow : .027;
  for(let n=0;n<feather.length;n++){
   const k=1.15-n*.062;
   g.save();g.scale(k,k);g.globalAlpha=opacity*feather[n];
   g.fill(path);g.restore()
  }
  if(active){
   // La luz cálida sigue el arco del pómulo y se funde con el rojo de fondo.
   if(!forehead)g.rotate(-.27);
   g.scale(forehead ? .97 : .91,forehead ? .81 : .69);
   const shine=g.createRadialGradient(0,0,0,0,0,1);
   shine.addColorStop(0,'#ff987d');shine.addColorStop(.38,'#ff5754');
   shine.addColorStop(.72,'#ff304880');shine.addColorStop(1,'#ff304800');
   g.globalAlpha=.16+.62*glow;g.fillStyle=shine;g.fillRect(-1,-1,2,2)
  }
  g.restore()
 }
 g.restore()
}

function waveform(a,live){
 const o=canvas($('signal'));if(!o)return;
 const {g,w,h}=o,amp=Optical.rms(a);
 g.strokeStyle=live?'#068a79':'#75aaa3';g.lineWidth=1.9;g.lineJoin='round';g.beginPath();
 if(a.length<8||amp<.000015){g.setLineDash([6,5]);g.moveTo(0,h/2);g.lineTo(w,h/2)}
 else{g.setLineDash([]);a.forEach((v,i)=>g.lineTo(i*w/(a.length-1),h/2-Optical.clamp(v/amp,-2.5,2.5)*h*.18))}
 g.stroke();g.setLineDash([])
}
function breathPlot(trace,now){
 const layer=canvas($('breathPlot'));if(!layer)return;
 const {g,w,h}=layer,margin=7,mid=h/2;
 const x=t=>margin+(w-margin*2)*(1-(now-t)/12);
 g.save();g.lineWidth=1;g.strokeStyle='#d9e8f1';
 for(let i=1;i<4;i++){const a=margin+(w-2*margin)*i/4;g.beginPath();g.moveTo(a,0);g.lineTo(a,h);g.stroke()}
 g.setLineDash([5,4]);g.strokeStyle='#9fbfd5';g.beginPath();g.moveTo(0,mid);g.lineTo(w,mid);g.stroke();
 g.setLineDash([]);
 const values=trace.filter(p=>p.v!=null).map(p=>Math.abs(p.v)).sort((a,b)=>a-b);
 const scale=Math.max(.35,values[Math.floor(values.length*.97)]||0);
 const y=v=>mid+Optical.clamp(v/scale,-1.05,1.05)*h*.39;
 g.strokeStyle='#257ab4';g.lineWidth=2.3;g.lineCap='round';g.lineJoin='round';
 let prev=null;g.beginPath();
 for(const p of trace){
  if(p.v==null){prev=null;continue}
  if(!prev||p.t-prev.t>.27)g.moveTo(x(p.t),y(p.v));else g.lineTo(x(p.t),y(p.v));
  prev=p
 }
 g.stroke();
 if(prev&&now-prev.t<.27){
  g.beginPath();g.arc(x(prev.t),y(prev.v),4,0,Math.PI*2);g.fillStyle='#257ab4';g.fill();
  g.strokeStyle='white';g.lineWidth=1;g.stroke()
 }
 g.restore()
}
function trend(rows,now,range){
 const o=canvas($('trend'));if(!o)return;
 const {g,w,h}=o,small=w<220,L=small?25:34,R=w-(small?4:9),T=10,B=h-24;
 const windowSize=range||Math.max(60,Math.ceil(now)),start=Math.max(0,now-windowSize);
 const a=rows.filter(v=>v.t>=start);
 const lo=a.length?Math.max(0,Math.floor((a.reduce((m,v)=>Math.min(m,v.b),Infinity)-10)/10)*10):50;
 const hi=a.length?Math.max(lo+30,Math.ceil((a.reduce((m,v)=>Math.max(m,v.b),0)+10)/10)*10):110;
 const X=t=>L+(R-L)*(t-start)/windowSize,Y=b=>B-(b-lo)*(B-T)/(hi-lo);
 g.font=small?'550 10px Manrope, sans-serif':'550 12px Manrope, sans-serif';g.textBaseline='middle';g.fillStyle='#637a82';
 for(let i=0;i<4;i++){
  const b=Math.round(lo+(hi-lo)*i/3),y=Y(b);
  g.textAlign='right';g.fillText(b,L-(small?5:9),y);g.strokeStyle='#d9e5e5';g.lineWidth=1;g.setLineDash([4,4]);
  g.beginPath();g.moveTo(L,y);g.lineTo(R,y);g.stroke()
 }
 const labelWidth=g.measureText(clock(start+windowSize)).width;
 const n=Math.max(1,Math.min(w>510?6:3,Math.floor((R-L)/(labelWidth*1.6+7))));
 for(let i=0;i<=n;i++){
  g.textAlign=i===0?'left':i===n?'right':'center';const t=start+windowSize*i/n;
  g.fillText(clock(t),small&&i===0?0:X(t),B+17,n===1?(w-6)/2:w)
 }
 $('empty').hidden=!!a.length;
 $('empty').textContent=rows.length?'Sin lecturas':'Esperando pulso';
 g.setLineDash([]);g.strokeStyle='#058574';g.lineWidth=2.4;g.lineJoin='round';
 const fill=g.createLinearGradient(0,T,0,B);fill.addColorStop(0,'#45d5ad50');fill.addColorStop(1,'#45d5ad02');
 let i=0;
 while(i<a.length){
  const first=i;g.beginPath();g.moveTo(X(a[i].t),Y(a[i].b));
  while(i+1<a.length&&a[i+1].t-a[i].t<1.6){i++;g.lineTo(X(a[i].t),Y(a[i].b))}
  g.stroke();g.lineTo(X(a[i].t),B);g.lineTo(X(a[first].t),B);g.closePath();g.fillStyle=fill;g.fill();
  if(first===i||i===a.length-1){g.fillStyle='#008474';g.beginPath();g.arc(X(a[i].t),Y(a[i].b),3.7,0,Math.PI*2);g.fill()}
  i++
 }
 $('trend').onpointermove=e=>{
  const x=e.clientX-e.currentTarget.getBoundingClientRect().left;
  const p=a.reduce((q,v)=>Math.abs(X(v.t)-x)<(q?Math.abs(X(q.t)-x):16)?v:q,null);
  const el=$('tool');el.hidden=!p;if(!p)return;
  const pad=Math.min(w/2,67);el.style.left=Optical.clamp(X(p.t),pad,w-pad)+'px';el.style.top=Y(p.b)-5+'px';el.textContent=clock(p.t)+' · '+p.b+' ppm'
 };
 $('trend').onpointerleave=()=>$('tool').hidden=true
}
root.View={faceMask,$,icon,portrait,canvas,waveform,breathPlot,trend,clock};
})(globalThis);


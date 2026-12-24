/* Pulso Web · cálculo local. Las unidades temporales son segundos de vídeo. */
(function(root){
'use strict';
const tau=2*Math.PI, rate=25;
const clamp=(z,l,h)=>Math.max(l,Math.min(h,z)), sum=a=>a.reduce((u,v)=>u+v,0),
 mean=a=>sum(a)/Math.max(1,a.length), rms=a=>Math.sqrt(mean(a.map(v=>v*v))),
 med=a=>a.slice().sort((x,y)=>x-y)[a.length>>1]||0, axes=[0,1,2], mix=(a,b,u)=>a+(b-a)*u;
function dot(x,y){let v=0; for(let i=0;i<x.length;i++)v+=x[i]*y[i];return v}
function corr(x,y){return dot(x,y)/Math.sqrt(Math.max(1e-30,dot(x,x)*dot(y,y)))}
function interpolate(frames){
 const out=[],t0=frames[0].t,n=Math.floor((frames.at(-1).t-t0)*rate+1e-6);
 let j=1;
 for(let i=0;i<=n;i++){
  const t=t0+i/rate;
  while(j<frames.length-1&&frames[j].t<t)j++;
  const a=frames[j-1],b=frames[j],u=(t-a.t)/(b.t-a.t);
  const blend=(v,w)=>v&&w?v.map((k,r)=>mix(k,w[r],u)):null;
  out.push({c:a.c.map((q,r)=>blend(q,b.c[r])),bg:blend(a.bg,b.bg),pos:blend(a.pos,b.pos)});
 }
 return out;
}
// Solo se corrigen huecos interiores de una única zona. Las imágenes se descartan.
function bridge(rows){
 if(!rows.some(f=>f.c.includes(null)))return rows;
 const copy=rows.map(f=>({...f,c:f.c.slice()}));
 for(const k of axes){
  let gaps=[],total=0;
  for(let i=0;i<rows.length;){
   if(rows[i].c[k]){i++;continue}
   const l=i-1;
   while(i<rows.length&&!rows[i].c[k])i++;
   if(l<0||i===rows.length)continue;
   const a=rows[l],b=rows[i],dt=b.t-a.t;
   if(dt>.17||rows.slice(l+1,i).some(f=>f.c.filter(Boolean).length<2)||
     a.c[k].some((v,j)=>Math.abs(v-b.c[k][j])>Math.max(3,.06*v)))continue;
   total+=dt*(i-l-1)/(i-l);gaps.push([l,i])
  }
  if(total>.24)continue;
  for(const [l,r] of gaps)for(let i=l+1;i<r;i++)
   copy[i].c[k]=rows[l].c[k].map((v,j)=>mix(v,rows[r].c[k][j],(rows[i].t-rows[l].t)/(rows[r].t-rows[l].t)));
 }
 return copy
}
function pos(rgb){
 const n=rgb.length,w=40;
 if(n<w)return [];
 const x=new Float64Array(n),wt=new Float64Array(n);
 const a=new Float64Array(w), b=new Float64Array(w);
 for(let start=0;start+w<=n;start+=2){
  let R=0,G=0,B=0;
  for(let j=start;j<start+w;j++){R+=rgb[j][0];G+=rgb[j][1];B+=rgb[j][2]}
  if(Math.min(R,G,B)<=w)continue;
  let xx=0,yy=0;
  for(let i=0;i<w;i++){
   const q=rgb[start+i],r=q[0]*w/R,g=q[1]*w/G,z=q[2]*w/B;
   a[i]=g-z;b[i]=g+z-2*r; xx+=a[i]*a[i];yy+=b[i]*b[i]
  }
  const gain=Math.min(8,Math.sqrt(xx/Math.max(yy,1e-16)));
  for(let i=0;i<w;i++){
   const h=.5-.5*Math.cos(tau*(i+.5)/w);
   x[start+i]+=h*(a[i]+gain*b[i]);wt[start+i]+=h
  }
 }
 return Array.from(x,(v,i)=>v/Math.max(1e-7,wt[i])).slice(12,-12)
}
function filtered(x){
 let out=[],s=0;
 for(let j=0;j<x.length;j++){
  s+=x[j]; if(j>=21)s-=x[j-21]; if(j<20)continue;
  const i=j-10;
  out.push((x[i-2]+2*x[i-1]+3*x[i]+2*x[i+1]+x[i+2])/9-s/21)
 }
 return out
}
function trace(rgb,method='POS'){
 return filtered(method==='POS'?pos(rgb):rgb.slice(12,-12).map(c=>Math.log(Math.max(1,c[1])/Math.max(1,c[0]))))
}
function average(s,ids){
 return s.map(f=>axes.map(j=>mean(ids.map(k=>f.c[k][j]))))
}
function harmonic(y,bpm){
 const step=tau*bpm/(60*rate),c=Math.cos(step),s=Math.sin(step);
 let co=1,si=0,r=0,i=0;
 for(let j=0;j<y.length;j++){
  r+=y[j]*co;i+=y[j]*si;
  const t=co*c-si*s;si=si*c+co*s;co=t;
 }
 return [r,i]
}
function taper(x){
 const mu=mean(x);
 return x.map((v,i)=>(v-mu)*(.5-.5*Math.cos(tau*i/Math.max(1,x.length-1))))
}
function spectrum(x){
 const y=taper(x),power=new Float64Array(181);
 let best=42,total=0,next=0;
 for(let b=42;b<=180;b++){
  const [u,v]=harmonic(y,b);power[b]=u*u+v*v;total+=power[b];if(power[b]>power[best])best=b
 }
 for(let b=42;b<=180;b++)if(Math.abs(best-b)>8)next=Math.max(next,power[b]);
 const share=(b,r=4)=>{let p=0;for(let i=Math.max(42,b-r);i<=Math.min(180,b+r);i++)p+=power[i];return p/Math.max(1e-20,total)};
 return {b:best,q:share(best),adv:power[best]/Math.max(1e-20,next),share,power}
}
function angle(x,b){const [u,v]=harmonic(taper(x),b);return Math.atan2(v,u)}
const delta=(a,b)=>Math.abs(Math.atan2(Math.sin(a-b),Math.cos(a-b)));
function movement(s,b){
 if(!s.every(f=>f.pos))return false;
 for(let k=0;k<4;k++){
  const a=s.map(f=>f.pos[k]),avg=mean(a),size=mean(s.map(f=>Math.exp(f.pos[2]))),
    [re,im]=harmonic(taper(a),b),power=16*(re*re+im*im)/(a.length*a.length);
  if(power>[.005*size,.008*size,.008,.007][k]**2&&power>.48*mean(a.map(x=>(x-avg)**2)))return true;
 }
 return false
}
function commonLight(s,b,strength){
 if(!s.every(f=>f.bg))return false;
 const bg=s.map(f=>f.bg), g=filtered(bg.map(c=>Math.log(Math.max(1,c[1]))));
 if(rms(g)>.001&&spectrum(g).share(b)>.30)return true;
 return ['POS','GR'].some(m=>{const x=trace(bg,m);return rms(x)>strength*.35&&spectrum(x).share(b)>.22})
}
const issues={
 light:'Hay reflejos o poca luz. Ilumina ambas mejillas de manera uniforme.',
 face:'Sitúa tu rostro frente a la cámara y deja visible el pecho.',
 far:'Acércate un poco y deja las mejillas a la vista.',
 zones:'Las zonas no coinciden. Evita hablar o girarte unos segundos.',
 weak:'Señal débil. Prueba con luz suave de frente.',
 motion:'El movimiento coincide con la señal. Reduce el balanceo.',
 lamp:'La luz del fondo también oscila. Prueba con otra fuente de luz.',
 unstable:'El ritmo aún es inestable. Mantén la posición unos segundos.',
 fps:'La imagen llega a saltos. Esperando una secuencia estable.',
 confirm:'Confirmando la lectura con el siguiente análisis.',
 wait:'Recogiendo señal de las mejillas y la frente.',
 group:'Elige a quién medir tocando su recuadro.',
 cross:'Separa los rostros y vuelve a elegir a la persona.',
 lost:'Vuelve a elegir el rostro cuando esté visible.',
 manual:'Rostro manual. Mantén la cara dentro del recuadro.',
 ok:'Medición continua · Actualización cada segundo.'
};
function evaluate(s,secs,anchor){
 const valid=axes.filter(k=>s.every(f=>f.c[k]));
 if(valid.length<2)return {err:'zones',veto:true};
 const quick=secs===7||secs===6,follow=secs===9, resume=secs===6;
 if(resume&&valid.length!==3)return {err:'zones'};
 let issue='weak',best=null;
 const masks=valid.length===2?[valid]:resume?[axes]:[axes,[0,1],[0,2],[1,2]];
 for(const method of ['POS','GR']){
  const local=axes.map(k=>valid.includes(k)?trace(s.map(f=>f.c[k]),method):null);
  const peaks=local.map(x=>x?spectrum(x):null);
  for(const ids of masks){
   const parts=ids.map(k=>local[k]);
   if(!parts.every(x=>rms(x)>.00005&&rms(x)<.045))continue;
   const rgb=average(s,ids),x=trace(rgb,method),amplitude=rms(x);
   if(amplitude<(quick?.00014:.00007)||amplitude>.045)continue;
   const p=spectrum(x),b=p.b;
   if(b<=42||b>=180||p.q<(resume?.35:quick?.39:follow?.265:method==='GR'?.37:.31)||p.adv<(resume?1.55:quick||follow?1.9:method==='GR'?2.6:1.7))continue;
   if(follow&&(anchor==null||Math.abs(b-anchor)>4))continue;
   if(!ids.every(k=>follow?peaks[k].share(b)>=.145:
      peaks[k].q>=(quick?.29:.15)&&Math.abs(peaks[k].b-b)<=(quick?2:method==='GR'?3:4))){issue='zones';continue}
   const phase=angle(x,b);
   if(!parts.every(y=>delta(angle(y,b),phase)<(quick?.55:.86))||
      !parts.some((y,i)=>parts.some((z,j)=>j>i&&corr(y,z)>(quick?.54:.12)))){issue='zones';continue}
   const g=spectrum(filtered(rgb.map(c=>Math.log(Math.max(1,c[1]))))),
     r=spectrum(filtered(rgb.map(c=>Math.log(Math.max(1,c[0])))));
   if((r.share(b)>.26&&r.power[b]>36*g.power[b])||((method==='GR'||follow||resume)&&g.share(b)<.13))continue;
   if(resume&&(!parts.every(y=>corr(y,x)>.65)||!ids.every(k=>{
    const z=spectrum(filtered(s.map(f=>Math.log(f.c[k][1]))));return Math.abs(z.b-b)<=3&&z.q>.29
   })||Math.abs(spectrum(trace(rgb,'GR')).b-b)>2))continue;
   if(follow&&(Math.abs(g.b-b)>4||g.q<.17))continue;
   const n=x.length>>1;
   const agree=(a,tol)=>{const aPeak=spectrum(a);return Math.abs(aPeak.b-b)<=tol&&aPeak.q>.18};
   let dependent=false;
   if(!agree(x.slice(0,n),quick?5:6)||!agree(x.slice(-n),quick?5:6)){
    if(anchor==null||Math.abs(anchor-b)>2||secs!==12||!agree(x.slice(0,Math.floor(x.length*2/3)),5)||
     !agree(x.slice(-Math.floor(x.length*2/3)),5)){issue='unstable';continue}
    dependent=true
   }
   if((follow||secs===18||dependent)&&(!agree(x.slice(-112),5)||rms(x.slice(-112))<.00006||
    parts.filter(z=>spectrum(z.slice(-112)).share(b,6)>.12).length<2))continue;
   if(movement(s,b))return {err:'motion',veto:true};
   if(commonLight(s,b,amplitude))return {err:'lamp',veto:true};
   if(best&&Math.abs(best.b-b)>4)return {err:'zones',veto:true};
   if(!best||p.q>best.q)best={b,q:p.q,method,ids,secs,amplitude,dependent:follow||dependent,
    confirm:method==='GR'||secs===18||(ids.length===2&&(p.q<.39||Math.abs((anchor??b)-b)>6))};
   if(ids.length===3)break;
  }
  if(best)return best
 }
 return {err:issue}
}
function windowOf(rows,seconds){
 if(!rows.length)return [];
 let i=rows.length-1;while(i>0&&rows[i].t>rows.at(-1).t-seconds+1e-6)i--;
 return rows.slice(i)
}
function assess(frames,prior,tracking,recovering){
 const a=windowOf(frames,12);
 if(a.length<2||a.at(-1).t-a[0].t<11.99)return {err:'wait'};
 const fps=(a.length-1)/(a.at(-1).t-a[0].t);
 let missing=0;
 for(let i=1;i<a.length;i++){
  const dt=a[i].t-a[i-1].t;
  if(dt<=0||dt>.30||fps<12)return {err:'fps',veto:true};
  if(dt>Math.max(.085,1.9/fps))missing+=dt-1/fps;
 }
 if(missing>=.45)return {err:'fps',veto:true};
 const s=interpolate(bridge(a)),standard=evaluate(s,12,prior);
 if(standard.veto)return standard;
 if(tracking&&fps>=15&&missing<.10){
  for(const sec of recovering?[6,7,9]:[7,9]){
   if(sec===9&&(standard.b||prior==null))continue;
   const q=evaluate(s.slice(-(sec*rate+1)),sec,prior);
   if(!q.b||(prior!=null&&Math.abs(prior-q.b)>32))continue;
   if(sec===7&&prior==null){if(q.ids.length<3||standard.b)continue;q.confirm=true}
   if(sec===7&&standard.b&&Math.abs(standard.b-q.b)<2)break;
   if(!movement(s,q.b)&&!commonLight(s,q.b,q.amplitude))return q;
  }
 }
 if(!standard.b&&missing<.10&&frames.at(-1).t-frames[0].t>=17.99){
  const h=windowOf(frames,18);
  if(h.every((f,i)=>!i||f.t-h[i-1].t<.115)){
   const q=evaluate(interpolate(bridge(h)),18,prior);
   if(q.b&&!movement(s,q.b)&&!commonLight(s,q.b,q.amplitude))return q;
  }
 }
 return standard;
}
function variability(frames,r){
 const a=windowOf(frames,30);
 if(a.length<598||a.at(-1).t-a[0].t<29.95||a.some((f,i)=>i&&f.t-a[i-1].t>=.115))return null;
 const s=interpolate(a),ids=r.ids.filter(k=>s.every(f=>f.c[k]));
 if(ids.length<2||movement(s,r.b))return null;
 function measure(rgb){
  const x=trace(rgb),p=spectrum(x),amp=rms(x),interval=60/r.b;
  if(amp<.00006||Math.abs(p.b-r.b)>5||p.q<.23||p.adv<1.5)return null;
  let peaks=[];
  for(let i=1;i<x.length-1;i++){
   if(x[i]<.24*amp||x[i]<=x[i-1]||x[i]<x[i+1])continue;
   const d=x[i-1]-2*x[i]+x[i+1],offset=Math.abs(d)<1e-12?0:clamp(.5*(x[i-1]-x[i+1])/d,-.5,.5);
   const v={t:(i+offset)/rate,y:x[i]},last=peaks.at(-1);
   if(last&&v.t-last.t<.60*interval){if(last.y<v.y)peaks[peaks.length-1]=v}else peaks.push(v)
  }
  const gaps=peaks.slice(1).map((q,i)=>q.t-peaks[i].t);
  if(Math.abs(peaks.length-x.length/rate/interval)>Math.max(2,.12*peaks.length))return null;
  const changes=gaps.slice(1).map((q,i)=>[q,gaps[i]]).filter(v=>v.every(y=>y>.68*interval&&y<1.32*interval)&&Math.abs(v[0]-v[1])<.26*interval);
  return changes.length>=Math.max(14,.84*(gaps.length-1))?rms(changes.map(v=>v[0]-v[1]))*1000:null
 }
 const v=measure(average(s,ids));
 return v!=null&&ids.map(k=>measure(s.map(f=>f.c[k]))).filter(y=>y!=null&&Math.abs(y-v)<=Math.max(14,.4*v)).length>=2?Math.round(v):null
}
// Indicador visual independiente de las ppm y de la PRV. Usa muestras nuevas,
// sin los bordes recortados de la curva de previsualización.
class BeatLight{
 constructor(){this.clear()}
 clear(){
  this.key=null;this.last=null;this.flash=-Infinity;this.level=0;
  this.powerA=this.powerB=this.energy=this.fast=this.smooth=this.crest=0;
  this.armed=false
 }
 observe(f,reading){
  if(!reading||!f){this.clear();return}
  const {ids,b,method}=reading,t=f.t;
  if(ids.length<2||ids.some(i=>!f.c[i])){this.clear();return}
  const [r,g,z]=axes.map(j=>mean(ids.map(i=>f.c[i][j])));
  if(!(Math.min(r,g,z)>1&&b>=42&&b<=180)){this.clear();return}
  const a=Math.log(g/z),c=Math.log(g/r),key=ids.join('')+method;
  const dt=t-this.last,period=60/b;
  if(this.key!==key||dt<=0||dt>.16||Math.abs(a-this.a)>.04||Math.abs(c-this.c)>.032){
   this.clear();this.key=key;this.start=this.changed=this.last=t;
   this.baseA=this.a=a;this.baseC=this.c=c;return
  }
  const fresh=a!==this.a||c!==this.c;
  if(fresh)this.changed=t;
  if(t-this.changed>.16){this.clear();return}
  this.last=t;this.a=a;this.c=c;
  const weight=k=>1-Math.exp(-dt/(period*k));
  const A=a-this.baseA,C=c-this.baseC,B=2*C-A;
  this.baseA+=weight(.36)*A;this.baseC+=weight(.36)*C;
  const slow=weight(.85);
  this.powerA+=slow*(A*A-this.powerA);this.powerB+=slow*(B*B-this.powerB);
  const gain=Math.min(8,Math.sqrt(this.powerA/Math.max(1e-14,this.powerB)));
  const value=method==='GR'?C:A+gain*B;
  const k=weight(.057);
  this.fast+=k*(value-this.fast);this.smooth+=k*(this.fast-this.smooth);
  this.energy+=slow*(this.smooth*this.smooth-this.energy);
  const scale=Math.max(.000065,Math.sqrt(this.energy));
  // Un valle arma el detector. Una caída tras la cresta confirma el pico.
  if(this.armed){
   this.crest=Math.max(this.crest,this.smooth);
   if(fresh&&this.crest>.62*scale&&this.crest-this.smooth>.105*scale){
    if(t-this.start>.28*period&&t-this.flash>.62*period)this.flash=t;
    this.armed=false
   }
  }
  if(this.smooth<-.32*scale){this.armed=true;this.crest=0}
  const u=clamp((t-this.flash-.055)/Math.min(.43,.69*period),0,1);
  this.level=(1-u)*(1-u)*(1+2*u)
 }
}

class Pulse {
 constructor(){this.beat=new BeatLight();this.reset()}
 reset(err='face'){
  this.beat.clear()
  this.rows=[];this.err=err;this.live=null;this.prv=null;this.span=0;this.next=null;this.prior=null;this.pending=null;this.last=null;this.light=null;this.fps=0;this.log=[];this.wave=[];this.waveAt=-1;this.began=null;
 }
 pause(t,err,hard=false){
  if(hard||!this.rows.length||t-this.rows.at(-1).t>.20)this.reset(err);
  this.live=null;this.prv=null;this.err=err;this.beat.clear();
 }
 push(f){
  const result=this.measure(f);
  this.beat.observe(f,this.live);
  return result
 }
 measure(f){
  const t=f.t,last=this.rows.at(-1);
  if(last&&(t<=last.t||t-last.t>.30))this.reset('fps');
  if(f.c.filter(Boolean).length<2||f.light<36||f.light>231||
      (this.light!=null&&Math.abs(f.light-this.light)>Math.max(10,.12*f.light))){
    this.pause(t,'light',!this.last);return
  }
  if(this.last&&last&&t-last.t<.16&&f.c.filter((v,i)=>{
    const a=last.c[i];return a&&v&&(Math.abs(v[0]/a[0]-v[1]/a[1])>.032||Math.abs(v[2]/a[2]-v[1]/a[1])>.042)
  }).length>=2){this.pause(t,'light');return}
  this.light=f.light;
  if(this.began==null)this.began=t;
  if(t-this.began<1){this.err='wait';return}
  this.rows.push(f);while(this.rows.length>1&&this.rows[1].t<t-30)this.rows.shift();
  this.span=t-this.rows[0].t;this.fps=this.span>.3?(this.rows.length-1)/this.span:0;
  if(this.span>=2&&t-this.waveAt>.18){
    const s=interpolate(bridge(windowOf(this.rows,8)));
    const ids=(this.live?.ids||axes).filter(k=>s.every(r=>r.c[k]));
    this.wave=ids.length?trace(average(s,ids),this.live?.method).slice(-145):[];
    this.waveAt=t
  }
  if(this.next==null)this.next=t+12;
  if(t<this.next-1e-5){if(!this.live&&this.span<12)this.err='wait';return}
  this.next+=1;
  if(this.prior&&t-this.prior.t>7.1)this.prior=null;
  let q=assess(this.rows,this.prior?.b,this.last!=null,this.last!=null&&t-this.last>=1.9);
  const pending=this.pending;this.pending=null;
  if(q.b&&(q.confirm||(this.last&&!this.prior&&q.ids.length===2))&&Math.abs(q.b-(this.prior?.b||0))>4&&Math.abs(q.b-(pending||0))>3){
    this.pending=q.b;q={err:'confirm'}
  }
  if(q.veto)this.prior=null;
  this.live=q.b?q:null;this.err=q.err||'ok';this.prv=null;
  this.log.push(this.err);if(this.log.length>12)this.log.shift();
  if(!q.b)return;
  if(!q.dependent)this.prior={b:q.b,t};
  this.last=t;this.prv=variability(this.rows,q);
  return {...q,t,fps:this.fps}
 }
}
root.Optical={Pulse,BeatLight,assess,variability,trace,spectrum,interpolate,issues,axes,clamp,mean,rms,med,mix,tau};
})(globalThis);


/* Geometría normalizada. El análisis se hace antes del recorte de presentación. */
(function(root){
'use strict';
const {axes,med,mean,rms,clamp,mix,tau}=Optical;
const cx=r=>r.x+r.w/2,cy=r=>r.y+r.h/2,box=(x,y,w,h)=>({x,y,w,h});
function overlap(a,b){
 return Math.max(0,Math.min(a.x+a.w,b.x+b.w)-Math.max(a.x,b.x))*
 Math.max(0,Math.min(a.y+a.h,b.y+b.h)-Math.max(a.y,b.y))/Math.min(a.w*a.h,b.w*b.h)
}
function decode(result,w,h){
 return result.detections.map(d=>{
  const r=d.boundingBox,k=d.keypoints||[];
  const f=box(r.originX/w,r.originY/h,r.width/w,r.height/h);
  if(k.length>=4){
   const [l,z,,m]=k;
   f.ex=(l.x+z.x)/2;f.ey=(l.y+z.y)/2;f.lip=m.y;
   f.angle=Math.atan2((z.y-l.y)*h*Math.sign(z.x-l.x),Math.abs(z.x-l.x)*w);
  }
  return f
 }).filter(f=>f.w>.06&&f.h>.10)
}
const distance=(a,b)=>Math.hypot((cx(a)-cx(b))/a.w,(cy(a)-cy(b))/a.h)+.42*Math.abs(Math.log(b.h/a.h));
function regions(f){
 const x=f.ex??cx(f),y=f.ey??f.y+.38*f.h, lip=f.lip??(f.y+.76*f.h),s=clamp(f.angle||0,-.43,.43);
 const ellipse=(dx,dy,w,h)=>({x:x+(dx-dy*s)*f.w,y:y+(dy+dx*s)*f.h,rx:w*f.w/2,ry:h*f.h/2});
 const v=clamp(.55*(lip-y)/f.h,.15,.265);
 return [ellipse(-.23,v,.225,.156),ellipse(.23,v,.225,.156),ellipse(0,-.238,.346,.125)]
}
class Tracker{
 constructor(){this.boxes=[];this.serial=0;this.target=null;this.smooth=null;this.choose=false;this.group=false;this.miss=null;this.start=null}
 pick(id,t){
  const f=this.boxes.find(v=>v.id===id&&!v.blocked);
  if(!f||t-f.t>.45)return false;
  this.choose=false;this.target=f;this.smooth={...f};this.miss=null;this.group=true;return true
 }
 update(faces,t){
  const before=this.boxes.slice();
  if(this.target&&!before.some(r=>r.id===this.target.id))before.push(this.target);
  const costs=before.map(prev=>faces.map(f=>{
    let dt=clamp(t-prev.t,0,.13);
    const p={...prev,x:prev.x+prev.vx*dt,y:prev.y+prev.vy*dt};
    return t-prev.t>(this.group ? .38:.5)||Math.abs(Math.log(f.w/prev.w))>.3?99:distance(p,f)
  }));
  this.boxes=faces.map((f,i)=>{
   const blocked=faces.some((g,j)=>i!==j&&overlap(g,f)>.17);
   let j=-1,best=.31;
   costs.forEach((c,a)=>{if(c[i]<best){best=c[i];j=a}});
   if(!blocked&&j>=0&&costs.every((c,a)=>a===j||c[i]>best+.12)&&costs[j].every((v,k)=>i===k||v>best+.12)){
    const old=before[j],dt=Math.max(.02,t-old.t);
    return {...f,id:old.id,blocked,t,vx:clamp(.65*(cx(f)-cx(old))/dt+.35*old.vx,-f.w,f.w),vy:clamp(.65*(cy(f)-cy(old))/dt+.35*old.vy,-f.h,f.h)}
   }
   return {...f,t,blocked,id:++this.serial,vx:0,vy:0}
  });
  if(faces.length>1){
   if(!this.group&&(this.start==null||t-this.start<.40)){this.target=null;this.choose=true}
   this.group=true;
  }
  if(!this.target&&!this.group&&faces.length===1){this.target=this.boxes[0];this.start=t}
  let current=this.boxes.find(f=>f.id===this.target?.id&&!f.blocked);
  if(!current){
   if(this.miss==null)this.miss=t;
   if(this.boxes.some(f=>f.blocked)||t-this.miss>.20){
    this.target=null;this.smooth=null;
    this.choose=this.group||faces.length>0;
    if(this.choose)this.group=true
   }
   return null;
  }
  this.miss=null;
  const last=this.smooth;
  const d=last?distance(last,current):0;
  this.jumped=d>.19;
  const a=clamp(.25+d*9,.25,1);
  this.smooth={...current};
  if(last&&last.id===current.id)for(const k of ['x','y','w','h','ex','ey','lip','angle']){
   if(current[k]!=null&&last[k]!=null)this.smooth[k]=mix(last[k],current[k],a)
  }
  this.target=current;return this.smooth
 }
}
function sample(im,f,others,t){
 const {data,width:w,height:h}=im;
 function avg(e,skin){
  let r=0,g=0,b=0,n=0,total=0;
  const ax=e.rx*w,ay=e.ry*h,x0=e.x*w,y0=e.y*h;
  for(let y=Math.max(0,Math.floor(y0-ay));y<Math.min(h,y0+ay);y++){
   const j=(y-y0)/ay;
   for(let x=Math.max(0,Math.floor(x0-ax));x<Math.min(w,x0+ax);x++){
    const i=(x-x0)/ax,weight=Math.min(1,(1-i*i-j*j)*2.8);
    if(weight<=0)continue;
    let k=4*(y*w+x);total+=weight;
    if(skin&&(Math.max(data[k],data[k+1],data[k+2])>249||data[k+1]<10))continue;
    r+=weight*data[k];g+=weight*data[k+1];b+=weight*data[k+2];n+=weight
   }
  }
  return n>30&&n>.5*total?[r/n,g/n,b/n]:null
 }
 const zones=regions(f),colors=zones.map(e=>avg(e,true));
 const intensity=colors.map(v=>v ? .21*v[0]+.72*v[1]+.07*v[2]:0);
 const light=med(intensity);
 const c=colors.map((v,k)=>v&&v[1]>23&&intensity[k]>.46*light&&intensity[k]<1.9*light?v:null);
 let bg=null;
 if([f,...others].every(r=>r.x>.13&&r.x+r.w<.87)){
  let sides=[.08,.92].map(x=>avg({x,y:.22,rx:.05,ry:.07},false));
  if(sides.every(v=>v&&Math.min(...v)>20&&Math.max(...v)<246))bg=axes.map(i=>mean(sides.map(v=>v[i])))
 }
 return {t,c,light,bg,pos:[cx(f),cy(f),Math.log(f.h),f.angle||0]}
}
// Todas las capas usan un único plano, independiente del rostro y de las lecturas.
function fitImage(w,h,sw,sh,mirror){
 const scale=Math.min(w/sw,h/sh),W=sw*scale,H=sh*scale;
 const dx=(w-W)/2,dy=(h-H)/2;
 const X=x=>dx+(mirror?1-x:x)*W,Y=y=>dy+y*H;
 const inverse=(x,y)=>({x:mirror?1-(x-dx)/W:(x-dx)/W,y:(y-dy)/H});
 return {W,H,dx,dy,X,Y,inverse}
}
// Flujo óptico vertical con normalización local y penalización del movimiento lateral.
function tile(im,r){
 const {width:w,height:h,data}=im;
 const x0=Math.round(w*r.x),y0=Math.round(h*r.y),sw=Math.floor(w*r.w),sh=Math.floor(h*r.h);
 if(x0<0||y0<0||x0+sw>w||y0+sh>h||sw<13||sh<13)return null;
 const dx=Math.max(1,Math.floor(sw/32)),dy=Math.max(1,Math.floor(sh/32)),W=Math.floor(sw/dx),H=Math.floor(sh/dy);
 const a=new Float32Array(W*H);
 let total=0,sq=0;
 for(let y=0;y<H;y++)for(let x=0;x<W;x++){
  let b=0;
  for(let j=0;j<dy;j++)for(let i=0;i<dx;i++){
   const k=4*((y0+y*dy+j)*w+x0+x*dx+i);b+=data[k]+2*data[k+1]+data[k+2]
  }
  b/=4*dx*dy;a[y*W+x]=b;total+=b;sq+=b*b
 }
 const m=total/a.length,sd=Math.sqrt(Math.max(0,sq/a.length-m*m));
 if(sd<1.6||m<10||m>247)return null;
 for(let i=0;i<a.length;i++)a[i]=(a[i]-m)/sd;
 return {a,W,H,scale:dy*720/h}
}
function motion(prev,cur){
 if(!prev||!cur||prev.W!==cur.W||prev.H!==cur.H)return null;
 const a=prev.a,{a:b,W,H}=cur;let xx=0,yy=0,xy=0,xt=0,yt=0,tt=0;
 for(let y=1;y<H-1;y++)for(let x=1;x<W-1;x++){
  const i=y*W+x,dx=(a[i+1]+b[i+1]-a[i-1]-b[i-1])/4,dy=(a[i+W]+b[i+W]-a[i-W]-b[i-W])/4,dt=b[i]-a[i];
  xx+=dx*dx;yy+=dy*dy;xy+=dx*dy;xt+=dx*dt;yt+=dy*dt;tt+=dt*dt;
 }
 const n=(W-2)*(H-2),reg=.003*(xx+yy)+1e-8,k=xy/(xx+reg),norm=yy-k*xy;
 if(norm<n*.00055||tt>n*.38)return null;
 const vy=(k*xt-yt)/(norm+reg),vx=(-xt-vy*xy)/(xx+reg);
 return (tt+vx*xt+vy*yt)/n<.135?vy*cur.scale:null
}
function respiration(points){
 const ok=points.filter(p=>p.v!=null);
 if(ok.length<82||ok.length<.75*points.length)return null;
 const end=ok.at(-1).t,span=end-ok[0].t;if(span<19.4||points.at(-1).t-end>.7)return null;
 const x=ok.map(p=>p.t-end),raw=ok.map(p=>p.v),center=med(raw),limit=Math.max(.18,4.2*med(raw.map(y=>Math.abs(y-center))));
 const y=raw.map(y=>clamp(y-center,-limit,limit)),mx=mean(x),my=mean(y);
 const slope=mean(x.map((v,i)=>(v-mx)*(y[i]-my)))/mean(x.map(v=>(v-mx)**2));
 const z=y.map((v,i)=>v-my-slope*(x[i]-mx)),energy=rms(z);
 if(energy<.07||energy>16||rms(raw.filter((_,i)=>x[i]>-5))<Math.max(.052,.16*energy))return null;
 const weight=x.map(v=>.65+.35*Math.cos(tau*(v/span+.5))),total=weight.reduce((u,v)=>u+v,0);
 const power=[];
 for(let b=2;b<=42;b+=.5){
  let c=0,s=0;
  for(let i=0;i<x.length;i++){const a=tau*b*x[i]/60,r=weight[i]*z[i];c+=r*Math.cos(a);s+=r*Math.sin(a)}
  power.push({b,score:2*(c*c+s*s)/(total*total*energy*energy),phase:Math.atan2(s,c)})
 }
 power.sort((a,b)=>b.score-a.score);
 const p=power[0],other=power.find(v=>Math.abs(v.b-p.b)>Math.max(2.6,72/span));
 if(p.b<6||p.b>32||p.b*span/60<2.45||p.score<.24||p.score<other.score*1.55)return null;
 for(const half of [0,1]){
  const mask=x.map((v,i)=>[v,z[i]]).filter(v=>(v[0]<-span/2?0:1)===half);
  if(!mask.length||mean(mask.map(([v,y])=>Math.cos(v*tau*p.b/60-p.phase)*y))<Math.max(.045,.19*rms(mask.map(v=>v[1]))))return null
 }
 return {...p,energy}
}
// Misma vista previa que en Mac. Suavizado causal de la velocidad vertical.
function motionTrace(rows,now){
 const out=[];
 let sum=0,n=0,start=0,last=null;
 for(let i=0;i<rows.length;i++){
  const p=rows[i];
  if(last!=null&&p.t-last>.27){start=i;n=0;sum=0}
  last=p.t;
  if(p.v!=null){sum+=p.v;n++}
  while(start<i&&rows[start].t<p.t-.7){
   const old=rows[start++];if(old.v!=null){sum-=old.v;n--}
  }
  if(now-p.t<=12&&p.t<=now){
   const valid=p.v!=null&&n>=3&&3*n>=2*(i-start+1);
   out.push({t:p.t,v:valid?sum/n:null})
  }
 }
 return out
}
class Breath{
 constructor(){this.reset()}
 trace(){
  const k=this.tracks.find(track=>track.r===this.area&&!track.control);
  return k&&this.last!=null?motionTrace(k.rows,this.last):[]
 }
 reset(focus=null){this.focus=focus;this.tracks=[];this.face=null;this.last=null;this.rpm=null;this.area=null;this.next=0;this.span=0;this.hint='Encuadra el pecho'}
 plan(f){
  this.tracks=[];this.face=f;this.rpm=null;this.span=0;this.next=0;
  const chin=f.y+f.h;
  const add=(x,y,w,h,control=false)=>{
    const l=clamp(x-w/2,.01,.99),u=clamp(y,.01,.99);
    const r=box(l,u,Math.min(.99,x+w/2)-l,Math.min(.99,y+h)-u);
    if(r.w>.04&&r.h>.048)this.tracks.push({r,control,rows:[]})
  };
  if(this.focus){
   const w=Math.max(.12,.56*f.w),h=Math.max(.12,.38*f.h),x=clamp(this.focus.x,.01+w/2,.99-w/2),y=clamp(this.focus.y-h/2,chin+.004,Math.max(chin+.004,.99-h));
   add(x,y,w,h);for(const d of [-.24,.24])add(x+d*w,y,.5*w,h);
  }else{
   add(cx(f),chin+.02*f.h,.74*f.w,.48*f.h);
   for(const sign of [-1,1]){
    add(cx(f)+.47*sign*f.w,chin+.04*f.h,.47*f.w,.46*f.h);
    add(cx(f)+.80*sign*f.w,chin-.08*f.h,.48*f.w,.57*f.h);
   }
   for(const d of [-.57,0,.57])add(cx(f)+d*f.w,chin+.46*f.h,.55*f.w,.49*f.h);
  }
  add(cx(f),f.y+.21*f.h,.75*f.w,.28*f.h,true);
  for(const x of [.09,.91])add(x,.075,.14,.23,true);
  this.area=this.tracks.find(t=>!t.control)?.r||null
 }
 observe(im,t,f,others){
  if(this.last!=null&&t-this.last<.078)return;
  if(!this.face||this.last==null||t-this.last>.45||distance(f,this.face)>.29)this.plan(f);
  const dt=t-(this.last??t);this.last=t;
  for(const k of this.tracks){
   const blocked=others.some(o=>overlap(o,k.r)>.04||(!k.control&&Math.abs(cx(k.r)-cx(o))<Math.abs(cx(k.r)-cx(f))+.02));
   const a=blocked?null:tile(im,k.r);
   const v=motion(k.prev,a);k.prev=a;
   k.rows.push({t,v:v==null||dt<=0||dt>.27?null:v/dt});
   while(t-k.rows[0].t>30)k.rows.shift()
  }
  if(t<this.next)return;this.next=t+1;
  const active=this.tracks.filter(k=>!k.control&&k.prev);
  this.span=Math.max(0,...active.map(k=>t-k.rows[0].t));
  this.hint=!active.length?'Busca una costura':this.span<20?'Analizando · '+Math.ceil(20-this.span)+' s':'Sin ritmo claro';
  this.rpm=null;if(!active.length){this.area=null;return}
  const controls=this.tracks.filter(k=>k.control).map(k=>respiration(k.rows)).filter(Boolean);
  const ranked=active.map(k=>({...respiration(k.rows),k})).filter(p=>p.b&&!controls.some(c=>Math.abs(c.b-p.b)<1.9&&c.energy>.4*p.energy)).sort((a,b)=>b.score-a.score);
  const win=ranked[0];this.area=win?.k.r||active[0].r;
  if(!win)return;
  if(ranked.some(p=>Math.abs(p.b-win.b)>3&&p.score>.84*win.score))return;
  if(win.score<.42&&!ranked.slice(1).some(p=>Math.abs(p.b-win.b)<2))return;
  this.rpm=Math.round(win.b);this.hint=this.focus?'Zona elegida':'Movimiento del pecho'
 }
}
root.Imaging={Tracker,decode,regions,sample,fitImage,motionTrace,Breath,respiration,overlap,cx,cy,box,distance};
})(globalThis);


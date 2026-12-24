'use strict';
const check=require('node:assert/strict'),test=require('node:test');
for(const f of ['engine','camera','demo'])require('../../docs/'+f+'.js');
const {Tracker,Breath,fitImage,motionTrace,sample}=Imaging;
function frame(t,b=83){
 let q=Math.sin(2*Math.PI*t*b/60);
 return {t,light:125,c:[0,1,2].map(i=>[135+5*i+.05*q,104+i+.42*q,88+i+.04*q]),bg:null,pos:[.5,.4,-1,0]}
}
function feed(transform=x=>x,duration=15,rate=25){
 const p=new Optical.Pulse(),values=[];
 for(let i=0;i<=duration*rate;i++){
  const t=i/rate,r=p.push(transform(frame(t)));if(r)values.push(r.b)
 }
 return {p,values}
}
test('Frecuencias inyectadas a 25 y 30 fps',()=>{
 for(const b of [59,83,115,157]){
  const {p,values}=feed(f=>frame(f.t,b),15,b>100?30:25);
  check.equal(p.live?.b,b);check.equal(values.length,3)
 }
});
test('Luz insuficiente, zona única, imagen estática y frecuencia de vídeo baja',()=>{
 check.equal(feed(f=>({...f,light:10})).values.length,0);
 check.equal(feed(f=>({...f,c:[null,f.c[1],null]})).values.length,0);
 check.equal(feed(f=>frame(f.t,0)).values.length,0);
 check.equal(feed(f=>f,15,10).p.err,'fps')
});
test('Movimiento periódico y parpadeo del fondo',()=>{
 const v=t=>Math.sin(2*Math.PI*t*83/60);
 check.equal(feed(f=>({...f,pos:[.5+.01*v(f.t),.4,-1,0]})).p.err,'motion');
 check.equal(feed(f=>({...f,bg:[121,102+v(f.t),97]})).p.err,'lamp')
});
test('Dos zonas y una zona intermitente con movimiento suave',()=>{
 const {p}=feed(f=>({...f,c:[f.c[0],f.c[1],null],pos:[.50+.014*Math.sin(f.t),.4,-1,0]}));
 check.equal(p.live?.b,83);
 const q=feed(f=>({...f,c:[f.c[0],Math.abs(f.t-7)<.045?null:f.c[1],f.c[2]]}));
 check.equal(q.p.live?.b,83)
});
test('Las pausas no devuelven lecturas en directo',()=>{
 const {p}=feed();p.pause(15.05,'face');check.equal(p.live,null);check.equal(p.prv,null);
 p.pause(15.25,'face');check.equal(p.span,0);check.equal(p.rows.length,0);
 for(let i=0;i<200;i++)check.equal(p.push(frame(16+i/25)),undefined)
});
test('Elección inicial, cambio de orden, cruce y pérdida',()=>{
 const [a,b]=new Simulation().faces,k=new Tracker();
 check.equal(k.update([a,b],0),null);check.ok(k.choose);const id=k.boxes[1].id;
 check.ok(k.pick(id,.05));check.equal(k.update([b,a],.14).id,id);
 check.equal(k.update([a],.25),null);
 check.equal(k.update([a,b],.35).id,id);
 check.equal(k.update([b,{...b,x:b.x+.01}],.46),null);
 check.ok(k.choose);check.ok(!k.pick(id,.5));check.equal(k.update([a],.57),null);
 check.equal(k.update([b],1.20),null);check.equal(k.pick(k.boxes[0].id,2),false)
});
test('Una cara nueva no sustituye al rostro activo',()=>{
 const [a,b]=new Simulation().faces,k=new Tracker(),id=k.update([a],0).id;
 for(let i=1;i<=12;i++)check.equal(k.update(i>5?[b,a]:[a],i*.11).id,id);
 for(let i=13;i<=21;i++)check.equal(k.update([b],i*.11),null);
 check.ok(k.choose)
});
test('La imagen completa y la selección se conservan en cualquier formato',()=>{
 for(const [w,h] of [[1440,820],[340,400],[440,310]])for(const [sw,sh] of [[640,360],[360,640]])for(const mirror of [true,false]){
  const v=fitImage(w,h,sw,sh,mirror);
  check.ok(v.W<=w+1e-8&&v.H<=h+1e-8&&Math.abs(v.W/v.H-sw/sh)<1e-6);
  for(const [x,y] of [[0,0],[1,1],[.18,.88]]){
   const r=v.inverse(v.X(x),v.Y(y));
   check.ok(Math.abs(r.x-x)<1e-7&&Math.abs(r.y-y)<1e-7)
  }
 }
});
test('La curva del pecho es causal, dura 12 s y se corta al perder movimiento',()=>{
 const rows=Array.from({length:161},(_,i)=>({t:i/10,v:i===140?null:Math.sin(i*.15)}));
 const wave=motionTrace(rows,16);
 check.equal(wave.length,121);check.equal(wave[0].t,4);check.equal(wave[100].v,null);
 check.ok(wave.some(p=>p.v>.75)&&wave.some(p=>p.v<-.75));
 check.deepEqual(motionTrace(rows.slice(0,50),4.9),motionTrace(rows,4.9));
 check.ok(motionTrace([{t:1,v:3},{t:2,v:3},{t:3,v:3}],3).every(p=>p.v==null))
});
test('Simulación de píxeles, movimiento del pecho y variabilidad',()=>{
 const sim=new Simulation(),p=sim.faces.map(()=>new Optical.Pulse()),br=sim.faces.map(()=>new Breath());
 for(let i=0;i<=820;i++){
  const t=i/25,im=sim.frame(t);
  sim.faces.forEach((f,j)=>{const rest=[sim.faces[1-j]];p[j].push(sample(im,f,rest,t));br[j].observe(im,t,f,rest)})
 }
 check.deepEqual(p.map(x=>x.live?.b),[72,96]);check.deepEqual(br.map(x=>x.rpm),[15,18]);
 check.ok(p.every(x=>Number.isFinite(x.prv)));
 for(const b of br){
  check.ok(b.trace().length>80&&b.trace().some(p=>p.v>0)&&b.trace().some(p=>p.v<0));
  b.reset();check.deepEqual(b.trace(),[])
 }
 check.equal(Imaging.respiration(Array.from({length:300},(_,i)=>({t:i/10,v:0}))),null)
});
require('../../docs/capture.js');
function im(value){return {width:8,height:8,data:new Uint8ClampedArray(8*8*4).fill(value)}}
test('Marcas fijas, ausentes, que retroceden o saltan',()=>{
 const clock=new Capture.FrameClock();
 let previous=-1;
 [0,0,0,0,undefined,NaN,null,1.2,1.23,.7,.74,600,600.04].forEach((stamp,i)=>{
  const t=clock.take(im(i),i*.04,stamp);
  check.ok(t>previous&&Math.abs(t-i*.04)<.05);previous=t
 });
 check.equal(clock.accepted,13);check.ok(clock.retimed>7)
});
test('Una imagen inmóvil no hace avanzar el cálculo y un hueco real se conserva',()=>{
 const clock=new Capture.FrameClock();
 clock.take(im(8),0,100);
 for(let i=1;i<=200;i++)check.equal(clock.take(im(8),i/25,100+i/25),null);
 check.equal(clock.accepted,1);check.equal(clock.duplicates,200);
 check.ok(clock.take(im(9),8.1,100.04)>=8)
});
test('El aviso ausente o interrumpido activa el sondeo y la parada cancela ambas rutas',()=>{
 let tick=0,poll,cb,cancelled=0,read=[];
 const env={performance:{now:()=>tick},setInterval:f=>{poll=f;return 12},clearInterval:n=>{check.equal(n,12);poll=null}};
 const video={readyState:2,requestVideoFrameCallback:f=>{cb=f;return 7},cancelVideoFrameCallback:n=>{check.equal(n,7);cancelled++}};
 const p=new Capture.Pump(video,(t,m)=>read.push([t,m]),e=>{throw e},env);
 p.start();poll();tick=35;cb(tick,{mediaTime:.035});tick=60;poll();
 check.deepEqual(read,[[0,null],[.035,.035]]);
 tick=130;poll();tick=132;cb(tick,{mediaTime:.132});check.equal(read.length,3);
 tick=164;cb(tick,{mediaTime:.164});check.equal(read.length,4);check.equal(p.fallback,2);
 p.stop();tick=200;cb(tick,{});check.equal(read.length,4);check.equal(poll,null);check.equal(cancelled,1)
});
test('Si el navegador no ofrece la API de fotogramas o esta falla, la medición arranca',()=>{
 for(const method of [null,()=>{throw Error('API no disponible')}]){
  let poll,count=0;
  const env={performance:{now:()=>40},setInterval:f=>{poll=f;return 1},clearInterval:()=>{}};
  const p=new Capture.Pump({readyState:2,requestVideoFrameCallback:method},()=>count++,e=>{throw e},env);
  p.start();poll();check.equal(count,1);p.stop()
 }
});
test('La pérdida de los tiempos del navegador no impide estimar las ppm',()=>{
 const clock=new Capture.FrameClock(),p=new Optical.Pulse();
 for(let i=0;i<400;i++){
  const t=clock.take(im(i%255),i/25,0);
  p.push(frame(t,79));check.equal(clock.take(im(i%255),i/25+.015,0),null);
 }
 check.equal(p.live.b,79);check.equal(clock.duplicates,400)
});
test('Un detalle pequeño que se desplaza entre filas también cuenta como imagen nueva',()=>{
 const clock=new Capture.FrameClock();
 for(let i=0;i<170;i++){
  const data=new Uint8ClampedArray(480*270*4);
  for(let y=i;y<i+20;y++)data.fill(255,y*480*4,(y*480+20)*4);
  check.notEqual(clock.take({width:480,height:270,data},i/30,i/30),null)
 }
 check.equal(clock.accepted,170)
});
test('La máscara responde a picos ópticos a varias cadencias, con POS y verde/rojo',()=>{
 for(const fps of [12,15,25,30])for(const b of [44,59,72,96,115,157,175])for(const method of ['POS','GR']){
  const light=new Optical.BeatLight();
  let count=0;
  for(let i=0;i<16*fps;i++){
   const t=i/fps;
   light.observe(frame(t,b),{b,method,ids:[0,1,2]});
   check.ok(light.level>=0&&light.level<=1);
   if(t>=1&&light.flash===t)count++
  }
  check.ok(Math.abs(count-b/4)<=1,method+' '+b+' ppm a '+fps+' fps, '+count+' picos en 15 s')
 }
});
test('La máscara no late por las ppm guardadas ni tras una pausa o cambio de rostro',()=>{
 const light=new Optical.BeatLight(),r={b:72,method:'POS',ids:[0,1,2]};
 for(let i=0;i<100;i++)light.observe(frame(i/25,0),r);
 check.equal(light.level,0);
 check.equal(light.flash,-Infinity);
 const p=new Optical.Pulse();
 let flashes=0;
 for(let i=0;i<25*26;i++){
  const t=i/25;p.push(frame(t,72));
  if(!p.live)check.equal(p.beat.level,0);
  if(p.beat.flash===t){
   flashes++;
   if(flashes===5){
    check.equal(p.beat.level,1);p.pause(t,'lost');check.equal(p.beat.level,0)
   }
  }
 }
 check.ok(flashes>=12&&flashes<=16);
 p.reset();check.equal(p.beat.level,0);check.equal(p.beat.flash,-Infinity)
});

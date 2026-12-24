/* Entrada de cámara. El elemento de vídeo sigue siendo la vista en directo.
   Los avisos del navegador son una optimización, nunca la única fuente de cuadros. */
(function(root){
'use strict';
class FrameClock{
 constructor(){this.accepted=0;this.duplicates=0;this.retimed=0;this.previous=null;this.last=null;this.media=null;this.time=0}
 take(image,wall,media){
  if(!Number.isFinite(wall)||(this.last!=null&&wall<=this.last))return null;
  const {width:w,height:h,data}=image;
  // Conservamos una muestra pequeña de píxeles para descartar relecturas del mismo cuadro.
  const pixels=new Uint32Array(data.buffer,data.byteOffset,w*h);
  const sx=Math.max(1,Math.floor(w/32)),sy=1;
  const size=Math.ceil(w/sx)*Math.ceil(h/sy);
  let changed=!this.previous||this.w!==w||this.h!==h;
  if(changed){this.previous=new Uint32Array(size);this.w=w;this.h=h}
  let j=0;
  for(let y=0;y<h;y+=sy)for(let x=(y*7)%sx;x<w;x+=sx){
   const pixel=pixels[y*w+x];if(this.previous[j]!==pixel)changed=true;
   this.previous[j++]=pixel
  }
  if(!changed){this.duplicates++;return null}
  const dt=wall-(this.last??wall),dm=media-this.media;
  // Un reloj a cero, retrasado o que vuelve atrás no descarta imágenes que sí cambian.
  const sane=this.last!=null&&Number.isFinite(media)&&Number.isFinite(this.media)&&dm>.006&&dm<.25&&
    Math.abs(dm-dt)<.055&&Math.abs(this.time+dm-wall)<.045;
  if(!sane&&this.last!=null)this.retimed++;
  this.time=sane?this.time+dm:Math.max(this.time+.001,wall);
  this.media=media;this.last=wall;this.accepted++;
  return this.time
 }
}
class Pump{
 constructor(video,read,fail,env=root){
  this.video=video;this.read=read;this.fail=fail;this.env=env;this.active=false;
  this.callback=null;this.timer=null;this.lastRead=-Infinity;this.lastNotify=-Infinity;this.fallback=0
 }
 start(){
  if(this.active)return;
  this.active=true;
  const sample=(fallback,media)=>{
   if(!this.active)return;
   try{
    const t=this.env.performance.now();
    if(!fallback)this.lastNotify=t;
    if(this.video.readyState<2||t-this.lastRead<10)return;
    if(fallback&&t-this.lastNotify<86)return;
    this.lastRead=t;
    if(fallback)this.fallback++;
    this.read(t/1000,media)
   }catch(e){this.stop();this.fail(e)}
  };
  const again=()=>{
   if(!this.active||!this.video.requestVideoFrameCallback)return;
   try{
    this.callback=this.video.requestVideoFrameCallback((_,meta)=>{
     if(!this.active)return;
     again();sample(false,meta?.mediaTime)
    })
   }catch{this.callback=null}
  };
  again();
  this.timer=this.env.setInterval(()=>sample(true,null),20);
 }
 stop(){
  this.active=false;
  if(this.callback!=null){try{this.video.cancelVideoFrameCallback?.(this.callback)}catch{}}
  this.callback=null;this.env.clearInterval(this.timer);this.timer=null
 }
}
root.Capture={FrameClock,Pump}
})(globalThis);

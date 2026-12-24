/* Entrada de demostración aislada. No se usa en el modo de cámara. */
(function(root){
'use strict';
class Simulation{
 constructor(){
  this.im={width:480,height:270,data:new Uint8ClampedArray(480*270*4).fill(70)};
  this.faces=[.1875,.6125].map(x=>({x,y:.16,w:.20,h:.46,angle:0}));
 }
 frame(t){
  const {data,width:w,height:h}=this.im;
  this.faces.forEach((f,i)=>{
   const p=Math.sin(2*Math.PI*(i?96:72)*t/60+.24*Math.sin(t*1.35));
   const shift=2*Math.sin(2*Math.PI*(i?18:15)*t/60);
   const cx=Math.round((f.x+f.w/2)*w);
   for(let y=42;y<168;y++)for(let x=cx-48;x<cx+48;x++){
    let j=(y*w+x)*4,d=((17*x+23*y)%101)/101;
    data[j]=Math.floor(161+.055*p+d);data[j+1]=Math.floor(119+.52*p+d);data[j+2]=Math.floor(91+.025*p+d)
   }
   for(let y=168;y<h;y++){
    const c=94+28*Math.tanh((y-195-shift)/3)+13*Math.cos((y-shift)*.27);
    data.fill(c,(y*w+cx-98)*4,(y*w+cx+98)*4)
   }
  });
  return this.im
 }
 paint(canvas,portrait,t){
  const g=canvas.getContext('2d');g.fillStyle='#0c3540';g.fillRect(0,0,480,270);
  for(const [i,f] of this.faces.entries()){
   const x=(f.x+f.w/2)*480;
   g.save();g.beginPath();g.rect(x-101,0,202,270);g.clip();
   if(i)g.filter='hue-rotate(35deg)';
   g.drawImage(portrait,x-162.5,23,325,215);g.restore();
   g.fillStyle='#62dabc';g.font='600 11px Manrope, sans-serif';g.textAlign='center';g.fillText('0'+(i+1),x,35);
  }
 }
}
root.Simulation=Simulation
})(globalThis);

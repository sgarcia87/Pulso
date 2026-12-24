(function(){
'use strict';
const {$,icon,clock}=View, {Tracker,Breath,regions,fitImage,sample,decode}=Imaging;
const video=$('source'),frame=document.createElement('canvas'),ctx=frame.getContext('2d',{alpha:false,willReadFrequently:true});
const live=$('liveView'),small=document.createElement('canvas'),smallCtx=small.getContext('2d',{alpha:false,willReadFrequently:true});
let frameClock,recovery=0,repairs=0,slowDetection=false,lastError='',lastDiagnostic='';
const body=document.body,classes=body.classList,history=[],pulse=new Optical.Pulse(),breath=new Breath();
const now=()=>performance.now()/1000;
let tracker,stream,detector,simulation,mode='',generation=0,raf,pump,interval,session=null;
let startTime=0,lastFrame=-1,lastDetect=-1,previousDraw=-1,previousGraph=-1;
let front=true,mirror=true,range=60,mark=true,forcePick=false,pickArea=false,face=null;
let inverse,toastTimer,stall=false,lastStatus='';
const running=()=>mode==='camera'||mode==='demo';
function txt(id,value){const el=$(id);if(el.textContent!==String(value))el.textContent=value}
function notify(text){
 txt('toast',text);$('toast').hidden=false;clearTimeout(toastTimer);
 toastTimer=setTimeout(()=>$('toast').hidden=true,3600)
}
function modal(title,html){
 txt('modalTitle',title);$('content').innerHTML=html;
 if(!$('dialog').open)$('dialog').showModal()
}
function badge(label,key='video'){
 if(lastStatus===label)return;
 lastStatus=label;$('camStatus').innerHTML=icon(key)+label;
 $('camStatus').classList.toggle('active',running())
}
function hint(s){txt('hint',s);$('hint').hidden=!s}
function mini(on){
 classes.toggle('compact',on);$('mini').setAttribute('aria-pressed',String(on));
 $('mini').querySelector('span').textContent=on?'Vista completa':'Vista mini';
 $('mini').title=on?'Vista completa':'Vista mini';$('mini').setAttribute('aria-label',$('mini').title);
 if(on)expand(false);refresh(true);if(!on&&running()&&lastFrame>=0)paint()
}
function expand(on){
 classes.toggle('expanded',on);$('expand').innerHTML=icon(on?'collapse':'expand');
 $('expand').title=on?'Volver al panel':'Ver cámara a pantalla completa';$('expand').setAttribute('aria-label',$('expand').title)
}
function controls(){
 const on=!!mode,active=running();
 classes.toggle('active',active);classes.toggle('live',mode==='camera');$('picture').classList.toggle('idle',!active);
 $('portrait').hidden=active;$('feed').hidden=!active;$('demo').hidden=on;$('flip').hidden=mode!=='camera';
 $('toggle').classList.toggle('stop',on);
 $('toggle').innerHTML=icon(on?'stop':'video')+'<span>'+(!mode?'Iniciar medición':active?(simulation?'Finalizar simulación':'Detener medición'):'Cancelar')+'</span>';
 $('diagnose').hidden=!active;$('settings').disabled=on&&!active;
 $('choose').hidden=true;$('setArea').hidden=true;
 $('targets').replaceChildren()
}
function addSession(t){
 pulse.reset();breath.reset();previousGraph=-1;pickArea=forcePick=false;
 session={date:new Date(),demo:!!simulation,from:t,elapsed:0,rows:[]};
 refresh(true)
}
function graph(){
 const rows=session?.rows||[],t=session?.elapsed||0;
 View.trend(rows,t,range);
 const r=range?rows.filter(v=>v.t>=t-range):rows;
 const data=r.map(v=>v.b);
 txt('min',r.length?data.reduce((a,b)=>Math.min(a,b)):'--');
 txt('avg',r.length?Math.round(Optical.mean(data)):'--');
 txt('max',r.length?data.reduce((a,b)=>Math.max(a,b)):'--');
 txt('historyCount',history.length);$('historyCount').hidden=!history.length
}
function refresh(force=false){
 const active=running(), t=session?.elapsed||0, rows=session?.rows||[],last=rows.at(-1),live=active&&pulse.live;
 const recent=last&&active?Math.max(0,Math.floor(t-last.t)):0;
 txt('elapsed',clock(t));txt('bpm',live?.b??last?.b??'--');
 $('bpm').classList.toggle('off',!!last&&!live);
 const ready=active&&!live&&pulse.err==='wait', left=Math.ceil(12-pulse.span);
 const state=mode==='loading'?'Iniciando…':!active?(session?(session.demo?'Fin de simulación':'Finalizado'):'Sin iniciar'):
  live?(simulation?'Simulación':'En directo'):last?'Última válida\nhace '+(recent<60?recent+' s':clock(recent)):
  stall?'Recuperando vídeo':ready?'Midiendo · '+Math.max(1,left)+' s':tracker.choose?'Elegir rostro':face?'Sin señal':'Buscando rostro';
 txt('status',state);$('status').className=live?'ok':active&&!ready?'warn':'';
 $('progress').firstElementChild.style.width=(ready?Math.min(99,pulse.span/12*100):0)+'%';
 View.waveform(active?pulse.wave:[],!!live);
 txt('quality',live?'Señal · '+live.ids.length+' zonas':active?(ready?'Recogiendo señal':last?'Señal interrumpida':'Esperando señal'):'Señal óptica');
 const change=live&&rows.length>1?live.b-rows[0].b:null;
 txt('change',change==null?'':(change>0?'+':'')+change+' ppm desde el inicio');
 txt('breath',active&&face?breath.rpm??'--':'--');
 txt('breathState',active&&face?breath.hint:'Movimiento del pecho');
 drawBreath();
 txt('prv',live?pulse.prv??'--':'--');
 txt('prvState',live&&pulse.prv!=null?'PRV · RMSSD':active&&pulse.span>=29.9?'Señal insuficiente':'PRV · 30 s de señal');
 if(force||previousGraph!==Math.floor(t)){graph();previousGraph=Math.floor(t)}
 let visible=active&&face&&!stall;
 $('checkFace').className=active?(visible?'good':'bad'):'';
 $('checkLight').className=visible?(pulse.err==='light'?'bad':pulse.light!=null?'good':''):'';
 $('checkSteady').className=visible?(['motion','fps','unstable'].includes(pulse.err)?'bad':pulse.span>1?'good':''):'';
 if(!active)return;
 const choosing=forcePick||tracker.choose;
 badge(simulation?'Simulación':stall?'Recuperando':visible?'En cámara':'Buscando',simulation?'play':'video');
 $('choose').hidden=tracker.choose||!visible||pickArea;
 txt('choose',forcePick?'Cancelar':'Cambiar rostro');
 $('setArea').hidden=!visible||choosing;
 txt('setArea',pickArea?'Cancelar':breath.focus?'Zona automática':'Elegir zona');
 $('feed').style.cursor=pickArea?'crosshair':'default';
 if(choosing&&tracker.boxes.length&&classes.contains('compact'))mini(false);
 if(stall){hint('Recuperando la imagen de la cámara…');return}
 const err=choosing?(tracker.boxes.some(f=>f.blocked)?'cross':tracker.boxes.length?'group':'lost'):pulse.err;
 hint(pickArea?'Toca un borde de la ropa bajo la barbilla':err==='ok'?'':Optical.issues[err]||'Buscando señal')
}
function drawBreath(){
 const showing=running()&&face&&!stall&&!tracker.choose;
 const trace=showing?breath.trace():[];
 const hasSignal=trace.some(p=>p.v!=null&&Math.abs(p.v)>.03);
 const moving=hasSignal&&trace.at(-1)?.v!=null;
 txt('motionNote',!running()?'Últimos 12 s':!showing?'Esperando imagen':
   !moving?'Buscando movimiento':breath.rpm!=null?breath.rpm+' resp/min':breath.focus?'Zona elegida':'Zona automática');
 $('motionEmpty').hidden=hasSignal;
 txt('motionEmpty',!running()?'Esperando movimiento':
   !showing?'Encuadra el pecho':'Elige una costura');
 View.breathPlot(trace,breath.last)
}
function selectFace(id){
 const t=now()-startTime,old=tracker.target?.id;
 if(!tracker.pick(id,t)){notify('El rostro se ha movido. Vuelve a tocarlo.');return}
 forcePick=false;face=tracker.smooth;
 if(old!==id){addSession(t);notify(simulation?'Nueva simulación':'Nueva medición para el rostro elegido')}
 $('targets').replaceChildren();refresh(true)
}
function paint(){
 const layer=View.canvas($('feed'));if(!layer)return;
 const {g,w,h}=layer,sw=frame.width,sh=frame.height;
 const choosing=tracker.choose||forcePick;
 const view=fitImage(w,h,video.videoWidth||sw,video.videoHeight||sh,mirror),{W,H,dx,dy,X,Y}=view;
 inverse=view.inverse;
 if(simulation)g.drawImage(frame,dx,dy,W,H);
 const x0=f=>Math.min(X(f.x),X(f.x+f.w));
 if(face&&!choosing&&mark){
  g.save();g.lineWidth=1.7;g.strokeStyle='#7affa7';g.shadowColor='#08232999';g.shadowBlur=3;
  const x=x0(face),y=Y(face.y),a=face.w*W,b=face.h*H;
  for(let i of [0,1])for(let j of [0,1]){
   const u=x+i*a,v=y+j*b;
   g.beginPath();g.moveTo(u+(1-2*i)*a*.18,v);g.lineTo(u,v);g.lineTo(u,v+(1-2*j)*b*.15);g.stroke()
  }
  const valid=pulse.live?.ids??Optical.axes;
  View.faceMask(g,view,regions(face),valid,pulse.live?pulse.beat.level:0,!!simulation);
  const r=breath.area;
  if(r){g.strokeStyle='#8cd3ff';g.setLineDash([6,3]);g.lineWidth=1.6;g.strokeRect(x0(r),Y(r.y),W*r.w,H*r.h)}
  g.restore()
 }
 const targets=$('targets'),boxes=choosing?tracker.boxes:[];
 for(const el of Array.from(targets.children))if(!boxes.some(b=>b.id===Number(el.dataset.id)))el.remove();
 for(const [i,b] of boxes.entries()){
  let btn=targets.querySelector('[data-id="'+b.id+'"]');
  if(!btn){
   btn=document.createElement('button');btn.dataset.id=b.id;
   btn.innerHTML='<b></b>';btn.onclick=()=>selectFace(b.id);targets.append(btn)
  }
  if(btn.firstElementChild.textContent!==String(i+1)){
   btn.firstElementChild.textContent=i+1;btn.setAttribute('aria-label','Elegir rostro '+(i+1))
  }
  Object.assign(btn.style,{left:x0(b)+'px',top:Y(b.y)+'px',width:W*b.w+'px',height:H*b.h+'px'});
  btn.disabled=b.blocked
 }
}
let simFrame=-1,previousTag=0;
function analyze(t,media){
 const demo=!!simulation;
 const w=demo?480:video.videoWidth,h=demo?270:video.videoHeight;
 if(!w||!h)return;
 const factor=Math.min(1,640/Math.max(w,h)),sw=Math.round(w*factor),sh=Math.round(h*factor);
 const resize=sw!==frame.width||sh!==frame.height;
 if(resize){frame.width=sw;frame.height=sh}
 let image,signalTime=t;
 if(!demo){
  try{ctx.drawImage(video,0,0,sw,sh)}catch(e){if(e.name==='InvalidStateError')return;throw e}
  image=ctx.getImageData(0,0,sw,sh);
  signalTime=frameClock.take(image,t,media);
  if(signalTime==null)return
 }
 if(resize||lastFrame>=0&&t-lastFrame>.30){
  const hadSignal=pulse.span>0;
  pulse.reset('fps');breath.reset();lastDetect=-1;
  if(lastFrame>=0&&tracker.target&&(tracker.group||session.rows.length||hadSignal||t-lastFrame>.6)){tracker=new Tracker();tracker.group=tracker.choose=true;face=null;pickArea=forcePick=false}
  else if(lastFrame>=0&&!tracker.group){tracker=new Tracker();face=null}
 }
 lastFrame=t;stall=false;recovery=0;
 if(t-lastDetect>=(slowDetection ? .185 : .117)||lastDetect<0){
  lastDetect=t;
  previousTag=Math.max(previousTag+1,Math.floor(performance.now()));
  let faces;
  if(demo)faces=simulation.faces;
  else{
   const ratio=Math.min(1,432/Math.max(sw,sh)),dw=Math.round(sw*ratio),dh=Math.round(sh*ratio);
   if(small.width!==dw||small.height!==dh){small.width=dw;small.height=dh}
   smallCtx.drawImage(frame,0,0,dw,dh);
   const before=performance.now();
   faces=decode(detector.detectForVideo(small,previousTag),dw,dh);
   if(performance.now()-before>28&&t>1)slowDetection=true
  }
  const old=tracker.target;
  face=tracker.update(faces,t);
  if(!face&&old&&!tracker.target){
   tracker.group=tracker.choose=true;pickArea=forcePick=false;breath.reset();pulse.reset('lost')
  }
  if(!face)pickArea=false;
  if(tracker.jumped&&face){pulse.reset('motion');breath.reset()}
 }
 let read;
 if(!face){
  pulse.pause(signalTime,tracker.choose?'group':tracker.target?'lost':'face');
  if(!tracker.target)breath.reset()
 }else if(face.w*sw<68||face.h*sh<68){
  pulse.pause(signalTime,'far',true);breath.reset()
 }else{
  if(demo)image=simulation.frame(t);
  const others=tracker.boxes.filter(b=>b.id!==face.id);
  read=pulse.push(sample(image,face,others,signalTime));
  const before=breath.last;
  breath.observe(image,signalTime,face,others);
  if(breath.last!==before)drawBreath()
 }
 session.elapsed=Math.max(0,t-session.from);
 if(read){
  if(!session.demo&&!session.rows.length)history.unshift(session);
  session.rows.push({t:session.elapsed,b:read.b,prv:pulse.prv,rpm:breath.rpm,zones:read.ids.length,method:read.method,window:read.secs,fps:Math.round(read.fps*10)/10})
 }
 if(t-previousDraw>(pulse.beat.level>0 ? .032 : .075)||read){
  previousDraw=t;if(demo)simulation.paint(frame,$('portrait'),media);
  paint()
 }
 if(!demo&&pulse.err==='fps')slowDetection=true;
 if(read)refresh(true)
}
function schedule(ticket){
 const active=()=>ticket===generation&&running();
 const fail=e=>{
  if(!active())return;
  console.error(e);lastError=e?.name||'análisis';
  stop('No se pudo analizar la imagen. Puedes copiar el diagnóstico y volver a iniciar.')
 };
 if(!simulation){
  pump=new Capture.Pump(video,(wall,media)=>{if(active())analyze(wall-startTime,media)},fail);
  pump.start();return
 }
 const step=()=>{
  if(!active())return;
  try{
   const target=Math.floor((now()-startTime)*25);
   for(let i=Math.max(target-3,simFrame+1);i<=target;i++){simFrame=i;analyze(i/25,i/25)}
   raf=requestAnimationFrame(step)
  }catch(e){fail(e)}
 };
 raf=requestAnimationFrame(step)
}
function recover(t){
 const gap=t-Math.max(lastFrame,0);
 if(gap<.55)return;
 if(!stall){
  stall=true;pulse.reset('fps');breath.reset();face=null;pickArea=forcePick=false;
  $('targets').replaceChildren();View.canvas($('feed'))
 }
 if(simulation)return;
 if(gap>1&&recovery===0){
  recovery=1;repairs++;video.play().catch(()=>{})
 }
 if(gap>2.4&&recovery===1){
  // Reconectar la pista autorizada, sin volver a pedir acceso ni cambiar de cámara.
  recovery=2;repairs++;
  video.srcObject=null;video.srcObject=stream;
  video.play().catch(()=>{});
 }
 if(gap>4.5&&recovery===2){
  recovery=3;repairs++;slowDetection=true;
  const track=stream?.getVideoTracks()[0];
  track?.applyConstraints?.({width:{ideal:640},height:{ideal:480},frameRate:{ideal:24}})?.catch(()=>{})
 }
 if(gap>12)stop('No llegan imágenes nuevas. Vuelve a iniciar la medición o copia el diagnóstico.')
}
function stop(message=''){
 if(mode==='camera'&&message)lastDiagnostic=diagnostic();
 generation++;mode='';clearInterval(interval);cancelAnimationFrame(raf);
 pump?.stop();pump=null;frameClock=null;
 if(stream)stream.getTracks().forEach(t=>t.stop());
 stream=null;video.pause();video.srcObject=null;frame.width=small.width=1;$('feed').width=1;
 live.hidden=true;video.removeAttribute('style');
 if(detector){try{detector.close()}catch{}detector=null;releaseDetector()}
 tracker=null;simulation=null;face=null;inverse=null;pickArea=forcePick=stall=false;pulse.reset();breath.reset();
 controls();expand(false);mini(false);badge('Cámara apagada','videoOff');
 hint(message||'Centra el rostro y deja el pecho visible');
 if(message)notify(message);
 $('diagnose').hidden=!lastDiagnostic
}
async function start(demo){
 if(mode)return;
 const ticket=++generation;
 lastDiagnostic=lastError='';slowDetection=false;recovery=repairs=0;frameClock=new Capture.FrameClock();
 mode='loading';session=null;mini(false);controls();badge(demo?'Preparando':'Solicitando acceso');hint(demo?'Simulando dos rostros':'Permite el acceso a la cámara en el navegador');
 let phase='access';
 try{
  if(demo){simulation=new Simulation();mirror=false}
  else{
   if(!cameraPermitted())throw new Error('insecure');
   const s=await navigator.mediaDevices.getUserMedia({video:{facingMode:{ideal:front?'user':'environment'},width:{ideal:960},height:{ideal:540},frameRate:{ideal:30}},audio:false});
   if(ticket!==generation){s.getTracks().forEach(t=>t.stop());return}
   stream=s;
   const track=s.getVideoTracks()[0];
   mirror=(track.getSettings?.().facingMode||(front?'user':'environment'))==='user';
   track.onended=()=>{if(ticket===generation)stop('La cámara se ha desconectado.')};
   live.hidden=false;$('portrait').hidden=true;video.muted=true;video.playsInline=true;
   video.style.transform=mirror?'scaleX(-1)':'none';video.srcObject=s;
   hint('Preparando la imagen de la cámara…');
   let timeout;
   try{
    await Promise.race([video.play(),new Promise(resolve=>{timeout=setTimeout(resolve,2400)})])
   }finally{clearTimeout(timeout)}
   if(ticket!==generation)return;
   phase='model';badge('Preparando');hint('Cargando el detector facial en tu dispositivo…');
   const model=await loadDetector();if(ticket!==generation)return;
   detector=model
  }
  mode=demo?'demo':'camera';startTime=now();
  simFrame=lastFrame=lastDetect=previousDraw=-1;
  tracker=new Tracker();face=null;controls();addSession(0);
  schedule(ticket);
  interval=setInterval(()=>{
   if(ticket!==generation||!running())return;
   const t=now()-startTime;
   session.elapsed=Math.max(0,t-session.from);
   recover(t);
   if(ticket!==generation)return;
   refresh()
  },200)
 }catch(e){
  if(ticket!==generation)return;
  const messages={NotAllowedError:'El navegador ha bloqueado la cámara. Abre Pulso directamente y permite el acceso en los ajustes del sitio.',
   NotReadableError:'La cámara está ocupada. Cierra otras aplicaciones que la usen y vuelve a probar.',
   NotFoundError:'No se ha encontrado una cámara disponible.',AbortError:'Se interrumpió la conexión con la cámara.'};
  stop(phase==='model'?'No se pudo iniciar el detector. Recarga la página o prueba la copia descargable.':
   e.message==='insecure'?'Abre el enlace HTTPS en el navegador principal y permite la cámara.':messages[e.name]||'No se pudo abrir la cámara. Comprueba los permisos y vuelve a probar.')
 }
}
function cameraPermitted(){
 const policy=document.permissionsPolicy||document.featurePolicy;
 return !!(navigator.mediaDevices?.getUserMedia&&isSecureContext&&(!policy?.allowsFeature||policy.allowsFeature('camera')))
}
async function compatibility(){
 const el=$('compatibility'),btn=$('checkBrowser');
 btn.disabled=true;el.textContent='Comprobando el detector sin encender la cámara…';
 try{
  const m=await loadDetector();
  if(!mode){
   const test=document.createElement('canvas');test.width=320;test.height=240;
   test.getContext('2d').fillRect(0,0,320,240);
   previousTag=Math.max(previousTag+1,Math.floor(performance.now()));
   m.detectForVideo(test,previousTag)
  }
  el.textContent=cameraPermitted()?'Detector listo. El navegador ofrece acceso a la cámara. El permiso y la imagen se comprobarán al iniciar.':'El detector funciona, pero este visor restringe el acceso a la cámara. Abre Pulso en una pestaña independiente o utiliza la copia descargable.'
 }catch(e){el.textContent='No se pudo cargar el detector. Prueba en otro navegador o abre la copia descargable.'}
 finally{btn.disabled=false}
}
function settings(){
 modal('Ajustes de cámara','<label for="facing">Cámara preferida</label><select id="facing"><option value="user">Frontal o webcam</option><option value="environment">Trasera</option></select>'+
 '<label><input id="mark" type="checkbox"> Mostrar las zonas de medición</label><p>La máscara de color rojo coral se ilumina con los picos de la señal óptica. Las zonas descartadas quedan en gris. El azul señala la zona de respiración. La cámara mantiene el encuadre completo.</p>'+
 '<p>Al cambiar de cámara se inicia otra sesión. Las lecturas anteriores quedan en el historial de esta pestaña.</p><button id="apply" class="primary">Guardar ajustes</button><div class="row"><button id="checkBrowser" class="normal">Comprobar compatibilidad</button></div><p id="compatibility" role="status">Esta prueba no enciende la cámara.</p>');
 $('checkBrowser').onclick=compatibility;
 $('facing').value=front?'user':'environment';$('mark').checked=mark;
 $('apply').onclick=()=>{
  const changed=front!==($('facing').value==='user');front=$('facing').value==='user';mark=$('mark').checked;
  $('dialog').close();
  if(changed&&mode==='camera'){stop();start(false)}
 }
}
function help(){
 modal('Cómo usar Pulso',
 '<h3>1. Prepara la imagen</h3><p>Apoya el dispositivo, ilumina la cara de frente con luz uniforme y deja que se vean los hombros y el pecho. Evita reflejos directos y filtros de vídeo.</p>'+
 '<h3>2. Elige el rostro</h3><p>Si hay varias caras, toca la tuya. El seguimiento usa posición y movimiento. Si hay un cruce o se pierde el rostro, vuelve a seleccionarlo. Cada cambio inicia una sesión independiente.</p>'+
 '<h3>3. Lee las ppm</h3><p>Los pequeños cambios de color en la piel permiten estimar el pulso. La primera lectura necesita unos 13 segundos de señal estable. Si la imagen se detiene, se intenta recuperar la misma cámara. Tras un corte puede ser necesario volver a elegir el rostro. Después se revisa cada segundo. La máscara se ilumina al detectar un pico en la señal óptica, con un pequeño retraso. «Última válida» indica el tiempo desde la última lectura aceptada. Los huecos en la gráfica son periodos sin lectura.</p>'+
 '<h3>Respiración</h3><p>La línea azul muestra el movimiento vertical de la zona observada durante los últimos 12 segundos. También puede moverse por otras causas. La cifra de respiraciones por minuto requiere al menos 20 segundos de movimiento regular. Si no aparece, pulsa «Elegir zona» y toca un cuello, una costura o un dibujo que se mueva al respirar.</p>'+
 '<h3>Privacidad y límites</h3><p>Uso personal y orientativo. Los movimientos, la iluminación y la cámara pueden alterar las cifras. No uses estos resultados para decisiones médicas ni para juzgar a otras personas.</p>'+
 '<p>El vídeo se analiza en tu dispositivo, sin grabar ni subir imágenes. Al ocultar la pestaña se detiene la cámara. El historial se pierde al recargar o cerrar la página. Puedes exportarlo antes en CSV.</p>')
}
function csv(s){
 const lines=['instante_iso;segundos;ppm;resp_min;prv_rmssd_ms;fps;zonas;metodo;ventana_s'];
 for(const r of s.rows)lines.push([new Date(s.date.getTime()+r.t*1000).toISOString(),r.t.toFixed(2),r.b,r.rpm??'',r.prv??'',r.fps,r.zones,r.method,r.window].join(';'));
 const url=URL.createObjectURL(new Blob(['\ufeff'+lines.join('\r\n')],{type:'text/csv;charset=utf-8'}));
 const a=document.createElement('a');a.href=url;a.download='Pulso_'+s.date.toISOString().slice(0,19).replace(/:/g,'-')+'.csv';
 document.body.append(a);a.click();a.remove();setTimeout(()=>URL.revokeObjectURL(url),30000)
}
function showHistory(){
 modal('Historial','<p>Las sesiones con cámara se conservan hasta que cierres o recargues esta página. Las simulaciones quedan fuera del historial.</p>'+
 (!history.length?'<h3>Todavía no hay lecturas de cámara.</h3>':'')+
 history.map((s,i)=>'<details '+(!i?'open':'')+'><summary>'+s.date.toLocaleString('es-ES')+' · '+clock(s.elapsed)+(s===session&&running()?' · En curso':'')+'</summary>'+
 '<p>'+s.rows.length+' lecturas · Media de '+Math.round(Optical.mean(s.rows.map(r=>r.b)))+' ppm</p>'+
 '<table><thead><tr><th>Tiempo</th><th>ppm</th><th>resp/min</th><th>PRV (ms)</th></tr></thead><tbody>'+
 s.rows.slice(-6).reverse().map(r=>'<tr><td>'+clock(r.t)+'</td><td>'+r.b+'</td><td>'+(r.rpm??'—')+'</td><td>'+(r.prv??'—')+'</td></tr>').join('')+
 '</tbody></table><div class="row"><button class="primary" data-save="'+i+'">Exportar CSV completo</button></div></details>').join(''));
 document.querySelectorAll('[data-save]').forEach(b=>{const s=history[+b.dataset.save];b.onclick=()=>csv(s)})
}
function diagnostic(){
 const track=stream?.getVideoTracks()[0];
 return ['Pulso web 1.5',simulation?'simulación':'cámara',frame.width+'×'+frame.height,Math.round(pulse.fps)+' fps',
 'vídeo '+video.videoWidth+'×'+video.videoHeight,'estado '+video.readyState+(video.paused?' pausado':''),track?.muted?'pista sin datos':track?.readyState||'prueba',
 'cuadros '+(frameClock?.accepted||0),'repetidos '+(frameClock?.duplicates||0),'reloj local '+(frameClock?.retimed||0),
 'sondeos '+(pump?.fallback||0),'recuperaciones '+repairs,'detector '+(slowDetection?'ligero':'normal'),lastError||'',
 tracker.boxes.length+' rostros',pulse.err,Math.round(pulse.span)+' s de señal','luz '+Math.round(pulse.light||0),
 'zonas '+(pulse.rows.at(-1)?.c.filter(Boolean).length||0),'respiración '+breath.hint,pulse.log.join(', ')].join(' · ');
}
async function diagnose(){
 const d=lastDiagnostic||diagnostic();
 try{await navigator.clipboard.writeText(d);notify('Diagnóstico copiado, sin imágenes ni pulsaciones.')}
 catch{modal('Diagnóstico','<textarea id="log" readonly rows="6"></textarea>');$('log').value=d;$('log').select()}
}
$('close').onclick=()=>$('dialog').close();
$('toggle').onclick=()=>mode?stop():start(false);
$('demo').onclick=()=>start(true);
$('help').onclick=help;$('history').onclick=showHistory;$('settings').onclick=settings;
$('diagnose').onclick=diagnose;
$('prvHelp').onclick=()=>modal('Variabilidad del pulso','<p>La PRV estima cuánto cambian los intervalos entre las ondas del pulso. Se muestra en milisegundos mediante el cálculo RMSSD.</p><p>Requiere 30 segundos estables, unas 20 imágenes por segundo y coincidencia entre zonas. Si la señal es insuficiente queda en blanco. La cámara no sustituye a un electrocardiograma.</p>');
$('mini').onclick=()=>mini(!classes.contains('compact'));
$('expand').onclick=()=>expand(!classes.contains('expanded'));
$('flip').onclick=()=>{if(mode==='camera'){front=!front;stop();start(false)}};
$('choose').onclick=()=>{forcePick=!forcePick;pickArea=false;refresh()};
$('setArea').onclick=()=>{
 if(breath.focus){breath.reset();notify('Búsqueda automática de la zona de respiración.');refresh();return}
 pickArea=!pickArea;forcePick=false;mini(false);refresh();
 if(pickArea)$('picture').scrollIntoView({block:'nearest'})
};
$('feed').onclick=e=>{
 if(!pickArea||!face||!inverse)return;
 const rect=$('feed').getBoundingClientRect(),p=inverse(e.clientX-rect.left,e.clientY-rect.top);
 if(p.x<0||p.y<face.y+face.h||p.x>1||p.y>1||Math.abs(p.x-Imaging.cx(face))>1.3*face.w){
  notify('Elige una zona de tu ropa bajo la barbilla.');return
 }
 breath.reset(p);pickArea=false;refresh()
};
function setRange(value){
 range=Number(value);$('rangeMobile').value=String(range);
 document.querySelectorAll('[data-range]').forEach(b=>b.setAttribute('aria-pressed',String(+b.dataset.range===range)));
 $('tool').hidden=true;graph()
}
document.querySelectorAll('[data-range]').forEach(el=>el.onclick=()=>setRange(el.dataset.range));
$('rangeMobile').onchange=e=>setRange(e.target.value);
document.addEventListener('keydown',e=>{
 if(e.key==='Escape'&&!$('dialog').open){expand(false);mini(false);pickArea=forcePick=false;refresh()}
});
window.addEventListener('resize',()=>refresh(true));
window.addEventListener('pagehide',()=>{if(mode)stop()});
document.addEventListener('visibilitychange',()=>{if(document.hidden&&mode&&mode!=='demo')stop('Cámara detenida al ocultar la página.')});
View.portrait();controls();refresh(true);document.fonts?.ready.then(()=>refresh(true))
})();

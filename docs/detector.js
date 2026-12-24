/* MediaPipe se inicia bajo petición. Todas las dependencias se sirven con la página. */
(function(root){
'use strict';
let ready,packed;
async function setup(){
 let api,files,baseOptions;
 const pack=root.PulsoBundle;
 if(pack&&packed){({api,files,baseOptions}=packed)}else if(pack){
  const bytes=name=>Uint8Array.from(atob(pack[name]),c=>c.charCodeAt(0));
  const blob=(name,type)=>URL.createObjectURL(new Blob([bytes(name)],{type}));
  api=await import(blob('module','text/javascript'));
  files={wasmLoaderPath:blob('loader','text/javascript'),wasmBinaryPath:blob('wasm','application/wasm')};
  baseOptions={modelAssetBuffer:bytes('model'),delegate:'CPU'};packed={api,files,baseOptions};
 }else{
  api=await import('./vendor/vision.mjs');
  files=await api.FilesetResolver.forVisionTasks(new URL('./vendor',document.baseURI).href);
  baseOptions={modelAssetPath:new URL('./vendor/blazeface.tflite',document.baseURI).href,delegate:'CPU'};
 }
 return api.FaceDetector.createFromOptions(files,{baseOptions:pack?{...baseOptions,modelAssetBuffer:baseOptions.modelAssetBuffer.slice()}:baseOptions,runningMode:'VIDEO',minDetectionConfidence:0.52,minSuppressionThreshold:0.3})
}
root.releaseDetector=()=>{ready=null};
root.loadDetector=()=>ready||(ready=setup().catch(e=>{ready=null;throw e}));
})(globalThis);

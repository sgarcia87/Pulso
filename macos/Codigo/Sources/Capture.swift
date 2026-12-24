import Foundation
import AVFoundation
import CoreImage
import Metal

struct Snapshot {
    var image: CGImage?
    var zones: [CGRect] = []
    var beatLevel = 0.0
    var chin: Double?
    var breath = BreathState()
    var variability: Int?
    var variationSeconds = 0.0
    var face = false
    var steady = false
    var tracking = false
    var light = false
    var progress = 0.0
    var reading: Reading?
    var readingAt: Double?
    var elapsed = 0.0
    var trace: [Double] = []
    var title = "Buscando tu rostro"
    var hint = "Mira de frente y sitúate en el centro."
    var options:[FaceOption] = []
    var selectedID:Int?
    var choosingFace=false
    var selectionRun=0
    var mask:UInt8=0
    var fps=0
    var diagnostic=""
}

final class Acquisition {
    private var breathing = Breathing()
    private var beat = BeatLight()
    func chooseBreathArea(_ point:CGPoint?) {
        breathing.target(point)
        state.breath=breathing.result
    }
    private var selection=FaceSelection()
    private var selectionRun=0
    private var hasMeasured=false
    private var trackingPulse=false
    private var lastAccepted:Double?
    @discardableResult func chooseFace(_ ticket:FaceOption) -> Bool {
        guard selection.choose(ticket) else{return false}
        // Ninguna muestra, zona manual ni referencia pasa al rostro nuevo.
        selectionRun+=1;elapsed=0;lastTime=nil;hasMeasured=false
        tracker=FaceTracker();retryAt = -Double.infinity;lightLevel=nil
        breathing.clear(keepingFocus:false)
        state=Snapshot()
        reset("Rostro seleccionado","Preparando una nueva medición.")
        return true
    }
    private var tracker=FaceTracker()
    private var pausedAt:Double?
    private var retryAt = -Double.infinity
    private var brieflyMissing=false
    private var lastTrace = -Double.infinity
    private var frames = [Frame]()
    private var variationFrames = [Frame]()
    private var readyAt: Double?
    private var lastTime: Double?
    private var state = Snapshot()
    private var lightLevel: Double?
    private var lightPause=false
    private var briefInterruptions=0
    private let detector = Optics.Detector()
    private var nextEvaluation: Double?
    private var reference: (time:Double,bpm:Int)?
    private var tentative: Int?
    private var outcomes=[String]()
    // Solo métricas técnicas y motivos. No se incluyen imágenes, coordenadas,
    // trazas, fecha, identificadores ni valores de pulso, PRV o respiración.
    private func report(_ check:Assessment, sample:Optics.Sample) -> String {
        let outcome=check.result.map{$0.resumed ? "Recuperación en tres zonas" : $0.recovered ? "Seguimiento por fase" : $0.extended ? "Señal integrada de 18 s" : $0.contrast ? "Contraste confirmado":"Lectura aceptada"} ?? check.title
        outcomes.append(outcome)
        if outcomes.count>12 {outcomes.removeFirst()}
        let age=lastAccepted.map{ " · hace \(Int((elapsed-$0).rounded())) s" } ?? ""
        let counts=Dictionary(grouping:outcomes,by:{$0}).map{ "\($0.key) × \($0.value.count)" }.sorted()
        let usable=(0..<3).map{ k in
            let count=frames.filter{$0.mask & UInt8(1<<k) != 0}.count
            return "\(100*count/frames.count)%"
        }
        let maxGap=zip(frames,frames.dropFirst()).map{$1.time-$0.time}.max() ?? 0
        let bg=frames.filter{$0.background != nil}.count
        return """
        Pulso 0.12 · \(outcome)
        Última lectura del tramo\(age.isEmpty ? " pendiente":age)
        \(frames.count) muestras en 12 s · \(state.fps) fps · intervalo máximo \(Int((1000*maxGap).rounded())) ms
        Zonas útiles (mejillas y frente) \(usable.joined(separator:" / ")) · fondo \(100*bg/frames.count)%
        Brillo actual \(Int(sample.brightness.rounded()))/255 · reflejos \(Int((sample.highlights*100).rounded()))%
        Pausas breves por luz en el tramo · \(briefInterruptions)
        Últimos \(outcomes.count) análisis del tramo · \(counts.joined(separator:" · "))
        """
    }
    private var elapsed = 0.0
    private(set) var error: Assessment?
    var currentElapsed: Double { elapsed }
    var retainedFrames: Int { frames.count }
    var retainedVariationFrames: Int { variationFrames.count }
    private func reset(_ title: String, _ hint: String) {
        beat=BeatLight(); state.beatLevel=0
        pausedAt=nil;brieflyMissing=false;state.tracking=false
        frames.removeAll(keepingCapacity:true)
        variationFrames.removeAll(keepingCapacity:true)
        state.variability = nil
        state.variationSeconds = 0
        readyAt = nil
        state.reading = nil; state.readingAt = nil
        nextEvaluation = nil
        reference = nil
        trackingPulse=false;lastAccepted=nil
        tentative = nil
        lightPause=false;briefInterruptions=0
        outcomes.removeAll(keepingCapacity:true)
        state.fps=0;state.diagnostic=""
        state.progress = 0; state.trace = []
        state.title = title; state.hint = hint
        lastTrace = -Double.infinity
    }
    func ingest(_ pixel: CVPixelBuffer, time: Double,
                detect: ((CVPixelBuffer) throws -> [Face])? = nil) -> Snapshot {
        process(pixel,time:time,detect:detect)
        let current=state.face && state.light && state.steady && !state.choosingFace && frames.last?.time==time
        beat.observe(current ? frames.last : nil,state.reading)
        state.beatLevel=beat.level
        return state
    }
    private static func tintChanged(from a:Frame,to b:Frame) -> Bool {
        let usable=a.mask & b.mask
        var changed=0
        for k in 0..<3 where usable & (1<<k) != 0 {
            let v=a.colors[k], w=b.colors[k]
            let g=w.y/max(1,v.y)
            if abs(w.x/max(1,v.x)-g)>0.032 || abs(w.z/max(1,v.z)-g)>0.042 {changed+=1}
        }
        return changed>=2
    }
    private func process(_ pixel:CVPixelBuffer,time:Double,detect:((CVPixelBuffer)throws->[Face])?) {
        defer {
            state.options=selection.options
            state.selectedID=selection.selected
            state.choosingFace=selection.choosing
            state.selectionRun=selectionRun
        }
        guard error == nil else { return }
        if let prev = lastTime { elapsed += max(0,time-prev) }
        state.elapsed = elapsed

        if let prev = lastTime, time-prev > 0.30 || time <= prev {
            selection.interrupt()
            breathing.pause(time:time,hard:time<=prev || selection.choosing)
            reset("Se ha interrumpido la imagen","Reiniciando la captura con fotogramas continuos.")
            tracker=FaceTracker(); lightLevel = nil;retryAt = -Double.infinity
        }
        lastTime = time
        if time<retryAt {return}
        if tracker.due(time) {
            let faces: [Face]
            do { faces = try (detect ?? detector.locate)(pixel) }
            catch { self.error = Assessment("No se pudo analizar la imagen con Vision. Vuelve a intentarlo."); return }
            let target=selection.update(faces,at:time)
            guard let found=target, found.fits else {
                let choosing=selection.choosing
                breathing.pause(time:time,hard:choosing)
                if !choosing, target==nil, let prev=frames.last, time-prev.time<0.17, pausedAt==nil {
                    brieflyMissing=true
                    retryAt=time+0.03
                    state=Snapshot(breath:breathing.result,elapsed:elapsed,title:"Recuperando el rostro",
                                   hint:"La última cifra válida queda en gris.")
                    return
                }
                state=Snapshot(breath:breathing.result,elapsed:elapsed)
                tracker=FaceTracker(); lightLevel=nil; retryAt=time+(choosing ? 0.095:0.15)
                if choosing {
                    if faces.isEmpty {
                        reset("Rostro fuera de imagen","Cuando vuelva a aparecer, haz clic en su recuadro.")
                    } else if selection.options.allSatisfy({$0.blocked}) {
                        reset("Rostros superpuestos","Separa los rostros para poder elegir sin confusiones.")
                    } else {
                        reset(selectionRun==0 && !hasMeasured ? "Elige un rostro":"Confirma el rostro",
                              "Haz clic en el recuadro de la persona que quieres medir.")
                    }
                } else if let f=target ?? (selection.selected==nil ? faces.first:nil) {
                    let msg = f.box.height < 0.28 ? "Acércate un poco" : f.box.height >= 0.89 ? "Aléjate un poco" : "Centra la cara"
                    reset(msg,"Mira de frente y deja visibles ambas mejillas.")
                } else {
                    reset("Buscando el rostro","Vuelve a situarte en el encuadre.")
                }
                return
            }
            if brieflyMissing {
                let elapsedGap=time-(frames.last?.time ?? time)
                if !tracker.nearby(found) || elapsedGap>0.21 {
                    reset("Recuperando el rostro","Vuelve a mirar de frente.")
                    tracker=FaceTracker()
                    lightLevel=nil
                }
                brieflyMissing=false
            }
            state.face = true
            let change=tracker.update(found,at:time)
            if change == .lost || change == .settle {
                breathing.pause(time:time,reason:.movement)
                state.breath=breathing.result
                state.zones=found.zones
                state.chin=Double(found.box.maxY)
                state.steady=false
                if change == .lost || time-(pausedAt ?? time)>0.18 {
                    reset("Movimiento amplio","Vuelve a mirar de frente para recuperar la señal.")
                    lightLevel=nil
                } else {
                    if pausedAt==nil {pausedAt=time}
                    state.title="Ajustando el encuadre"
                    state.hint="Retomando la señal sin contar los fotogramas movidos."
                    state.reading=nil; state.readingAt=nil
                    state.variability=nil; state.tracking=true
                }
                return
            }
        }
        guard let current=tracker.predict(time) else{return}
        if pausedAt != nil {
            if let last=frames.last, time-last.time>0.23 {
                reset("Ajustando el encuadre","Espera a que la imagen se estabilice.")
            }
            pausedAt=nil
        }
        state.tracking=tracker.following(time)
        state.zones=current.zones
        state.chin=Double(current.box.maxY)
        guard let data = Optics.sample(pixel,current,time,excluding:selection.others) else {
            error = Assessment("No se pudo leer el formato de la cámara."); return
        }
        state.mask=data.frame.mask
        let jump = abs(data.brightness-(lightLevel ?? data.brightness)) > max(10,0.12*data.brightness)
        // Un destello aislado no convierte el fotograma saturado en la
        // nueva referencia luminosa. Tampoco se utiliza para medir.
        let prior=frames.last
        let established=reference.map{time-$0.time<=7.1} ?? false
        let colorJump=established && data.reliable && prior.map{
            Self.tintChanged(from:$0,to:data.frame)
        } == true
        state.light = data.reliable && !jump && !colorJump
        if !state.light {
            state.steady = false
            let bright=data.highlights>=0.50 || data.brightness>231
            let message = bright ? "Hay reflejos en el rostro" : data.brightness < 36 ? "Hace falta más luz" :
                jump ? "La luz cambia de golpe" : "Busca una luz más uniforme"
            breathing.pause(time:time)
            state.breath=breathing.result
            if established, let prior, time-prior.time<0.155 {
                if !lightPause {briefInterruptions+=1}
                lightPause=true
                state.title="Ajustando la luz"
                state.hint="Pausa breve mientras se estabiliza la imagen."
                state.reading=nil;state.readingAt=nil;state.variability=nil
                return
            }
            lightLevel=data.brightness
            reset(message,bright ? "Aparta la luz directa y usa luz suave de frente." : "Ilumina ambas mejillas y evita el contraluz.")
            state.diagnostic="Pulso 0.12 · \(message) · \(state.mask.nonzeroBitCount)/3 zonas útiles · reflejos \(Int((data.highlights*100).rounded()))%"
            return
        }
        if lightPause {
            if let prior, time-prior.time>0.21 {
                reset("Cambio de luz","Recogiendo señal con la nueva iluminación.")
            } else {
                state.title="Recuperando la señal"
                state.hint="Comprobando de nuevo el pulso."
            }
            lightPause=false
        }
        lightLevel=data.brightness
        // La estimación respiratoria no depende de la presencia de pulso ni reinicia sus ventanas.
        breathing.observe(pixel,time:time,face:current,excluding:selection.others)
        state.breath=breathing.result
        if readyAt == nil { readyAt = time + 1.4 }
        if time < readyAt! {
            state.title = "Estabilizando la imagen"; state.hint = "Mantén la cabeza quieta un momento."
            state.steady = false
            return
        }
        state.steady = true
        frames.append(data.frame)
        if let prior=variationFrames.last, time-prior.time>=0.115 {
            variationFrames.removeAll(keepingCapacity:true)
            state.variability=nil
        }
        variationFrames.append(data.frame)
        while variationFrames.count > 1 && variationFrames[1].time <= time-30 { variationFrames.removeFirst() }
        state.variationSeconds = min(30,time-variationFrames[0].time)
        // Conservar un único fotograma anterior al comienzo de la ventana.
        while frames.count > 1 && frames[1].time <= time-Pulse.seconds { frames.removeFirst() }
        let span=time-frames[0].time
        state.progress = span+1e-6>=Pulse.seconds ? 1:span/Pulse.seconds
        if span>0.5 {state.fps=Int((Double(frames.count-1)/span).rounded())}
        if frames.count > 40 && time-lastTrace >= 0.16 {
            state.trace = Pulse.preview(frames,mask:state.reading?.mask ?? state.mask,contrast:state.reading?.contrast ?? false)
            lastTrace = time
        }
        if nextEvaluation == nil { nextEvaluation = time+Pulse.seconds }
        if let next = nextEvaluation, time+1e-6 >= next {
            nextEvaluation = next+Pulse.step
            if let last=reference, time-last.time>7.1 {reference=nil}
            let recovering=lastAccepted.map{elapsed-$0>=1.9} ?? false
            var check = Pulse.assess(frames,previous:reference?.bpm,history:variationFrames,
                                     tracking:trackingPulse,recovering:recovering)
            let pending=tentative
            tentative=nil
            if let r=check.result, r.needsConfirmation || (hasMeasured && reference==nil && r.agreement==2),
               abs((reference?.bpm ?? 0)-r.bpm)>4, abs((pending ?? 0)-r.bpm)>3 {
                tentative=r.bpm
                check=Assessment("Comprobando otra lectura en un segundo.",title:"Confirmando el pulso")
            }
            // Los tramos solapados nunca prolongan su propia referencia.
            if let r=check.result, !r.overlap {reference=(time,r.bpm)}
            else if check.veto {reference=nil}
            if check.result != nil {lastAccepted=elapsed}
            state.diagnostic=report(check,sample:data)
            state.reading = check.result
            state.variability = check.result.flatMap { PulseVariation.estimate(variationFrames,bpm:$0.bpm,mask:$0.mask) }
            state.readingAt = check.result == nil ? nil : elapsed
            if check.result == nil {
                state.title = check.title
                state.hint = data.highlights>0.15 && !check.veto && tentative==nil ?
                    "Se ven reflejos. Aparta la luz directa del rostro." : check.reason
            }
        } else if state.progress < 0.999 {
            state.title = state.tracking ? "Siguiendo el rostro":"Capturando la señal"
            state.hint = "Mira de frente y evita los movimientos bruscos."
        }
        if state.reading != nil {
            hasMeasured=true;trackingPulse=true
            state.title = selection.options.count>1 ? "Siguiendo el rostro marcado" : (state.tracking ? "Siguiendo el rostro":"Seguimiento en curso")
            state.hint = state.reading?.resumed == true ? "Pulso recuperado en las tres zonas con los últimos 6 s." :
                state.reading?.recovered == true ? "Dos zonas confirman el ritmo en los últimos 9 s." :
                state.reading?.extended == true ? "Pulso calculado con los últimos 18 s de señal." :
                state.reading?.contrast == true ? "Pulso por contraste de color · Se actualiza cada segundo." :
                state.reading?.recent == true ? "Pulso calculado con los últimos 7 s de señal." : "El pulso se actualiza cada segundo."
        }
        return
    }
}

final class Capture: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate {
    private let queue = DispatchQueue(label:"local.pulso.camera",qos:.userInitiated)
    private var session: AVCaptureSession?
    private var task: Acquisition?
    private let context = CIContext(options:[.cacheIntermediates:false,.useSoftwareRenderer:MTLCreateSystemDefaultDevice() == nil])
    private var lastPreview = -Double.infinity
    private var lastReceived = 0.0
    private weak var videoOutput: AVCaptureVideoDataOutput?
    private var sink: ((Snapshot?,Assessment?) -> Void)?
    func start(_ callback: @escaping (Snapshot?, Assessment?) -> Void) {
        queue.async { [self] in
            close()
            sink = callback
            do {
                guard let device = AVCaptureDevice.default(.builtInWideAngleCamera,for:.video,position:.unspecified) ??
                        AVCaptureDevice.default(for:.video) else {
                    finish(Assessment("No hay una cámara disponible. Conecta una cámara y vuelve a intentarlo.")); return
                }
                let session = AVCaptureSession()
                let input = try AVCaptureDeviceInput(device:device)
                guard session.canAddInput(input) else {
                    finish(Assessment("La cámara no está disponible. Cierra otras aplicaciones de vídeo.")); return
                }
                session.addInput(input)
                if session.canSetSessionPreset(.hd1280x720) { session.sessionPreset = .hd1280x720 }
                else if session.canSetSessionPreset(.medium) { session.sessionPreset = .medium }
                let output = AVCaptureVideoDataOutput()
                output.alwaysDiscardsLateVideoFrames = true
                output.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String:kCVPixelFormatType_32BGRA]
                guard session.canAddOutput(output) else { finish(Assessment("No se pudo configurar la cámara.")); return }
                session.addOutput(output)
                if let connection = output.connection(with:.video), connection.isVideoMirroringSupported {
                    connection.automaticallyAdjustsVideoMirroring = false
                    connection.isVideoMirrored = false
                }
                output.setSampleBufferDelegate(self,queue:queue)
                self.session = session
                videoOutput = output
                let task = Acquisition()
                self.task = task; lastPreview = -Double.infinity
                session.startRunning()
                if !session.isRunning { finish(Assessment("No se pudo iniciar la cámara. Comprueba los permisos.")); return }
                lastReceived = ProcessInfo.processInfo.systemUptime
                watch(task)
            } catch { finish(Assessment("No se pudo abrir la cámara. Comprueba los permisos y vuelve a intentarlo.")) }
        }
    }
    // Sin límite de sesión. Solo detener si la cámara deja de enviar imágenes.
    private func watch(_ task: Acquisition) {
        queue.asyncAfter(deadline:.now()+1) { [weak self,weak task] in
            guard let self, let task, self.task === task else { return }
            let delay = ProcessInfo.processInfo.systemUptime-self.lastReceived
            if delay >= 8 {
                self.finish(Assessment("La cámara no envía imágenes. Comprueba la conexión e inténtalo de nuevo."))
                return
            }
            if delay > 1.2, self.lastPreview.isFinite, let deliver = self.sink {
                let elapsed = task.currentElapsed + delay
                let update = Snapshot(elapsed:elapsed,title:"Imagen interrumpida",hint:"Esperando a que vuelva la cámara.")
                DispatchQueue.main.async { deliver(update,nil) }
            }
            self.watch(task)
        }
    }
    func chooseFace(_ ticket:FaceOption) {
        queue.async { [self] in task?.chooseFace(ticket) }
    }
    func chooseBreathArea(_ point:CGPoint?) {
        queue.async { [weak self] in self?.task?.chooseBreathArea(point) }
    }
    func stop() { queue.async { [self] in close() } }
    private func close() {
        videoOutput = nil
        session?.stopRunning()
        session = nil; task = nil; sink = nil
    }
    private func finish(_ result: Assessment) {
        let deliver = sink
        close()
        DispatchQueue.main.async { deliver?(nil,result) }
    }
    func captureOutput(_ output: AVCaptureOutput,didOutput sampleBuffer: CMSampleBuffer,from connection: AVCaptureConnection) {
        autoreleasepool {
            guard output === videoOutput, let task, let deliver = sink, let pixel = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
            let t = CMSampleBufferGetPresentationTimeStamp(sampleBuffer).seconds
            guard t.isFinite else { return }
            lastReceived = ProcessInfo.processInfo.systemUptime
            var update = task.ingest(pixel,time:t)
            if let report = task.error { finish(report); return }
            if t-lastPreview < 0.055 && t >= lastPreview { return }
            lastPreview = t
            let base = CIImage(cvPixelBuffer:pixel)
            let scale = min(1.0,864/base.extent.width)
            let image = base.transformed(by:CGAffineTransform(scaleX:scale,y:scale))
            update.image = context.createCGImage(image,from:image.extent)
            let snapshot = update
            DispatchQueue.main.async { deliver(snapshot,nil) }
        }
    }
}

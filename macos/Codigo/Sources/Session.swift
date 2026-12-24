import SwiftUI
import AVFoundation
import UniformTypeIdentifiers

@MainActor final class Session: ObservableObject {
    enum Phase { case idle, permission, live, done, failed }
    enum Sheet: String, Identifiable {
        case help, history
        var id: String { rawValue }
    }
    @Published var phase: Phase = .idle
    @Published var snap = Snapshot()
    private(set) var diagnostic=""
    @Published private(set) var copied=false
    func copyDiagnostic() {
        guard !diagnostic.isEmpty else{return}
        let board=NSPasteboard.general
        board.clearContents()
        copied=board.setString(diagnostic,forType:.string)
        DispatchQueue.main.asyncAfter(deadline:.now()+2) { [weak self] in self?.copied=false }
    }
    @Published var reason = ""
    @Published var denied = false
    @Published var journal = Journal()
    @Published var sheet: Sheet?
    @Published var exportError = false
    @Published var confirm = false
    @Published var floating = false
    @Published var samples = [VariationSample]()
    @Published var pickingArea = false
    @Published var switchingFace = false
    private var appliedRun = 0
    var choosingFace:Bool { phase == .live && (snap.choosingFace || switchingFace) }
    var canSwitch:Bool { phase == .live && snap.selectedID != nil && snap.options.count>1 }
    func toggleFaceMenu() {
        guard canSwitch else{return}
        pickingArea=false
        switchingFace.toggle()
    }
    func chooseFace(_ ticket:FaceOption) {
        guard choosingFace, !ticket.blocked, snap.options.contains(where:{$0.id==ticket.id && !$0.blocked}) else{return}
        pickingArea=false;switchingFace=false
        if ticket.id != snap.selectedID {camera.chooseFace(ticket)}
    }
    func chooseBreathArea(_ point:CGPoint?) {
        guard phase == .live, !choosingFace else {return}
        pickingArea=false
        snap.breath=BreathState(manual:point != nil)
        camera.chooseBreathArea(point)
    }
    private var lastTick = -1
    var variationHint: String {
        if snap.variability != nil { return phase == .live ? "RMSSD óptica · 30 s" : "Última lectura" }
        if phase == .done || phase == .failed { return "Sin lectura final" }
        guard phase == .live else { return "Necesita 30 s de señal" }
        if !snap.steady { return "Esperando señal estable" }
        if snap.variationSeconds < 29.95 { return "\(Int(snap.variationSeconds)) de 30 s de señal" }
        if let rate = snap.reading?.fps, rate < 19.9 { return "Cámara por debajo de 20 fps" }
        return "Señal insuficiente"
    }
    private var mini: NSPanel?
    private var generation = UUID()
    private let camera = Capture()
    var active: Bool { phase == .permission || phase == .live }
    var fresh: Bool { phase == .live && snap.reading != nil }
    var valueText: String { snap.choosingFace ? "– –" : journal.latest.map { String($0.value.bpm) } ?? "– –" }
    var remaining: Int { max(1,Int(ceil(Pulse.seconds*(1-snap.progress)))) }
    var context: String {
        if snap.choosingFace {return "Elige un rostro en la cámara"}
        if fresh {
            if let d = journal.change {
                return d == 0 ? "Sin cambio en 10 s" : "\(d > 0 ? "+" : "−")\(abs(d)) ppm en 10 s"
            }
            return "Cada segundo"
        }
        if let latest = journal.latest {
            if phase == .live {
                let elapsed = max(0,Int(snap.elapsed-latest.time))
                return "Última válida · hace " + (elapsed < 60 ? "\(elapsed) s" : clockText(Double(elapsed)))
            }
            return "Última lectura"
        }
        if phase == .live {
            if snap.progress>=1 {return "Nuevo análisis cada segundo"}
            return snap.steady ? "Recogiendo señal · \(remaining) s" : "Buscando señal"
        }
        return phase == .permission ? "Permiso pendiente" : "Sin lectura"
    }
    func toggle() {
        if active { stop(); return }
        generation = UUID()
        let token = generation
        snap = Snapshot(); diagnostic=""; reason = ""; denied = false
        samples=[]; lastTick = -1; pickingArea=false; switchingFace=false; appliedRun=0
        journal.begin()
        phase = .permission
        switch AVCaptureDevice.authorizationStatus(for:.video) {
        case .authorized: launch(token)
        case .notDetermined:
            AVCaptureDevice.requestAccess(for:.video) { [weak self] allowed in
                DispatchQueue.main.async {
                    guard let self, self.generation == token else { return }
                    if allowed { self.launch(token) } else { self.permissionDenied() }
                }
            }
        default: permissionDenied()
        }
    }
    private func permissionDenied() {
        phase = .failed; denied = true
        reason = "Permite el acceso en Ajustes del Sistema → Privacidad y seguridad → Cámara."
    }
    private func launch(_ token: UUID) {
        phase = .live
        camera.start { [weak self] snapshot, report in
            guard let self, self.generation == token else { return }
            if let snapshot { self.receive(snapshot) }
            if let report { self.stop(failure:report.reason) }
        }
    }
    func receive(_ state: Snapshot) {
        guard phase == .live else { return }
        if state.selectionRun>appliedRun {
            appliedRun=state.selectionRun; diagnostic=""
            if journal.count>0 {journal.begin()}
            samples=[];lastTick = -1;switchingFace=false;pickingArea=false
        }
        if !state.diagnostic.isEmpty {diagnostic=state.diagnostic}
        snap = state
        if !canSwitch {switchingFace=false}
        if state.choosingFace || !state.face {pickingArea=false}
        let tick=Int(state.elapsed)
        if tick>lastTick {
            lastTick=tick
            samples.append(VariationSample(time:state.elapsed,value:state.variability))
            if samples.count>63 { samples.removeFirst() }
        }
        if let r = state.reading, let t = state.readingAt, t != journal.latest?.time {
            journal.add(r,at:t)
        }
    }
    func stop(failure:String? = nil) {
        guard active else { return }
        generation = UUID(); camera.stop()
        hideMini()
        pickingArea=false;switchingFace=false
        snap = Snapshot(breath:snap.breath,variability:snap.variability,elapsed:snap.elapsed,trace:snap.trace)
        if let failure { phase = .failed; reason = failure }
        else { phase = .done }
    }
    func toggleMini() {
        if floating { hideMini(); return }
        guard phase == .live else { return }
        let size = NSSize(width:268,height:148)
        let panel = NSPanel(contentRect:NSRect(origin:.zero,size:size),
                            styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
        panel.isFloatingPanel = true
        panel.becomesKeyOnlyIfNeeded = true
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces,.fullScreenAuxiliary]
        panel.isReleasedWhenClosed = false
        panel.hidesOnDeactivate = false
        panel.isOpaque = false; panel.backgroundColor = .clear
        panel.hasShadow = true; panel.isMovableByWindowBackground = true
        panel.contentView = NSHostingView(rootView:MiniMeter(model:self))
        if let f=(NSApp.mainWindow?.screen ?? NSScreen.main)?.visibleFrame {
            panel.setFrameOrigin(NSPoint(x:f.maxX-size.width-22,y:f.maxY-size.height-20))
        }
        mini = panel; floating = true; panel.orderFrontRegardless()
    }
    func hideMini() {
        mini?.orderOut(nil); mini?.contentView = nil; mini = nil; floating = false
    }
    func wipe() {
        guard !active else { return }
        samples=[]; lastTick = -1; pickingArea=false; switchingFace=false; appliedRun=0
        journal = Journal(); diagnostic=""; phase = .idle; reason = ""; denied = false; snap = Snapshot()
    }
    func export() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.commaSeparatedText]
        panel.nameFieldStringValue = "Pulso.csv"
        panel.title = "Exportar lecturas de pulso"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do { try journal.csv().write(to:url,atomically:true,encoding:.utf8) }
        catch { exportError = true }
    }
}

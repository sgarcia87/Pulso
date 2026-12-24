import Foundation
struct Random {
    var seed: UInt64 = 1990
    mutating func draw() -> Double {
        seed = 6364136223846793005 &* seed &+ 1442695040888963407
        return Double(seed >> 11) / 4503599627370496.0 - 1
    }
}
func makeSeries(_ bpm: Double, fps: Double = 30, noise: Double = 0.0007, mode: String = "") -> [Frame] {
    var rng = Random(), t = 0.0, out: [Frame] = []
    let base = [RGB(174,112,92),RGB(93,56,40),RGB(211,174,154)]
    while t < 12.001 {
        let w = 2 * Double.pi * t
        let flicker = 0.008*sin(w*0.19) + (mode == "lighting" ? 0.04*sin(w*1.3) : 0)
        var colors: [RGB] = []
        for i in 0...2 {
            let f = mode == "split" && t>6 ? 114 : bpm
            let rate = mode == "zones" ? f + Double(i)*23 : f
            let p = sin(w*rate/60)+0.15*sin(2*w*rate/60)
            let wave = RGB(0.00065,0.002,0.00048)*p
            let jitter = RGB(rng.draw(),rng.draw(),rng.draw())*noise
            colors.append(base[i]*(RGB(repeating:1+flicker)+wave+jitter))
        }
        let bg = mode == "correlated" ? colors[0] : RGB(repeating:118*(1+flicker))
        if mode != "missing" || t < 8 || t > 8.6 {
            out.append(Frame(time:t,colors:colors,background:bg))
        }
        t += (1 + 0.09*rng.draw())/fps
        if t > 12 && t < 12.2 { t = out.last!.time < 12 ? 12 : 13 }
    }
    return out
}
@main struct SignalTests {
    static func main() {
        var passed = 0, failed = 0
        func check(_ name: String,_ ok: Bool) {
            if ok { passed += 1 } else { failed += 1; print("FALLO",name) }
        }
        for f in [15.0,24,30,60] {
            for b in [46.0,54,60,67,72,86,97,103,116,132,147,160,174] {
                let s = Pulse.assess(makeSeries(b,fps:f))
                check("entrada \(b), fps \(f), salida \(String(describing:s.result?.bpm)) \(s.reason)",abs(Double(s.result?.bpm ?? 0)-b)<=1)
            }
        }
        for (n,x) in [("plana",makeSeries(0,noise:0)),("solo ruido",makeSeries(0,noise:0.005)),
                      ("poca frecuencia",makeSeries(72,fps:9)),("breve",Array(makeSeries(72).prefix(200))),
                      ("fuera de rango",makeSeries(201)),("oscuridad",[])] {
            let res=Pulse.assess(x)
            check(n+" \(res.result?.bpm ?? -1)",res.result == nil)
        }
        for failure in ["split","missing","zones","correlated","lighting"] {
            let res=Pulse.assess(makeSeries(78,mode:failure))
            check(failure+" \(res.result?.bpm ?? -1)",res.result == nil)
        }
        // Aislar el método secundario. El verde y azul son exactamente
        // proporcionales, lo que anula la primera componente de POS.
        for bpm in [61,82,117] {
            var data=[Frame]()
            for i in 0...360 {
                let t=Double(i)/30
                let beat=sin(2 * .pi*t*Double(bpm)/60)
                let c=RGB(155+0.03*beat,120+0.33*beat,60+0.165*beat)
                data.append(Frame(time:t,colors:[c,c,c],background:nil))
            }
            let r=Pulse.assess(data).result
            check("contraste con confirmación \(bpm)",r?.bpm==bpm && r?.contrast==true && r?.needsConfirmation==true)
            let bg=data.map { f -> Frame in var x=f;x.background=x.colors[0];return x }
            check("contraste con luz coincidente",Pulse.assess(bg).result==nil)
            let sway=data.map { f -> Frame in
                var x=f;x.position=SIMD4(0.5+0.04*sin(2 * .pi*f.time*Double(bpm)/60),0.4,-0.5,0)
                return x
            }
            check("contraste con balanceo",Pulse.assess(sway).result==nil)
        }
        let source=makeSeries(78)
        var broken=source
        for i in [51,52,202,203] {broken[i].mask=i<100 ? 6:5}
        let repaired=Pulse.bridging(broken)
        check("se mantiene la fuente original",repaired[51].mask==7 && broken[51].mask==6)
        check("dos fallos breves separados",Pulse.assess(broken).result?.bpm==78)
        for i in 51...63 {broken[i].mask=6}
        for i in 202...217 {broken[i].mask=5}
        check("dos fallos largos",Pulse.assess(broken).result==nil)
        var pair=source
        for i in 101...102 {pair[i].mask=4}
        check("pérdida simultánea de zonas",Pulse.assess(pair).result==nil)
        var many=source
        for i in stride(from:20,to:300,by:16) {many[i].mask=6}
        check("límite acumulado",Pulse.bridging(many)[20].mask==6)
        let long=(0...540).map{ i -> Frame in
            let t=Double(i)/30
            let beat=sin(t*Double.pi*73/30)
            let c=RGB(158,112,83)+RGB(0.048,0.28,0.022)*beat
            return Frame(time:t,colors:[c,c,c],background:nil)
        }
        func integrate(_ frames:[Frame]) -> Reading? {
            Pulse.integrate(frames,recent:Pulse.uniform(Array(frames.suffix(361))))
        }
        let extended=integrate(long)
        check("señal larga",extended?.bpm==73 && extended?.extended==true && extended?.needsConfirmation==true)
        check("historial corto",integrate(Array(long.dropFirst(30)))==nil)
        check("corte en el historial",integrate(long.filter{$0.time<3 || $0.time>3.25})==nil)
        var lost=long, shifted=long, lamp=long, moved=long
        for i in 331...540 {
            let t=long[i].time
            let beat=sin(t*Double.pi*101/30)
            let c=RGB(158,112,83)+RGB(0.048,0.28,0.022)*beat
            lost[i].colors=Array(repeating:RGB(158,112,83),count:3)
            shifted[i].colors=Array(repeating:c,count:3)
        }
        for i in long.indices {
            lamp[i].background=long[i].colors[0]
            moved[i].position=SIMD4(0.5+0.03*sin(long[i].time*Double.pi*73/30),0.4,-0.5,0)
        }
        check("sin señal reciente",integrate(lost)==nil)
        check("otro ritmo reciente",integrate(shifted)==nil)
        check("fondo periódico largo",integrate(lamp)==nil)
        check("balanceo largo",integrate(moved)==nil)
        let tail=Array(long.suffix(361))
        let resumption=Pulse.assess(tail,tracking:true,recovering:true)
        check("señal confirmada en tres zonas",resumption.result?.resumed==true && resumption.result?.bpm==73)
        check("sin adelantar la primera lectura",Pulse.assess(tail).result?.resumed==false)
        check("sin adelantar tras un reinicio",Pulse.assess(Array(tail.suffix(210)),tracking:true,recovering:true).result==nil)
        let pairOnly=tail.map { f -> Frame in var x=f;x.mask=3;return x }
        check("sin recuperación rápida con dos regiones",Pulse.assess(pairOnly,tracking:true,recovering:true).result?.resumed==false)
        for series in [lamp,moved,lost] {
            check("rechazo durante la recuperación",Pulse.assess(Array(series.suffix(361)),tracking:true,recovering:true).result==nil)
        }
        print("Pruebas de señal sintética correctas: \(passed). Fallos: \(failed).")
        if failed != 0 { exit(1) }
    }
}

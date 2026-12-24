import Foundation
import CoreVideo

// El generador dibuja vídeo de prueba sin datos personales. El detector recibe
// la caja con un pequeño error para aislar el seguimiento y el cálculo de señal.
@main struct MotionTests {
    enum Scene: String, CaseIterable {
        case quiet, slide, tilt, nearFar, glare, singleShadow, turns, spike, movementOnly, rhythmConflict, stationaryNoise
        var bpm: Double {
            switch self {
            case .movementOnly,.stationaryNoise: return 0
            case .rhythmConflict: return 84
            case .slide: return 75
            case .tilt: return 97
            case .nearFar: return 112
            case .glare: return 69
            case .turns: return 92
            default: return 81
            }
        }
        var reject:Bool { self == .movementOnly || self == .rhythmConflict || self == .stationaryNoise }
    }
    enum Trial:String, CaseIterable {
        case clear, weak, veryWeak, nearby, slide, motionOnly, noise, same, increase, decrease, ramp
        var scene:Scene {
            switch self {
            case .slide: return .slide
            case .motionOnly: return .movementOnly
            case .noise: return .stationaryNoise
            default: return .quiet
            }
        }
        var expected:Int {
            switch self {
            case .motionOnly,.noise,.same: return 0
            case .increase: return 99
            case .decrease: return 63
            default: return 81
            }
        }
        var repeats:Int { self == .increase || self == .decrease || self == .ramp ? 1:12 }
    }

    // Los intervalos se solapan y se consideran ocasiones de lectura,
    // no ensayos clínicos independientes. La semilla solo cambia el ruido.
    static func compare(_ pixel:CVPixelBuffer) {
        var passed=0, failed=0
        for trial in Trial.allCases {
            var valid=0,other=0,delay:Double?,sequence=[Int]()
            for seed in 0..<trial.repeats {
                let scan=Acquisition()
                var prior:Double?
                for i in 0..<(24*34) {
                    let t=Double(i)/24
                    let noiseSeed=trial.repeats==1 ? 0 : seed+1
                    let f=render(pixel,trial.scene,t,trial:trial,seed:noiseSeed)
                    let snap=scan.ingest(pixel,time:t,detect:{_ in [f]})
                    guard let at=snap.readingAt,at != prior,let r=snap.reading else{continue}
                    prior=at
                    if trial.repeats==1 {
                        sequence.append(r.bpm)
                        if t>=20, abs(r.bpm-trial.expected)<=1, delay==nil {delay=t-20}
                    } else if trial.expected>0 && abs(r.bpm-trial.expected)<=3 {
                        valid+=1
                    } else {other+=1}
                }
            }
            let success:Bool
            if trial.repeats>1 {
                let minimum=trial == .weak ? 222 : trial == .veryWeak ? 70 : trial.expected==0 ? 0:245
                success=valid>=minimum && other==0
                print(trial.rawValue, "en margen",valid,"fuera de margen",other,"sin dato",252-valid-other)
            } else if trial == .ramp {
                success=sequence.count>=19 && abs((sequence.last ?? 0)-99)<=4
                print(trial.rawValue,sequence)
            } else {
                success=(delay ?? 99)<7 && sequence.count>=18 &&
                    sequence.suffix(4).allSatisfy{ abs($0-trial.expected)<=1 }
                print(trial.rawValue,"retardo (s)",delay ?? -1,sequence)
            }
            if success {passed+=1} else {failed+=1}
        }
        print("Pruebas adaptativas correctas: \(passed). Fallos: \(failed).")
        if failed>0 {exit(1)}
    }
    static let w=384,h=240
    static func render(_ p:CVPixelBuffer,_ mode:Scene,_ t:Double,trial:Trial? = nil,seed:Int = 0) -> Face {
        let q=t*2*Double.pi
        var dx=0.0,dy=0.0,scale=1.0,roll=0.0,yaw=0.0, falseWave=0.0
        switch mode {
        case .slide: dx=0.16*sin(q*0.39)
        case .tilt: dy=0.12*sin(q*0.37);roll=0.13*sin(q*0.25)
        case .nearFar: scale=1+0.12*sin(q*0.28)
        case .glare,.singleShadow: dx=0.054*sin(q*0.25)
        case .turns: dx=0.165*sin(q*0.29);dy=0.05*cos(q*0.19);yaw=0.26*sin(q*0.19)
        case .spike: dx=(t>=16 && t<25) ? 0.102:0
        case .movementOnly,.rhythmConflict:
            // Oscilación de color sincronizada con la cabeza, sin pulso distinguible.
            falseWave=sin(q*1.4)
            dx=0.04*falseWave
        default: break
        }
        if trial == .nearby {dx=0.022*sin(q*1.40)}
        if trial == .same {dx=0.022*sin(q*1.35)}
        let fw=110*scale,fh=130*scale,x0=Double(w)*0.5+110*dx,y0=106+130*dy
        let box=CGRect(x:(x0-fw/2+0.32*sin(q*1.7))/Double(w),y:(y0-fh/2+0.27*cos(q*2.7))/Double(h),width:fw/Double(w),height:fh/Double(h))
        let person=Face(box:box,roll:roll,yaw:yaw,eyes:CGPoint(x:0.5+0.17*yaw,y:0.38))
        CVPixelBufferLockBaseAddress(p,[])
        defer {CVPixelBufferUnlockBaseAddress(p,[])}
        let ptr=CVPixelBufferGetBaseAddress(p)!.assumingMemoryBound(to:UInt8.self)
        let row=CVPixelBufferGetBytesPerRow(p)
        memset(ptr,104,h*row)
        let strength=trial == .weak ? 0.18 : trial == .veryWeak ? 0.12 : 1.0
        var phase=q*mode.bpm/60
        if let trial {
            var cycles=(mode.bpm==0 ? 0:81.0)*t/60
            if trial == .increase {cycles += max(0,t-20)*18/60}
            if trial == .decrease {cycles -= max(0,t-20)*18/60}
            if trial == .ramp {cycles += pow(max(0,t-15),2)*0.5/60}
            phase=cycles*Double.pi*2
        }
        let signal=strength*(sin(phase)+0.12*sin(2*phase))
        let ca=cos(roll),sa=sin(roll)
        let spot=3.0*sin(q*1.91)
        var rng=UInt32(t*9679+67) &+ (UInt32(seed) &* 928238741)
        let lamp=1+0.028*sin(q*0.14)
        for y in max(0,Int(y0-0.60*fh))..<min(h,Int(y0+0.60*fh)) {
            for x in max(0,Int(x0-0.58*fw))..<min(w,Int(x0+0.58*fw)) {
                let X=((Double(x)-x0)*ca+(Double(y)-y0)*sa)/fw
                let Y=(-(Double(x)-x0)*sa+(Double(y)-y0)*ca)/fh
                guard X*X+Y*Y<0.233 else{continue}
                let u=X-yaw*0.17
                let shade=lamp*(1-0.14*X-0.17*Y+0.06*dx)
                var g=(119+0.34*signal+0.85*falseWave)*shade
                var red=(163+0.075*signal)*shade+u*1.4
                var b=(93+0.04*signal)*shade+Y*1.1
                if abs(abs(u)-0.203)<0.091 && abs(Y+0.113)<0.042 {g=52;red=69;b=45}
                if Y>0.21 && abs(u)<0.18 {g=72;red=146;b=54}
                if mode == .glare && u>0.085 && Y>0 { g+=spot }
                if mode == .singleShadow && u < -0.07 && Y>0 {g-=8+spot}
                rng=1664525 &* rng &+ 1013904223
                let k=y*row+4*x
                let noise=(mode == .stationaryNoise || strength<1 ? 8.0:1.55)
                ptr[k]=UInt8(b+(Double(rng & 255)/255-0.5)*noise)
                ptr[k+1]=UInt8(g+(Double((rng>>8) & 255)/255-0.5)*noise)
                ptr[k+2]=UInt8(red+(Double((rng>>16) & 255)/255-0.5)*noise)
                ptr[k+3]=255
            }
        }
        return person
    }
    static func main() {
        var buffer:CVPixelBuffer?
        precondition(CVPixelBufferCreate(nil,w,h,kCVPixelFormatType_32BGRA,nil,&buffer)==kCVReturnSuccess)
        let pixel=buffer!
        if CommandLine.arguments.contains("--adaptive") {compare(pixel);return}
        var passed=0,failed=0
        for scene in Scene.allCases {
            let a=Acquisition()
            var correct=0,wrong=0
            var latest:Double?
            var readings=[Int]()
            for i in 0..<(24*34) {
                let t=Double(i)/24
                let f=render(pixel,scene,t)
                let snap=a.ingest(pixel,time:t,detect:{_ in [f]})
                if let at=snap.readingAt,at != latest,let r=snap.reading {
                    latest=at
                    readings.append(r.bpm)
                    if abs(Double(r.bpm)-scene.bpm)<=3 && !scene.reject {correct+=1} else {wrong+=1}
                }
            }
            print(scene.rawValue, "objetivo", Int(scene.bpm), "aciertos",correct,"otras",wrong,"rango",readings.min() ?? 0,readings.max() ?? 0)
            let enough=scene.reject || correct>=16
            if enough && wrong==0 {passed+=1} else {failed+=1}
        }
        print("Pruebas de movimiento correctas: \(passed). Fallos: \(failed).")
        if failed>0 {exit(1)}
    }
}

import Foundation
import CoreVideo

// Una sesión empieza siempre con señal. Después se introducen perturbaciones
// sin mover el objetivo de referencia, o se corta la señal en los controles.
@main struct ContinuityTests {
    enum Event:String, CaseIterable {
        case clear, flash, exposure, tint, transient, noisyGap, interruption, pause, weakInterval, dropout, lowContrast, faint, missing, sustained, lost, noise, flat, light, swing, different
    }
    static let face=Face(box:CGRect(x:0.36,y:0.17,width:0.28,height:0.59))
    static func render(_ p:CVPixelBuffer,_ event:Event,_ i:Int,_ rate:Int,_ bpm:Int,_ seed:UInt32) -> (Face,Bool) {
        let t=Double(i)/Double(rate)
        let active=t>=18
        let hit=active && (i-18*rate)%(8*rate)<2
        let phase=t*Double.pi*Double(bpm)/30
        let move=event == .swing && active ? 0.016*sin(phase):0
        let f=face.translated(move,0)
        let pulse=sin(phase)+0.13*sin(phase*2+0.12)
        let burst=hit && (event == .flash || event == .exposure || event == .tint)
        let blind=active && (event == .lost || (event == .missing && t<18.12))
        let dim=active && event == .sustained && t<19
        let muted=active && (event == .flat || event == .noise || (event == .pause && t<25))
        let side=event == .light && active ? Int32(115+18*pulse):105
        CVPixelBufferLockBaseAddress(p,[])
        defer {CVPixelBufferUnlockBaseAddress(p,[])}
        let ptr=CVPixelBufferGetBaseAddress(p)!.assumingMemoryBound(to:UInt8.self)
        let row=CVPixelBufferGetBytesPerRow(p)
        memset(ptr,side,row*240)
        var rng=seed &+ (UInt32(i) &* 4047081839)
        func noise()->Double {
            rng=rng &* 1664525 &+ 1013904223
            return Double(rng>>8)/16777216.0-0.5
        }
        let lamp=(burst && event == .exposure ? 1.26:1.0)*(1.0+0.017*sin(1.13*t))
        for (k,z) in f.zones.enumerated() {
            let wave=active && event == .different ? sin(t*Double.pi*Double(54+30*k)/30):pulse
            let factor=event == .faint && active ? 0.09 : event == .lowContrast && active ? 0.16:1.0
            let v=muted ? 0:factor*wave
            let n=event == .lowContrast || event == .noise || event == .faint ? 0.36:0.045
            var rgb=RGB(155+0.043*v,120+0.33*v,90+0.029*v)*lamp
            rgb+=RGB(noise(),noise(),noise())*n
            if event == .noisyGap && t>=18 && t<20.5 {
                rgb+=RGB(noise()*2.9,noise()*2.7,noise()*3.2)
            }
            if (event == .interruption && t>=18 && t<21.5) || (event == .weakInterval && t>=18 && t<25) {
                rgb=RGB(155,120,90)*lamp+RGB(noise()*3.8,noise()*3.3,noise()*4.1)
            }
            if burst && event == .tint {rgb+=RGB(5,-2,3)}
            // Un cambio de color suave y breve de 0,6 s interrumpe el
            // ritmo en las tres regiones sin saturar la cámara.
            if event == .transient && t>=18 && t<18.6 {
                rgb+=RGB(1.0,-1.7,1.3)*sin((t-18)*Double.pi/0.6)
            }
            let x0=Int(400*z.minX)-4,x1=Int(400*z.maxX)+4
            let y0=Int(240*z.minY)-3,y1=Int(240*z.maxY)+3
            for y in y0...y1 {for x in x0...x1 {
                let j=y*row+4*x
                if dim || burst && event == .flash {
                    let value:UInt8=dim ? 4:255
                    ptr[j]=value;ptr[j+1]=value;ptr[j+2]=value
                } else {
                    ptr[j]=UInt8(rgb.z+noise()*3)
                    ptr[j+1]=UInt8(rgb.y+noise()*3)
                    ptr[j+2]=UInt8(rgb.x+noise()*3)
                }
                ptr[j+3]=255
            }}
        }
        return (f,blind)
    }
    static func main() {
        var p:CVPixelBuffer?
        precondition(CVPixelBufferCreate(nil,400,240,kCVPixelFormatType_32BGRA,nil,&p)==kCVReturnSuccess)
        var passed=0, failed=0
        for event in Event.allCases {
            if let only=CommandLine.arguments.last,only.hasPrefix("events="),!only.contains(event.rawValue) {continue}
            var slots=0,good=0,other=0,stale=0,resets=0,initial=0,maxMiss=0
            var reasons=[String:Int]()
            for (fps,bpm,seed) in [(24,64,UInt32(3719)),(30,83,UInt32(919)),(25,109,UInt32(5641))] {
                let scan=Acquisition()
                var prior:Double?, consecutive=0
                var started=false,tracking=true,lit=false
                for i in 0..<(fps*42) {
                    let t=Double(i)/Double(fps)
                    if event == .dropout && t>=18 && (i-18*fps)%(8*fps)<2 {continue}
                    let (f,blind)=render(p!,event,i,fps,bpm,seed)
                    let s=scan.ingest(p!,time:t,detect:{_ in blind ? []:[f]})
                    if s.beatLevel>0 {
                        if !s.face || !s.light || s.reading==nil || s.choosingFace { stale+=1 }
                        lit=true
                    }
                    if t>=18 {
                        if tracking && s.progress<0.01 {resets+=1}
                        tracking=s.progress>=1
                        if (!s.face || !s.light) && s.reading != nil {stale+=1}
                        if i%fps==fps-1 {
                            slots+=1
                            if let r=s.reading, let stamp=s.readingAt,stamp != prior && t-stamp<=1.05 {
                                if CommandLine.arguments.contains("--detail")  {
                                    print("detail",event.rawValue,fps,Int(t),r.bpm,r.mask,r.recent,r.overlap,r.contrast,r.extended)
                                }
                                prior=stamp;consecutive=0
                                if abs(r.bpm-bpm)<=3 {good+=1} else {other+=1}
                            } else {consecutive+=1; maxMiss=max(maxMiss,consecutive);reasons[s.title,default:0]+=1}
                        }
                        if t>=30 && [.lost,.flat,.light,.swing,.different,.noise].contains(event) && s.reading != nil {stale+=1}
                    } else if let r=s.reading,abs(r.bpm-bpm)<=2 {started=true}
                }
                if started && lit {initial+=1}
            }
            var ok=initial==3 && stale==0
            switch event {
            case .lost,.flat,.light,.swing,.different,.noise: break
            case .pause,.weakInterval:ok=ok && other==0 && maxMiss<=11 && good>=33
            case .interruption:ok=ok && other==0 && maxMiss<=8
            case .noisyGap:ok=ok && other==0 && maxMiss<=7
            case .transient:ok=ok && other==0 && maxMiss<=4
            case .sustained:ok=ok && resets>=3 && good>=21 && other==0
            case .faint:ok=ok && other==0 && good>=9
            case .lowContrast:ok=ok && other==0 && good>=18
            default:ok=ok && good>=63 && other==0 && maxMiss<=2
            }
            print(event.rawValue,good,"/",slots,"otras",other,"reinicios",resets,"hueco",maxMiss,"indebidas",stale,ok ? "OK":"FALLO",reasons)
            if ok {passed+=1} else {failed+=1}
        }
        print("Pruebas de continuidad correctas: \(passed). Fallos: \(failed).")
        if failed>0 {exit(1)}
    }
}

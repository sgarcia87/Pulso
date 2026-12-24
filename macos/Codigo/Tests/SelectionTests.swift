import Foundation
import CoreVideo

@main struct SelectionTests {
    static func main() {
        var passed=0, failed=0
        func check(_ ok:Bool,_ what:String) {
            if ok {passed+=1} else {failed+=1;print("FALLO",what)}
        }
        let a=Face(box:CGRect(x:0.105,y:0.14,width:0.20,height:0.55))
        let b=Face(box:CGRect(x:0.665,y:0.16,width:0.23,height:0.56))
        let c=Face(box:CGRect(x:0.414,y:0.20,width:0.15,height:0.39))
        let nearA=a.translated(0.018,0.008)
        var group=FaceSelection()
        check(group.update([a,b],at:0)==nil && group.choosing,"elección obligatoria")
        let ticketA=group.options.first{$0.box==a.box}!
        let ticketB=group.options.first{$0.box==b.box}!
        let visible=ticketA.displayed(width:600,height:300)
        check(abs(visible.midX-477)<0.001 && abs(visible.midY-124.5)<0.001,"coordenadas reflejadas")
        check(group.update([b,a],at:0.11)==nil && group.choose(ticketA),"clic con detecciones reordenadas")
        check(group.update([c,nearA,b],at:0.19)?.box==nearA.box && group.selected==ticketA.id,"nuevo rostro más centrado")
        check(group.update([a],at:0.26)?.box==a.box && !group.choosing,"se van los acompañantes")
        check(!group.choose(ticketB),"clic obsoleto")
        check(group.update([a,b],at:0.34)?.box==a.box,"regresa el acompañante")
        check(!group.choose(ticketB),"evitar reutilizar identificadores")
        check(group.update([b],at:0.44)==nil,"no asignar cara restante")
        check(group.update([b],at:0.68)==nil && group.choosing,"exigir confirmación al perder a la persona")
        check(group.update([b],at:1.70)==nil && group.choosing,"no cambiar tras la espera")
        check(group.choose(group.options[0]) && group.update([a,b],at:1.8)?.box==b.box,"elección explícita tras pérdida")
        check(group.update([b,b.translated(-0.02,0)],at:1.9)==nil && group.choosing,"pausa en cruce")
        check(!group.choose(group.options[0]),"no permitir elección ambigua")
        check(group.update([a,b],at:2.0)==nil && group.choosing,"no adivinar tras cruce")
        var boot=FaceSelection()
        check(boot.update([a],at:0)?.box==a.box,"automático si hay una cara")
        check(boot.update([a,b],at:0.2)==nil && boot.choosing,"grupo detectado en dos imágenes al arrancar")
        check(boot.update([b],at:0.4)==nil,"sin elección automática tras ver un grupo")
        var auto=FaceSelection()
        _=auto.update([a],at:0)
        _=auto.update([a],at:0.20)
        let id=auto.selected
        check(auto.update([b,a],at:0.51)?.box==a.box && id==auto.selected,"segunda persona tras inicio")
        check(auto.update([b],at:0.61)==nil && auto.update([b,a],at:0.70)?.box==a.box,"fallo breve en grupo")
        auto.interrupt()
        check(auto.update([b,a],at:2.0)==nil && auto.choosing,"corte de cámara en grupo")
        check(!Breathing.belongs(CGRect(x:0.68,y:0.72,width:0.18,height:0.21),to:a.box,excluding:[b.box]),"excluir ropa de otra persona")
        check(Breathing.belongs(CGRect(x:0.10,y:0.72,width:0.18,height:0.21),to:a.box,excluding:[b.box]),"conservar ropa elegida")

        // Dos señales de color independientes. A está a la derecha del visor.
        let w=480,h=270
        var px:CVPixelBuffer?
        precondition(CVPixelBufferCreate(nil,w,h,kCVPixelFormatType_32BGRA,nil,&px)==kCVReturnSuccess)
        let pixel=px!
        func paint(_ t:Double) {
            CVPixelBufferLockBaseAddress(pixel,[])
            defer{CVPixelBufferUnlockBaseAddress(pixel,[])}
            let data=CVPixelBufferGetBaseAddress(pixel)!.assumingMemoryBound(to:UInt8.self)
            let row=CVPixelBufferGetBytesPerRow(pixel)
            memset(data,115,h*row)
            for (f,bpm) in [(a,72.0),(b,108.0)] {
                let v=sin(t*2*Double.pi*bpm/60)*0.46
                let box=f.box
                for y in Int(box.minY*Double(h))..<Int(box.maxY*Double(h)) {
                    for x in Int(box.minX*Double(w))..<Int(box.maxX*Double(w)) {
                        let j=y*row+4*x
                        data[j]=92;data[j+1]=UInt8(120.0+v+Double((x*31+y*59)%101)/101.0)
                        data[j+2]=168;data[j+3]=255
                    }
                }
            }
        }
        func feed(_ scan:Acquisition,_ i:Int,_ faces:[Face])->Snapshot {
            let time=Double(i)/24
            paint(time)
            return scan.ingest(pixel,time:time,detect:{ _ in i%3==0 ? Array(faces.reversed()):faces })
        }
        let scan=Acquisition()
        var snap=Snapshot()
        for j in 0...48 {snap=feed(scan,j,[b,a])}
        check(snap.choosingFace && snap.options.count==2 && !snap.face && scan.retainedFrames==0,"esperar clic sin medir")
        let chosen=snap.options.first{$0.box==a.box}!
        check(scan.chooseFace(chosen),"elegir A")
        var wrong=0,valid=0,dropped=0
        for j in 49...874 {
            let group=[a,b]+(j>485 && j<749 ? [c]:[])
            snap=feed(scan,j,group)
            if let value=snap.reading?.bpm {
                if value==72 {valid+=1} else {wrong+=1}
            }
            if j>420 && (snap.reading==nil || snap.selectedID != chosen.id) {dropped+=1}
        }
        check(valid>450 && wrong==0 && dropped==0,"72 ppm sin cortes al entrar y salir C")
        check(snap.variability != nil && snap.selectionRun==1 && snap.variationSeconds>=29.9,"mantener PRV y sesión")
        scan.chooseBreathArea(CGPoint(x:0.20,y:0.82))
        let other=snap.options.first{$0.box==b.box}!
        check(scan.chooseFace(other),"cambio de A a B")
        snap=feed(scan,875,[a,b])
        check(snap.selectionRun==2 && snap.reading==nil && snap.variability==nil && snap.trace.isEmpty &&
              !snap.breath.manual && snap.elapsed==0 && scan.retainedFrames==0,"reinicio completo al cambiar")
        for j in 876...1340 {snap=feed(scan,j,[a,b])}
        check(snap.reading?.bpm==108 && snap.selectedID==other.id,"108 ppm del segundo rostro")
        for j in 1341...1370 {snap=feed(scan,j,[a])}
        check(snap.choosingFace && snap.reading==nil && snap.breath.rpm==nil && scan.retainedFrames==0,"B sale y A sigue sin seleccionarse")
        let solo=Acquisition()
        var kept=true
        for j in 0...572 {
            snap=feed(solo,j,j<400 ? [a]:[a,b])
            if j>=395 && (snap.reading?.bpm != 72 || snap.choosingFace || snap.progress<1) {kept=false}
        }
        check(kept && snap.options.count==2,"inicio individual y entrada posterior de otra persona")
        print("Pruebas de selección correctas: \(passed). Fallos: \(failed).")
        if failed>0 {exit(1)}
    }
}

import Foundation

enum PulseVariation {
    // PRV óptica. Los máximos se interpolan en la señal POS, no en la serie de ppm.
    static func rmssd(trace:[Double], hz:Double, bpm:Int) -> Double? {
        guard trace.count>=Int(hz*20), hz>0, bpm>0 else { return nil }
        let amp=Pulse.rms(trace)
        guard amp>0.00006 else { return nil }
        let period=60.0/Double(bpm)
        var peaks:[(t:Double,v:Double)] = []
        for i in 1..<(trace.count-1) {
            let a=trace[i-1], b=trace[i], c=trace[i+1]
            guard b>0.24*amp, b>=a, b>c else {continue}
            let delta = 0.5*(a-c)/(a-2*b+c)
            let t = (Double(i)+delta)/hz
            if let p=peaks.last, t-p.t < period*0.60 {
                if b>p.v { peaks[peaks.count-1]=(t,b) }
            } else { peaks.append((t,b)) }
        }
        let intervals = zip(peaks,peaks.dropFirst()).map { $1.t-$0.t }
        let expected = Double(trace.count)/hz/period
        guard intervals.count >= 16, abs(Double(peaks.count)-expected)<max(2,expected*0.12) else {return nil}
        var square=0.0, count=0
        for (u,v) in zip(intervals,intervals.dropFirst()) {
            guard min(u,v)>period*0.68, max(u,v)<period*1.32,
                  abs(u-v)<0.26*period else { continue }
            square += (u-v)*(u-v); count+=1
        }
        guard count>=14, Double(count)>=0.84*Double(intervals.count-1) else { return nil }
        return sqrt(square/Double(count))*1000
    }
    static func estimate(_ frames:[Frame], bpm:Int, mask:UInt8=7) -> Int? {
        guard let l=frames.last,let f=frames.first, l.time-f.time >= 29.95,
              Double(frames.count-1)/(l.time-f.time)>=19.9,
              zip(frames,frames.dropFirst()).allSatisfy({ $1.time-$0.time < 0.115 && $1.time>$0.time }) else { return nil }
        let usable=frames.reduce(mask){$0 & $1.mask}
        guard usable.nonzeroBitCount>=2 else{return nil}
        let data=Pulse.uniform(frames)
        guard !Pulse.motionConflict(data,bpm:bpm) else{return nil}
        func measure(_ values:[RGB]) -> Double? {
            let trace=Pulse.filtered(Pulse.pos(values))
            let p=Pulse.peak(trace)
            guard abs(p.bpm-bpm)<=5, p.fraction>0.23, p.advantage>1.5 else { return nil }
            return rmssd(trace:trace,hz:Pulse.rate,bpm:bpm)
        }
        guard let value=measure(data.map {Pulse.composite($0.colors,mask:usable)}) else {return nil}
        let local = (0...2).filter{usable & (1<<$0) != 0}.compactMap { k in measure(data.map { $0.colors[k] }) }
        guard local.filter({ abs($0-value)<=max(14,0.40*value) }).count>=2 else {return nil}
        return Int(value.rounded())
    }
}

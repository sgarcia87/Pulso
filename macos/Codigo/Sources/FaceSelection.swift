import Foundation

// Identificadores efímeros para el vídeo actual. Solo se conserva geometría.
struct FaceOption: Identifiable {
    let id: Int
    let box: CGRect
    let blocked: Bool
    func displayed(width:CGFloat,height:CGFloat) -> CGRect {
        CGRect(x:(1-box.maxX)*width,y:box.minY*height,width:box.width*width,height:box.height*height)
    }
}

struct FaceSelection {
    private struct Track {
        let id:Int
        let face:Face
        let at:Double
        var velocity=CGPoint.zero
        func cost(_ next:Face, at time:Double) -> Double {
            let b=face.box,c=next.box
            let dt=min(0.13,max(0,time-at))
            let dx=(c.midX-b.midX-velocity.x*dt)/b.width
            let dy=(c.midY-b.midY-velocity.y*dt)/b.height
            let scale=max(abs(log(c.width/b.width)),abs(log(c.height/b.height)))
            guard scale<0.29 else{return .infinity}
            return hypot(dx,dy)+0.48*scale
        }
        func moved(_ next:Face,at time:Double) -> Track {
            let dt=time-at
            var t=Track(id:id,face:next,at:time)
            if dt>0,dt<0.24 {
                let b=face.box,c=next.box
                let vx=0.65*(c.midX-b.midX)/dt+0.35*velocity.x
                let vy=0.65*(c.midY-b.midY)/dt+0.35*velocity.y
                t.velocity=CGPoint(x:max(-b.width,min(b.width,vx)),y:max(-b.height,min(b.height,vy)))
            }
            return t
        }
    }
    private var tracks=[Track]()
    private var lastTarget:Track?
    private var nextID=0
    private var auto=true
    private var firstSeen:Double?
    private var missedAt:Double?
    private(set) var grouped=false
    private(set) var options=[FaceOption]()
    var selected:Int? { lastTarget?.id }
    var choosing:Bool { !auto && selected==nil }
    var others:[CGRect] { options.filter{$0.id != selected}.map(\.box) }

    mutating func interrupt() {
        tracks=[]; options=[]; missedAt=nil
        if grouped {lastTarget=nil;auto=false}
    }
    // El clic se vincula a una trayectoria, nunca a un índice del detector.
    mutating func choose(_ ticket:FaceOption) -> Bool {
        guard !ticket.blocked, ticket.id != selected,
              let option=options.first(where:{$0.id==ticket.id}), !option.blocked,
              let track=tracks.first(where:{$0.id==ticket.id}),
              option.box.intersects(ticket.box) else{return false}
        lastTarget=track; missedAt=nil; auto=false; grouped=true
        return true
    }
    private static func overlaps(_ a:CGRect,_ b:CGRect) -> Bool {
        let intersection=a.intersection(b)
        return !intersection.isNull && intersection.width*intersection.height >
            0.18*min(a.width*a.height,b.width*b.height)
    }
    mutating func update(_ detected:[Face],at time:Double) -> Face? {
        let faces=detected.filter{ $0.box.width>0 && $0.box.height>0 }
            .sorted{ $0.box.midX > $1.box.midX }
        if faces.count>1 {
            grouped=true
            // El detector puede necesitar varias imágenes para localizar al grupo.
            if auto && time-(firstSeen ?? time)<0.40 {lastTarget=nil}
            auto=false
        }
        if let prior=lastTarget {
            let gap=time-prior.at
            if gap<0 || gap>(grouped ? 0.35:3.8) {
                lastTarget=nil; auto=false; missedAt=nil
            }
        }
        var previous=tracks
        if let locked=lastTarget,!previous.contains(where:{$0.id==locked.id}) {previous.append(locked)}
        let costs=previous.map{ old in faces.map{ old.cost($0,at:time) } }
        var newTracks=[Track]()
        var blocked=[Bool]()
        for (i,f) in faces.enumerated() {
            let overlap=faces.indices.contains{ j in i != j && Self.overlaps(f.box,faces[j].box) }
            let ranked=previous.indices.sorted{costs[$0][i]<costs[$1][i]}
            var match:Track?
            if !overlap, let k=ranked.first {
                let cost=costs[k][i]
                let limit=time-previous[k].at>0.35 ? 0.14:0.31
                let distinct=ranked.count==1 || costs[ranked[1]][i]>cost+0.12
                let unique=faces.indices.allSatisfy{ $0==i || costs[k][$0]>cost+0.12 }
                if cost<limit && distinct && unique {match=previous[k].moved(f,at:time)}
            }
            if match==nil {nextID+=1;match=Track(id:nextID,face:f,at:time)}
            newTracks.append(match!)
            blocked.append(overlap)
        }
        tracks=newTracks
        options=tracks.enumerated().map { FaceOption(id:$1.id,box:$1.face.box,blocked:blocked[$0]) }
        if auto && lastTarget==nil, let first=tracks.first, first.face.fits {
            firstSeen=time; lastTarget=first
        }
        guard let locked=lastTarget else {return nil}
        if let same=tracks.first(where:{$0.id==locked.id}) {
            missedAt=nil;lastTarget=same
            return same.face
        }
        if missedAt==nil {missedAt=time}
        // Un cruce o la aparición de otra cara en una trayectoria dudosa
        // requieren confirmación. No se asigna la cara que quede por descarte.
        let conflict=options.contains{ $0.blocked && $0.box.intersects(locked.face.box) }
        if conflict || (!faces.isEmpty && time-(missedAt ?? time)>=0.18) {
            lastTarget=nil;auto=false;missedAt=nil
        }
        return nil
    }
}

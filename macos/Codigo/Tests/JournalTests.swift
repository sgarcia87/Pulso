import Foundation
@main struct JournalTests {
    static func main() {
        var count=0
        func check(_ pass:Bool) {
            if !pass { fatalError("Control de sesión \(count+1)") }
            count += 1
        }
        var j = Journal()
        let date = Date(timeIntervalSince1970:0)
        func add(_ t:Int,_ b:Int) {
            j.add(Reading(bpm:b,fps:30,agreement:3),at:Double(t),date:date.addingTimeInterval(Double(t)))
        }
        j.begin()
        check(j.mean==nil && j.latest==nil)
        for t in 0...10 { add(t,t+70) }
        check(j.change==10)
        check(j.mean==75 && j.minimum==70 && j.maximum==80)
        add(10,95)
        check(j.count==11 && j.latest?.value.bpm==80)
        add(5,90)
        check(j.rows.count==11)
        add(18,72)
        check(j.change==nil)
        check(!j.rows[11].continuous(after:j.rows[10]))
        for t in 19...100 { add(t,125-t/2) }
        check(j.change == -5)
        check(j.recent(until:100).count==61)
        check(j.recent(until:161).isEmpty)
        let n = j.rows.count
        j.begin()
        check(j.latest==nil && j.count==0 && j.minimum==nil && j.maximum==nil)
        check(j.recent(until:15).isEmpty)
        add(15,77)
        check(j.rows.count==n+1 && j.latest?.run==2 && j.mean==77)
        check(j.csv().contains("2;1970-01-01T00:00:15.000Z;15.00;77;30.00;3"))
        check(j.csv().split(whereSeparator:{$0.isNewline}).allSatisfy{$0.split(separator:";").count==6})
        check(clockText(3662)=="1:01:02" && clockText(32)=="00:32")
        print("Pruebas de registro y exportación correctas: \(count). Fallos: 0.")
    }
}

import Foundation

struct Point: Identifiable {
    let run: Int
    let time: Double
    let date: Date
    let value: Reading
    var id: String { "\(run):\(time)" }
    func continuous(after other: Point) -> Bool {
        run == other.run && time>other.time && time-other.time<1.6
    }
}
struct Journal {
    private(set) var rows: [Point] = []
    private(set) var run = 0
    private(set) var count = 0
    private(set) var minimum: Int?
    private(set) var maximum: Int?
    private var sum = 0
    var mean: Int? { count == 0 ? nil : Int((Double(sum)/Double(count)).rounded()) }
    var latest: Point? { rows.last?.run == run ? rows.last : nil }
    var change: Int? {
        guard count >= 11, let p=latest else { return nil }
        let window = rows.suffix(11)
        guard let first=window.first, abs(p.time-first.time-10) < 0.55,
              zip(window,window.dropFirst()).allSatisfy({ $1.continuous(after:$0) }) else { return nil }
        return p.value.bpm-first.value.bpm
    }
    func recent(until end: Double) -> [Point] {
        Array(rows.suffix(65).filter { $0.run == run && $0.time >= end-60 && $0.time <= end })
    }
    mutating func begin() {
        run += 1; count = 0; minimum = nil; maximum = nil; sum = 0
    }
    mutating func add(_ r: Reading, at t: Double,date: Date = .now) {
        guard run>0, t.isFinite, t >= 0, t > (latest?.time ?? -1) else { return }
        count += 1; sum += r.bpm
        minimum = min(minimum ?? r.bpm,r.bpm)
        maximum = max(maximum ?? r.bpm,r.bpm)
        rows.append(Point(run:run,time:t,date:date,value:r))
    }
    func csv() -> String {
        let fmt = ISO8601DateFormatter()
        fmt.formatOptions = [.withInternetDateTime,.withFractionalSeconds]
        var result = "sesion;fecha_utc;segundos;pulso_estimado_ppm;fps;zonas_coincidentes\r\n"
        for row in rows {
            func decimal(_ x: Double) -> String { String(format:"%.2f",locale:Locale(identifier:"en_US_POSIX"),x) }
            let line = [String(row.run),fmt.string(from:row.date),decimal(row.time),
                        String(row.value.bpm),decimal(row.value.fps),String(row.value.agreement)]
            result += line.joined(separator:";")+"\r\n"
        }
        return result
    }
}
func clockText(_ value: Double) -> String {
    let s = max(0,Int(value))
    if s>=3600 { return String(format:"%d:%02d:%02d",s/3600,(s/60)%60,s%60) }
    return String(format:"%02d:%02d",s/60,s%60)
}

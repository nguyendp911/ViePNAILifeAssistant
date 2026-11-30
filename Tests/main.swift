import Foundation
let cases: [(Int,Int,Int,LunarDate)] = [
 (10,2,2024,.init(day:1,month:1,year:2024,leap:false)),
 (29,1,2025,.init(day:1,month:1,year:2025,leap:false)),
 (17,2,2026,.init(day:1,month:1,year:2026,leap:false)),
 (6,2,2027,.init(day:1,month:1,year:2027,leap:false)),
 (23,3,2023,.init(day:2,month:2,year:2023,leap:true)),
 (25,7,2025,.init(day:1,month:6,year:2025,leap:true)),
 (6,10,2025,.init(day:15,month:8,year:2025,leap:false)),
 (17,9,2024,.init(day:15,month:8,year:2024,leap:false))]
for (d,m,y,expected) in cases { let actual = LunarCalendar.convert(d,m,y); precondition(actual == expected,"\(d)/\(m)/\(y): \(actual) != \(expected)") }
let c = LunarCalendar.civil
var date = LunarCalendar.date(1901,1,1), count = 0
let end = LunarCalendar.date(2099,12,31)
var prev: LunarDate? = nil
while date <= end {
 let l = LunarCalendar.convert(date)
 precondition((1...30).contains(l.day) && (1...12).contains(l.month), "\(date) \(l)")
 if let p = prev { if l.day != 1 { precondition(l.day == p.day+1 && l.month == p.month && l.year == p.year && l.leap == p.leap, "\(date) \(p) -> \(l)") } else { precondition(p.day == 29 || p.day == 30) } }
 prev = l; count += 1; date = c.date(byAdding:.day,value:1,to:date)!
}
print("PASS: \(cases.count) anchor dates; \(count) consecutive dates (1901–2099), lunar month transitions and valid day ranges.")

let sample = DayInformation(date:LunarCalendar.date(2026,11,30))
precondition(sample.lunarMonthName == "Kỷ Hợi")
precondition(sample.zodiac == "Ngựa")
precondition(sample.termIndex == 16 && sample.nextTerm == "Đại tuyết")
precondition(sample.termInterval.start <= sample.dayStart && sample.termInterval.end > sample.dayStart)
precondition(sample.dayOfYear == 334 && sample.daysInYear == 365)
precondition(sample.lunarMonthLength == 30 || sample.lunarMonthLength == 29)
for year in [1901,2024,2025,2026,2099] {
    for month in 1...12 {
        let info = DayInformation(date:LunarCalendar.date(year,month,15))
        precondition((0..<24).contains(info.termIndex))
        precondition(info.termInterval.start <= info.dayStart && info.termInterval.end > info.dayStart)
        precondition(info.lunar.day <= info.lunarMonthLength)
        for target in [1,15] {
            let next = info.nextLunarDay(target)!
            precondition(next > info.dayStart && LunarCalendar.convert(next).day == target)
        }
    }
}
print("PASS: day information, solar-term boundaries, lunar month and next lunar milestones.")

precondition(SolarTermArticle.all.count == 24)
for y in [1900,1901,2024,2025,2026,2099] {
 let records = SolarTermRecord.year(y)
 precondition(records.count == 24 && Set(records.map(\.index)).count == 24)
 for r in records { precondition(r.start < r.end && LunarCalendar.civil.component(.year,from:r.start) == y) }
}
print("PASS: 24 unique articles and annual solar-term records.")

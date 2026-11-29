import Foundation

struct LunarDate: Equatable, Codable {
    let day: Int, month: Int, year: Int
    let leap: Bool
    var label: String { "\(day)/\(month)\(leap ? " nhuận" : "")" }
}

// Vietnamese lunisolar calendar: astronomical approximation after Hồ Ngọc Đức / Meeus.
// Vietnam civil time is UTC+7; supported UI range 1901–2099.
enum LunarCalendar {
    static let zone = 7.0
    static var civil: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(secondsFromGMT: 25200)!
        c.locale = Locale(identifier: "vi_VN"); c.firstWeekday = 2
        return c
    }
    static let stems = ["Giáp","Ất","Bính","Đinh","Mậu","Kỷ","Canh","Tân","Nhâm","Quý"]
    static let branches = ["Tý","Sửu","Dần","Mão","Thìn","Tỵ","Ngọ","Mùi","Thân","Dậu","Tuất","Hợi"]
    static let terms = ["Xuân phân","Thanh minh","Cốc vũ","Lập hạ","Tiểu mãn","Mang chủng","Hạ chí","Tiểu thử","Đại thử","Lập thu","Xử thử","Bạch lộ","Thu phân","Hàn lộ","Sương giáng","Lập đông","Tiểu tuyết","Đại tuyết","Đông chí","Tiểu hàn","Đại hàn","Lập xuân","Vũ thủy","Kinh trập"]
    static func jd(_ d: Int, _ m: Int, _ y: Int) -> Int {
        let a = (14-m)/12, yy = y+4800-(14-m)/12, mm = m+12*a-3
        return d+(153*mm+2)/5+365*yy+yy/4-yy/100+yy/400-32045
    }
    static func moon(_ k: Int) -> Int {
        let t = Double(k)/1236.85, t2 = t*t, t3 = t2*t, r = Double.pi/180
        var j = 2415020.75933+29.53058868*Double(k)+0.0001178*t2-0.000000155*t3
        j += 0.00033*sin((166.56+132.87*t-0.009173*t2)*r)
        let m = (359.2242+29.10535608*Double(k)-0.0000333*t2-0.00000347*t3)*r
        let mp = (306.0253+385.81691806*Double(k)+0.0107306*t2+0.00001236*t3)*r
        let f = (21.2964+390.67050646*Double(k)-0.0016528*t2-0.00000239*t3)*r
        var c = (0.1734-0.000393*t)*sin(m)+0.0021*sin(2*m)
        c += -0.4068*sin(mp)+0.0161*sin(2*mp)-0.0004*sin(3*mp)
        c += 0.0104*sin(2*f)-0.0051*sin(m+mp)-0.0074*sin(m-mp)
        c += 0.0004*sin(2*f+m)-0.0004*sin(2*f-m)-0.0006*sin(2*f+mp)+0.0010*sin(2*f-mp)+0.0005*sin(2*mp+m)
        let dt: Double
        if t < -11 { dt = 0.001+0.000839*t+0.0002261*t2-0.00000845*t3-0.000000081*t*t3 }
        else { dt = -0.000278+0.000265*t+0.000262*t2 }
        return Int(floor(j+c-dt+0.5+zone/24))
    }
    static func sun(_ j: Double) -> Double {
        let t = (j-2451545.0)/36525, t2 = t*t, r = Double.pi/180
        let m = (357.52910+35999.05030*t-0.0001559*t2-0.00000048*t*t2)*r
        let l0 = 280.46645+36000.76983*t+0.0003032*t2
        let dl = (1.914600-0.004817*t-0.000014*t2)*sin(m)+(0.019993-0.000101*t)*sin(2*m)+0.000290*sin(3*m)
        let l = (l0+dl)*r
        return l-2*Double.pi*floor(l/(2*Double.pi))
    }
    static func sector(_ j: Int) -> Int { Int(floor(sun(Double(j)-0.5-zone/24)/Double.pi*6)) }
    static func month11(_ y: Int) -> Int {
        let k = Int(floor(Double(jd(31,12,y)-2415021)/29.530588853))
        let n = moon(k)
        return sector(n) >= 9 ? moon(k-1) : n
    }
    static func leapOffset(_ a: Int) -> Int {
        let k = Int(floor(0.5+(Double(a)-2415021.076998695)/29.530588853))
        var i = 1, arc = sector(moon(k+1)), last = -1
        repeat { last = arc; i += 1; arc = sector(moon(k+i)) } while arc != last && i < 14
        return i-1
    }
    static func convert(_ d: Int, _ m: Int, _ y: Int) -> LunarDate {
        let j = jd(d,m,y), k = Int(floor((Double(j)-2415021.076998695)/29.530588853))
        var lunation = k
        while moon(lunation+1) <= j { lunation += 1 }
        while moon(lunation) > j { lunation -= 1 }
        let start = moon(lunation)
        var a = month11(y), b = a, ly = y
        if a >= start { a = month11(y-1) } else { ly = y+1; b = month11(y+1) }
        let diff = (start-a)/29
        var lm = diff+11, leap = false
        if b-a > 365 { let offset = leapOffset(a); if diff >= offset { lm = diff+10; leap = diff == offset } }
        if lm > 12 { lm -= 12 }; if lm >= 11 && diff < 4 { ly -= 1 }
        return LunarDate(day: j-start+1, month: lm, year: ly, leap: leap)
    }
    static func convert(_ date: Date) -> LunarDate {
        let x = civil.dateComponents([.day,.month,.year], from: date)
        return convert(x.day!,x.month!,x.year!)
    }
    static func date(_ year: Int, _ month: Int, _ day: Int) -> Date { civil.date(from: DateComponents(year: year,month: month,day: day,hour: 12))! }
    static func dayName(_ date: Date) -> String {
        let x = civil.dateComponents([.day,.month,.year],from: date), j = jd(x.day!,x.month!,x.year!)
        return stems[(j+9)%10]+" "+branches[(j+1)%12]
    }
    static func yearName(_ y: Int) -> String { stems[(y+6)%10]+" "+branches[(y+8)%12] }
    static func term(_ date: Date) -> String {
        let x = civil.dateComponents([.day,.month,.year],from:date)
        let j = jd(x.day!,x.month!,x.year!)
        return terms[Int(floor(sun(Double(j)-0.5-zone/24)/Double.pi*12))%24]
    }
    static func event(_ date: Date) -> String? {
        let l = convert(date)
        if !l.leap {
            switch (l.month,l.day) {
            case (1,1): return "Tết Nguyên đán"
            case (1,15): return "Tết Nguyên tiêu"
            case (3,10): return "Giỗ Tổ Hùng Vương"
            case (5,5): return "Tết Đoan ngọ"
            case (7,15): return "Vu Lan"
            case (8,15): return "Tết Trung thu"
            case (12,23): return "Ông Công, ông Táo"
            default: break
            }
        }
        let x = civil.dateComponents([.month,.day],from:date)
        switch (x.month!,x.day!) { case (1,1): return "Tết Dương lịch"; case (4,30): return "Ngày Giải phóng miền Nam"; case (5,1): return "Quốc tế Lao động"; case (9,2): return "Quốc khánh"; case (12,25): return "Giáng sinh"; default: break }
        if l.day == 1 { return "Mùng 1" }; if l.day == 15 { return "Ngày rằm" }; return nil
    }
}

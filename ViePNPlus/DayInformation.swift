import Foundation

// Civil Vietnamese calendar, UTC+7. Solar-term boundaries are approximate
// astronomical instants using the same solar longitude model as LunarCalendar.
struct DayInformation {
    let date: Date
    private var cal: Calendar { LunarCalendar.civil }
    var lunar: LunarDate { LunarCalendar.convert(date) }
    var dayStart: Date { cal.startOfDay(for:date) }
    var lunarMonthName: String {
        // Can Chi of the lunar month, not the solar-term month of Ba Tu.
        let l = lunar
        return LunarCalendar.stems[(l.year*12+l.month+3)%10] + " " + LunarCalendar.branches[(l.month+1)%12]
    }
    var zodiac: String {
        let animals = ["Chuột","Trâu","Hổ","Mèo","Rồng","Rắn","Ngựa","Dê","Khỉ","Gà","Chó","Lợn"]
        return animals[(lunar.year+8)%12]
    }
    var lunarMonthLength: Int {
        guard let first = cal.date(byAdding:.day,value:1-lunar.day,to:dayStart),
              let probe = cal.date(byAdding:.day,value:29,to:first) else { return 30 }
        return LunarCalendar.convert(probe).day == 1 ? 29 : 30
    }
    func nextLunarDay(_ target:Int) -> Date? {
        for offset in 1...31 {
            guard let d = cal.date(byAdding:.day,value:offset,to:dayStart) else { continue }
            if LunarCalendar.convert(d).day == target { return d }
        }
        return nil
    }
    var dayOfYear: Int { cal.ordinality(of:.day,in:.year,for:date) ?? 1 }
    var daysInYear: Int { cal.range(of:.day,in:.year,for:date)?.count ?? 365 }
    var termIndex: Int {
        Int(floor(LunarCalendar.sun(dayStart.timeIntervalSince1970/86400+2440587.5)/Double.pi*12))%24
    }
    private func index(at date:Date) -> Int {
        Int(floor(LunarCalendar.sun(date.timeIntervalSince1970/86400+2440587.5)/Double.pi*12))%24
    }
    private func boundary(_ lo:Date,_ hi:Date,_ old:Int) -> Date {
        var a = lo, b = hi
        for _ in 0..<35 {
            let m = a.addingTimeInterval(b.timeIntervalSince(a)/2)
            if index(at:m) == old { a = m } else { b = m }
        }
        return b
    }
    var termInterval: (start:Date,end:Date) {
        let t = termIndex, previous = (t+23)%24
        var before = dayStart, after = dayStart
        while index(at:before) == t { before = before.addingTimeInterval(-86400) }
        while index(at:after) == t { after = after.addingTimeInterval(86400) }
        return (boundary(before,before.addingTimeInterval(86400),previous),
                boundary(after.addingTimeInterval(-86400),after,t))
    }
    var season: String { ["Xuân","Hạ","Thu","Đông"][((termIndex+3)%24)/6] }
    var nextTerm: String { LunarCalendar.terms[(termIndex+1)%24] }
    var termMeaning: String { Self.meanings[termIndex] }
    static let meanings = [
        "Ngày và đêm có độ dài gần bằng nhau. Đây là mốc thiên văn giữa mùa xuân theo cách chia tiết khí.",
        "Tên gọi gợi trời trong sáng. Trong văn hóa Việt, Thanh minh gắn với tục tảo mộ, tưởng nhớ tổ tiên.",
        "Gợi những cơn mưa nuôi cây trồng vào cuối xuân; phản ánh kinh nghiệm mùa vụ truyền thống.",
        "Mốc bắt đầu mùa hạ trong hệ thống tiết khí, khi thời kỳ ngày dài ở Bắc bán cầu tiếp tục phát triển.",
        "Gợi giai đoạn hạt ngũ cốc bắt đầu đầy nhưng chưa chín, một hình ảnh của nông lịch cổ.",
        "Gắn với thời kỳ gieo trồng và thu hoạch một số cây có hạt; lịch mùa vụ thực tế tùy địa phương.",
        "Mốc Mặt Trời đạt vị trí cực bắc biểu kiến; ngày dài nhất hoặc gần dài nhất trong năm ở Bắc bán cầu.",
        "Tên gọi chỉ thời kỳ nóng bắt đầu rõ hơn theo kinh nghiệm khí hậu của vùng hình thành tiết khí.",
        "Gợi thời kỳ nóng mạnh giữa mùa hạ. Không phải dự báo nhiệt độ cho ngày đang chọn.",
        "Mốc bắt đầu mùa thu theo lịch tiết khí, dù nhiều nơi vẫn có thể còn nóng.",
        "Tên gọi mang ý nghĩa cái nóng dần dịu đi; điều kiện thực tế phụ thuộc từng vùng.",
        "Gợi hiện tượng sương trắng vào thời điểm không khí mát hơn trong nông lịch truyền thống.",
        "Mốc ngày và đêm gần bằng nhau, đánh dấu giữa mùa thu theo hệ thống tiết khí.",
        "Tên gọi gợi sương lạnh và sự chuyển dần sang thời kỳ mát, lạnh hơn.",
        "Gợi thời điểm có thể xuất hiện sương giá ở vùng khí hậu lạnh; không đồng nghĩa Việt Nam có sương giá.",
        "Mốc bắt đầu mùa đông trong hệ thống tiết khí, khi thời gian ban ngày ở Bắc bán cầu tiếp tục ngắn lại.",
        "Tên gọi nghĩa là tuyết nhỏ, phản ánh dấu hiệu lạnh trong nông lịch cổ. Không có nghĩa Việt Nam sẽ có tuyết.",
        "Tên gọi gợi thời kỳ tuyết nhiều hơn ở vùng lạnh, không phải dự báo tuyết hoặc thời tiết tại Việt Nam.",
        "Mốc Mặt Trời đạt vị trí cực nam biểu kiến; ngày ngắn nhất hoặc gần ngắn nhất năm ở Bắc bán cầu.",
        "Tên gọi nghĩa là rét nhẹ trong cách mô tả mùa đông truyền thống; mức lạnh thực tế khác nhau theo vùng.",
        "Gợi giai đoạn rét mạnh cuối đông trong nông lịch cổ, trước khi chuyển sang chu kỳ mùa xuân.",
        "Mốc bắt đầu mùa xuân theo hệ thống tiết khí, khác với ngày Tết Nguyên đán tính theo âm lịch.",
        "Tên gọi gợi nước mưa và thời kỳ thiên nhiên chuyển dần sang xuân.",
        "Gợi sự thức dậy của côn trùng và sinh vật khi xuân ấm lên trong cách quan sát thiên nhiên truyền thống."
    ]
}

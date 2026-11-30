import SwiftUI

struct DailyInformationCards: View {
    let selected: Date
    private var info: DayInformation { DayInformation(date:selected) }
    @State private var showTermGuide = false
    private func dateLabel(_ date:Date) -> String {
        let f = DateFormatter()
        f.calendar = LunarCalendar.civil
        f.timeZone = LunarCalendar.civil.timeZone
        f.locale = Locale(identifier:"vi_VN")
        f.dateFormat = "dd/MM/yyyy"
        return f.string(from:date)
    }
    private func intervalLabel(_ date:Date) -> String {
        let f = DateFormatter()
        f.calendar = LunarCalendar.civil
        f.timeZone = LunarCalendar.civil.timeZone
        f.locale = Locale(identifier:"vi_VN")
        f.dateFormat = "dd/MM"
        return f.string(from:date)
    }
    var body: some View {
        VStack(spacing:10) {
            section("Âm lịch & Can Chi","premium_icons_moon") {
                row("Can Chi tháng âm",info.lunarMonthName + (info.lunar.leap ? " · Nhuận" : ""))
                line
                row("Can Chi năm",LunarCalendar.yearName(info.lunar.year))
                line
                row("Con giáp của năm",info.zodiac)
                line
                row("Tháng âm lịch","\(info.lunarMonthLength) ngày · \(info.lunarMonthLength == 29 ? "Tháng thiếu" : "Tháng đủ")")
                Text("Can Chi tháng ở đây tính theo tháng âm lịch, không theo tháng tiết khí của Bát Tự.")
                    .font(.system(size:11)).foregroundStyle(PremiumPalette.muted)
                    .fixedSize(horizontal:false,vertical:true)
            }
            section("Tiết khí trong ngày","premium_icons_solar_term") {
                HStack(alignment:.firstTextBaseline) {
                    Text(LunarCalendar.terms[info.termIndex]).font(.system(size:24,weight:.bold,design:.serif)).foregroundStyle(PremiumPalette.red)
                    Spacer(minLength:6)
                    Text("Mùa \(info.season)").font(.system(size:12,weight:.semibold,design:.serif))
                        .padding(.horizontal,10).padding(.vertical,6).background { PremiumSurface(radius:9) }
                }
                Text(info.termMeaning).font(.system(size:14,design:.serif)).lineSpacing(3)
                    .fixedSize(horizontal:false,vertical:true)
                let interval = info.termInterval
                let progress = min(1,max(0,info.dayStart.timeIntervalSince(interval.start)/interval.end.timeIntervalSince(interval.start)))
                ProgressView(value:progress).tint(PremiumPalette.gold)
                HStack {
                    Text("Từ \(intervalLabel(interval.start))")
                    Spacer()
                    Text("Đến \(intervalLabel(interval.end))")
                }.font(.system(size:11)).foregroundStyle(PremiumPalette.muted)
                line
                row("Tiết khí tiếp theo",info.nextTerm)
                row("Ngày chuyển tiết (ước tính)",dateLabel(interval.end))
                Text("Tính theo vị trí Mặt Trời lúc 00:00, giờ Việt Nam (UTC+7). Mùa và tên tiết khí là quy ước lịch pháp, không phải dự báo thời tiết.")
                    .font(.system(size:11)).foregroundStyle(PremiumPalette.muted).fixedSize(horizontal:false,vertical:true)
                Button { showTermGuide = true } label: {
                    Label("Khám phá 24 tiết khí",systemImage:"book.closed")
                        .font(.system(size:13,weight:.semibold,design:.serif))
                        .foregroundStyle(PremiumPalette.red)
                        .frame(maxWidth:.infinity,minHeight:40)
                        .background { PremiumSurface(radius:15) }
                }.buttonStyle(.plain)
            }
            section("Nhịp thời gian","premium_icons_calendar") {
                row("Ngày trong năm","\(info.dayOfYear) / \(info.daysInYear)")
                ProgressView(value:Double(info.dayOfYear)/Double(info.daysInYear)).tint(PremiumPalette.gold)
                row("Còn lại trong năm","\(info.daysInYear-info.dayOfYear) ngày")
                line
                if let d = info.nextLunarDay(15) { row("Rằm tiếp theo",dateLabel(d)) }
                if let d = info.nextLunarDay(1) { row("Mùng một tiếp theo",dateLabel(d)) }
                Text("Các mốc trên tính từ ngày đang chọn, không phải ngày hôm nay.")
                    .font(.system(size:11)).foregroundStyle(PremiumPalette.muted)
            }
        }.sheet(isPresented:$showTermGuide) { termGuide }
    }
    private var line: some View {
        Rectangle().fill(PremiumPalette.gold.opacity(0.22)).frame(height:0.7)
    }
    private func row(_ title:String,_ value:String) -> some View {
        HStack(alignment:.firstTextBaseline,spacing:8) {
            Text(title).font(.system(size:12,design:.serif)).foregroundStyle(PremiumPalette.muted)
                .fixedSize(horizontal:false,vertical:true)
            Spacer(minLength:4)
            Text(value).font(.system(size:14,weight:.semibold,design:.serif)).foregroundStyle(PremiumPalette.red)
                .multilineTextAlignment(.trailing).fixedSize(horizontal:false,vertical:true)
        }.accessibilityElement(children:.combine)
    }
    private func section<Content:View>(_ title:String,_ icon:String,@ViewBuilder content:()->Content) -> some View {
        VStack(alignment:.leading,spacing:9) {
            HStack(spacing:8) {
                Image(icon).resizable().scaledToFit().frame(width:24,height:24)
                Text(title).font(.system(size:17,weight:.bold,design:.serif)).foregroundStyle(PremiumPalette.red)
                Spacer(minLength:0)
            }
            line
            content()
        }.padding(14).frame(maxWidth:.infinity,alignment:.leading)
            .background { PremiumSurface(radius:16) }
    }
    private var termGuide: some View {
        VStack(spacing:10) {
            HStack {
                Text("24 tiết khí").font(.system(size:23,weight:.bold,design:.serif)).foregroundStyle(PremiumPalette.red)
                Spacer()
                Button("Đóng") { showTermGuide = false }.font(.system(size:14,weight:.semibold,design:.serif))
                    .padding(.horizontal,16).frame(height:44).background { PremiumSurface(radius:14) }
            }.padding(.horizontal,16).padding(.top,12)
            ScrollView {
                VStack(spacing:10) {
                    Text("Một năm được chia thành 24 mốc, cách nhau 15° kinh độ biểu kiến Mặt Trời. Các diễn giải về mùa vụ mang tính văn hóa và lịch sử.")
                        .font(.system(size:14,design:.serif)).fixedSize(horizontal:false,vertical:true)
                    ForEach(0..<24,id:\.self) { i in
                        let idx = (i+21)%24
                        section(LunarCalendar.terms[idx],"premium_icons_solar_term") {
                            Text("Kinh độ \(idx*15)°").font(.system(size:11)).foregroundStyle(PremiumPalette.gold)
                            Text(DayInformation.meanings[idx]).font(.system(size:14,design:.serif))
                                .fixedSize(horizontal:false,vertical:true)
                        }
                    }
                }.padding(.horizontal,16).padding(.bottom,20)
            }.scrollIndicators(.hidden)
        }.foregroundStyle(PremiumPalette.ink)
            .background { PremiumPaperBackground().ignoresSafeArea() }
            .buttonStyle(.plain).presentationDetents([.large])
    }
}

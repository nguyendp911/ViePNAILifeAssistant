import SwiftUI

private func termDate(_ d:Date, _ format:String = "dd/MM/yyyy · HH:mm") -> String {
    let f = DateFormatter()
    f.locale = Locale(identifier:"vi_VN")
    f.calendar = LunarCalendar.civil
    f.timeZone = LunarCalendar.civil.timeZone
    f.dateFormat = format
    return f.string(from:d)
}
struct SolarTermSummary: View {
    let info: DayInformation
    let open: () -> Void
    var body: some View {
        let i = info.termIndex
        let interval = info.termInterval
        let article = SolarTermArticle.all[i]
        VStack(alignment:.leading,spacing:10) {
            HStack(alignment:.center) {
                VStack(alignment:.leading,spacing:4) {
                    Text("MÙA \(info.season.uppercased()) · \(i*15)°").font(.system(size:10,weight:.semibold)).tracking(1).foregroundStyle(PremiumPalette.gold)
                    Text(LunarCalendar.terms[i]).font(.system(size:29,weight:.bold,design:.serif)).foregroundStyle(PremiumPalette.red)
                    Text(article.han).font(.system(size:18)).foregroundStyle(PremiumPalette.muted)
                }
                Spacer()
                Image(systemName:["leaf","sun.max","leaf","snowflake"][((i+3)%24)/6])
                    .font(.system(size:38,weight:.light)).foregroundStyle(PremiumPalette.gold)
                    .frame(width:64,height:64)
            }
            Text(article.meaning).font(.system(size:14,design:.serif)).lineSpacing(4).fixedSize(horizontal:false,vertical:true)
            ProgressView(value:min(1,max(0,info.dayStart.timeIntervalSince(interval.start)/interval.end.timeIntervalSince(interval.start)))).tint(PremiumPalette.gold)
            HStack {
                Text(termDate(interval.start,"dd/MM"))
                Spacer()
                Text(termDate(interval.end,"dd/MM"))
            }.font(.caption).foregroundStyle(PremiumPalette.muted)
            Text("Tiếp theo: \(info.nextTerm) · \(termDate(interval.end,"dd/MM HH:mm")) (ước tính)")
                .font(.system(size:12,weight:.semibold,design:.serif)).fixedSize(horizontal:false,vertical:true)
            if LunarCalendar.civil.isDate(interval.end,inSameDayAs:info.date) {
                Text("Ngày đang chọn có chuyển tiết trong ngày. Mốc hiển thị phía trên là tiết tại 00:00.")
                    .font(.caption).foregroundStyle(PremiumPalette.muted)
            }
            Button(action:open) {
                HStack {
                    Image(systemName:"book.closed")
                    Text("Khám phá tiết khí").font(.system(size:15,weight:.semibold,design:.serif))
                    Spacer()
                    Image(systemName:"chevron.right").font(.caption.bold())
                }.foregroundStyle(.white).padding(.horizontal,15).frame(minHeight:44)
                    .background { PremiumSurface(red:true,radius:18) }
            }.buttonStyle(PremiumPressStyle())
        }
    }
}
struct SolarTermAtlas: View {
    let selected: Date
    @Environment(\.dismiss) private var dismiss
    @State private var year: Int
    @State private var records: [SolarTermRecord]
    @State private var active: Int
    @State private var browse = false
    @State private var season = -1
    @State private var search = ""
    init(selected:Date) {
        self.selected = selected
        let info = DayInformation(date:selected)
        let y = LunarCalendar.civil.component(.year,from:info.termInterval.start)
        _year = State(initialValue:y)
        _records = State(initialValue:SolarTermRecord.year(y))
        _active = State(initialValue:info.termIndex)
    }
    private var record: SolarTermRecord? { records.first { $0.index == active } }
    private let seasons = ["Xuân","Hạ","Thu","Đông"]
    var body: some View {
        VStack(spacing:8) {
            HStack {
                Button { dismiss() } label: { Image(systemName:"chevron.left").frame(width:44,height:44).background { PremiumSurface(radius:14) } }.accessibilityLabel("Đóng")
                Spacer()
                VStack(spacing:2) {
                    Text("Tiết khí bốn mùa").font(.system(size:22,weight:.bold,design:.serif)).foregroundStyle(PremiumPalette.red)
                    Text("LỊCH PHÁP & VĂN HÓA").font(.system(size:9,weight:.semibold)).tracking(2).foregroundStyle(PremiumPalette.gold)
                }
                Spacer()
                Button { browse.toggle() } label: { Image(systemName:browse ? "book" : "list.bullet").frame(width:44,height:44).background { PremiumSurface(radius:14) } }.accessibilityLabel(browse ? "Bài viết" : "Tra cứu")
            }.padding(.horizontal,16)
            ScrollView {
                VStack(spacing:12) {
                    if browse { catalog }
                    else if let record { article(record) }
                }.padding(.horizontal,16).padding(.bottom,20).frame(maxWidth:560).frame(maxWidth:.infinity)
            }.scrollIndicators(.hidden)
        }.padding(.top,8).foregroundStyle(PremiumPalette.ink)
            .background { PremiumPaperBackground().ignoresSafeArea() }.buttonStyle(PremiumPressStyle())
    }
    private var catalog: some View {
        VStack(spacing:10) {
            HStack {
                Button { changeYear(-1) } label: { Image(systemName:"chevron.left").frame(width:44,height:44).background { PremiumSurface(radius:12) } }.disabled(year<=1900)
                Spacer()
                Text("Năm \(String(year))").font(.system(size:19,weight:.bold,design:.serif))
                Spacer()
                Button { changeYear(1) } label: { Image(systemName:"chevron.right").frame(width:44,height:44).background { PremiumSurface(radius:12) } }.disabled(year>=2099)
            }
            TextField("Tìm tên tiết khí…",text:$search).padding(12).background { PremiumSurface(radius:12) }
            ScrollView(.horizontal,showsIndicators:false) {
                HStack(spacing:7) {
                    ForEach(-1..<4,id:\.self) { s in
                        Button { season = s } label: {
                            Text(s == -1 ? "Tất cả" : seasons[s]).font(.system(size:13,weight:.semibold,design:.serif))
                                .foregroundStyle(season == s ? Color.white : PremiumPalette.ink)
                                .padding(.horizontal,15).frame(height:38).background { PremiumSurface(red:season == s,radius:15) }
                        }
                    }
                }
            }
            ForEach(records.filter { (season == -1 || $0.seasonIndex == season) && (search.isEmpty || $0.name.range(of:search,options:[.caseInsensitive,.diacriticInsensitive]) != nil) }) { r in
                Button { active = r.index; browse = false } label: {
                    HStack(spacing:12) {
                        Text(r.article.han).font(.system(size:23,design:.serif)).foregroundStyle(PremiumPalette.gold).frame(width:56)
                        VStack(alignment:.leading,spacing:4) {
                            Text(r.name).font(.system(size:17,weight:.bold,design:.serif)).foregroundStyle(PremiumPalette.red)
                            Text(termDate(r.start)).font(.system(size:12)).foregroundStyle(PremiumPalette.muted)
                        }
                        Spacer()
                        Image(systemName:"chevron.right").font(.caption)
                    }.padding(13).background { PremiumSurface(radius:14) }
                }
            }
        }
    }
    private func changeYear(_ delta:Int) {
        year = min(2099,max(1900,year+delta)); records = SolarTermRecord.year(year)
    }
    private func article(_ r:SolarTermRecord) -> some View {
        VStack(spacing:12) {
            VStack(spacing:9) {
                Text("MÙA \(seasons[r.seasonIndex].uppercased()) · \((r.index+3)%24+1)/24").font(.system(size:11,weight:.semibold)).tracking(1).foregroundStyle(PremiumPalette.gold)
                Text(r.article.han).font(.system(size:35,weight:.light)).foregroundStyle(PremiumPalette.gold)
                Text(r.name).font(.system(size:36,weight:.bold,design:.serif)).foregroundStyle(PremiumPalette.red)
                Text(r.index%2 == 0 ? "Trung khí" : "Tiết mở tháng").font(.system(size:13,weight:.medium,design:.serif))
                Image("premium_ornaments_divider").resizable().scaledToFit().frame(width:100,height:15)
                Text("Kinh độ Mặt Trời \(r.index*15)°").font(.system(size:14,weight:.semibold,design:.serif))
                Text("Bắt đầu: \(termDate(r.start))\nChuyển tiết: \(termDate(r.end))").font(.system(size:13)).multilineTextAlignment(.center).lineSpacing(4)
                Text("Giờ Việt Nam · ước tính thiên văn").font(.caption).foregroundStyle(PremiumPalette.muted)
            }.frame(maxWidth:.infinity).padding(20).background { PremiumSurface(radius:20) }
            chapter("Tên gọi & thiên văn","sun.max",r.article.meaning)
            chapter("Ở Việt Nam","map",r.article.vietnam)
            chapter("Nông lịch & văn hóa","book.closed",r.article.culture)
            chapter("Gợi ý sinh hoạt","leaf",r.article.activity)
            chapter("Lưu ý khi tra cứu","info.circle","Các tiết cách nhau 15° kinh độ Mặt Trời, thường khoảng 15 ngày. Giờ trên dùng mô hình gần đúng và có thể lệch so với lịch thiên văn chuẩn. Tên mùa và gợi ý không thay thế dự báo thời tiết hay lịch nông vụ tại địa phương.")
            Button { browse = true } label: {
                Label("Tra cứu đủ 24 tiết khí",systemImage:"list.bullet").font(.system(size:15,weight:.semibold,design:.serif))
                    .foregroundStyle(.white).frame(maxWidth:.infinity,minHeight:44).background { PremiumSurface(red:true,radius:18) }
            }
            VStack(alignment:.leading,spacing:8) {
                Text("Tài liệu tham khảo").font(.system(size:14,weight:.bold,design:.serif))
                Link("Đài Thiên văn Hồng Kông – 24 tiết khí",destination:URL(string:"https://www.hko.gov.hk/en/gts/time/24solarterms.htm")!)
                Link("UNESCO – Tri thức 24 tiết khí",destination:URL(string:"https://ich.unesco.org/en/RL/the-twenty-four-solar-terms-knowledge-of-time-and-practices-developed-in-china-through-observation-of-the-suns-annual-motion-00647")!)
                Text("Các bài diễn giải và gợi ý sinh hoạt do ViePN biên soạn; không phải trích nguyên văn các nguồn.").font(.caption).foregroundStyle(PremiumPalette.muted)
            }.font(.system(size:12)).frame(maxWidth:.infinity,alignment:.leading).padding(14).background { PremiumSurface(radius:14) }
        }
    }
    private func chapter(_ title:String,_ icon:String,_ text:String) -> some View {
        VStack(alignment:.leading,spacing:10) {
            Label(title,systemImage:icon).font(.system(size:17,weight:.bold,design:.serif)).foregroundStyle(PremiumPalette.red)
            Rectangle().fill(PremiumPalette.gold.opacity(0.25)).frame(height:1)
            Text(text).font(.system(size:16,design:.serif)).lineSpacing(5).fixedSize(horizontal:false,vertical:true)
        }.frame(maxWidth:.infinity,alignment:.leading).padding(16).background { PremiumSurface(radius:16) }
    }
}

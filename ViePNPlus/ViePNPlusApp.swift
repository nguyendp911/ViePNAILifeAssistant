import SwiftUI
import PhotosUI
import UIKit

@main struct ViePNPlusApp: App {
    var body: some Scene { WindowGroup { CalendarHome() } }
}

enum Theme: String, CaseIterable, Identifiable {
    case auto, original, spring, summer, autumn, christmas, mai, lantern
    var id: String { rawValue }
    var name: String {
        switch self { case .auto: "Tự động"; case .original: "Đào xuân"; case .spring: "Xuân sum vầy"; case .summer: "Hè nhiệt đới"; case .autumn: "Trung thu"; case .christmas: "Giáng sinh"; case .mai: "Mai vàng"; case .lantern: "Hội đèn lồng" }
    }
    var asset: String { "theme_"+rawValue }
    static func resolve(_ key: String, date: Date) -> Theme {
        if let t = Theme(rawValue:key), t != .auto { return t }
        let l = LunarCalendar.convert(date), m = LunarCalendar.civil.component(.month, from:date)
        if l.month == 8 && (10...17).contains(l.day) && !l.leap { return .autumn }
        if l.month == 1 && !l.leap { return (13...16).contains(l.day) ? .lantern : .spring }
        if l.month == 12 && l.day >= 23 { return .mai }
        switch m { case 12,1: return .christmas; case 3...5: return .original; case 6...8: return .summer; case 9...11: return .autumn; default: return .spring }
    }
}

struct CalendarHome: View {
    @AppStorage("theme") private var theme = Theme.auto.rawValue
    @AppStorage("lowerPanel") private var panel = "today"
    @State private var selected = LunarCalendar.civil.startOfDay(for: Date())
    @State private var showSettings = false
    @State private var showJump = false
    @State private var showModules = false
    @State private var note = ""
    @State private var photo: UIImage?
    @State private var picker: PhotosPickerItem?
    @State private var photoError = false
    private let cal = LunarCalendar.civil
    private var lunar: LunarDate { LunarCalendar.convert(selected) }
    private var actualTheme: Theme { Theme.resolve(theme,date:selected) }
    private var month: Int { cal.component(.month,from:selected) }
    private var year: Int { cal.component(.year,from:selected) }
    private var dayKey: String { let d = cal.dateComponents([.year,.month,.day],from:selected); return "\(d.year!)-\(d.month!)-\(d.day!)" }
    private var solarLabel: String { let f = DateFormatter(); f.locale = Locale(identifier:"vi_VN"); f.calendar = cal; f.timeZone = cal.timeZone; f.dateFormat = "EEEE, dd/MM/yyyy"; return f.string(from:selected) }
    private var dateRange: ClosedRange<Date> { cal.startOfDay(for:LunarCalendar.date(1901,1,1))...LunarCalendar.date(2099,12,31) }
    var body: some View {
        GeometryReader { g in
            let h = g.size.height/2
            ZStack(alignment: .top) {
                Color(red:0.97,green:0.95,blue:0.91).ignoresSafeArea()
                VStack(spacing:0) {
                    Color.clear.frame(height:h)
                    lowerPanel.frame(height:h)
                }
                Image(actualTheme.asset).resizable().interpolation(.high)
                    .frame(width:g.size.width,height:g.size.height)
                    .allowsHitTesting(false).accessibilityHidden(true)
                header(height:h).frame(width:g.size.width,height:h,alignment:.top)
            }.clipped()
        }
        .preferredColorScheme(.light)
        .sheet(isPresented:$showSettings) { themeSheet }
        .sheet(isPresented:$showJump) {
            PremiumDatePicker(selection:$selected, theme:actualTheme, range:dateRange)
                .presentationDetents([.large])
                .presentationDragIndicator(.hidden)
                .presentationCornerRadius(28)
        }
        .sheet(isPresented:$showModules) { VStack(alignment:.leading,spacing:20) { Text("ViePN Plus+").font(.largeTitle.bold()); Text("Tiện ích của bạn").foregroundStyle(.secondary); Label("Lịch Âm",systemImage:"calendar").font(.title3.bold()); Text("Module đầu tiên đang hoạt động. Các tiện ích khác có thể được bổ sung vào đây.").foregroundStyle(.secondary); Spacer(); Button("Đóng") { showModules = false }.buttonStyle(.borderedProminent) }.padding(24).presentationDetents([.medium]) }
        .onAppear(perform:loadDay)
        .onChange(of:dayKey) { _,_ in loadDay() }
        .onChange(of:picker) { _,item in
            guard let item else { return }; let key = dayKey
            Task { do { guard let data = try await item.loadTransferable(type:Data.self), let image = UIImage(data:data), let jpeg = image.jpegData(compressionQuality:0.85) else { throw CocoaError(.fileReadCorruptFile) }; try jpeg.write(to:photoURL(key),options:.atomic); if dayKey == key { photo = image } } catch { photoError = true } }
        }
        .alert("Không thể lưu ảnh",isPresented:$photoError) { Button("OK",role:.cancel) {} }
    }
    // The approved artwork is the calendar's only background.
    private var darkArtwork: Bool { actualTheme == .christmas || actualTheme == .lantern }
    private var calendarInk: Color { darkArtwork ? Color(red:1,green:0.98,blue:0.89) : Color(red:0.24,green:0.10,blue:0.04) }
    private var lunarInk: Color { darkArtwork ? Color(red:1,green:0.90,blue:0.70) : Color(red:0.32,green:0.17,blue:0.05) }
    private var festivalInk: Color { darkArtwork ? Color(red:1,green:0.83,blue:0.46) : Color(red:0.58,green:0.06,blue:0.08) }
    private var inkShadow: Color { darkArtwork ? .black.opacity(0.85) : .white.opacity(0.8) }
    private func header(height:CGFloat) -> some View {
        // Reserve the bottom of the artwork for its gold clouds and torn paper.
        let usable = height * 0.73
        let compact = usable < 260
        let slots = calendarSlots()
        let rows = CGFloat(slots.count / 7)
        let cellHeight = max(17, min(35, (usable - (compact ? 101 : 116)) / rows))
        return VStack(spacing:3) {
            HStack {
                Button { showModules = true } label: {
                    Image(systemName:"square.grid.2x2").font(.system(size:15,weight:.semibold)).frame(width:36,height:30)
                }.accessibilityLabel("Tiện ích")
                Spacer()
                Text("ViePN Plus+").font(.system(size:16,weight:.heavy,design:.rounded))
                Spacer()
                Button { showSettings = true } label: {
                    Image(systemName:"paintpalette").font(.system(size:15,weight:.semibold)).frame(width:36,height:30)
                }.accessibilityLabel("Chủ đề")
            }.foregroundStyle(calendarInk)
            VStack(spacing:2) {
                HStack(spacing:8) {
                    Button { move(-1) } label: { Image(systemName:"chevron.left").frame(width:32,height:24) }.accessibilityLabel("Tháng trước")
                    Spacer()
                    Button { showJump = true } label: {
                        HStack(spacing:4) {
                            Text("Tháng \(month), \(String(year))").font(.system(size:compact ? 16 : 19,weight:.bold))
                            Image(systemName:"chevron.down").font(.system(size:10,weight:.semibold))
                        }
                    }
                    Spacer()
                    Button { move(1) } label: { Image(systemName:"chevron.right").frame(width:32,height:24) }.accessibilityLabel("Tháng sau")
                }
                HStack {
                    Text("Âm lịch \(lunar.month)\(lunar.leap ? " nhuận" : "") · \(LunarCalendar.yearName(lunar.year))").font(.system(size:11,weight:.semibold))
                    Spacer()
                    Button("Hôm nay") { selected = cal.startOfDay(for:Date()) }.font(.system(size:11,weight:.bold))
                }
                HStack(spacing:2) {
                    ForEach(["T2","T3","T4","T5","T6","T7","CN"],id:\.self) { w in
                        Text(w).font(.system(size:10,weight:.bold)).foregroundStyle(w == "CN" ? festivalInk : lunarInk).frame(maxWidth:.infinity)
                    }
                }
                LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:2),count:7),spacing:1) {
                    ForEach(slots.indices,id:\.self) { i in
                        if let date = slots[i] { dayCell(date,height:cellHeight) }
                        else { Color.clear.frame(height:cellHeight) }
                    }
                }
            }
            .padding(.horizontal,4)
            .foregroundStyle(calendarInk)
            .gesture(DragGesture(minimumDistance:40).onEnded { if abs($0.translation.width) > abs($0.translation.height) { move($0.translation.width < 0 ? 1 : -1) } })
            Spacer(minLength:0)
        }
        .buttonStyle(.plain)
        .shadow(color:inkShadow,radius:1,x:0,y:1)
        .padding(.horizontal,22)
        .padding(.top,5)
    }
    private func calendarSlots() -> [Date?] {
        let first = LunarCalendar.date(year,month,1), count = cal.range(of:.day,in:.month,for:first)!.count
        let offset = (cal.component(.weekday,from:first)+5)%7
        let total = ((offset + count + 6) / 7) * 7
        return Array(repeating:nil,count:offset)+(1...count).map { Optional(LunarCalendar.date(year,month,$0)) }+Array(repeating:nil,count:total-offset-count)
    }
    private func dayCell(_ date:Date,height:CGFloat) -> some View {
        let l = LunarCalendar.convert(date), isSelected = cal.isDate(selected,inSameDayAs:date), isToday = cal.isDateInToday(date)
        let sunday = cal.component(.weekday,from:date) == 1
        let special = l.day == 1 || l.day == 15
        let dayColor = isSelected ? Color.white : (sunday ? festivalInk : calendarInk)
        let lunarColor = isSelected ? Color.white : (special ? festivalInk : lunarInk)
        return Button { selected = date } label: {
            VStack(spacing:0) {
                Text("\(cal.component(.day,from:date))")
                    .font(.system(size:height < 23 ? 12 : 15,weight:isSelected ? .bold : .semibold))
                    .foregroundStyle(dayColor)
                Text(l.day == 1 ? "1/\(l.month)" : "\(l.day)")
                    .font(.system(size:height < 23 ? 8 : 10,weight:special ? .bold : .medium))
                    .foregroundStyle(lunarColor)
            }
            .frame(maxWidth:.infinity)
            .frame(height:height)
            .background {
                if isSelected { RoundedRectangle(cornerRadius:8).fill(Color(red:0.53,green:0.08,blue:0.08).opacity(0.94)) }
            }
            .overlay {
                if isSelected || isToday {
                    RoundedRectangle(cornerRadius:8).strokeBorder(isSelected ? Color(red:1,green:0.80,blue:0.36) : festivalInk,lineWidth:isSelected ? 1.2 : 1)
                }
            }
            .contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityLabel("Ngày \(cal.component(.day,from:date)) dương, \(l.label) âm")
    }
    private func move(_ offset:Int) { if let d = cal.date(byAdding:.month,value:offset,to:selected), (1901...2099).contains(cal.component(.year,from:d)) { selected = d } }
    private var lowerPanel: some View {
        VStack(alignment:.leading,spacing:9) {
            Picker("Nội dung",selection:$panel) { Text("Ngày đã chọn").tag("today"); Text("Kỷ niệm").tag("memory") }.pickerStyle(.segmented)
            ScrollView(showsIndicators:false) {
                if panel == "memory" { memoryPanel } else { dayPanel }
            }.frame(maxHeight:.infinity)
        }.padding(.horizontal,18).padding(.top,12).padding(.bottom,8)
    }
    private var dayPanel: some View {
        VStack(alignment:.leading,spacing:12) {
            HStack(alignment:.center,spacing:15) {
                Text("\(lunar.day)").font(.system(size:56,weight:.light,design:.serif)).foregroundStyle(Color(red:0.65,green:0.15,blue:0.11)).monospacedDigit()
                VStack(alignment:.leading,spacing:4) { Text("Ngày \(lunar.day) tháng \(lunar.month)\(lunar.leap ? " nhuận" : "") âm").font(.headline); Text(solarLabel).font(.caption).foregroundStyle(.secondary) }
                Spacer()
            }
            HStack(spacing:10) { info("Can Chi",LunarCalendar.dayName(selected),"moon.stars"); info("Tiết khí",LunarCalendar.term(selected),"sun.max") }
            if let event = LunarCalendar.event(selected) { Label(event,systemImage:"sparkles").font(.subheadline.bold()).foregroundStyle(.red).padding(12).frame(maxWidth:.infinity,alignment:.leading).background(.white.opacity(0.85),in:RoundedRectangle(cornerRadius:14)) }
            Text("Ghi chú trong ngày").font(.subheadline.bold())
            TextField("Thêm việc cần nhớ…",text:Binding(get:{note},set:{value in note = value; UserDefaults.standard.set(value,forKey:"note."+dayKey)}),axis:.vertical).lineLimit(2...4).padding(12).background(.white,in:RoundedRectangle(cornerRadius:12))
        }.padding(.bottom,8)
    }
    private func info(_ title:String,_ value:String,_ icon:String) -> some View { VStack(alignment:.leading,spacing:6) { Label(title,systemImage:icon).font(.caption).foregroundStyle(.secondary); Text(value).font(.subheadline.bold()) }.frame(maxWidth:.infinity,alignment:.leading).padding(12).background(.white.opacity(0.85),in:RoundedRectangle(cornerRadius:14)) }
    private var memoryPanel: some View {
        VStack(alignment:.leading,spacing:12) {
            if let photo { Image(uiImage:photo).resizable().scaledToFit().frame(maxWidth:.infinity,maxHeight:260).clipShape(RoundedRectangle(cornerRadius:16)) }
            else { VStack(spacing:8) { Image(systemName:"photo.on.rectangle.angled").font(.system(size:38,weight:.light)); Text("Lưu một khoảnh khắc của ngày này").font(.subheadline) }.foregroundStyle(.secondary).frame(maxWidth:.infinity,minHeight:125).background(.white.opacity(0.8),in:RoundedRectangle(cornerRadius:16)) }
            HStack { PhotosPicker(selection:$picker,matching:.images) { Label(photo == nil ? "Thêm ảnh" : "Đổi ảnh",systemImage:"plus.circle") }.buttonStyle(.borderedProminent); if photo != nil { Button("Xóa ảnh",role:.destructive) { try? FileManager.default.removeItem(at:photoURL(dayKey)); photo = nil }.buttonStyle(.bordered) } }
        }
    }
    private func photoURL(_ key:String) -> URL { FileManager.default.urls(for:.documentDirectory,in:.userDomainMask)[0].appendingPathComponent("memory-\(key).jpg") }
    private func loadDay() { note = UserDefaults.standard.string(forKey:"note."+dayKey) ?? ""; photo = UIImage(contentsOfFile:photoURL(dayKey).path); picker = nil }
    private var themeSheet: some View {
        NavigationStack { ScrollView { LazyVGrid(columns:[GridItem(.flexible()),GridItem(.flexible())],spacing:16) { ForEach(Theme.allCases) { t in Button { theme = t.rawValue; showSettings = false } label: { VStack(spacing:6) { if t == .auto { Image(systemName:"calendar.badge.clock").font(.largeTitle).frame(maxWidth:.infinity).frame(height:105).background(.orange.opacity(0.13),in:RoundedRectangle(cornerRadius:12)) } else { GeometryReader { p in Image(t.asset).resizable().frame(width:p.size.width,height:p.size.height*2,alignment:.top) }.frame(height:105).clipped().clipShape(RoundedRectangle(cornerRadius:12)) }; HStack { Text(t.name).font(.subheadline.bold()); Spacer(); if theme == t.rawValue { Image(systemName:"checkmark.circle.fill").foregroundStyle(.green) } } }.padding(8).background(Color.white,in:RoundedRectangle(cornerRadius:15)) }.buttonStyle(.plain) } }.padding() }.background(Color(red:0.97,green:0.95,blue:0.91)).navigationTitle("Bộ chủ đề").toolbar { ToolbarItem(placement:.cancellationAction) { Button("Đóng") { showSettings = false } } } }
    }
}

private struct PremiumDatePicker: View {
    @Binding var selection: Date
    let theme: Theme
    let range: ClosedRange<Date>
    @Environment(\.dismiss) private var dismiss
    @State private var draft: Date
    @State private var displayed: Date
    private let cal = LunarCalendar.civil
    init(selection: Binding<Date>, theme: Theme, range: ClosedRange<Date>) {
        _selection = selection; self.theme = theme; self.range = range
        _draft = State(initialValue: selection.wrappedValue)
        _displayed = State(initialValue: selection.wrappedValue)
    }
    private var tint: Color {
        switch theme {
        case .summer: Color(red:0.04,green:0.38,blue:0.36)
        case .mai, .autumn: Color(red:0.48,green:0.28,blue:0.08)
        default: Color(red:0.49,green:0.08,blue:0.15)
        }
    }
    private let gold = Color(red:0.83,green:0.64,blue:0.31)
    private var year: Int { cal.component(.year,from:displayed) }
    private var month: Int { cal.component(.month,from:displayed) }
    private var lunar: LunarDate { LunarCalendar.convert(draft) }
    private var solarTitle: String { let f = DateFormatter(); f.locale = Locale(identifier:"vi_VN"); f.calendar = cal; f.timeZone = cal.timeZone; f.dateFormat = "EEEE, dd/MM/yyyy"; return f.string(from:draft) }
    private var slots: [Date?] {
        let first = LunarCalendar.date(year,month,1)
        let count = cal.range(of:.day,in:.month,for:first)?.count ?? 0
        let offset = (cal.component(.weekday,from:first)+5)%7
        return Array(repeating:nil,count:offset)+(0..<count).map { Optional(LunarCalendar.date(year,month,$0+1)) }+Array(repeating:nil,count:42-offset-count)
    }
    var body: some View {
        VStack(spacing:0) {
            HStack {
                Button { dismiss() } label: {
                    Image(systemName:"xmark").font(.system(size:15,weight:.semibold)).frame(width:44,height:44)
                }.accessibilityLabel("Đóng")
                Spacer()
                VStack(spacing:3) {
                    Text("CHỌN NGÀY").font(.system(size:19,weight:.bold,design:.serif))
                    Text("LỊCH ÂM · DƯƠNG").font(.system(size:10,weight:.semibold)).tracking(2)
                }
                Spacer()
                Button { draft = min(max(cal.startOfDay(for:Date()),range.lowerBound),range.upperBound); displayed = draft } label: {
                    Image(systemName:"calendar.badge.clock").font(.system(size:21)).frame(width:44,height:44)
                }.accessibilityLabel("Hôm nay")
            }.foregroundStyle(.white).padding(.horizontal,16).padding(.vertical,14)
                .background {
                    ZStack {
                        tint
                        GeometryReader { g in
                            Image(theme.asset).resizable().scaledToFill().frame(width:g.size.width,height:g.size.height*2,alignment:.top).clipped()
                        }.clipped().opacity(0.35)
                        tint.opacity(0.55)
                    }.clipped()
                }
            ScrollView(showsIndicators:false) {
                VStack(spacing:18) {
                    HStack(spacing:16) {
                        Text(String(cal.component(.day,from:draft))).font(.system(size:54,weight:.light,design:.serif)).foregroundStyle(tint)
                        VStack(alignment:.leading,spacing:4) {
                            Text(solarTitle).font(.subheadline.weight(.semibold))
                            Text("Âm lịch · "+lunar.label).font(.subheadline).foregroundStyle(tint)
                            Text(LunarCalendar.dayName(draft)).font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                    }.padding(16).background(.white,in:RoundedRectangle(cornerRadius:20))
                        .overlay { RoundedRectangle(cornerRadius:20).strokeBorder(gold.opacity(0.5)) }
                    HStack {
                        arrow(-1)
                        Spacer()
                        Menu {
                            ForEach(1...12,id:\.self) { m in Button("Tháng \(m)") { jump(year,m) } }
                        } label: { Text("Tháng \(month)").font(.headline) }
                        Picker("Năm",selection:Binding(get:{year},set:{jump($0,month)})) {
                            ForEach(1901...2099,id:\.self) { y in Text(String(y)).tag(y) }
                        }.pickerStyle(.menu)
                        Spacer()
                        arrow(1)
                    }.foregroundStyle(tint)
                    HStack(spacing:0) {
                        ForEach(["T2","T3","T4","T5","T6","T7","CN"],id:\.self) { w in
                            Text(w).font(.caption.bold()).foregroundStyle(w == "CN" ? tint : Color.secondary).frame(maxWidth:.infinity)
                        }
                    }
                    LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:4),count:7),spacing:5) {
                        ForEach(slots.indices,id:\.self) { i in
                            if let date = slots[i] { cell(date) }
                            else { Color.clear.frame(height:46) }
                        }
                    }.gesture(DragGesture(minimumDistance:35).onEnded { v in
                        if abs(v.translation.width)>abs(v.translation.height) { move(v.translation.width<0 ? 1 : -1) }
                    })
                    HStack(spacing:12) {
                        Label("Mùng 1 / Rằm",systemImage:"moon.circle").foregroundStyle(tint)
                        Spacer()
                        Button("Về hôm nay") { draft = min(max(cal.startOfDay(for:Date()),range.lowerBound),range.upperBound); displayed = draft }
                    }.font(.caption.weight(.semibold)).foregroundStyle(tint)
                }.padding(20)
            }
            Button { selection = draft; dismiss() } label: {
                Label("Xác nhận ngày",systemImage:"checkmark").font(.headline).foregroundStyle(.white)
                    .frame(maxWidth:.infinity).padding(16).background(tint,in:RoundedRectangle(cornerRadius:17))
                    .overlay { RoundedRectangle(cornerRadius:17).strokeBorder(gold,lineWidth:1) }
            }.padding(.horizontal,20).padding(.vertical,12)
        }.background(Color(red:0.98,green:0.96,blue:0.92)).buttonStyle(.plain).tint(tint)
    }
    private func jump(_ y:Int,_ m:Int) { displayed = LunarCalendar.date(y,m,1) }
    private func move(_ delta:Int) {
        if let date = cal.date(byAdding:.month,value:delta,to:LunarCalendar.date(year,month,1)), range.contains(date) { withAnimation(.easeInOut(duration:0.18)) { displayed = date } }
    }
    private func arrow(_ delta:Int) -> some View {
        Button { move(delta) } label: { Image(systemName:delta<0 ? "chevron.left" : "chevron.right").font(.headline).frame(width:40,height:40).background(.white,in:Circle()) }
            .accessibilityLabel(delta<0 ? "Tháng trước" : "Tháng sau")
    }
    private func cell(_ date:Date) -> some View {
        let l = LunarCalendar.convert(date)
        let chosen = cal.isDate(draft,inSameDayAs:date)
        let special = l.day == 1 || l.day == 15
        return Button { draft = date; UISelectionFeedbackGenerator().selectionChanged() } label: {
            VStack(spacing:3) {
                Text(String(cal.component(.day,from:date))).font(.system(size:17,weight:.semibold))
                Text(l.day == 1 ? "1/\(l.month)" : String(l.day)).font(.system(size:10,weight:special ? .bold : .regular))
                    .foregroundStyle(chosen ? Color.white : (special ? tint : Color.secondary))
            }.foregroundStyle(chosen ? Color.white : (cal.component(.weekday,from:date)==1 ? tint : Color.primary))
                .frame(maxWidth:.infinity).frame(height:46)
                .background(chosen ? tint : Color.white.opacity(0.65),in:RoundedRectangle(cornerRadius:11))
                .overlay { RoundedRectangle(cornerRadius:11).strokeBorder(chosen || cal.isDateInToday(date) ? gold : Color.clear,lineWidth:1.3) }
        }.disabled(!range.contains(date)).accessibilityLabel("Ngày \(cal.component(.day,from:date)) dương, \(l.label) âm").accessibilityAddTraits(chosen ? .isSelected : [])
    }
}

import SwiftUI
import UIKit
import PhotosUI

// All date and calendar text is generated live. Artwork contains no text.
enum PremiumPalette {
    static let ink = Color(red:0.25,green:0.12,blue:0.07)
    static let red = Color(red:0.49,green:0.07,blue:0.08)
    static let gold = Color(red:0.70,green:0.45,blue:0.13)
    static let paper = Color(red:0.98,green:0.94,blue:0.86)
    static let muted = Color(red:0.43,green:0.32,blue:0.23)
}
struct PremiumPaperBackground: View {
    var body: some View {
        GeometryReader { g in
            ZStack {
                PremiumPalette.paper
                Image("premium_backgrounds_paper_clouds_01").resizable().scaledToFill()
            }.frame(width:g.size.width,height:g.size.height).clipped()
        }.allowsHitTesting(false).accessibilityHidden(true)
    }
}
private struct PremiumPlate: View {
    let asset: String
    var body: some View {
        Image(asset).resizable().accessibilityHidden(true).allowsHitTesting(false)
    }
}
struct PremiumDayPanel: View {
    let selected: Date
    @Binding var panel: String
    @Binding var note: String
    let photo: UIImage?
    @Binding var picker: PhotosPickerItem?
    let removePhoto: () -> Void
    private let cal = LunarCalendar.civil
    private var lunar: LunarDate { LunarCalendar.convert(selected) }
    private var day: Int { cal.component(.day,from:selected) }
    private var month: Int { cal.component(.month,from:selected) }
    private var year: Int { cal.component(.year,from:selected) }
    private var weekday: String {
        let f = DateFormatter(); f.calendar = cal; f.locale = Locale(identifier:"vi_VN"); f.timeZone = cal.timeZone; f.dateFormat = "EEEE"
        return f.string(from:selected).capitalized(with:Locale(identifier:"vi_VN"))
    }
    private var dayIndex: Int {
        (LunarCalendar.jd(day,month,year)+49)%60
    }
    private var dayGod: Int { (dayIndex%12 - ((lunar.month-1)%6)*2 + 12)%12 }
    private var auspicious: Bool { [0,1,4,5,7,10].contains(dayGod) }
    private var napAm: String {
        let names = ["Hải Trung Kim","Lư Trung Hỏa","Đại Lâm Mộc","Lộ Bàng Thổ","Kiếm Phong Kim","Sơn Đầu Hỏa","Giản Hạ Thủy","Thành Đầu Thổ","Bạch Lạp Kim","Dương Liễu Mộc","Tuyền Trung Thủy","Ốc Thượng Thổ","Tích Lịch Hỏa","Tùng Bách Mộc","Trường Lưu Thủy","Sa Trung Kim","Sơn Hạ Hỏa","Bình Địa Mộc","Bích Thượng Thổ","Kim Bạch Kim","Phú Đăng Hỏa","Thiên Hà Thủy","Đại Trạch Thổ","Thoa Xuyến Kim","Tang Đố Mộc","Đại Khê Thủy","Sa Trung Thổ","Thiên Thượng Hỏa","Thạch Lựu Mộc","Đại Hải Thủy"]
        return names[dayIndex/2]
    }
    var body: some View {
        GeometryReader { g in
            let compact = g.size.height < 365
            let pad: CGFloat = g.size.width < 350 ? 10 : 16
            VStack(spacing:compact ? 5 : 8) {
                Text("Chi tiết ngày")
                    .font(.system(size:compact ? 17 : 20,weight:.bold,design:.serif))
                    .foregroundStyle(PremiumPalette.red)
                    .frame(width:min(245,g.size.width*0.64),height:compact ? 30 : 37)
                    .background { PremiumPlate(asset:"premium_frames_title_cloud") }
                    .shadow(color:PremiumPalette.gold.opacity(0.18),radius:3,y:2)
                    .accessibilityAddTraits(.isHeader)
                tabBar
                ScrollView(showsIndicators:false) {
                    VStack(spacing:compact ? 8 : 11) {
                        switch panel {
                        case "memory": memoryContent
                        case "fortune": fortuneContent
                        default: overview(compact:compact)
                        }
                    }.padding(.bottom,10)
                }
                .id(panel)
                if panel == "today" {
                    Button {
                        withAnimation(.easeInOut(duration:0.2)) { panel = "fortune" }
                    } label: {
                        HStack(spacing:7) {
                            Image(systemName:"checkmark.circle").font(.system(size:16,weight:.medium))
                            Text("Xem vạn sự trong ngày").font(.system(size:14,weight:.semibold,design:.serif))
                            Image(systemName:"chevron.right").font(.system(size:11,weight:.semibold))
                        }.foregroundStyle(Color(red:1,green:0.96,blue:0.85))
                            .frame(maxWidth:270).frame(height:compact ? 35 : 42)
                            .background { PremiumPlate(asset:"premium_buttons_cta_cloud") }
                    }.buttonStyle(.plain).shadow(color:PremiumPalette.red.opacity(0.22),radius:3,y:2)
                }
            }.padding(.horizontal,pad).padding(.top,compact ? 16 : 19).padding(.bottom,7)
            .frame(width:g.size.width,height:g.size.height,alignment:.top)
        }
        .foregroundStyle(PremiumPalette.ink)
    }
    private var tabBar: some View {
        HStack(spacing:3) {
            tab("Thông tin","calendar","today")
            tab("Vạn sự","moon.stars","fortune")
            tab("Kỷ niệm","photo","memory")
        }.padding(3)
        .background { PremiumPlate(asset:"premium_buttons_tab_normal") }
        .shadow(color:PremiumPalette.gold.opacity(0.12),radius:3,y:2)
    }
    private func tab(_ title:String,_ icon:String,_ value:String) -> some View {
        let active = panel == value || (value == "today" && !["fortune","memory"].contains(panel))
        return Button {
            withAnimation(.easeInOut(duration:0.18)) { panel = value }
            UISelectionFeedbackGenerator().selectionChanged()
        } label: {
            HStack(spacing:4) {
                Image(systemName:icon).font(.system(size:12,weight:.semibold))
                Text(title).font(.system(size:13,weight:.semibold,design:.serif)).lineLimit(1).minimumScaleFactor(0.8)
            }.foregroundStyle(active ? Color.white : PremiumPalette.muted)
            .frame(maxWidth:.infinity).frame(height:31)
            .background { if active { PremiumPlate(asset:"premium_buttons_tab_selected") } }
            .contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityAddTraits(active ? .isSelected : [])
    }
    private func overview(compact:Bool) -> some View {
        VStack(spacing:9) {
            HStack(alignment:.center,spacing:10) {
                VStack(spacing:2) {
                    Text(weekday).font(.system(size:11,weight:.semibold,design:.serif))
                        .foregroundStyle(.white)
                        .padding(.horizontal,10).padding(.vertical,4)
                        .background { PremiumPlate(asset:"premium_buttons_tab_selected") }
                    Text(String(day)).font(.system(size:compact ? 47 : 56,weight:.bold,design:.serif))
                        .monospacedDigit().foregroundStyle(PremiumPalette.red)
                        .contentTransition(.numericText())
                    Text("Tháng \(month) · \(year)").font(.system(size:11,weight:.semibold,design:.serif))
                        .lineLimit(1).minimumScaleFactor(0.7)
                }.padding(9)
                    .frame(maxWidth:.infinity,minHeight:compact ? 108 : 124)
                    
                    
                    .frame(maxWidth:140)
                Rectangle().fill(PremiumPalette.gold.opacity(0.27)).frame(width:1,height:compact ? 95 : 113)
                VStack(alignment:.leading,spacing:5) {
                    detail("Âm lịch","\(lunar.day) tháng \(lunar.month)\(lunar.leap ? " nhuận" : "") · \(LunarCalendar.yearName(lunar.year))","moon")
                    rule
                    detail("Can Chi",LunarCalendar.dayName(selected),"circle.hexagongrid")
                    rule
                    detail("Tiết khí",LunarCalendar.term(selected),"leaf")
                }.frame(maxWidth:.infinity,alignment:.leading)
            }.padding(8).background { PremiumPlate(asset:"premium_frames_day_dual_calendar") }
            HStack(spacing:8) {
                infoTile("Ngày",auspicious ? "Hoàng đạo" : "Hắc đạo","sun.max")
                infoTile("Nạp âm ngày",napAm,"flame")
            }
            if let event = LunarCalendar.event(selected) {
                Label(event,systemImage:"sparkles").font(.system(size:13,weight:.semibold,design:.serif))
                    .frame(maxWidth:.infinity,alignment:.leading).padding(12)
                    .background { PremiumPlate(asset:"premium_frames_info_simple") }
            }
            notes
        }
    }
    private var rule: some View { Rectangle().fill(PremiumPalette.gold.opacity(0.22)).frame(height:0.7) }
    private func detail(_ title:String,_ value:String,_ icon:String) -> some View {
        HStack(alignment:.top,spacing:7) {
            Image(systemName:icon).font(.system(size:15,weight:.medium))
                .foregroundStyle(PremiumPalette.gold).frame(width:19)
            VStack(alignment:.leading,spacing:2) {
                Text(title).font(.system(size:11,weight:.medium,design:.serif)).foregroundStyle(PremiumPalette.ink)
                Text(value).font(.system(size:14,weight:.bold,design:.serif)).foregroundStyle(PremiumPalette.red)
                    .fixedSize(horizontal:false,vertical:true)
            }
        }.accessibilityElement(children:.combine)
    }
    private func infoTile(_ title:String,_ value:String,_ icon:String) -> some View {
        detail(title,value,icon).padding(.horizontal,9).padding(.vertical,9)
            .frame(maxWidth:.infinity,minHeight:51,alignment:.leading)
            .background { PremiumPlate(asset:"premium_frames_info_simple") }
            .shadow(color:PremiumPalette.gold.opacity(0.14),radius:2,y:2)
    }
    private var fortuneContent: some View {
        VStack(alignment:.leading,spacing:10) {
            infoTile("Can Chi ngày",LunarCalendar.dayName(selected),"circle.hexagongrid")
            HStack(spacing:8) {
                infoTile("Ngày",auspicious ? "Hoàng đạo" : "Hắc đạo","sun.max")
                infoTile("Nạp âm ngày",napAm,"flame")
            }
            infoTile("Tiết khí",LunarCalendar.term(selected),"leaf")
            Text("Hoàng đạo và nạp âm là cách phân loại theo lịch pháp dân gian, không phải dự báo khoa học.").font(.caption).foregroundStyle(PremiumPalette.muted)
            notes
        }
    }
    private var notes: some View {
        VStack(alignment:.leading,spacing:7) {
            Label("Ghi chú trong ngày",systemImage:"square.and.pencil").font(.system(size:14,weight:.bold,design:.serif))
            TextField("Thêm việc cần nhớ…",text:$note,axis:.vertical).font(.subheadline).lineLimit(2...4)
        }.padding(13).frame(maxWidth:.infinity,alignment:.leading)
            .background { PremiumPlate(asset:"premium_frames_info_simple") }
    }
    private var memoryContent: some View {
        VStack(alignment:.leading,spacing:10) {
            if let photo {
                Image(uiImage:photo).resizable().scaledToFit().frame(maxWidth:.infinity,maxHeight:250)
                    .clipShape(RoundedRectangle(cornerRadius:12)).padding(5)
                    .background { PremiumPlate(asset:"premium_frames_info_simple") }
            } else {
                VStack(spacing:7) {
                    Image(systemName:"photo.on.rectangle.angled").font(.system(size:33,weight:.light)).foregroundStyle(PremiumPalette.gold)
                    Text("Lưu một khoảnh khắc của ngày này").font(.system(size:14,weight:.medium,design:.serif))
                }.frame(maxWidth:.infinity,minHeight:100)
                .background { PremiumPlate(asset:"premium_frames_info_simple") }
            }
            HStack {
                PhotosPicker(selection:$picker,matching:.images) {
                    Label(photo == nil ? "Thêm ảnh" : "Đổi ảnh",systemImage:"plus.circle").font(.system(size:14,weight:.semibold,design:.serif))
                        .foregroundStyle(.white).frame(maxWidth:.infinity).frame(height:36)
                        .background { PremiumPlate(asset:"premium_buttons_tab_selected") }
                }.buttonStyle(.plain)
                if photo != nil {
                    Button(role:.destructive,action:removePhoto) {
                        Text("Xóa ảnh").font(.system(size:14,weight:.medium,design:.serif)).foregroundStyle(PremiumPalette.red)
                            .frame(maxWidth:.infinity).frame(height:36).background { PremiumPlate(asset:"premium_buttons_tab_normal") }
                    }.buttonStyle(.plain)
                }
            }
        }
    }
}

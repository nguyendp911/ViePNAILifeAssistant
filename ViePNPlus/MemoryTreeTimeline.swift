import SwiftUI
import UIKit

struct MemoryTreeDay: Identifiable {
    let date: Date
    let key: String
    let note: String
    let photos: [URL]
    let videos: [URL]
    var id: String { key }
    var cover: URL? { photos.first ?? videos.first }
    var coverIsVideo: Bool { photos.isEmpty && !videos.isEmpty }
}

enum MemoryTreeStore {
    static var root: URL { FileManager.default.urls(for:.documentDirectory,in:.userDomainMask)[0] }
    static func key(_ date:Date) -> String {
        let d = LunarCalendar.civil.dateComponents([.year,.month,.day],from:date)
        return "\(d.year ?? 0)-\(d.month ?? 0)-\(d.day ?? 0)"
    }
    static func date(_ key:String) -> Date? {
        let parts = key.split(separator:"-").compactMap { Int($0) }
        guard parts.count == 3,(1901...2099).contains(parts[0]),(1...12).contains(parts[1]),(1...31).contains(parts[2]) else { return nil }
        let date = LunarCalendar.date(parts[0],parts[1],parts[2])
        guard self.key(date) == key else { return nil }
        return date
    }
    static func legacyURL(_ key:String) -> URL { root.appendingPathComponent("memory-\(key).jpg") }
    static func days() -> [MemoryTreeDay] {
        let fm = FileManager.default
        let journal = root.appendingPathComponent("LifeJournal",isDirectory:true)
        let folders = (try? fm.contentsOfDirectory(at:journal,includingPropertiesForKeys:[.isDirectoryKey],options:[.skipsHiddenFiles])) ?? []
        let oldFiles = (try? fm.contentsOfDirectory(at:root,includingPropertiesForKeys:nil,options:[.skipsHiddenFiles])) ?? []
        var keys = Set(folders.filter { (try? $0.resourceValues(forKeys:[.isDirectoryKey]).isDirectory) == true }.map(\.lastPathComponent))
        for file in oldFiles where file.lastPathComponent.hasPrefix("memory-") && file.pathExtension.lowercased() == "jpg" {
            keys.insert(String(file.deletingPathExtension().lastPathComponent.dropFirst(7)))
        }
        for (name,value) in UserDefaults.standard.dictionaryRepresentation() where name.hasPrefix("note.") {
            if let note = value as? String,!note.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty { keys.insert(String(name.dropFirst(5))) }
        }
        return keys.compactMap { key -> MemoryTreeDay? in
            guard let date = date(key) else { return nil }
            let files = ((try? fm.contentsOfDirectory(at:journal.appendingPathComponent(key,isDirectory:true),includingPropertiesForKeys:[.isRegularFileKey],options:[.skipsHiddenFiles])) ?? []).filter { (try? $0.resourceValues(forKeys:[.isRegularFileKey]).isRegularFile) == true }.sorted { $0.lastPathComponent < $1.lastPathComponent }
            var photos = files.filter { $0.pathExtension.lowercased() == "jpg" }
            let videos = files.filter { $0.pathExtension.lowercased() != "jpg" }
            let legacy = legacyURL(key)
            if fm.fileExists(atPath:legacy.path) { photos.insert(legacy,at:0) }
            let note = UserDefaults.standard.string(forKey:"note."+key) ?? ""
            guard !photos.isEmpty || !videos.isEmpty || !note.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty else { return nil }
            return MemoryTreeDay(date:date,key:key,note:note,photos:photos,videos:videos)
        }.sorted { $0.date > $1.date }
    }
}

private struct MemoryTreeRoute: Identifiable {
    let date: Date
    var id: String { MemoryTreeStore.key(date) }
}

struct MemoryTreeTimeline: View {
    let selected: Date
    let refreshDay: () -> Void
    var expanded = false
    @Environment(\.chromeTheme) private var theme
    @Environment(\.chromeMotion) private var motion
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var days: [MemoryTreeDay] = []
    @State private var route: MemoryTreeRoute?
    @State private var allYears = false
    @State private var showFullTree = false
    private var cal: Calendar { LunarCalendar.civil }
    private var year: Int { cal.component(.year,from:selected) }
    private var visible: [MemoryTreeDay] { allYears ? days : days.filter { cal.component(.year,from:$0.date) == year } }
    private var accent: Color { SeasonalChrome.resolve(theme).accent }
    private var monthGroups: [[MemoryTreeDay]] {
        let grouped = Dictionary(grouping:visible) { cal.dateComponents([.year,.month],from:$0.date) }
        return grouped.values.map { $0.sorted { $0.date > $1.date } }.sorted { ($0.first?.date ?? .distantPast) > ($1.first?.date ?? .distantPast) }
    }
    var body: some View {
        VStack(spacing:10) {
            header
            tree
        }
        .onAppear(perform:reload)
        .onChange(of:selected) { _,_ in reload() }
        .sheet(item:$route,onDismiss:{ reload(); refreshDay() }) { item in
            MemoryTreeDayEditor(date:item.date).environment(\.chromeTheme,theme).environment(\.chromeMotion,motion)
        }
        .fullScreenCover(isPresented:$showFullTree,onDismiss:{ reload(); refreshDay() }) {
            AnyView(MemoryTreeExpanded(selected:selected,refreshDay:refreshDay)
                .environment(\.chromeTheme,theme).environment(\.chromeMotion,motion))
        }
    }
    private func reload() { days = MemoryTreeStore.days() }
    private var header: some View {
        VStack(spacing:10) {
            HStack(spacing:10) {
                Image(systemName:"tree").font(.system(size:26,weight:.light)).foregroundStyle(accent)
                    .frame(width:42,height:42).background { PremiumSurface(radius:14) }
                VStack(alignment:.leading,spacing:3) {
                    Text("Cây kỷ niệm").font(.system(size:22,weight:.bold,design:.serif)).foregroundStyle(PremiumPalette.red)
                    Text("\(visible.count) ngày lưu giữ · \(visible.reduce(0){$0+$1.photos.count+$1.videos.count}) khoảnh khắc")
                        .font(.system(size:11,design:.serif)).foregroundStyle(PremiumPalette.muted)
                }
                Spacer(minLength:0)
                if !expanded { Button { showFullTree = true } label: { Image(systemName:"arrow.up.left.and.arrow.down.right").font(.system(size:14,weight:.semibold)).frame(width:40,height:40).background { PremiumSurface(radius:12) } }.accessibilityLabel("Mở cây toàn màn hình") }
            }
            HStack(spacing:8) {
                Button { allYears = false } label: { filter("Năm \(String(year))",active:!allYears) }
                Button { allYears = true } label: { filter("Tất cả",active:allYears) }
            }
            Button { route = MemoryTreeRoute(date:selected) } label: {
                Label("Kỷ niệm ngày \(cal.component(.day,from:selected))/\(cal.component(.month,from:selected))",systemImage:"plus.circle")
                    .font(.system(size:14,weight:.semibold,design:.serif)).foregroundStyle(.white)
                    .frame(maxWidth:.infinity,minHeight:44).background { PremiumSurface(red:true,radius:19) }
            }
        }.padding(13).background { PremiumSurface(radius:18) }.buttonStyle(PremiumPressStyle())
    }
    private func filter(_ label:String,active:Bool) -> some View {
        Text(label).font(.system(size:13,weight:.semibold,design:.serif))
            .foregroundStyle(active ? Color.white : PremiumPalette.ink)
            .frame(maxWidth:.infinity,minHeight:36).background { PremiumSurface(red:active,radius:15) }
    }
    private var tree: some View {
        VStack(spacing:0) {
            if visible.isEmpty {
                VStack(spacing:10) {
                    Image(systemName:"leaf").font(.system(size:36,weight:.light)).foregroundStyle(accent)
                    Text("Hạt giống đầu tiên").font(.system(size:19,weight:.bold,design:.serif)).foregroundStyle(PremiumPalette.red)
                    Text("Thêm ảnh, video hoặc viết một câu chuyện để bắt đầu cây kỷ niệm của bạn.")
                        .font(.system(size:13,design:.serif)).multilineTextAlignment(.center).foregroundStyle(PremiumPalette.muted)
                }.padding(20).frame(maxWidth:.infinity).background { PremiumSurface(radius:18) }
            } else {
                ForEach(Array(monthGroups.enumerated()),id:\.offset) { _,group in
                    if let first = group.first {
                        Text("THÁNG \(cal.component(.month,from:first.date)) · \(String(cal.component(.year,from:first.date)))")
                            .font(.system(size:11,weight:.semibold,design:.serif)).tracking(1)
                            .foregroundStyle(PremiumPalette.red).padding(.horizontal,15).frame(height:32)
                            .background { PremiumSurface(radius:13) }.padding(.vertical,5)
                    }
                    ForEach(Array(group.enumerated()),id:\.element.id) { index,day in
                        MemoryBranchRow(day:day,left:index%2 == 0,selected:cal.isDate(day.date,inSameDayAs:selected),accent:accent) {
                            route = MemoryTreeRoute(date:day.date)
                        }
                    }
                }
                VStack(spacing:4) {
                    Image(systemName:"leaf.fill").font(.system(size:23)).foregroundStyle(accent)
                    Text("Mỗi ngày, một nhánh ký ức").font(.system(size:11,design:.serif)).foregroundStyle(PremiumPalette.muted)
                }.padding(.top,8).padding(.bottom,12)
            }
        }
    }
}

// The branch occupies a reserved central lane; cards never overlap the trunk.
private struct MemoryBranchRow: View {
    let day: MemoryTreeDay
    let left: Bool
    let selected: Bool
    let accent: Color
    let open: () -> Void
    private var c: Calendar { LunarCalendar.civil }
    var body: some View {
        HStack(alignment:.center,spacing:0) {
            if left { card; branch; dateLabel }
            else { dateLabel; branch; card }
        }
        .padding(.vertical,5)
        .background(alignment:.center) {
            Canvas { ctx,size in
                let x = size.width/2
                var p = Path()
                p.move(to:CGPoint(x:x,y:0))
                p.addCurve(to:CGPoint(x:x,y:size.height),control1:CGPoint(x:x+6,y:size.height*0.35),control2:CGPoint(x:x-6,y:size.height*0.65))
                ctx.stroke(p,with:.color(PremiumPalette.gold.opacity(0.64)),style:StrokeStyle(lineWidth:3,lineCap:.round))
                ctx.stroke(p,with:.color(accent.opacity(0.78)),style:StrokeStyle(lineWidth:1.3,lineCap:.round))
            }.allowsHitTesting(false).accessibilityHidden(true)
        }
    }
    private var branch: some View {
        Canvas { ctx,size in
            let mid = CGPoint(x:size.width/2,y:size.height/2)
            let edge = CGPoint(x:left ? 0 : size.width,y:mid.y-12)
            var p = Path()
            p.move(to:mid); p.addQuadCurve(to:edge,control:CGPoint(x:left ? 6 : size.width-6,y:mid.y+4))
            ctx.stroke(p,with:.color(accent),style:StrokeStyle(lineWidth:2,lineCap:.round))
            let r = CGRect(x:mid.x-4,y:mid.y-4,width:8,height:8)
            ctx.fill(Path(ellipseIn:r),with:.color(PremiumPalette.paper))
            ctx.stroke(Path(ellipseIn:r),with:.color(PremiumPalette.gold),lineWidth:1.4)
            var leaf = Path()
            leaf.move(to:CGPoint(x:mid.x,y:mid.y-18))
            leaf.addQuadCurve(to:CGPoint(x:mid.x+9,y:mid.y-29),control:CGPoint(x:mid.x+11,y:mid.y-16))
            leaf.addQuadCurve(to:CGPoint(x:mid.x,y:mid.y-18),control:CGPoint(x:mid.x-1,y:mid.y-27))
            ctx.fill(leaf,with:.color(accent.opacity(0.8)))
        }.frame(width:30,height:90).allowsHitTesting(false).accessibilityHidden(true)
    }
    private var dateLabel: some View {
        VStack(spacing:4) {
            Text(String(c.component(.day,from:day.date))).font(.system(size:30,weight:.bold,design:.serif)).monospacedDigit().foregroundStyle(PremiumPalette.red)
            Text("Tháng \(c.component(.month,from:day.date))").font(.system(size:11,weight:.semibold,design:.serif))
            Text("Âm \(LunarCalendar.convert(day.date).label)").font(.system(size:10,design:.serif)).foregroundStyle(PremiumPalette.muted)
            if selected { Text("Đang chọn").font(.system(size:9,weight:.semibold)).foregroundStyle(accent) }
        }.frame(maxWidth:.infinity).accessibilityElement(children:.combine)
    }
    private var card: some View {
        Button(action:open) {
            VStack(alignment:.leading,spacing:6) {
                if let cover = day.cover {
                    ZStack(alignment:.bottomTrailing) {
                        JournalThumbnail(url:cover,video:day.coverIsVideo,legacy:nil)
                        if day.coverIsVideo { Image(systemName:"play.circle.fill").foregroundStyle(.white).padding(5) }
                    }.frame(height:82).clipShape(RoundedRectangle(cornerRadius:8))
                } else {
                    Image(systemName:"book.closed").font(.system(size:25,weight:.light)).foregroundStyle(accent)
                        .frame(maxWidth:.infinity,minHeight:50)
                }
                Text(day.note.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty ? "Khoảnh khắc của ngày" : day.note)
                    .font(.system(size:12,weight:.medium,design:.serif)).lineLimit(3).foregroundStyle(PremiumPalette.ink)
                    .frame(maxWidth:.infinity,alignment:.leading)
                HStack(spacing:3) {
                    if !day.photos.isEmpty { Label("\(day.photos.count)",systemImage:"photo") }
                    if !day.videos.isEmpty { Label("\(day.videos.count)",systemImage:"video") }
                    Spacer(minLength:0)
                    Image(systemName:"chevron.right")
                }.font(.system(size:10)).foregroundStyle(PremiumPalette.muted)
            }.padding(9).frame(maxWidth:.infinity,alignment:.leading).background { PremiumSurface(radius:13) }
        }.buttonStyle(PremiumPressStyle()).accessibilityLabel("Mở kỷ niệm ngày \(c.component(.day,from:day.date)) tháng \(c.component(.month,from:day.date))")
    }
}

private struct MemoryTreeExpanded: View {
    let selected: Date
    let refreshDay: () -> Void
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        VStack(spacing:0) {
            HStack {
                Button { dismiss() } label: { Image(systemName:"chevron.left").frame(width:44,height:44).background { PremiumSurface(radius:14) } }
                Spacer()
                Text("Nhật ký cuộc đời").font(.system(size:22,weight:.bold,design:.serif)).foregroundStyle(PremiumPalette.red)
                Spacer()
                Color.clear.frame(width:44,height:44)
            }.padding(.horizontal,16).padding(.vertical,8)
            ScrollView { MemoryTreeTimeline(selected:selected,refreshDay:refreshDay,expanded:true).padding(16) }.scrollIndicators(.hidden)
        }.background { PremiumPaperBackground().ignoresSafeArea() }.buttonStyle(PremiumPressStyle())
    }
}

private struct MemoryTreeDayEditor: View {
    let date: Date
    @Environment(\.dismiss) private var dismiss
    @State private var note: String
    @State private var photo: UIImage?
    init(date:Date) {
        self.date = date
        let key = MemoryTreeStore.key(date)
        _note = State(initialValue:UserDefaults.standard.string(forKey:"note."+key) ?? "")
        _photo = State(initialValue:UIImage(contentsOfFile:MemoryTreeStore.legacyURL(key).path))
    }
    var body: some View {
        VStack(spacing:8) {
            HStack {
                Text("Trang kỷ niệm").font(.system(size:22,weight:.bold,design:.serif)).foregroundStyle(PremiumPalette.red)
                Spacer()
                Button("Xong") { dismiss() }.font(.system(size:14,weight:.semibold,design:.serif)).foregroundStyle(.white)
                    .padding(.horizontal,16).frame(height:44).background { PremiumSurface(red:true,radius:14) }
            }.padding(.horizontal,16).padding(.top,8)
            ScrollView {
                MemoryJournal(selected:date,note:Binding(get:{note},set:{ value in
                    note = value
                    UserDefaults.standard.set(value,forKey:"note."+MemoryTreeStore.key(date))
                }),legacyPhoto:photo,removeLegacy:{
                    do { try FileManager.default.removeItem(at:MemoryTreeStore.legacyURL(MemoryTreeStore.key(date))); photo = nil }
                    catch { }
                }).padding(16)
            }.scrollIndicators(.hidden)
        }.background { PremiumPaperBackground().ignoresSafeArea() }.buttonStyle(PremiumPressStyle()).presentationDetents([.large])
    }
}

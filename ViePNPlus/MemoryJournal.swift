import SwiftUI
import PhotosUI
import UIKit
import AVKit
import UniformTypeIdentifiers
import CoreTransferable

private struct JournalMovie: Transferable {
    let url: URL
    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(contentType:.movie) { movie in
            SentTransferredFile(movie.url)
        } importing: { received in
            let ext = received.file.pathExtension.isEmpty ? "mov" : received.file.pathExtension
            let copy = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).appendingPathExtension(ext)
            try FileManager.default.copyItem(at:received.file,to:copy)
            return Self(url:copy)
        }
    }
}

private struct JournalMedia: Identifiable {
    let url: URL
    var id: URL { url }
    var isVideo: Bool { url.pathExtension.lowercased() != "jpg" }
}

struct MemoryJournal: View {
    let selected: Date
    @Binding var note: String
    let legacyPhoto: UIImage?
    let removeLegacy: () -> Void
    @State private var entries: [JournalMedia] = []
    @State private var selection: [PhotosPickerItem] = []
    @State private var importing = false
    @State private var errorMessage: String?
    @State private var showGallery = false
    @State private var page = 0
    @State private var pendingRemoval: JournalMedia?
    private var folder: URL {
        let d = LunarCalendar.civil.dateComponents([.year,.month,.day],from:selected)
        return FileManager.default.urls(for:.documentDirectory,in:.userDomainMask)[0]
            .appendingPathComponent("LifeJournal",isDirectory:true)
            .appendingPathComponent("\(d.year ?? 0)-\(d.month ?? 0)-\(d.day ?? 0)",isDirectory:true)
    }
    private var photos: [JournalMedia] { entries.filter { !$0.isVideo } }
    private var videos: [JournalMedia] { entries.filter { $0.isVideo } }
    private var count: Int { entries.count + (legacyPhoto == nil ? 0 : 1) }
    private var title: String {
        let c = LunarCalendar.civil
        return "Kỷ niệm ngày \(c.component(.day,from:selected)) tháng \(c.component(.month,from:selected))"
    }
    var body: some View {
        VStack(spacing:10) {
            VStack(spacing:10) {
                Text(title).font(.system(size:18,weight:.bold,design:.serif))
                    .foregroundStyle(PremiumPalette.red).multilineTextAlignment(.center)
                HStack(spacing:4) {
                    Rectangle().fill(PremiumPalette.gold.opacity(0.45)).frame(height:1)
                    Image("premium_ornaments_divider").resizable().scaledToFit().frame(width:30,height:12)
                    Rectangle().fill(PremiumPalette.gold.opacity(0.45)).frame(height:1)
                }.padding(.horizontal,26)
                HStack(alignment:.top,spacing:10) {
                    collage.frame(maxWidth:.infinity)
                    Rectangle().fill(PremiumPalette.gold.opacity(0.3)).frame(width:1,height:112)
                    Text(note.isEmpty ? "Lưu lại câu chuyện và những khoảnh khắc đáng nhớ của ngày này." : note)
                        .font(.system(size:13,weight:.medium,design:.serif))
                        .foregroundStyle(PremiumPalette.ink).lineLimit(7)
                        .frame(maxWidth:.infinity,alignment:.topLeading)
                }
                Divider().overlay(PremiumPalette.gold.opacity(0.2))
                HStack(spacing:4) {
                    Label("\(photos.count + (legacyPhoto == nil ? 0 : 1)) ảnh",systemImage:"photo")
                    Spacer(minLength:2)
                    Label("\(videos.count) video",systemImage:"video")
                    Spacer(minLength:2)
                    Label("Ghi chú",systemImage:"square.and.pencil")
                }.font(.system(size:12,weight:.semibold,design:.serif))
                    .foregroundStyle(PremiumPalette.ink).lineLimit(1).minimumScaleFactor(0.75)
            }.padding(14)
                .background {
                    RoundedRectangle(cornerRadius:18).fill(PremiumPalette.paper)
                    Image("premium_frames_mountain_panel").resizable().opacity(0.62)
                    RoundedRectangle(cornerRadius:18).strokeBorder(PremiumPalette.gold.opacity(0.75),lineWidth:1.1)
                }
                .shadow(color:PremiumPalette.gold.opacity(0.23),radius:3,y:3)
            if count > 0 {
                Button { page = 0; showGallery = true } label: {
                    Label("Xem kỷ niệm trong ngày",systemImage:"play.circle")
                        .font(.system(size:15,weight:.semibold,design:.serif))
                        .foregroundStyle(.white).frame(maxWidth:295).frame(height:44)
                        .background { TornPaperButtonSurface(red:true) }
                }.buttonStyle(.plain)
            }
            PhotosPicker(selection:$selection,maxSelectionCount:20,matching:.any(of:[.images,.videos])) {
                Label(importing ? "Đang lưu…" : "Thêm ảnh & video",systemImage:"plus.circle")
                    .font(.system(size:14,weight:.semibold,design:.serif))
                    .foregroundStyle(count == 0 ? Color.white : PremiumPalette.ink)
                    .frame(maxWidth:295).frame(height:44)
                    .background { TornPaperButtonSurface(red:count == 0,seed:7) }
            }.buttonStyle(.plain).disabled(importing)
            VStack(alignment:.leading,spacing:7) {
                Label("Ghi chú trong ngày",systemImage:"square.and.pencil").font(.system(size:14,weight:.bold,design:.serif))
                TextField("Viết câu chuyện của bạn…",text:$note,axis:.vertical)
                    .font(.system(size:15,design:.serif)).lineLimit(3...7)
            }.padding(13).frame(maxWidth:.infinity,alignment:.leading)
                .background { RoundedRectangle(cornerRadius:12).fill(PremiumPalette.paper).overlay { RoundedRectangle(cornerRadius:12).strokeBorder(PremiumPalette.gold.opacity(0.45)) } }
        }
        .onAppear(perform:reload)
        .onChange(of:selection) { _,items in
            guard !items.isEmpty,!importing else { return }
            importing = true
            Task { await importItems(items) }
        }
        .alert("Không thể lưu kỷ niệm",isPresented:Binding(get:{errorMessage != nil},set:{if !$0 { errorMessage = nil }})) {
            Button("OK",role:.cancel) { errorMessage = nil }
        } message: { Text(errorMessage ?? "") }
        .fullScreenCover(isPresented:$showGallery) { gallery }
    }
    private var collage: some View {
        ZStack(alignment:.bottomTrailing) {
            if let first = photos.first {
                picture(first.url).frame(height:115).rotationEffect(.degrees(-3))
            } else if let legacyPhoto {
                framedImage(legacyPhoto).frame(height:115).rotationEffect(.degrees(-3))
            } else if !videos.isEmpty {
                Image(systemName:"play.rectangle.fill").font(.system(size:34)).foregroundStyle(PremiumPalette.gold)
                    .frame(maxWidth:.infinity).frame(height:115).background { TornPaperButtonSurface() }
            } else {
                VStack(spacing:6) {
                    Image(systemName:"photo.on.rectangle.angled").font(.system(size:27,weight:.light))
                    Text("Chưa có ảnh").font(.system(size:11,design:.serif))
                }.foregroundStyle(PremiumPalette.gold)
                    .frame(maxWidth:.infinity).frame(height:115).background { TornPaperButtonSurface() }
            }
            if photos.count > 1 {
                picture(photos[1].url).frame(width:55,height:48).rotationEffect(.degrees(7)).offset(x:3,y:-4)
            }
            if photos.count > 2 {
                picture(photos[2].url).frame(width:52,height:42).rotationEffect(.degrees(-6)).offset(x:1,y:3)
            }
        }.padding(4).accessibilityHidden(true)
    }
    @ViewBuilder private func picture(_ url:URL) -> some View {
        if let image = UIImage(contentsOfFile:url.path) { framedImage(image) }
        else { Color.clear }
    }
    private func framedImage(_ image:UIImage) -> some View {
        GeometryReader { g in
            Image(uiImage:image).resizable().scaledToFill()
                .frame(width:max(1,g.size.width-8),height:max(1,g.size.height-8)).clipped()
                .frame(width:g.size.width,height:g.size.height)
                .background { TornPaperButtonSurface() }
        }.clipShape(TornPaperShape()).shadow(color:.black.opacity(0.20),radius:2,y:2)
    }
    private var gallery: some View {
        VStack(spacing:12) {
            HStack {
                Button("Đóng") { showGallery = false }.padding(10).background { TornPaperButtonSurface() }
                Spacer()
                Text(count == 0 ? "0 / 0" : "\(min(page+1,count)) / \(count)").font(.headline)
                Spacer()
                if page < entries.count {
                    Button(role:.destructive) { pendingRemoval = entries[page] } label: {
                        Image(systemName:"trash").frame(width:44,height:44).background { TornPaperButtonSurface() }
                    }
                } else if legacyPhoto != nil {
                    Button("Xóa ảnh",role:.destructive) { removeLegacy(); showGallery = false }
                }
            }.padding(.horizontal)
            TabView(selection:$page) {
                ForEach(Array(entries.enumerated()),id:\.element.id) { index,item in
                    if item.isVideo { JournalVideo(url:item.url,active:page == index).tag(index) }
                    else if let image = UIImage(contentsOfFile:item.url.path) {
                        Image(uiImage:image).resizable().scaledToFit().tag(index)
                    } else { Text("Không thể mở ảnh").tag(index) }
                }
                if let legacyPhoto { Image(uiImage:legacyPhoto).resizable().scaledToFit().tag(entries.count) }
            }.tabViewStyle(.page(indexDisplayMode:.always))
            if !note.isEmpty { ScrollView { Text(note).font(.system(.body,design:.serif)).padding() }.frame(maxHeight:130) }
        }.padding(.vertical).foregroundStyle(PremiumPalette.ink)
            .background { PremiumPaperBackground().ignoresSafeArea() }
            .confirmationDialog("Xóa kỷ niệm này?",isPresented:Binding(get:{pendingRemoval != nil},set:{if !$0 { pendingRemoval = nil }}),titleVisibility:.visible) {
                Button("Xóa",role:.destructive) {
                    if let item = pendingRemoval {
                        do { try FileManager.default.removeItem(at:item.url); reload(); page = max(0,min(page,count-1)); if count == 0 { showGallery = false } }
                        catch { errorMessage = error.localizedDescription }
                    }
                    pendingRemoval = nil
                }
                Button("Hủy",role:.cancel) { pendingRemoval = nil }
            }
    }
    private func reload() {
        entries = ((try? FileManager.default.contentsOfDirectory(at:folder,includingPropertiesForKeys:nil,options:[.skipsHiddenFiles])) ?? [])
            .sorted { $0.lastPathComponent < $1.lastPathComponent }.map { JournalMedia(url:$0) }
    }
    @MainActor private func importItems(_ items:[PhotosPickerItem]) async {
        let destination = folder
        var failed = 0
        defer { reload(); selection = []; importing = false; if failed > 0 { errorMessage = "\(failed) mục chưa được lưu. Vui lòng thử lại." } }
        do { try FileManager.default.createDirectory(at:destination,withIntermediateDirectories:true) }
        catch { failed = items.count; return }
        for item in items {
            do {
                let name = String(format:"%020.0f",Date().timeIntervalSince1970*1_000_000)+"-"+UUID().uuidString
                if item.supportedContentTypes.contains(where:{$0.conforms(to:.movie)}) {
                    guard let movie = try await item.loadTransferable(type:JournalMovie.self) else { throw CocoaError(.fileReadCorruptFile) }
                    defer { try? FileManager.default.removeItem(at:movie.url) }
                    try FileManager.default.moveItem(at:movie.url,to:destination.appendingPathComponent(name).appendingPathExtension(movie.url.pathExtension))
                } else {
                    guard let data = try await item.loadTransferable(type:Data.self),let image = UIImage(data:data),let jpeg = image.jpegData(compressionQuality:0.9) else { throw CocoaError(.fileReadCorruptFile) }
                    try jpeg.write(to:destination.appendingPathComponent(name).appendingPathExtension("jpg"),options:.atomic)
                }
            } catch { failed += 1 }
        }
    }
}

private struct JournalVideo: View {
    let url: URL
    let active: Bool
    @State private var player: AVPlayer?
    var body: some View {
        VideoPlayer(player:player).onAppear { player = AVPlayer(url:url) }
            .onChange(of:active) { _,value in if !value { player?.pause() } }
            .onDisappear { player?.pause(); player = nil }
    }
}

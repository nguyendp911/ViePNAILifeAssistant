import SwiftUI
import PhotosUI
import UIKit
import AVKit
import UniformTypeIdentifiers
import CoreTransferable
import ImageIO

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
    @State private var confirmLegacyRemoval = false
    @State private var editingStory = false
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
                Text(title)
                    .font(.system(size:17,weight:.bold,design:.serif))
                    .foregroundStyle(PremiumPalette.red)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal:false,vertical:true)
                    .frame(maxWidth:.infinity)
                HStack(spacing:6) {
                    Rectangle().fill(PremiumPalette.gold.opacity(0.35)).frame(height:1)
                    Image("premium_ornaments_divider").resizable().scaledToFit().frame(width:24,height:10)
                    Rectangle().fill(PremiumPalette.gold.opacity(0.35)).frame(height:1)
                }.padding(.horizontal,20)
                ViewThatFits(in:.horizontal) {
                    HStack(alignment:.top,spacing:10) {
                        collage.frame(width:124,height:112)
                        Rectangle().fill(PremiumPalette.gold.opacity(0.22)).frame(width:1,height:112)
                        story.frame(minWidth:100,maxWidth:.infinity,alignment:.topLeading)
                    }
                    VStack(alignment:.leading,spacing:10) {
                        collage.frame(height:130)
                        story.frame(maxWidth:.infinity,alignment:.leading)
                    }
                }
                Rectangle().fill(PremiumPalette.gold.opacity(0.25)).frame(height:1)
                HStack(spacing:4) {
                    metric("\(photos.count + (legacyPhoto == nil ? 0 : 1)) ảnh","photo")
                    metric("\(videos.count) video","video")
                    metric("Ghi chú","square.and.pencil")
                }
            }
            .padding(14)
            .frame(maxWidth:.infinity)
            .background { PremiumSurface(radius:18) }
            if count > 0 {
                Button { page = 0; showGallery = true } label: {
                    Label("Xem kỷ niệm trong ngày",systemImage:"play.circle")
                        .font(.system(size:15,weight:.semibold,design:.serif))
                        .foregroundStyle(.white).frame(maxWidth:285).frame(height:41)
                        .background { PremiumSurface(red:true,radius:20) }
                }.buttonStyle(PremiumPressStyle())
            }
            PhotosPicker(selection:$selection,maxSelectionCount:20,matching:.any(of:[.images,.videos])) {
                Label(importing ? "Đang lưu…" : "Thêm ảnh & video",systemImage:"plus.circle")
                    .font(.system(size:14,weight:.semibold,design:.serif))
                    .foregroundStyle(count == 0 ? Color.white : PremiumPalette.ink)
                    .frame(maxWidth:285).frame(height:41)
                    .background { PremiumSurface(red:count == 0,radius:20) }
            }.buttonStyle(PremiumPressStyle()).disabled(importing)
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
    private var story: some View {
        Text(note.isEmpty ? "Lưu lại câu chuyện và những khoảnh khắc đáng nhớ của ngày này." : note)
            .font(.system(size:13,weight:.medium,design:.serif))
            .foregroundStyle(PremiumPalette.ink)
            .lineLimit(5)
            .fixedSize(horizontal:false,vertical:true)
    }
    private func metric(_ title:String,_ icon:String) -> some View {
        HStack(spacing:4) {
            Image(systemName:icon).foregroundStyle(PremiumPalette.gold)
            Text(title).foregroundStyle(PremiumPalette.ink)
        }
        .font(.system(size:11,weight:.semibold,design:.serif))
        .lineLimit(1).minimumScaleFactor(0.7)
        .frame(maxWidth:.infinity,minHeight:24)
    }
    private var collage: some View {
        GeometryReader { g in
            let w = g.size.width
            let h = g.size.height
            ZStack(alignment:.bottomTrailing) {
                Group {
                    if let first = photos.first {
                        picture(first.url)
                    } else if let legacyPhoto {
                        framedImage(legacyPhoto)
                    } else {
                        VStack(spacing:5) {
                            Image(systemName:videos.isEmpty ? "photo.on.rectangle.angled" : "play.rectangle.fill")
                                .font(.system(size:26,weight:.light))
                            Text(videos.isEmpty ? "Chưa có ảnh" : "Video").font(.system(size:11,design:.serif))
                        }.foregroundStyle(PremiumPalette.gold)
                            .frame(maxWidth:.infinity,maxHeight:.infinity)
                            .background { PremiumSurface(radius:10) }
                    }
                }.frame(width:max(1,w-12),height:max(1,h-12))
                    .rotationEffect(.degrees(-2))
                    .frame(width:w,height:h,alignment:.topLeading)
                if photos.count > 2 {
                    picture(photos[2].url).frame(width:42,height:37)
                        .rotationEffect(.degrees(-3)).offset(x:-5,y:-24)
                }
                if photos.count > 1 {
                    picture(photos[1].url).frame(width:49,height:42)
                        .rotationEffect(.degrees(3)).offset(x:-3,y:-3)
                }
            }.frame(width:w,height:h).clipped()
        }.accessibilityHidden(true)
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
                .background { PremiumSurface(radius:12) }
        }.clipShape(RoundedRectangle(cornerRadius:8)).shadow(color:.black.opacity(0.20),radius:2,y:2)
    }
    private var gallery: some View {
        GeometryReader { geo in
            let compact = geo.size.height < 650
            VStack(spacing:0) {
                galleryHeader
                ScrollView(showsIndicators:false) {
                    VStack(spacing:14) {
                        galleryDate
                        galleryPage(height:max(205,min(geo.size.height * (compact ? 0.45 : 0.48),440)))
                        galleryFilmstrip
                        galleryStory
                    }
                    .padding(.horizontal,16)
                    .padding(.top,10)
                    .padding(.bottom,16)
                    .frame(maxWidth:550)
                    .frame(maxWidth:.infinity)
                }
                galleryFooter
            }
            .frame(width:geo.size.width,height:geo.size.height)
        }
        .foregroundStyle(PremiumPalette.ink)
        .background { PremiumPaperBackground().ignoresSafeArea() }
        .buttonStyle(PremiumPressStyle())
        .confirmationDialog("Xóa kỷ niệm này?",isPresented:Binding(get:{pendingRemoval != nil || confirmLegacyRemoval},set:{if !$0 { pendingRemoval = nil; confirmLegacyRemoval = false }}),titleVisibility:.visible) {
            Button("Xóa",role:.destructive) {
                if let item = pendingRemoval {
                    do {
                        try FileManager.default.removeItem(at:item.url)
                        reload()
                        page = max(0,min(page,count-1))
                        if count == 0 { showGallery = false }
                    } catch { errorMessage = error.localizedDescription }
                } else if confirmLegacyRemoval {
                    removeLegacy()
                    page = max(0,entries.count-1)
                    if entries.isEmpty { showGallery = false }
                }
                pendingRemoval = nil
                confirmLegacyRemoval = false
            }
            Button("Hủy",role:.cancel) { pendingRemoval = nil; confirmLegacyRemoval = false }
        } message: { Text("Chỉ xóa bản lưu trong ViePN Plus+, không xóa ảnh gốc trong thư viện.") }
        .sheet(isPresented:$editingStory) {
            VStack(spacing:16) {
                HStack {
                    Text("Câu chuyện của ngày").font(.system(size:22,weight:.bold,design:.serif)).foregroundStyle(PremiumPalette.red)
                    Spacer()
                    Button("Xong") { editingStory = false }
                        .font(.system(size:14,weight:.semibold,design:.serif)).foregroundStyle(.white)
                        .padding(.horizontal,16).frame(height:44)
                        .background { PremiumSurface(red:true,radius:14) }
                }
                TextEditor(text:$note).font(.system(size:17,design:.serif))
                    .scrollContentBackground(.hidden)
                    .padding(10)
                    .background { PremiumSurface(radius:14) }
            }
            .padding(20)
            .background { PremiumPaperBackground().ignoresSafeArea() }
            .presentationDetents([.large])
        }
    }
    private var galleryHeader: some View {
        HStack(spacing:10) {
            Button { showGallery = false } label: {
                Image(systemName:"chevron.left").font(.system(size:17,weight:.semibold))
                    .frame(width:44,height:44).background { PremiumSurface(radius:14) }
            }.accessibilityLabel("Quay lại")
            Spacer(minLength:0)
            VStack(spacing:3) {
                Text("Nhật ký thời gian").font(.system(size:21,weight:.bold,design:.serif))
                    .foregroundStyle(PremiumPalette.red).lineLimit(1).minimumScaleFactor(0.75)
                Text("V I E P N   P L U S +").font(.system(size:8,weight:.semibold)).foregroundStyle(PremiumPalette.gold)
            }
            Spacer(minLength:0)
            Menu {
                Button { editingStory = true } label: { Label("Sửa câu chuyện",systemImage:"square.and.pencil") }
                Button(role:.destructive) {
                    if entries.indices.contains(page) { pendingRemoval = entries[page] }
                    else if legacyPhoto != nil { confirmLegacyRemoval = true }
                } label: { Label("Xóa mục đang xem",systemImage:"trash") }
            } label: {
                Image(systemName:"ellipsis").font(.system(size:19,weight:.semibold))
                    .frame(width:44,height:44).background { PremiumSurface(radius:14) }
            }.accessibilityLabel("Tùy chọn kỷ niệm")
        }
        .padding(.horizontal,16).padding(.vertical,8)
    }
    private var galleryDate: some View {
        let c = LunarCalendar.civil
        let lunar = LunarCalendar.convert(selected)
        return HStack(spacing:12) {
            VStack(spacing:0) {
                Text(String(c.component(.day,from:selected)))
                    .font(.system(size:35,weight:.bold,design:.serif)).monospacedDigit().foregroundStyle(PremiumPalette.red)
                Text("THÁNG \(c.component(.month,from:selected))")
                    .font(.system(size:9,weight:.semibold)).tracking(1)
            }.frame(width:76)
            Rectangle().fill(PremiumPalette.gold.opacity(0.35)).frame(width:1,height:44)
            VStack(alignment:.leading,spacing:5) {
                Text("\(c.component(.day,from:selected))/\(c.component(.month,from:selected))/\(c.component(.year,from:selected))")
                    .font(.system(size:16,weight:.bold,design:.serif))
                Text("Âm lịch · \(lunar.label)")
                    .font(.system(size:12,design:.serif)).foregroundStyle(PremiumPalette.muted)
                    .lineLimit(2)
            }
            Spacer(minLength:0)
            Image("premium_icons_lotus").resizable().scaledToFit().frame(width:33,height:33).opacity(0.8)
        }
        .padding(10)
        .background { PremiumSurface(radius:16) }
    }
    private func galleryPage(height:CGFloat) -> some View {
        VStack(spacing:8) {
            TabView(selection:$page) {
                ForEach(Array(entries.enumerated()),id:\.element.id) { index,item in
                    if item.isVideo {
                        JournalVideo(url:item.url,active:page == index).tag(index)
                    } else {
                        JournalPhotoPage(url:item.url,legacy:nil).tag(index)
                    }
                }
                if let legacyPhoto { JournalPhotoPage(url:nil,legacy:legacyPhoto).tag(entries.count) }
            }
            .tabViewStyle(.page(indexDisplayMode:.never))
            .frame(height:height)
            .clipShape(RoundedRectangle(cornerRadius:8))
            .background(Color.black.opacity(0.035),in:RoundedRectangle(cornerRadius:8))
            HStack(spacing:8) {
                galleryArrow(-1)
                Spacer()
                Text("KHOẢNH KHẮC \(count == 0 ? 0 : min(page+1,count)) / \(count)")
                    .font(.system(size:10,weight:.semibold)).tracking(1)
                    .foregroundStyle(PremiumPalette.muted).lineLimit(1).minimumScaleFactor(0.75)
                Spacer()
                galleryArrow(1)
            }
        }
        .padding(10)
        .background { PremiumSurface(radius:16) }
        .overlay { RoundedRectangle(cornerRadius:16).strokeBorder(PremiumPalette.gold.opacity(0.18),lineWidth:0.6) }
        .shadow(color:PremiumPalette.ink.opacity(0.10),radius:5,y:3)
    }
    private func galleryArrow(_ delta:Int) -> some View {
        Button {
            withAnimation(.easeInOut(duration:0.22)) { page = min(max(0,page+delta),max(0,count-1)) }
        } label: {
            Image(systemName:delta < 0 ? "chevron.left" : "chevron.right")
                .font(.system(size:13,weight:.semibold))
                .frame(width:44,height:36).background { PremiumSurface(radius:12) }
        }
        .disabled(delta < 0 ? page <= 0 : page >= count-1)
        .opacity((delta < 0 ? page <= 0 : page >= count-1) ? 0.38 : 1)
        .accessibilityLabel(delta < 0 ? "Ảnh trước" : "Ảnh tiếp theo")
    }
    private var galleryFilmstrip: some View {
        VStack(alignment:.leading,spacing:7) {
            HStack {
                Text("Những khoảnh khắc").font(.system(size:14,weight:.bold,design:.serif))
                Spacer()
                Text("\(photos.count + (legacyPhoto == nil ? 0 : 1)) ảnh · \(videos.count) video")
                    .font(.system(size:11,design:.serif)).foregroundStyle(PremiumPalette.muted)
            }
            ScrollViewReader { proxy in
                ScrollView(.horizontal,showsIndicators:false) {
                    HStack(spacing:8) {
                        ForEach(Array(entries.enumerated()),id:\.element.id) { index,item in
                            thumbnail(index:index,url:item.url,video:item.isVideo,legacy:nil).id(index)
                        }
                        if let legacyPhoto {
                            thumbnail(index:entries.count,url:nil,video:false,legacy:legacyPhoto).id(entries.count)
                        }
                    }.padding(2)
                }
                .onAppear { proxy.scrollTo(page,anchor:.center) }
                .onChange(of:page) { _,value in withAnimation(.easeInOut(duration:0.2)) { proxy.scrollTo(value,anchor:.center) } }
            }
        }.padding(12).background { PremiumSurface(radius:14) }
    }
    private func thumbnail(index:Int,url:URL?,video:Bool,legacy:UIImage?) -> some View {
        Button {
            withAnimation(.easeInOut(duration:0.22)) { page = index }
        } label: {
            ZStack(alignment:.bottomTrailing) {
                JournalThumbnail(url:url,video:video,legacy:legacy)
                if video { Image(systemName:"play.circle.fill").foregroundStyle(.white).padding(4) }
            }
            .frame(width:58,height:66).clipped()
            .clipShape(RoundedRectangle(cornerRadius:6))
            .padding(3)
            .background(page == index ? PremiumPalette.red : Color.white,in:RoundedRectangle(cornerRadius:9))
            .overlay { RoundedRectangle(cornerRadius:9).strokeBorder(PremiumPalette.gold.opacity(page == index ? 1 : 0.45),lineWidth:page == index ? 1.6 : 0.7) }
        }.accessibilityLabel("Khoảnh khắc \(index+1)").accessibilityAddTraits(page == index ? .isSelected : [])
    }
    private var galleryStory: some View {
        VStack(alignment:.leading,spacing:10) {
            HStack {
                Image(systemName:"book.closed").foregroundStyle(PremiumPalette.gold)
                Text("Câu chuyện của ngày").font(.system(size:16,weight:.bold,design:.serif)).foregroundStyle(PremiumPalette.red)
                Spacer()
                Button { editingStory = true } label: {
                    Image(systemName:"square.and.pencil").font(.system(size:15)).frame(width:44,height:36)
                        .background { PremiumSurface(radius:12) }
                }.accessibilityLabel("Sửa câu chuyện")
            }
            Rectangle().fill(PremiumPalette.gold.opacity(0.25)).frame(height:1)
            Text(note.isEmpty ? "Viết đôi dòng để lưu giữ cảm xúc của ngày hôm nay…" : note)
                .font(.system(size:16,design:.serif))
                .foregroundStyle(note.isEmpty ? PremiumPalette.muted : PremiumPalette.ink)
                .lineSpacing(5).frame(maxWidth:.infinity,alignment:.leading)
                .fixedSize(horizontal:false,vertical:true)
        }.padding(14).background { PremiumSurface(radius:16) }
    }
    private var galleryFooter: some View {
        Button { showGallery = false } label: {
            Label("Trở về trang lịch",systemImage:"calendar")
                .font(.system(size:14,weight:.semibold,design:.serif))
                .foregroundStyle(.white).frame(maxWidth:285).frame(height:44)
                .background { PremiumSurface(red:true,radius:20) }
        }.frame(maxWidth:.infinity).padding(.horizontal,16).padding(.vertical,8)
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


// Decode thumbnails at display size, not the full camera resolution.
private struct JournalThumbnail: View {
    let url: URL?
    let video: Bool
    let legacy: UIImage?
    @State private var image: UIImage?
    var body: some View {
        GeometryReader { g in
            ZStack {
                PremiumPalette.paper
                if let image = image ?? legacy {
                    Image(uiImage:image).resizable().scaledToFill()
                        .frame(width:g.size.width,height:g.size.height).clipped()
                } else {
                    Image(systemName:video ? "film" : "photo").foregroundStyle(PremiumPalette.gold)
                }
            }.frame(width:g.size.width,height:g.size.height).clipped()
        }
        .task(id:url) {
            image = nil
            guard let url else { return }
            if video {
                let generator = AVAssetImageGenerator(asset:AVURLAsset(url:url))
                generator.appliesPreferredTrackTransform = true
                generator.maximumSize = CGSize(width:220,height:220)
                if let result = try? await generator.image(at:.zero) {
                    if !Task.isCancelled { image = UIImage(cgImage:result.image) }
                }
            } else {
                let result = await Task.detached(priority:.utility) {
                    journalDownsample(url,maximum:220)
                }.value
                if !Task.isCancelled { image = result }
            }
        }
    }
}
private func journalDownsample(_ url:URL,maximum:Int) -> UIImage? {
    guard let source = CGImageSourceCreateWithURL(url as CFURL,nil),
          let cg = CGImageSourceCreateThumbnailAtIndex(source,0,[
            kCGImageSourceCreateThumbnailFromImageAlways:true,
            kCGImageSourceCreateThumbnailWithTransform:true,
            kCGImageSourceThumbnailMaxPixelSize:maximum
          ] as CFDictionary) else { return nil }
    return UIImage(cgImage:cg)
}
private struct JournalPhotoPage: View {
    let url: URL?
    let legacy: UIImage?
    @State private var image: UIImage?
    @State private var zoom: CGFloat = 1
    @State private var failed = false
    var body: some View {
        GeometryReader { g in
            ZStack {
                if let image = image ?? legacy {
                    Image(uiImage:image).resizable().scaledToFit()
                        .frame(width:g.size.width,height:g.size.height)
                        .scaleEffect(zoom)
                        .onTapGesture(count:2) { withAnimation(.easeInOut(duration:0.2)) { zoom = zoom == 1 ? 2 : 1 } }
                        .gesture(MagnifyGesture().onChanged { value in zoom = min(3,max(1,value.magnification)) })
                        .accessibilityLabel("Ảnh kỷ niệm")
                } else if failed {
                    Label("Không thể mở ảnh",systemImage:"photo")
                } else {
                    ProgressView().tint(PremiumPalette.gold)
                }
            }.frame(width:g.size.width,height:g.size.height).clipped()
        }
        .task(id:url) {
            zoom = 1; failed = false; image = nil
            guard let url else { return }
            let result = await Task.detached(priority:.userInitiated) {
                journalDownsample(url,maximum:2400)
            }.value
            if !Task.isCancelled { image = result; failed = result == nil }
        }
    }
}

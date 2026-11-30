import SwiftUI

private struct ChromeThemeKey: EnvironmentKey { static let defaultValue: Theme = .original }
private struct ChromeMotionKey: EnvironmentKey { static let defaultValue = true }
extension EnvironmentValues {
    var chromeTheme: Theme {
        get { self[ChromeThemeKey.self] }
        set { self[ChromeThemeKey.self] = newValue }
    }
    var chromeMotion: Bool {
        get { self[ChromeMotionKey.self] }
        set { self[ChromeMotionKey.self] = newValue }
    }
}

struct SeasonalChrome {
    let accent: Color
    let wash: Color
    let motif: Int
    static func resolve(_ theme:Theme) -> Self {
        switch theme {
        case .auto,.original: return .init(accent:Color(red:0.72,green:0.29,blue:0.38),wash:Color(red:1,green:0.91,blue:0.88),motif:0)
        case .spring: return .init(accent:Color(red:0.65,green:0.18,blue:0.12),wash:Color(red:1,green:0.91,blue:0.80),motif:1)
        case .summer: return .init(accent:Color(red:0.10,green:0.48,blue:0.43),wash:Color(red:0.88,green:0.96,blue:0.92),motif:2)
        case .autumn: return .init(accent:Color(red:0.68,green:0.36,blue:0.13),wash:Color(red:1,green:0.91,blue:0.76),motif:3)
        case .christmas: return .init(accent:Color(red:0.18,green:0.40,blue:0.31),wash:Color(red:0.89,green:0.95,blue:0.94),motif:4)
        case .mai: return .init(accent:Color(red:0.70,green:0.48,blue:0.10),wash:Color(red:1,green:0.95,blue:0.76),motif:5)
        case .lantern: return .init(accent:Color(red:0.70,green:0.20,blue:0.16),wash:Color(red:1,green:0.90,blue:0.81),motif:6)
        }
    }
}

// Native vector ornaments. Each mark uses a normalized 24-point canvas;
// decoration stays in the border and never changes the content's layout.
private func drawMotif(_ context:GraphicsContext, at p:CGPoint, size:CGFloat, angle:Double, chrome:SeasonalChrome, opacity:Double) {
    var c = context
    c.translateBy(x:p.x,y:p.y)
    c.rotate(by:.radians(angle))
    c.scaleBy(x:size/24,y:size/24)
    c.opacity = opacity
    let ink = chrome.accent
    let gold = PremiumPalette.gold
    switch chrome.motif {
    case 0,5:
        for n in 0..<5 {
            var petal = c
            petal.rotate(by:.degrees(Double(n)*72))
            petal.fill(Path(ellipseIn:CGRect(x:-3.4,y:-10,width:6.8,height:9)),with:.color(ink.opacity(0.83)))
        }
        c.fill(Path(ellipseIn:CGRect(x:-2,y:-2,width:4,height:4)),with:.color(gold))
    case 1,6:
        let r = CGRect(x:-7,y:-8,width:14,height:16)
        c.fill(Path(roundedRect:r,cornerRadius:5),with:.color(ink.opacity(0.85)))
        c.stroke(Path(roundedRect:r,cornerRadius:5),with:.color(gold),lineWidth:0.9)
        var lines = Path()
        for x in [-3.0,3.0] { lines.move(to:CGPoint(x:x,y:-6)); lines.addLine(to:CGPoint(x:x,y:6)) }
        lines.move(to:CGPoint(x:-5,y:-9)); lines.addLine(to:CGPoint(x:5,y:-9))
        lines.move(to:CGPoint(x:0,y:8)); lines.addLine(to:CGPoint(x:0,y:12))
        c.stroke(lines,with:.color(gold),lineWidth:1)
    case 2,3:
        var leaf = Path()
        leaf.move(to:CGPoint(x:-9,y:8))
        leaf.addQuadCurve(to:CGPoint(x:9,y:-9),control:CGPoint(x:-10,y:-9))
        leaf.addQuadCurve(to:CGPoint(x:-9,y:8),control:CGPoint(x:12,y:7))
        leaf.closeSubpath()
        c.fill(leaf,with:.color(ink.opacity(0.8)))
        var vein = Path(); vein.move(to:CGPoint(x:-9,y:8)); vein.addLine(to:CGPoint(x:7,y:-7))
        c.stroke(vein,with:.color(gold),lineWidth:0.9)
        if chrome.motif == 2 {
            var wave = Path(); wave.move(to:CGPoint(x:-11,y:10))
            wave.addQuadCurve(to:CGPoint(x:10,y:10),control:CGPoint(x:0,y:4))
            c.stroke(wave,with:.color(ink),lineWidth:1)
        }
    default:
        for n in 0..<6 {
            var arm = c; arm.rotate(by:.degrees(Double(n)*60))
            var line = Path(); line.move(to:.zero); line.addLine(to:CGPoint(x:0,y:-10))
            line.move(to:CGPoint(x:-3,y:-6)); line.addLine(to:CGPoint(x:0,y:-8)); line.addLine(to:CGPoint(x:3,y:-6))
            arm.stroke(line,with:.color(ink),style:StrokeStyle(lineWidth:1.1,lineCap:.round,lineJoin:.round))
        }
    }
}

struct SeasonalBorder: View {
    let radius: CGFloat
    @Environment(\.chromeTheme) private var theme
    var body: some View {
        let chrome = SeasonalChrome.resolve(theme)
        Canvas { context,size in
            // Buttons and small badges keep their existing gold borders.
            guard size.height >= 67, size.width >= 125 else { return }
            let inset:CGFloat = 9
            let points = [CGPoint(x:inset,y:inset),CGPoint(x:size.width-inset,y:inset),CGPoint(x:inset,y:size.height-inset),CGPoint(x:size.width-inset,y:size.height-inset)]
            for (i,p) in points.enumerated() {
                drawMotif(context,at:p,size:13,angle:Double(i)*0.65,chrome:chrome,opacity:0.85)
            }
            for y in [CGFloat(5),size.height-5] {
                var path = Path()
                path.move(to:CGPoint(x:22,y:y)); path.addLine(to:CGPoint(x:size.width*0.42,y:y))
                path.move(to:CGPoint(x:size.width*0.58,y:y)); path.addLine(to:CGPoint(x:size.width-22,y:y))
                context.stroke(path,with:.color(chrome.accent.opacity(0.24)),lineWidth:0.65)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius:radius))
        .allowsHitTesting(false).accessibilityHidden(true)
    }
}

struct SeasonalAmbient: View {
    @Environment(\.chromeTheme) private var theme
    @Environment(\.chromeMotion) private var motion
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var phase
    var body: some View {
        if motion && !reduceMotion && phase == .active {
            TimelineView(.animation(minimumInterval:1.0/24.0)) { timeline in
                Canvas { context,size in
                    let chrome = SeasonalChrome.resolve(theme)
                    let t = timeline.date.timeIntervalSinceReferenceDate
                    // Restricted to the side margins, avoiding the date grid.
                    for n in 0..<12 {
                        let speed = 12.0 + Double(n%4)*3
                        let travel = Double(size.height+40)
                        let y = (t*speed+Double(n)*travel/12).truncatingRemainder(dividingBy:travel)-20
                        let side = n%2 == 0 ? 1.0 : -1.0
                        let sway = sin(t*0.55+Double(n))*5
                        let x = side > 0 ? 9+sway : Double(size.width)-9+sway
                        drawMotif(context,at:CGPoint(x:x,y:y),size:CGFloat(6+n%4*2),angle:t*0.18+Double(n),chrome:chrome,opacity:0.42)
                    }
                }
            }
            .allowsHitTesting(false).accessibilityHidden(true)
        }
    }
}
struct PremiumPressStyle: ButtonStyle {
    @Environment(\.chromeMotion) private var motion
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    func makeBody(configuration:Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && motion && !reduceMotion ? 0.975 : 1)
            .opacity(configuration.isPressed ? 0.86 : 1)
            .animation(motion && !reduceMotion ? .easeOut(duration:0.16) : nil,value:configuration.isPressed)
    }
}
struct SeasonalReveal: ViewModifier {
    @Environment(\.chromeMotion) private var motion
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var appeared = false
    func body(content:Content) -> some View {
        content.opacity(!motion || reduceMotion || appeared ? 1 : 0)
            .offset(y:!motion || reduceMotion || appeared ? 0 : 6)
            .onAppear {
                withAnimation(motion && !reduceMotion ? .easeOut(duration:0.26) : nil) { appeared = true }
            }
    }
}
extension View {
    func seasonalReveal() -> some View { modifier(SeasonalReveal()) }
}
struct SelectedDayGlow: View {
    @Environment(\.chromeMotion) private var motion
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var phase
    var body: some View {
        if motion && !reduceMotion && phase == .active {
            TimelineView(.animation(minimumInterval:1.0/15.0)) { t in
                let strength = (sin(t.date.timeIntervalSinceReferenceDate*1.8)+1)/2
                RoundedRectangle(cornerRadius:8).strokeBorder(Color.yellow.opacity(0.18+strength*0.38),lineWidth:1.7)
            }.allowsHitTesting(false).accessibilityHidden(true)
        }
    }
}

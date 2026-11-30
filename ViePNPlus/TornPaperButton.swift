import SwiftUI

// Stable irregular contours, drawn at native display resolution. No scaling of a
// raster sprite, no random changes during animation, and no new artwork files.
struct TornPaperShape: Shape {
    var seed: Int = 3
    func path(in rect: CGRect) -> Path {
        let r = rect.insetBy(dx:2,dy:2)
        guard r.width > 1, r.height > 1 else { return Path() }
        let corners = [CGPoint(x:r.minX,y:r.minY),CGPoint(x:r.maxX,y:r.minY),CGPoint(x:r.maxX,y:r.maxY),CGPoint(x:r.minX,y:r.maxY)]
        var p = Path()
        let amplitude = min(CGFloat(2.1), r.height * 0.08)
        for edge in 0..<4 {
            let a = corners[edge], b = corners[(edge+1)%4]
            let dx = b.x-a.x, dy = b.y-a.y
            let length = max(1,hypot(dx,dy))
            let steps = max(4,Int(length/3.5))
            for i in 0..<steps {
                let t = CGFloat(i)/CGFloat(steps)
                let hash = (i*73 + edge*137 + seed*37 + i*i*17)%101
                let ripple = (CGFloat(hash)/50-1)*amplitude
                let q = CGPoint(x:a.x+dx*t-dy/length*ripple,y:a.y+dy*t+dx/length*ripple)
                if edge == 0 && i == 0 { p.move(to:q) } else { p.addLine(to:q) }
            }
        }
        p.closeSubpath()
        return p
    }
}

struct TornPaperButtonSurface: View {
    var red = false
    var tint: Color? = nil
    var seed = 3
    var body: some View {
        let shape = TornPaperShape(seed:seed)
        let colors: [Color] = red
            ? [tint ?? Color(red:0.70,green:0.17,blue:0.14),PremiumPalette.red]
            : [Color(red:1,green:0.98,blue:0.92),Color(red:0.94,green:0.86,blue:0.72)]
        shape.fill(LinearGradient(colors:colors,startPoint:.topLeading,endPoint:.bottomTrailing))
            .overlay {
                Image("premium_backgrounds_paper_clouds_01").resizable().scaledToFill()
                    .opacity(red ? 0.12 : 0.24).clipShape(shape)
            }
            .overlay { shape.stroke(Color(red:1,green:0.97,blue:0.88),lineWidth:1.3) }
            .shadow(color:Color(red:0.31,green:0.17,blue:0.07).opacity(0.30),radius:2,x:0,y:2)
            .shadow(color:PremiumPalette.gold.opacity(0.16),radius:4,x:0,y:3)
            .allowsHitTesting(false).accessibilityHidden(true)
    }
}

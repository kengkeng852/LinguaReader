import SwiftUI
extension Color {
    static let midnight=Color(red:0.105,green:0.126,blue:0.23)
    static let iris=Color(red:0.28,green:0.28,blue:0.68)
    static let lilac=Color(red:0.79,green:0.79,blue:1)
    static let amber=Color(red:1,green:0.80,blue:0.45)
    static let parchment=Color(red:0.992,green:0.978,blue:0.946)
}
struct NightSky:View {
    var coast=false
    var body:some View {
        Canvas { ctx,sz in
            let w=sz.width,h=sz.height
            let ink=Color.midnight
            func circle(_ x:CGFloat,_ y:CGFloat,_ r:CGFloat,_ c:Color){
                ctx.fill(Path(ellipseIn:CGRect(x:x-r,y:y-r,width:2*r,height:2*r)),with:.color(c))
            }
            func shape(_ pts:[CGPoint],_ color:Color){
                var path=Path()
                path.addLines(pts);path.closeSubpath()
                ctx.fill(path,with:.color(color))
            }
            ctx.fill(Path(CGRect(origin:.zero,size:sz)),with:.color(coast ? Color(red:0.16,green:0.36,blue:0.41) : Color(red:0.22,green:0.24,blue:0.49)))
            for i in 1...62 {
                let x=w*CGFloat((i*7919)%101)/101
                let y=h*CGFloat((i*i*527)%127)/184
                circle(x,y,i%5==0 ? 1.6:0.76,.amber.opacity(i%3==0 ? 0.7:1))
            }
            let r=min(h*0.195,w*0.18)
            circle(w*0.67,h*0.33,r,.amber)
            for j in 0...2 {
                var pts=[CGPoint(x:0,y:h)]
                for i in 0...50 {
                    let t=CGFloat(i)/50
                    let wave=sin(t*6+CGFloat(j*3))*0.085+cos(t*17+CGFloat(j))*0.026
                    let y=h*(0.64+CGFloat(j)*0.118+wave)
                    pts.append(CGPoint(x:w*t,y:y))
                }
                pts.append(CGPoint(x:w,y:h))
                shape(pts,[Color.lilac.opacity(0.42),ink.opacity(0.58),ink][j])
            }
            let count=coast ? 1:5
            if !coast {
                shape([CGPoint(x:w*0.12,y:h),CGPoint(x:w*0.17,y:h*0.7),CGPoint(x:w*0.41,y:h*0.55),CGPoint(x:w*0.72,y:h*0.75),CGPoint(x:w*0.81,y:h)],ink)
            }
            for i in 0..<count {
                let x=w*(coast ? 0.40:0.18+CGFloat(i)*0.102)
                let top=h*(coast ? 0.31:[0.56,0.48,0.36,0.54,0.45][i])
                let d=min(w*0.063,h*0.075)
                shape([CGPoint(x:x-d,y:h),CGPoint(x:x-d*0.72,y:top),CGPoint(x:x+d*0.72,y:top),CGPoint(x:x+d,y:h)],ink)
                shape([CGPoint(x:x-d,y:top),CGPoint(x:x,y:top-d*(coast ? 0.9:2.9)),CGPoint(x:x+d,y:top)],ink)
                if !coast && i==2 {
                    let roof=top-d*2.9
                    shape([CGPoint(x:x-0.7,y:roof+2),CGPoint(x:x,y:roof-10),CGPoint(x:x+14,y:roof-7),CGPoint(x:x+0.7,y:roof-4),CGPoint(x:x+0.7,y:roof+2)],ink)
                }
                for k in 0...2 {
                    let y=top+d*(0.5+CGFloat(k)*1.5)
                    ctx.fill(Path(roundedRect:CGRect(x:x-d*0.14,y:y,width:d*0.28,height:d*0.58),cornerRadius:2),with:.color(.amber))
                }
            }
            if !coast {
                let dark=Color(red:0.066,green:0.084,blue:0.18)
                shape([CGPoint(x:0,y:h),CGPoint(x:0,y:h*0.84),CGPoint(x:w*0.15,y:h*0.78),CGPoint(x:w*0.38,y:h*0.74),CGPoint(x:w*0.77,y:h*0.85),CGPoint(x:w,y:h*0.64),CGPoint(x:w,y:h)],dark)
                var river=Path()
                river.move(to:CGPoint(x:w*0.48,y:h*0.77))
                river.addCurve(to:CGPoint(x:w*0.63,y:h*0.89),control1:CGPoint(x:w*0.66,y:h*0.82),control2:CGPoint(x:w*0.32,y:h*0.84))
                river.addQuadCurve(to:CGPoint(x:w*0.58,y:h),control:CGPoint(x:w*0.84,y:h*0.93))
                river.addLine(to:CGPoint(x:w*0.42,y:h))
                river.addQuadCurve(to:CGPoint(x:w*0.57,y:h*0.90),control:CGPoint(x:w*0.77,y:h*0.91))
                river.addCurve(to:CGPoint(x:w*0.48,y:h*0.77),control1:CGPoint(x:w*0.31,y:h*0.84),control2:CGPoint(x:w*0.63,y:h*0.82))
                ctx.fill(river,with:.color(Color.lilac.opacity(0.7)))
            }
            for i in 0..<28 {
                let x=CGFloat((i*13)%29)*w/28
                if !coast && x>w*0.39 && x<w*0.73 {continue}
                let d=h*CGFloat(1+i%5)*0.021
                let y=h*(0.84+0.08*cos(x*0.04))
                shape([CGPoint(x:x-d*0.55,y:h),CGPoint(x:x,y:y-d),CGPoint(x:x+d*0.55,y:h)],ink)
            }
        }.accessibilityHidden(true)
    }
}

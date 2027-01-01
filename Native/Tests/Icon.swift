import AppKit

let rgb = CGColorSpaceCreateDeviceRGB()
let g = CGContext(data:nil, width:1024, height:1024, bitsPerComponent:8, bytesPerRow:4096,
                  space:rgb, bitmapInfo:CGImageAlphaInfo.noneSkipLast.rawValue)!
func color(_ n:UInt32) -> CGColor {
    CGColor(red:CGFloat(n>>16)/255, green:CGFloat((n>>8)&255)/255, blue:CGFloat(n&255)/255, alpha:1)
}
g.setFillColor(color(0xDED9FF))
g.fill(CGRect(x:0,y:0,width:1024,height:1024))
// Centre the letter by its ink bounds.
let face = CommandLine.arguments.dropFirst().first ?? "ChalkboardSE-Bold"
let font = CTFontCreateWithName(face as CFString, 800, nil)
var character: UniChar = 82
var glyph: CGGlyph = 0
precondition(CTFontGetGlyphsForCharacters(font,&character,&glyph,1))
let letter = CTFontCreatePathForGlyph(font,glyph,nil)!
let bounds = letter.boundingBoxOfPath
let scale = min(576/bounds.height,650/bounds.width)
g.translateBy(x:512,y:512)
g.scaleBy(x:scale,y:scale)
g.translateBy(x:-bounds.midX,y:-bounds.midY)
g.addPath(letter)
g.setFillColor(color(0x292442))
g.fillPath()
let data = NSBitmapImageRep(cgImage:g.makeImage()!).representation(using:.png,properties:[:])!
let output = CommandLine.arguments.dropFirst(2).first ?? "Resources/Assets.xcassets/AppIcon.appiconset/Icon.png"
try data.write(to:URL(fileURLWithPath:output))

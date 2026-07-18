import AppKit
import Foundation

guard CommandLine.arguments.count == 2 else {
  fputs("Usage: generate-dmg-background.swift <output.png>\n", stderr)
  exit(64)
}

let width: CGFloat = 720
let height: CGFloat = 500
let image = NSImage(size: NSSize(width: width, height: height))

func color(_ red: Int, _ green: Int, _ blue: Int, alpha: CGFloat = 1) -> NSColor {
  NSColor(
    calibratedRed: CGFloat(red) / 255,
    green: CGFloat(green) / 255,
    blue: CGFloat(blue) / 255,
    alpha: alpha
  )
}

func fill(_ rect: NSRect, with fillColor: NSColor) {
  fillColor.setFill()
  NSBezierPath(rect: rect).fill()
}

func drawText(
  _ value: String,
  in rect: NSRect,
  font: NSFont,
  textColor: NSColor,
  alignment: NSTextAlignment = .left
) {
  let paragraph = NSMutableParagraphStyle()
  paragraph.alignment = alignment
  value.draw(in: rect, withAttributes: [
    .font: font,
    .foregroundColor: textColor,
    .paragraphStyle: paragraph,
  ])
}

image.lockFocusFlipped(true)

let background = color(247, 249, 248)
let header = color(255, 255, 255)
let footer = color(241, 245, 244)
let graphite = color(47, 51, 56)
let secondary = color(103, 112, 118)
let divider = color(220, 226, 224)
let coral = color(239, 94, 86)
let teal = color(46, 151, 151)

fill(NSRect(x: 0, y: 0, width: width, height: height), with: background)
fill(NSRect(x: 0, y: 0, width: width, height: 104), with: header)
fill(NSRect(x: 0, y: 342, width: width, height: 158), with: footer)
fill(NSRect(x: 0, y: 103, width: width, height: 1), with: divider)
fill(NSRect(x: 0, y: 341, width: width, height: 1), with: divider)
fill(NSRect(x: 40, y: 24, width: 34, height: 5), with: coral)
fill(NSRect(x: 78, y: 24, width: 34, height: 5), with: teal)

drawText(
  "安装 Paletide",
  in: NSRect(x: 40, y: 37, width: 260, height: 38),
  font: .systemFont(ofSize: 27, weight: .semibold),
  textColor: graphite
)
drawText(
  "把 Paletide 拖到右侧「应用程序」文件夹",
  in: NSRect(x: 40, y: 75, width: 500, height: 24),
  font: .systemFont(ofSize: 14, weight: .regular),
  textColor: secondary
)

drawText(
  "拖动安装",
  in: NSRect(x: 270, y: 165, width: 180, height: 30),
  font: .systemFont(ofSize: 18, weight: .semibold),
  textColor: coral,
  alignment: .center
)

let arrow = NSBezierPath()
arrow.move(to: NSPoint(x: 276, y: 235))
arrow.line(to: NSPoint(x: 446, y: 235))
arrow.lineWidth = 8
arrow.lineCapStyle = .round
coral.setStroke()
arrow.stroke()

let arrowHead = NSBezierPath()
arrowHead.move(to: NSPoint(x: 446, y: 235))
arrowHead.line(to: NSPoint(x: 420, y: 213))
arrowHead.line(to: NSPoint(x: 420, y: 257))
arrowHead.close()
coral.setFill()
arrowHead.fill()

drawText(
  "使用说明与许可",
  in: NSRect(x: 60, y: 377, width: 430, height: 26),
  font: .systemFont(ofSize: 14, weight: .medium),
  textColor: graphite
)
drawText(
  "安装帮助、隐私说明、素材授权与第三方声明",
  in: NSRect(x: 60, y: 404, width: 430, height: 22),
  font: .systemFont(ofSize: 12, weight: .regular),
  textColor: secondary
)
fill(NSRect(x: 40, y: 375, width: 4, height: 52), with: teal)

image.unlockFocus()

guard let tiff = image.tiffRepresentation,
  let representation = NSBitmapImageRep(data: tiff),
  let png = representation.representation(using: .png, properties: [:])
else {
  fputs("Could not render the DMG background.\n", stderr)
  exit(1)
}

try png.write(to: URL(fileURLWithPath: CommandLine.arguments[1]), options: .atomic)

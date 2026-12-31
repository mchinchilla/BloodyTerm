// Dibuja un SVG en un PNG cuadrado con transparencia: icon.swift entrada.svg salida.png tamaño
import AppKit
let a = CommandLine.arguments, n = Int(a[3])!
guard let im = NSImage(contentsOfFile: a[1]) else { exit(1) }
let r = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: n, pixelsHigh: n, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
let rr = r.retagging(with: .sRGB)!
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rr)
NSGraphicsContext.current!.imageInterpolation = .high
im.draw(in: NSRect(x: 0, y: 0, width: n, height: n))
NSGraphicsContext.current!.flushGraphics()
try! rr.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: a[2]))

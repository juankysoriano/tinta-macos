import AppKit

@main struct Bench {
  static func main() {
    let w = 3840
    let h = 2160
    let ctx = CGContext(
      data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
      space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    let area = CGRect(x: 0, y: 0, width: w, height: h)
    let image = Fiber.image
    ctx.interpolationQuality = .none
    func draw(_ texture: Double) {
      ctx.clear(area)
      ctx.setAlpha(texture * 0.195)
      ctx.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height), byTiling: true)
      ctx.flush()
    }
    draw(1)
    let t = CFAbsoluteTimeGetCurrent()
    for i in 1...120 { draw(Double(i) / 120) }
    print("120 CPU redraws, ms", 1000 * (CFAbsoluteTimeGetCurrent() - t))
    let layer = TextureLayer(bounds: area)
    layer.update(scale: 1, texture: Settings.textureOpacity(at: 1))
    let start = CFAbsoluteTimeGetCurrent()
    for i in 1...120 {
      layer.update(scale: 1, texture: Settings.textureOpacity(at: Double(i) / 120))
      CATransaction.flush()
    }
    print("120 layer property updates (CPU only), ms", 1000 * (CFAbsoluteTimeGetCurrent() - start))
  }
}

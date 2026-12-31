import CoreGraphics
import Foundation

enum Fiber {
  static let size = 512
  static let image = make()
  // A repeatable tile. Every scale wraps on the same boundary.
  private static func make() -> CGImage {
    var seed: UInt64 = 5_126_534
    func random() -> Double {
      seed = seed &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
      return Double(seed >> 40) / 16_777_216 - 0.5
    }
    let noise = (0..<size * size).map { _ in random() }
    func sample(_ x: Int, _ y: Int) -> Double { noise[(y & (size - 1)) * size + (x & (size - 1))] }
    func field(_ x: Int, _ y: Int, _ sx: Int, _ sy: Int) -> Double {
      let a = x / sx
      let b = y / sy
      let fx = Double(x % sx) / Double(sx)
      let fy = Double(y % sy) / Double(sy)
      let c = (a + 1) % (size / sx)
      let d = (b + 1) % (size / sy)
      return (sample(a, b) * (1 - fx) + sample(c, b) * fx) * (1 - fy)
        + (sample(a, d) * (1 - fx) + sample(c, d) * fx) * fy
    }
    var result = [UInt8]()
    result.reserveCapacity(size * size)
    for y in 0..<size {
      for x in 0..<size {
        let speck = sample(x, y)
        let pulp = field(x, y, 2, 2)
        let mass = field(x, y, 8, 8)
        let fiber = field(x, y, 16, 2)
        // Soft cotton. Correlated neighbours replace harsh digital white noise.
        let wisps = field(y, x, 32, 2) * 0.085 + field(x, y, 32, 1) * 0.08
        let base = speck * 0.42 + pulp * 0.54 + fiber * 0.20 + mass * 0.19
        let fleck = sample(x - 1, y) * 0.12 + sample(x + 1, y) * 0.12
        let v = 0.54 + base + wisps + fleck
        result.append(UInt8(min(1, max(0, v)) * 255))
      }
    }
    let source = CGDataProvider(data: Data(result) as CFData)!
    return CGImage(
      width: size, height: size, bitsPerComponent: 8, bitsPerPixel: 8, bytesPerRow: size,
      space: CGColorSpaceCreateDeviceGray(), bitmapInfo: [], provider: source, decode: nil,
      shouldInterpolate: false, intent: .defaultIntent)!
  }
}

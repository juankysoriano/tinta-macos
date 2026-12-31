import CoreGraphics
import Foundation

enum Fiber {
  // One texel per physical display pixel, including Retina displays.
  static func size(for material: PaperMaterial) -> Int {
    switch material {
    case .cotton, .book: 1024
    default: 512
    }
  }

  // Immutable, lazily built tiles shared by the picker and every screen.
  static let image = make(.cotton)
  private static let linen = make(.linen)
  private static let rice = make(.rice)
  private static let book = make(.book)
  private static let watercolor = make(.watercolor)

  static func image(for material: PaperMaterial) -> CGImage {
    switch material {
    case .cotton: image
    case .linen: linen
    case .rice: rice
    case .book: book
    case .watercolor: watercolor
    }
  }

  private static let softCotton = soften(image, diffusion: 0.43, compression: 0.16)
  private static let softBook = soften(book, diffusion: 0.25, compression: 0.34)

  static func softenedImage(for material: PaperMaterial) -> CGImage? {
    switch material {
    case .cotton: softCotton
    case .book: softBook
    default: nil
    }
  }

  // Diffuse isolated flecks without losing the larger fibres. The filter wraps at the seams.
  private static func soften(_ image: CGImage, diffusion: Double, compression: Double) -> CGImage {
    let size = image.width
    let source = [UInt8](image.dataProvider!.data! as Data)
    func value(_ x: Int, _ y: Int) -> Int {
      Int(source[(y & (size - 1)) * size + (x & (size - 1))])
    }
    var result = [UInt8]()
    result.reserveCapacity(source.count)
    for y in 0..<size {
      for x in 0..<size {
        let v = value(x, y)
        let cross = value(x - 1, y) + value(x + 1, y) + value(x, y - 1) + value(x, y + 1)
        let top = value(x - 1, y - 1) + value(x + 1, y - 1)
        let bottom = value(x - 1, y + 1) + value(x + 1, y + 1)
        let average = Double(4 * v + 2 * cross + top + bottom) / 16
        let delta = Double(v) + diffusion * (average - Double(v)) - 137
        let scaled = delta / 118
        let soft = 137 + delta / (1 + compression * scaled * scaled)
        result.append(UInt8(clamping: Int(soft.rounded())))
      }
    }
    return tile(result, size: size)
  }

  private static func make(_ material: PaperMaterial) -> CGImage {
    let size = size(for: material)
    var seed: UInt64 = 5_126_534
    func random() -> Double {
      seed = seed &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
      return Double(seed >> 40) / 16_777_216 - 0.5
    }
    let noise = (0..<size * size).map { _ in random() }
    func index(_ x: Int, _ y: Int) -> Int { (y & (size - 1)) * size + (x & (size - 1)) }
    func sample(_ x: Int, _ y: Int) -> Double { noise[index(x, y)] }
    // Interpolate on periodic grids so every edge joins its neighbour.
    func field(_ x: Int, _ y: Int, _ sx: Int, _ sy: Int) -> Double {
      let x = x & (size - 1), y = y & (size - 1)
      let a = x / sx
      let b = y / sy
      let fx = Double(x % sx) / Double(sx)
      let fy = Double(y % sy) / Double(sy)
      let c = (a + 1) & (size / sx - 1)
      let d = (b + 1) & (size / sy - 1)
      return (sample(a, b) * (1 - fx) + sample(c, b) * fx) * (1 - fy)
        + (sample(a, d) * (1 - fx) + sample(c, d) * fx) * fy
    }

    // Tapered threads in a loose cotton mat or aligned with the grain of a book page.
    // Splat each sample across adjacent pixels to avoid hard ends and staircase edges.
    var threads = [Double]()
    if material == .cotton || material == .book {
      let cotton = material == .cotton
      threads = .init(repeating: 0, count: size * size)
      // Two samples per pixel on each curve retain fine threads at oblique angles.
      let count = size * size / (cotton ? 8 : 18)
      for _ in 0..<count {
        let startX = (random() + 0.5) * Double(size)
        let startY = (random() + 0.5) * Double(size)
        let angle = random() * (cotton ? .pi : 0.52)
        let dx = cos(angle), dy = sin(angle)
        let length = cotton ? 3.5 + (random() + 0.5) * 6.5 : 7 + (random() + 0.5) * 13
        let steps = Int(ceil(2 * length))
        let curve = random() * (cotton ? 2.8 : 1.6)
        let strength = random() * (cotton ? 0.86 : 0.61) * length / Double(steps)
        for i in 1..<steps {
          let t = Double(i) / Double(steps)
          let taper = 4 * t * (1 - t)
          let px = startX + dx * length * t - dy * curve * taper
          let py = startY + dy * length * t + dx * curve * taper
          let x = Int(floor(px)), y = Int(floor(py))
          let u = px - Double(x), v = py - Double(y)
          let a = strength * taper
          threads[index(x, y)] += a * (1 - u) * (1 - v)
          threads[index(x + 1, y)] += a * u * (1 - v)
          threads[index(x, y + 1)] += a * (1 - u) * v
          threads[index(x + 1, y + 1)] += a * u * v
        }
      }
    }

    func surface(_ x: Int, _ y: Int) -> Double {
      field(x, y, 4, 4) + field(x + 27, y + 71, 8, 8) * 0.84 + field(x, y, 16, 16) * 0.52
    }
    // A soft edge and its offset highlight give the rice paper a pressed square grain.
    func edge(_ angle: Double) -> Double {
      let a = 0.5 + 0.5 * cos(angle)
      let b = a * a
      return b * b * b * b
    }
    func grid(_ x: Double, _ y: Double) -> Double {
      let a = edge(x), b = edge(y)
      return a + b - a * b
    }
    let step = 2 * Double.pi / Double(size)
    var result = [UInt8]()
    result.reserveCapacity(size * size)
    for y in 0..<size {
      for x in 0..<size {
        let speck = sample(x, y)
        let pulp = field(x, y, 2, 2)
        let mass = field(x, y, 8, 8)
        let fiber = field(x, y, 16, 2)
        let relief: Double
        switch material {
        case .cotton:
          let tufts = field(x + 13, y + 23, 4, 4) * 0.35 + 0.19 * mass
          let nap = threads[index(x, y)]
          let shoulder = threads[index(x - 1, y)] + threads[index(x, y - 1)]
          relief = tufts + 0.36 * pulp + 0.16 * speck + 0.86 * nap + 0.13 * shoulder
        case .linen:
          // Alternate the over/under threads and vary the spacing along the weave.
          let warp = Double(x) * step * 44 + 1.8 * field(x, y, 8, 32)
          let weft = Double(y) * step * 48 + 1.7 * field(y, x, 8, 32)
          let thread = 0.14 * cos(2 * warp) + 0.13 * cos(2 * weft)
          let crossing = 0.17 * cos(warp) * cos(weft)
          relief = thread + crossing + 0.27 * speck + 0.28 * pulp + 0.19 * fiber
        case .rice:
          let u = Double(x) * step * 40 + 0.54 * field(x, y, 16, 32)
          let v = Double(y) * step * 40 + 0.54 * field(y + 17, x, 16, 32)
          let press = grid(u + 0.75, v + 0.75) - grid(u, v)
          relief = 0.28 * press + 0.24 * speck + 0.28 * pulp + 0.17 * mass + 0.13 * fiber
        case .book:
          let press = 0.39 * field(x + 11, y + 37, 4, 2) + 0.20 * fiber
          let body = 0.29 * field(x + 19, y + 5, 8, 4) + 0.18 * mass
          relief = press + body + 0.23 * speck + 0.34 * pulp + threads[index(x, y)]
        case .watercolor:
          // Low-angle light catches the raised edges of cold-pressed paper.
          let slope = surface(x - 1, y - 1) - surface(x + 1, y + 1)
          relief = 0.67 * slope + 0.25 * speck + 0.26 * pulp + 0.12 * mass
        }
        let v = 0.54 + relief
        result.append(UInt8(min(1, max(0, v)) * 255))
      }
    }
    return tile(result, size: size)
  }

  private static func tile(_ result: [UInt8], size: Int) -> CGImage {
    let source = CGDataProvider(data: Data(result) as CFData)!
    return CGImage(
      width: size, height: size, bitsPerComponent: 8, bitsPerPixel: 8, bytesPerRow: size,
      space: CGColorSpaceCreateDeviceGray(), bitmapInfo: [], provider: source, decode: nil,
      shouldInterpolate: false, intent: .defaultIntent)!
  }
}

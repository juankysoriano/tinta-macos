import Foundation
import QuartzCore

@main struct MaterialChecks {
  static func main() throws {
    // Older display.v1 and personal.v1 payloads have no material field.
    var original = Settings()
    original.schedule.automatic = true
    original.grain = 0.63
    original.warm[Tone.sunset.rawValue] = 0.58
    original.language = "es"
    let encoder = JSONEncoder(), decoder = JSONDecoder()
    let data = try encoder.encode(original)
    let legacy = try JSONSerialization.jsonObject(with: data) as! [String: Any]
    precondition(legacy["material"] == nil)
    var settings = try decoder.decode(Settings.self, from: data)
    precondition(settings == original && settings.paperMaterial == .cotton)

    let previous: [(String, PaperMaterial)] = [
      ("Verjurado", .rice), ("Clásico", .rice), ("Washi", .book), ("Unknown", .cotton),
    ]
    for (name, replacement) in previous {
      var draft = legacy
      draft["material"] = name
      let migrated = try decoder.decode(
        Settings.self, from: JSONSerialization.data(withJSONObject: draft))
      precondition(migrated.paperMaterial == replacement)
      precondition(migrated.grain == original.grain && migrated.warm == original.warm)
      precondition(migrated.schedule == original.schedule && migrated.language == original.language)
      precondition(migrated.system == original.system)
    }

    let layer = TextureLayer(bounds: CGRect(x: 0, y: 0, width: 1440, height: 900))
    let rows = layer.root.sublayers!.first as! CAReplicatorLayer
    let columns = rows.sublayers!.first as! CAReplicatorLayer
    let tile = columns.sublayers!.first!
    layer.update(scale: 0.5, texture: 0)
    precondition(tile.contents == nil && tile.opacity == 0)
    precondition(columns.instanceCount == 3 && rows.instanceCount == 2)

    var textures = Set<Data>()
    for material in PaperMaterial.allCases {
      settings.chooseMaterial(material)
      precondition(settings.paperMaterial == material && settings.system)
      precondition(settings.schedule == original.schedule && settings.warm == original.warm)
      precondition(settings.grain == original.grain)
      let saved = try decoder.decode(Settings.self, from: encoder.encode(settings))
      precondition(saved == settings)
      for preset in Preset.allCases {
        precondition(preset.applying(to: settings).paperMaterial == material)
      }

      let image = Fiber.image(for: material)
      let side = material == .cotton || material == .book ? 1024 : 512
      precondition(image.width == side && image.height == side)
      precondition(image.bitsPerPixel == 8 && image === Fiber.image(for: material))
      let bytes = image.dataProvider!.data! as Data
      precondition(textures.insert(bytes).inserted)
      // Comparable average luminance and contrast keep changes in texture subtle.
      let mean = Double(bytes.reduce(0) { $0 + Int($1) }) / Double(bytes.count)
      let variance = bytes.reduce(0.0) { $0 + pow(Double($1) - mean, 2) } / Double(bytes.count)
      precondition((132...142).contains(mean) && (35...55).contains(sqrt(variance)))
      layer.update(scale: 0.5, texture: settings.textureOpacity, material: material)
      precondition((tile.contents as AnyObject?) === image && tile.opacity == Float(settings.textureOpacity))
      precondition(tile.bounds.width == CGFloat(side) / 2)
      precondition(columns.instanceCount == (side == 1024 ? 3 : 6))
      precondition(rows.instanceCount == (side == 1024 ? 2 : 4))
      let soft = Fiber.softenedImage(for: material)
      precondition((soft != nil) == (material == .cotton || material == .book))
      if let soft {
        let smooth = soft.dataProvider!.data! as Data
        let average = Double(smooth.reduce(0) { $0 + Int($1) }) / Double(smooth.count)
        let reduced = smooth.reduce(0.0) { $0 + pow(Double($1) - average, 2) } / Double(smooth.count)
        precondition(abs(average - mean) < 1 && reduced < variance && reduced > variance * 0.45)
        print(material.rawValue, "grain contrast at maximum", sqrt(variance), "→", sqrt(reduced))
      }
      for step in Array(0...100) + [95, 80, 65, 0, 100] {
        let opacity = Settings.textureOpacity(at: Double(step) / 100)
        layer.update(scale: 0.5, texture: opacity, material: material)
        let overlay = columns.sublayers?.dropFirst().first
        let top = overlay?.isHidden == false ? Double(overlay!.opacity) : 0
        precondition((tile.contents as AnyObject?) === image)
        precondition(abs(top + Double(tile.opacity) * (1 - top) - opacity) < 1e-7)
        if let soft, step > 65 {
          precondition(top > 0 && (overlay?.contents as AnyObject?) === soft)
          precondition(overlay?.frame == tile.frame && soft.width == side && soft.height == side)
          if step == 100 { precondition(tile.opacity == 0) }
        } else {
          precondition(top == 0 && tile.opacity == Float(opacity))
        }
      }
    }

    settings.grain = 0
    precondition(settings.textureOpacity == 0)
    settings.chooseMaterial(.cotton)
    precondition(settings.grain == 0.5 && settings.paperMaterial == .cotton)
    layer.update(scale: 1, texture: 0, material: .cotton)
    precondition(tile.opacity == 0 && columns.instanceCount == 2 && rows.instanceCount == 1)
    layer.update(scale: 1, texture: settings.textureOpacity, material: .cotton)
    precondition((tile.contents as AnyObject?) === Fiber.image)
    print("OK · old settings · \(textures.count) distinct materials · zero intensity · cached tiles")
  }
}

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
      ("Verjurado", .classic), ("Washi", .book), ("Unknown", .cotton),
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
    precondition(columns.instanceCount == 6 && rows.instanceCount == 4)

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
      precondition(image.width == Fiber.size && image.height == Fiber.size)
      precondition(image.bitsPerPixel == 8 && image === Fiber.image(for: material))
      let bytes = image.dataProvider!.data! as Data
      precondition(textures.insert(bytes).inserted)
      // Comparable average luminance and contrast keep changes in texture subtle.
      let mean = Double(bytes.reduce(0) { $0 + Int($1) }) / Double(bytes.count)
      let variance = bytes.reduce(0.0) { $0 + pow(Double($1) - mean, 2) } / Double(bytes.count)
      if material == .classic {
        // Preserve the darker, more pronounced grain of the first release.
        precondition((126...128).contains(mean) && (58...60).contains(sqrt(variance)))
      } else {
        precondition((132...142).contains(mean) && (35...55).contains(sqrt(variance)))
      }
      layer.update(scale: 0.5, texture: settings.textureOpacity, material: material)
      precondition((tile.contents as AnyObject?) === image && tile.opacity == Float(settings.textureOpacity))
      for step in 0...100 {
        let opacity = Double(step) * 0.00195
        layer.update(scale: 0.5, texture: opacity, material: material)
        precondition((tile.contents as AnyObject?) === image && tile.opacity == Float(opacity))
      }
    }

    settings.grain = 0
    precondition(settings.textureOpacity == 0)
    settings.chooseMaterial(.cotton)
    precondition(settings.grain == 0.5 && settings.paperMaterial == .cotton)
    layer.update(scale: 1, texture: 0, material: .cotton)
    precondition(tile.opacity == 0 && columns.instanceCount == 3 && rows.instanceCount == 2)
    layer.update(scale: 1, texture: settings.textureOpacity, material: .cotton)
    precondition((tile.contents as AnyObject?) === Fiber.image)
    print("OK · old settings · \(textures.count) distinct materials · zero intensity · cached tiles")
  }
}

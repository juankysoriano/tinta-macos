import Foundation

enum Tone: String, Codable, CaseIterable, Identifiable {
  case paper = "Papel"
  case sunset = "Ocaso"
  case amber = "Ámbar"
  case ember = "Brasa"
  case red = "Rojo"
  var id: String { rawValue }
  // White-point samples from the public Phos screen demo, expressed in sRGB.
  var white: Int {
    switch self {
    case .paper: 0xFDF8EE
    case .sunset: 0xF7DCAE
    case .amber: 0xF0B468
    case .ember: 0xE48A44
    case .red: 0xD4432B
    }
  }
  var rgb: (Double, Double, Double) {
    (Double((white >> 16) & 255) / 255, Double((white >> 8) & 255) / 255, Double(white & 255) / 255)
  }
}
extension Date {
  var minuteOfDay: Int {
    let c = Calendar.current
    return c.component(.hour, from: self) * 60 + c.component(.minute, from: self)
  }
}
struct Phase: Codable, Equatable {
  var minute: Int
  var tone: Tone
}
struct Schedule: Codable, Equatable {
  var automatic = false
  var manual = Tone.paper
  var phases = [
    Phase(minute: 420, tone: .paper), Phase(minute: 1080, tone: .amber),
    Phase(minute: 1320, tone: .ember),
  ]
  func current(_ minute: Int) -> Tone {
    guard automatic else { return manual }
    let sorted = phases.sorted { $0.minute < $1.minute }
    return sorted.last(where: { $0.minute <= minute })?.tone ?? sorted.last?.tone ?? manual
  }
}

enum PaperMaterial: String, Codable, CaseIterable, Identifiable {
  case cotton = "Algodón"
  case linen = "Lino"
  case rice = "Arroz"
  case book = "Libro"
  case watercolor = "Acuarela"
  var id: String { rawValue }

  // Preserve other display settings when opening a profile from an earlier build.
  init(from decoder: Decoder) throws {
    let name = try decoder.singleValueContainer().decode(String.self)
    switch name {
    case "Verjurado", "Clásico": self = .rice
    case "Washi": self = .book
    default: self = PaperMaterial(rawValue: name) ?? .cotton
    }
  }
}

struct Settings: Codable, Equatable {
  var language: String?
  var selection: Preset?
  static func matteValue(_ value: Float, amount: Float) -> Float {
    value + amount * (0.028 - 0.116 * value - 0.132 * value * value * value)
  }
  var luminance: Double { (1 - dim * 0.88) * (1 - matte * 0.22) }
  static func textureOpacity(at grain: Double) -> Double { 0.195 * grain * (0.72 + 0.28 * grain) }
  var textureOpacity: Double { Self.textureOpacity(at: grain) }
  var english: Bool {
    language == "en"
      || (language == nil && Locale.preferredLanguages.first?.hasPrefix("es") != true)
  }
  var system = false
  var schedule = Schedule()
  var gray = true
  var dim = 0.0
  var matte = 0.25
  var grain = 0.38
  var strength = 1.0
  var warm: [String: Double] = [:]

  // Existing display and personal settings have no material key.
  private var material: PaperMaterial?
  var paperMaterial: PaperMaterial { material ?? .cotton }

  mutating func chooseMaterial(_ choice: PaperMaterial) {
    material = choice
    if grain == 0 { grain = 0.5 }
    system = true
  }

  var brightness: Double {
    get { 1 - dim }
    set { dim = 1 - newValue }
  }
  func intensity(_ tone: Tone) -> Double {
    min(1, max(0, warm[tone.rawValue] ?? (tone == .red ? 0.79 : strength)))
  }
  func rgb(for tone: Tone) -> (Double, Double, Double) {
    let v = tone.rgb
    let strength = intensity(tone)
    return (1 - (1 - v.0) * strength, 1 - (1 - v.1) * strength, 1 - (1 - v.2) * strength)
  }
}

enum Preset: String, CaseIterable, Codable, Identifiable {
  case book = "Lectura"
  case desk = "Trabajo"
  case dusk = "Atardecer"
  case night = "Noche"
  case late = "Madrugada"
  var id: String { rawValue }
  var values:
    (tone: Tone, light: Double, matte: Double, grain: Double, strength: Double, gray: Bool)
  {
    switch self {
    case .book: (.paper, 0.96, 0.46, 0.42, 1, true)
    case .desk: (.paper, 1, 0.19, 0.17, 0.65, false)
    case .dusk: (.sunset, 0.97, 0.28, 0.30, 1, true)
    case .night: (.amber, 0.87, 0.29, 0.24, 1, true)
    case .late: (.ember, 0.76, 0.25, 0.14, 1, true)
    }
  }
  func applying(to base: Settings) -> Settings {
    var s = base
    let v = values
    s.system = true
    s.schedule.manual = v.tone
    s.schedule.automatic = false
    s.brightness = v.light
    s.matte = v.matte
    s.grain = v.grain
    s.gray = v.gray
    s.warm[v.tone.rawValue] = v.strength
    s.selection = self
    return s
  }
}

import Foundation

@main struct Checks {
  static func main() throws {
    var config = Settings()
    config.schedule.automatic = true
    for m in 0..<1440 {
      let expected: Tone = m < 420 || m >= 1320 ? .ember : m < 1080 ? .paper : .amber
      precondition(config.schedule.current(m) == expected)
    }
    for tone in Tone.allCases {
      config.warm[tone.rawValue] = 0
      let a = config.rgb(for: tone)
      precondition(a == (1, 1, 1))
      config.warm[tone.rawValue] = 1
      let b = config.rgb(for: tone)
      precondition(b.0 >= b.1 && b.1 >= b.2 && b.2 > 0)
    }
    for p in Preset.allCases {
      let s = p.applying(to: config)
      precondition(s.system && !s.schedule.automatic && s.selection == p)
      precondition(p.applying(to: s) == s)
      let data = try JSONEncoder().encode(s)
      let decoded = try JSONDecoder().decode(Settings.self, from: data)
      precondition(s == decoded)
    }
    var previous: Double = -1
    for i in 0...100 {
      config.grain = Double(i) / 100
      precondition(config.textureOpacity > previous && config.textureOpacity <= 0.2)
      previous = config.textureOpacity
    }
    print("OK · 1440 minutes · 5 tones · 5 presets · 101 texture levels")
  }
}

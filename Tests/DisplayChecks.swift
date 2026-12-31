import Foundation

@main struct DisplayChecks {
  static func main() {
    var settings = Settings()
    precondition(settings.intensity(.red) == 0.79)
    for tone in Tone.allCases {
      let rgb = settings.rgb(for: tone)
      let channels = [rgb.0, rgb.1, rgb.2]
      print(tone.rawValue, channels.map { Int((255 * $0).rounded()) })
      for i in 0...100 {
        settings.matte = Double(i) / 100
        let m = settings.matte
        var last = -1.0
        for n in 0...1023 {
          let v = Double(n) / 1023
          let soft = Double(Settings.matteValue(Float(v), amount: Float(m)))
          precondition(soft >= 0 && soft <= 1 && soft > last)
          last = soft
        }
        precondition(abs(settings.luminance - last) < 1e-6)
      }
    }
    settings.warm["Rojo"] = 1
    let red = settings.rgb(for: .red)
    let hex = [red.0, red.1, red.2].map { Int((255 * $0).rounded()) }
    precondition(hex == [212, 67, 43])
    print("OK · monotonic transfer curves · 79% default red · 100% reference red")
  }
}

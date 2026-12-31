import Combine
import ServiceManagement
import SwiftUI

enum Palette {
  static let paper = Color(red: 0.976, green: 0.967, blue: 0.94)
  static let ink = Color(red: 0.147, green: 0.143, blue: 0.125)
  static let muted = Color(red: 0.39, green: 0.38, blue: 0.35)
  static let accent = Color(red: 0.705, green: 0.24, blue: 0.136)
  static let rule = ink.opacity(0.13)
}
extension Tone {
  var color: Color { Color(red: rgb.0, green: rgb.1, blue: rgb.2) }
  var swatch: Color {
    let v: Int
    switch self {
    case .paper: v = 0xEFE9DC
    case .sunset: v = 0xF2CF98
    case .amber: v = 0xEEA950
    case .ember: v = 0xDF7F3A
    case .red: v = 0xC73B24
    }
    return Color(
      .sRGB, red: Double(v >> 16) / 255, green: Double((v >> 8) & 255) / 255,
      blue: Double(v & 255) / 255)
  }
}

enum Panel: String, Identifiable {
  case schedule, options
  var id: String { rawValue }
}
@MainActor final class Studio: ObservableObject {
  @Published var now = Date()
  @Published var panel: Panel?
  @Published var warning: String?
  @Published var feedback: String?
  @Published var settings: Settings {
    didSet {
      guard settings != oldValue else { return }
      saveTask?.cancel()
      saveTask = Task { [weak self] in
        do { try await Task.sleep(for: .milliseconds(220)) } catch { return }
        self?.save()
      }
      MacControl.shared.queue(self)
    }
  }
  private var saveTask: Task<Void, Never>?
  func save() {
    if let data = try? JSONEncoder().encode(settings) {
      UserDefaults.standard.set(data, forKey: "display.v1")
    }
  }
  var locale: Locale { Locale(identifier: settings.english ? "en" : "es") }
  var currentPreset: Preset? {
    if let p = settings.selection, p.applying(to: settings) == settings { return p }
    return nil
  }
  @Published var hasPersonal = UserDefaults.standard.data(forKey: "personal.v1") != nil
  func preset(_ p: Preset) {
    if !hasPersonal { storePersonal() }
    settings = p.applying(to: settings)
  }
  func storePersonal() {
    var snapshot = settings
    snapshot.selection = nil
    if let data = try? JSONEncoder().encode(snapshot) {
      UserDefaults.standard.set(data, forKey: "personal.v1")
      hasPersonal = true
    }
  }
  func restorePersonal() {
    guard let data = UserDefaults.standard.data(forKey: "personal.v1"),
      var copy = try? JSONDecoder().decode(Settings.self, from: data)
    else { return }
    copy.language = settings.language
    copy.schedule.phases = settings.schedule.phases
    settings = copy
  }
  var tone: Tone { settings.schedule.current(now.minuteOfDay) }
  func translated(_ value: String) -> String {
    let lang = settings.english ? "en" : "es"
    guard let path = Bundle.main.path(forResource: lang, ofType: "lproj"),
      let localized = Bundle(path: path)
    else { return value }
    return localized.localizedString(forKey: value, value: value, table: nil)
  }
  var next: String {
    let list = settings.schedule.phases.sorted { $0.minute < $1.minute }
    guard let phase = list.first(where: { $0.minute > now.minuteOfDay }) ?? list.first else {
      return ""
    }
    return String(
      format: settings.english ? "%@ at %02d:%02d" : "%@ a las %02d:%02d",
      translated(phase.tone.rawValue), phase.minute / 60, phase.minute % 60)
  }
  private var timer: AnyCancellable?
  @Published var startup = SMAppService.mainApp.status == .enabled
  @Published var shortcut = true
  init() {
    let config =
      (try? JSONDecoder().decode(
        Settings.self, from: UserDefaults.standard.data(forKey: "display.v1") ?? Data()))
      ?? Settings()
    settings = config
    save()
    let minute = Timer(
      fire: Date(timeIntervalSince1970: (floor(Date().timeIntervalSince1970 / 60) + 1) * 60),
      interval: 60, repeats: true
    ) { [weak self] _ in
      Task { @MainActor in self?.refresh() }
    }
    minute.tolerance = 0.3
    RunLoop.main.add(minute, forMode: .common)
    timer = AnyCancellable { minute.invalidate() }
  }
  func refresh(_ date: Date = Date()) {
    guard date.minuteOfDay != now.minuteOfDay else { return }
    now = date
    MacControl.shared.apply(self)
  }
  func choose(_ tone: Tone) {
    var copy = settings
    copy.schedule.manual = tone
    copy.schedule.automatic = false
    copy.system = true
    settings = copy
  }
  func toggleSchedule(_ active: Bool) {
    var copy = settings
    if !active { copy.schedule.manual = tone }
    copy.schedule.automatic = active
    if active { copy.system = true }
    settings = copy
  }
  func setStartup(_ value: Bool) {
    do {
      if value {
        try SMAppService.mainApp.register()
      } else {
        try SMAppService.mainApp.unregister()
      }
      startup = SMAppService.mainApp.status == .enabled
      if SMAppService.mainApp.status == .requiresApproval {
        SMAppService.openSystemSettingsLoginItems()
      }
    } catch { warning = error.localizedDescription }
  }
}

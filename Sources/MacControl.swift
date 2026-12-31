import AppKit
import Carbon
import SwiftUI

private struct Ramp {
  var r: [Float], g: [Float], b: [Float]
  init?(_ id: CGDirectDisplayID) {
    let n = CGDisplayGammaTableCapacity(id)
    guard n > 1, n <= 65536 else { return nil }
    var a = [Float](repeating: 0, count: Int(n))
    var b = a
    var c = a
    var count: UInt32 = 0
    guard CGGetDisplayTransferByTable(id, n, &a, &b, &c, &count) == .success, count > 1 else {
      return nil
    }
    r = Array(a.prefix(Int(count)))
    g = Array(b.prefix(Int(count)))
    self.b = Array(c.prefix(Int(count)))
  }
  func apply(
    _ id: CGDirectDisplayID, _ rgb: (Double, Double, Double)? = nil, matte: Double = 0,
    dim: Double = 0
  ) -> Bool {
    let v = rgb ?? (1, 1, 1)
    func map(_ table: [Float], _ channel: Double) -> [Float] {
      if rgb == nil { return table }
      let scale = Float(channel * (1 - dim * 0.88))
      let m = Float(matte)
      return table.map { value in
        // Retain the shape of the midtones and gently roll off highlights.
        let soft = Settings.matteValue(value, amount: m)
        return min(1, max(0, soft * scale))
      }
    }
    return CGSetDisplayTransferByTable(id, UInt32(r.count), map(r, v.0), map(g, v.1), map(b, v.2))
      == .success
  }
}
private final class Veil: NSPanel {
  override var canBecomeMain: Bool { false }
  override var canBecomeKey: Bool { false }
  let texture: TextureLayer
  init(screen: NSScreen) {
    texture = TextureLayer(bounds: NSRect(origin: .zero, size: screen.frame.size))
    super.init(
      contentRect: screen.frame, styleMask: [.borderless, .nonactivatingPanel],
      backing: .buffered, defer: false)
    setFrame(screen.frame, display: false)
    isOpaque = false
    hasShadow = false
    ignoresMouseEvents = true
    backgroundColor = .clear
    level = .init(rawValue: Int(CGWindowLevelForKey(.overlayWindow)))
    collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]
    hidesOnDeactivate = false
    isReleasedWhenClosed = false
    let paper = NSView(frame: texture.root.bounds)
    paper.layer = texture.root
    paper.wantsLayer = true
    contentView = paper
    isExcludedFromWindowsMenu = true
    paper.setAccessibilityElement(false)
  }
  func update(_ settings: Settings, tone: Tone, fallback: Bool) {
    let v = settings.rgb(for: tone)
    let factor = max(0, 1 - settings.dim * 1.1 - settings.matte * 0.4)
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    texture.root.backgroundColor =
      fallback
      ? NSColor(
        red: v.0 * factor, green: v.1 * factor, blue: v.2 * factor,
        alpha: 0.35 + settings.dim * 0.5
      ).cgColor : nil
    texture.update(
      scale: 1 / backingScaleFactor, texture: settings.textureOpacity, material: settings.paperMaterial)
    CATransaction.commit()
    if fallback || settings.grain > 0 {
      if !isVisible { orderFrontRegardless() }
    } else if isVisible {
      orderOut(nil)
    }
  }
}
private struct DisplayState: Equatable {
  let tone: Tone
  let strength: Double
  let gray: Bool
  let dim: Double
  let grain: Double
  let material: PaperMaterial
  let matte: Double
  let frames: [NSRect]
}
@MainActor final class MacControl: NSObject {
  static let shared = MacControl()
  weak var window: NSWindow?
  weak var studio: Studio?
  private var ramps: [CGDirectDisplayID: Ramp] = [:]
  private var veils: [Veil] = []
  private var state: DisplayState?
  private var hotKey: EventHotKeyRef?
  private static let access = dlopen(
    "/System/Library/PrivateFrameworks/UniversalAccess.framework/UniversalAccess", RTLD_LAZY)
  private let grayGet = dlsym(MacControl.access, "UAGrayscaleIsEnabled").map {
    unsafeBitCast($0, to: (@convention(c) () -> Bool).self)
  }
  private let graySet = dlsym(MacControl.access, "UAGrayscaleSetEnabled").map {
    unsafeBitCast($0, to: (@convention(c) (Bool) -> Void).self)
  }
  private let filterEnabled = dlsym(MacControl.access, "MADisplayFilterPrefGetCategoryEnabled")
    .map { unsafeBitCast($0, to: (@convention(c) (UInt64) -> Bool).self) }
  private let filterType = dlsym(MacControl.access, "MADisplayFilterPrefGetType").map {
    unsafeBitCast($0, to: (@convention(c) (UInt64) -> UInt32).self)
  }
  private var previousGray: Bool?
  private var fallback: Set<CGDirectDisplayID> = []
  private var pending = false
  private var lastApply: TimeInterval = 0
  private var reloading = false
  private var generation = 0
  private var transition = 0
  private var appliedRGB: (Double, Double, Double)?
  private func fade(
    _ studio: Studio, from: (Double, Double, Double), to: (Double, Double, Double), ticket: Int
  ) {
    let start = CACurrentMediaTime()
    func step() {
      guard transition == ticket, studio.settings.system else { return }
      let t = min(1, (CACurrentMediaTime() - start) / 0.42)
      let f = t * t * (3 - 2 * t)
      let rgb = (
        from.0 + f * (to.0 - from.0), from.1 + f * (to.1 - from.1), from.2 + f * (to.2 - from.2)
      )
      appliedRGB = rgb
      for (id, ramp) in ramps where !fallback.contains(id) {
        _ = ramp.apply(id, rgb, matte: studio.settings.matte, dim: studio.settings.dim)
      }
      if t < 1 { DispatchQueue.main.asyncAfter(deadline: .now() + 1.0 / 30) { step() } }
    }
    step()
  }
  func queue(_ studio: Studio) {
    if !studio.settings.system || state == nil || state?.gray != studio.settings.gray {
      apply(studio)
      return
    }
    let wait = 1.0 / 60 - (CACurrentMediaTime() - lastApply)
    guard wait > 0 else {
      apply(studio)
      return
    }
    guard !pending else { return }
    pending = true
    DispatchQueue.main.asyncAfter(deadline: .now() + wait) {
      self.pending = false
      self.apply(studio)
    }
  }
  private func adjustGrayscale(_ studio: Studio, _ enabled: Bool) {
    guard let get = grayGet, let set = graySet else {
      if enabled { studio.feedback = "Activa la escala de grises en Accesibilidad → Pantalla." }
      return
    }
    if previousGray == nil {
      if filterEnabled?(1) == true && filterType?(1) != 1 {
        studio.feedback =
          "Hay otro filtro de accesibilidad activo. Selecciona escala de grises en Ajustes del Sistema."
        return
      }
      previousGray = get()
    }
    if previousGray == true {
      if !enabled { studio.feedback = "La escala de grises ya estaba activada en macOS." }
      return
    }
    guard get() != enabled else { return }
    UserDefaults.standard.set(enabled, forKey: "recoverGray")
    set(enabled)
    generation += 1
    let version = generation
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.28) {
      guard self.generation == version, studio.settings.system else { return }
      if get() != enabled || (enabled && self.filterEnabled?(1) == false) {
        studio.feedback =
          "macOS no confirmó el filtro. Revisa Accesibilidad → Pantalla → Filtros de color."
      }
      self.apply(studio, force: true)
    }
  }
  func attach(_ app: Studio, window: NSWindow) {
    self.window = window
    guard studio == nil else { return }
    studio = app
    window.titleVisibility = .hidden
    window.titlebarAppearsTransparent = true
    window.isMovableByWindowBackground = false
    window.backgroundColor = NSColor(Palette.paper)
    NSWorkspace.shared.notificationCenter.addObserver(
      self, selector: #selector(repaint), name: NSWorkspace.didWakeNotification, object: nil)
    NotificationCenter.default.addObserver(
      self, selector: #selector(repaint),
      name: NSApplication.didChangeScreenParametersNotification, object: nil)
    NotificationCenter.default.addObserver(
      self, selector: #selector(shutdown), name: NSApplication.willTerminateNotification,
      object: nil)
    var type = EventTypeSpec(
      eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
    InstallEventHandler(
      GetApplicationEventTarget(),
      { _, _, _ in
        DispatchQueue.main.async { MacControl.shared.studio?.settings.system.toggle() }
        return noErr
      }, 1, &type, nil, nil)
    let result = RegisterEventHotKey(
      UInt32(kVK_Escape), UInt32(controlKey | optionKey | cmdKey),
      EventHotKeyID(signature: 0x5449_4E54, id: 1), GetApplicationEventTarget(), 0, &hotKey)
    if result != noErr { app.shortcut = false }
    if UserDefaults.standard.bool(forKey: "recoverGray") {
      if grayGet?() == true { graySet?(false) }
      UserDefaults.standard.removeObject(forKey: "recoverGray")
      CGDisplayRestoreColorSyncSettings()
      app.settings.system = false
    }
    apply(app)
  }
  func show() {
    NSApp.activate(ignoringOtherApps: true)
    window?.deminiaturize(nil)
    window?.makeKeyAndOrderFront(nil)
  }
  @objc func repaint() {
    guard !reloading else { return }
    reloading = true
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.32) {
      if let studio = self.studio, studio.settings.system {
        let current = NSScreen.screens.map(\.frame)
        if self.state?.frames != current {
          self.veils.forEach { $0.orderOut(nil) }
          self.veils = []
          self.state = nil
        }
        self.apply(studio, force: true)
      }
      DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { self.reloading = false }
    }
  }
  @objc func shutdown() {
    studio?.save()
    restore()
  }
  @objc func restore() {
    veils.forEach { $0.orderOut(nil) }
    veils = []
    for (id, ramp) in ramps { _ = ramp.apply(id) }
    ramps = [:]
    transition += 1
    appliedRGB = nil
    fallback.removeAll()
    generation += 1
    if previousGray == false, UserDefaults.standard.bool(forKey: "recoverGray"),
      grayGet?() == true
    {
      graySet?(false)
    }
    previousGray = nil
    UserDefaults.standard.removeObject(forKey: "recoverGray")
    state = nil
  }
  func apply(_ studio: Studio, force: Bool = false) {
    let s = studio.settings
    guard s.system else {
      if state != nil { restore() }
      return
    }
    let current = DisplayState(
      tone: studio.tone, strength: s.intensity(studio.tone), gray: s.gray, dim: s.dim,
      grain: s.grain, material: s.paperMaterial, matte: s.matte,
      frames: NSScreen.screens.map(\.frame))
    guard current != state || force else { return }
    lastApply = CACurrentMediaTime()
    let colorChanged =
      force || state?.tone != current.tone || state?.strength != current.strength
      || state?.matte != current.matte || state?.dim != current.dim || state?.gray != current.gray
    let textureChanged =
      force || state?.grain != current.grain || state?.material != current.material
    if state?.gray != s.gray {
      studio.feedback = nil
      adjustGrayscale(studio, s.gray)
    }
    if state?.frames != current.frames {
      veils.forEach { $0.orderOut(nil) }
      veils = NSScreen.screens.map(Veil.init)
    }
    let rgb = s.rgb(for: studio.tone)
    let start = appliedRGB
    let smooth =
      !force && start != nil && state?.tone != current.tone
      && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    if colorChanged { transition += 1 }
    for (index, screen) in NSScreen.screens.enumerated() {
      guard let id = (screen.deviceDescription[.init("NSScreenNumber")] as? NSNumber)?.uint32Value
      else { continue }
      if ramps[id] == nil { ramps[id] = Ramp(id) }
      if colorChanged && !smooth {
        if ramps[id]?.apply(id, rgb, matte: s.matte, dim: s.dim) == true {
          fallback.remove(id)
        } else {
          fallback.insert(id)
        }
      }
      if textureChanged || fallback.contains(id) || state?.frames != current.frames {
        veils[index].update(s, tone: studio.tone, fallback: fallback.contains(id))
      }
    }
    state = current
    if smooth, let start {
      fade(studio, from: start, to: rgb, ticket: transition)
    } else if colorChanged {
      appliedRGB = rgb
    }
  }
}
struct WindowReader: NSViewRepresentable {
  let studio: Studio
  func makeNSView(context: Context) -> NSView {
    let view = NSView()
    DispatchQueue.main.async {
      if let window = view.window { MacControl.shared.attach(studio, window: window) }
    }
    return view
  }
  func updateNSView(_ nsView: NSView, context: Context) {}
}

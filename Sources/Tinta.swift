import ImageIO
import SwiftUI

@main struct TintaApp: App {
  @StateObject private var studio = Studio()
  var body: some Scene {
    Window("Tinta", id: "tinta") {
      Dashboard().environmentObject(studio).environment(\.locale, studio.locale)
        .frame(width: 432, height: 682)
        .background(WindowReader(studio: studio))
    }
    .windowStyle(.hiddenTitleBar)
    .windowResizability(.contentSize)
    .commands {
      CommandGroup(replacing: .newItem) {
        Button(studio.translated("Mostrar Tinta")) { MacControl.shared.show() }.keyboardShortcut(
          "1")
      }
      CommandMenu(studio.translated("Pantalla")) {
        ForEach(Array(Tone.allCases.enumerated()), id: \.offset) { i, t in
          Button(studio.translated(t.rawValue)) { studio.choose(t) }.keyboardShortcut(
            KeyEquivalent(Character(String(i + 1))), modifiers: [.command, .option])
        }
      }
    }
    MenuBarExtra("Tinta", systemImage: studio.settings.system ? "sun.max.fill" : "sun.max") {
      StatusMenu().environmentObject(studio).environment(\.locale, studio.locale)
    }
  }
}
struct StatusMenu: View {
  @EnvironmentObject var studio: Studio
  @Environment(\.openWindow) var open
  var body: some View {
    Toggle("Modo papel", isOn: $studio.settings.system)
    Divider()
    ForEach(Tone.allCases) { tone in
      Button {
        studio.choose(tone)
      } label: {
        if studio.tone == tone && studio.settings.system {
          Label(LocalizedStringKey(tone.rawValue), systemImage: "checkmark")
        } else {
          Text(LocalizedStringKey(tone.rawValue))
        }
      }
    }
    Menu("Material") {
      ForEach(PaperMaterial.allCases) { material in
        Button {
          studio.settings.chooseMaterial(material)
        } label: {
          if studio.settings.paperMaterial == material && studio.settings.grain > 0 {
            Label(LocalizedStringKey(material.rawValue), systemImage: "checkmark")
          } else {
            Text(LocalizedStringKey(material.rawValue))
          }
        }
      }
    }
    Divider()
    Toggle(
      "Horario automático",
      isOn: Binding(get: { studio.settings.schedule.automatic }, set: studio.toggleSchedule))
    Button(studio.translated("Mostrar Tinta")) {
      open(id: "tinta")
      MacControl.shared.show()
    }.keyboardShortcut("1")
    Button("Salir de Tinta") {
      MacControl.shared.restore()
      NSApp.terminate(nil)
    }.keyboardShortcut("q")
  }
}

struct Icon: View {
  var symbol: String
  var title: String
  var action: () -> Void
  init(_ symbol: String, _ title: String, action: @escaping () -> Void) {
    self.symbol = symbol
    self.title = title
    self.action = action
  }
  var body: some View {
    Button(action: action) {
      Image(systemName: symbol).font(.system(size: 19, weight: .regular)).frame(
        width: 36, height: 36
      ).contentShape(Rectangle())
    }
    .buttonStyle(.plain).accessibilityLabel(Text(LocalizedStringKey(title))).help(
      Text(LocalizedStringKey(title)))
  }
}
struct Artwork: View {
  static let lake: CGImage? = {
    guard let url = Bundle.main.url(forResource: "Lago", withExtension: "png"),
      let source = CGImageSourceCreateWithURL(url as CFURL, nil)
    else { return nil }
    return CGImageSourceCreateImageAtIndex(source, 0, nil)
  }()
  @EnvironmentObject var studio: Studio
  @Environment(\.accessibilityReduceMotion) var reduce
  var body: some View {
    GeometryReader { geo in
      let size = geo.size
      let hour = Double(studio.now.minuteOfDay) / 1440
      let x = size.width * (0.67 + 0.16 * hour)
      let y = size.height * (0.36 + 0.11 * cos(2 * Double.pi * hour))
      ZStack {
        Rectangle().fill(Color.white)
        if let lake = Self.lake {
          Image(decorative: lake, scale: 2).resizable().scaledToFill().frame(
            width: size.width, height: size.height
          ).clipped()
        }
        Circle().fill(studio.tone == .paper ? Palette.accent : studio.tone.swatch)
          .frame(width: size.height * 0.204).position(x: x, y: y).blendMode(.multiply)
      }
      .compositingGroup()
      .animation(reduce ? nil : .easeInOut(duration: 0.35), value: studio.tone)
      .animation(reduce ? nil : .easeInOut(duration: 0.25), value: studio.settings.system)
    }
    .accessibilityHidden(true)
  }
}
struct Tones: View {
  @EnvironmentObject var studio: Studio
  @Namespace var selection
  @Environment(\.accessibilityReduceMotion) var reduce
  var body: some View {
    HStack(spacing: 0) {
      ForEach(Tone.allCases) { tone in
        let selected = studio.tone == tone
        Button {
          studio.choose(tone)
        } label: {
          VStack(spacing: 8) {
            ZStack {
              Circle().fill(tone.swatch).overlay(
                Circle().stroke(Palette.ink.opacity(0.13), lineWidth: 0.6)
              ).frame(width: 35, height: 35)
              if selected {
                Circle().stroke(Palette.ink, lineWidth: 1.6).frame(width: 45, height: 45)
                  .matchedGeometryEffect(id: "tone", in: selection)
                Image(systemName: "checkmark").font(.system(size: 14, weight: .semibold))
                  .foregroundStyle(tone == .ember || tone == .red ? .white : Palette.ink)
              }
            }.frame(height: 46)
            Text(LocalizedStringKey(tone.rawValue)).font(
              .system(size: 14, weight: selected ? .semibold : .regular)
            ).lineLimit(1).minimumScaleFactor(0.7)
          }.frame(maxWidth: .infinity).contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityAddTraits(selected ? .isSelected : [])
      }
    }.animation(reduce ? nil : .spring(duration: 0.28), value: studio.tone)
  }
}
struct MaterialPicker: View {
  @EnvironmentObject var studio: Studio

  var body: some View {
    HStack(spacing: 8) {
      ForEach(PaperMaterial.allCases) { material in
        let selected = studio.settings.grain > 0 && studio.settings.paperMaterial == material
        Button {
          studio.settings.chooseMaterial(material)
        } label: {
          VStack(spacing: 6) {
            // A magnified crop of the actual tile, even when the slider is at zero.
            RoundedRectangle(cornerRadius: 6, style: .continuous)
              .fill(Palette.paper)
              .overlay {
                Image(decorative: Fiber.image(for: material), scale: 1.35)
                  .interpolation(.medium).opacity(0.39).blendMode(.multiply)
              }
              .compositingGroup()
              .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
              .overlay {
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                  .strokeBorder(Palette.rule, lineWidth: 0.6)
                if selected {
                  RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .stroke(Palette.ink, lineWidth: 1.6).padding(-3)
                }
              }
              .frame(height: 32).padding(3)
            Text(LocalizedStringKey(material.rawValue))
              .font(.system(size: 12, weight: selected ? .semibold : .regular))
              .lineLimit(1).minimumScaleFactor(0.86)
          }.frame(maxWidth: .infinity).contentShape(Rectangle())
        }.buttonStyle(.plain)
          .accessibilityAddTraits(selected ? .isSelected : [])
      }
    }
    .accessibilityElement(children: .contain)
    .accessibilityLabel("Material")
  }
}

struct Meter: View {
  var symbol: String
  var title: String
  @Binding var value: Double
  var minimum: Double = 0
  var body: some View {
    HStack(spacing: 12) {
      Image(systemName: symbol).font(.system(size: 16)).frame(width: 20).accessibilityHidden(true)
      Text(LocalizedStringKey(title)).font(.system(size: 15)).frame(width: 82, alignment: .leading)
      Slider(value: $value, in: minimum...1).tint(Palette.ink).accessibilityLabel(
        Text(LocalizedStringKey(title)))
      Text("\(Int((value*100).rounded())) %").monospacedDigit().font(.system(size: 13))
        .foregroundStyle(Palette.muted).frame(width: 49, alignment: .trailing)
    }.frame(minHeight: 33)
  }
}
struct Dashboard: View {
  @EnvironmentObject var studio: Studio
  @Environment(\.scenePhase) var phase
  var body: some View {
    GeometryReader { g in
      ScrollView {
        VStack(spacing: 0) {
          HStack(spacing: 6) {
            Text("Tinta").font(.system(size: 31, weight: .medium, design: .serif)).tracking(-1.3)
            Circle().fill(Palette.accent).frame(width: 7, height: 7).offset(y: 7)
            Spacer()
            PresetMenu()
            Icon("gearshape", "Ajustes") { studio.panel = .options }
          }
          .padding(.leading, 25).padding(.trailing, 18)
          .padding(.top, 13)
          Artwork().frame(height: max(105, min(144, g.size.height * 0.20)))
            .mask(
              LinearGradient(
                stops: [
                  .init(color: .clear, location: 0), .init(color: .black, location: 0.15),
                  .init(color: .black, location: 0.86), .init(color: .clear, location: 1),
                ], startPoint: .top, endPoint: .bottom)
            )
            .blendMode(.multiply)
          HStack {
            VStack(alignment: .leading, spacing: 4) {
              Text("Modo papel").font(.system(size: 23, weight: .medium, design: .serif))
              Text(
                LocalizedStringKey(
                  studio.settings.system ? "Activo en todo el Mac" : "Desactivado · ⌃ ⌥ ⌘ Esc")
              ).font(.system(size: 13)).foregroundStyle(Palette.muted)
            }
            Spacer()
            Toggle("Modo papel", isOn: $studio.settings.system).labelsHidden().toggleStyle(.switch)
              .controlSize(.large)
          }.padding(.horizontal, 26).padding(.top, 6)
          Tones().padding(.horizontal, 13).padding(.vertical, 14)
          VStack(spacing: 4) {
            Divider().padding(.bottom, 4)
            Meter(
              symbol: "sun.max", title: "Brillo", value: $studio.settings.brightness, minimum: 0.22)
            let tone = studio.tone
            Meter(
              symbol: "thermometer.medium", title: "Calidez",
              value: Binding(
                get: { studio.settings.intensity(tone) },
                set: { studio.settings.warm[tone.rawValue] = $0 })
            )
            Meter(symbol: "circle.lefthalf.filled", title: "Mate", value: $studio.settings.matte)
            Meter(symbol: "circle.grid.3x3", title: "Textura", value: $studio.settings.grain)
            MaterialPicker().padding(.top, 4).padding(.bottom, 3)
            Divider().padding(.vertical, 4)
            Button {
              studio.panel = .schedule
            } label: {
              HStack(spacing: 12) {
                Image(systemName: "clock").font(.system(size: 17))
                Text("Horario").font(.system(size: 16))
                Spacer()
                Text(studio.settings.schedule.automatic ? studio.next : "Manual").font(
                  .system(size: 14)
                ).foregroundStyle(Palette.muted)
                Image(systemName: "chevron.right").font(.system(size: 13, weight: .medium))
                  .foregroundStyle(Palette.muted)
              }.frame(minHeight: 37).contentShape(Rectangle())
            }.buttonStyle(.plain)
            Divider().padding(.vertical, 4)
            HStack(spacing: 12) {
              Image(systemName: "camera.filters").font(.system(size: 17))
              Text("Escala de grises").font(.system(size: 16))
              Spacer()
              Toggle("Escala de grises", isOn: $studio.settings.gray).labelsHidden().toggleStyle(
                .switch)
            }.frame(minHeight: 30)
          }.padding(.horizontal, 26)
          if let message = studio.feedback {
            Text(LocalizedStringKey(message)).font(.footnote).foregroundStyle(Palette.muted)
              .padding(.top, 12).padding(.horizontal)
          }
        }.frame(maxWidth: 510).frame(maxWidth: .infinity).padding(.bottom, 16)
      }.scrollBounceBehavior(.basedOnSize)
    }
    .background(Palette.paper.ignoresSafeArea()).foregroundStyle(Palette.ink).tint(Palette.ink)
    .preferredColorScheme(.light)
    .sheet(
      item: $studio.panel
    ) { panel in
      Details(panel: panel).environmentObject(studio).environment(\.locale, studio.locale)
    }
    .alert(
      "Tinta",
      isPresented: Binding(get: { studio.warning != nil }, set: { if !$0 { studio.warning = nil } })
    ) {
      Button("Aceptar") { studio.warning = nil }
    } message: {
      Text(studio.warning ?? "")
    }
    .onChange(of: phase) { _, v in if v == .active { studio.refresh() } else { studio.save() } }
  }
}

struct PresetMenu: View {
  @EnvironmentObject var studio: Studio
  var body: some View {
    Menu {
      ForEach(Preset.allCases) { preset in
        Button {
          studio.preset(preset)
        } label: {
          if studio.currentPreset == preset {
            Label(LocalizedStringKey(preset.rawValue), systemImage: "checkmark")
          } else {
            Text(LocalizedStringKey(preset.rawValue))
          }
        }
      }
      Divider()
      Button("Guardar mis ajustes") { studio.storePersonal() }
      Button("Volver a mis ajustes") { studio.restorePersonal() }.disabled(!studio.hasPersonal)
    } label: {
      HStack(spacing: 5) {
        Image(systemName: "slider.horizontal.3").accessibilityHidden(true)
        Text(LocalizedStringKey(studio.currentPreset?.rawValue ?? "Perfiles")).lineLimit(1)
      }.font(.system(size: 14, weight: .medium)).padding(.horizontal, 11).frame(height: 33)
        .background(Palette.ink.opacity(0.06), in: Capsule())
    }.menuStyle(.borderlessButton).fixedSize().accessibilityLabel("Perfiles")
  }
}

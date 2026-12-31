import SwiftUI

struct Details: View {
  @EnvironmentObject var studio: Studio
  @Environment(\.dismiss) var dismiss
  var panel: Panel
  var title: String {
    switch panel {
    case .schedule: "Horario"
    case .options: "Ajustes"
    }
  }
  var body: some View {
    VStack(spacing: 18) {
      HStack {
        Text(LocalizedStringKey(title)).font(.system(size: 26, weight: .medium, design: .serif))
        Spacer()
        Icon("xmark.circle", "Cerrar") { dismiss() }.keyboardShortcut(.cancelAction)
      }
      ScrollView {
        VStack(alignment: .leading, spacing: 18) {
          switch panel {
          case .options: options
          case .schedule: schedule
          }
        }.frame(maxWidth: .infinity, alignment: .leading)
      }.scrollBounceBehavior(.basedOnSize)
    }
    .padding(24)
    .frame(width: 410, height: 445)
    .font(.system(size: 16)).toggleStyle(.switch).background(Palette.paper).foregroundStyle(
      Palette.ink
    ).tint(Palette.ink)
  }
  @ViewBuilder var options: some View {
    let tone = studio.tone
    Text("Intensidad de \(studio.translated(tone.rawValue))").font(.headline)
    Meter(
      symbol: "thermometer.medium", title: "Calidez",
      value: Binding(
        get: { studio.settings.intensity(tone) }, set: { studio.settings.warm[tone.rawValue] = $0 })
    )
    Picker(
      "Idioma",
      selection: Binding(
        get: { studio.settings.language ?? "auto" },
        set: { studio.settings.language = $0 == "auto" ? nil : $0 })
    ) {
      Text("Sistema").tag("auto")
      Text("Español").tag("es")
      Text("English").tag("en")
    }
    Divider()
    Toggle(
      "Abrir al iniciar sesión", isOn: Binding(get: { studio.startup }, set: studio.setStartup))
    Text(
      LocalizedStringKey(
        studio.shortcut
          ? "Pulsa ⌃ ⌥ ⌘ Esc desde cualquier app para alternar entre el modo papel y el color original."
          : "El atajo está ocupado. Puedes cambiar el modo desde el sol de la barra de menús.")
    ).font(.callout).foregroundStyle(Palette.muted)
    Text(
      "El brillo de Tinta atenúa la imagen por software y conserva el brillo físico del monitor. Al salir se restaura el color."
    ).font(.callout).foregroundStyle(Palette.muted)
    Divider()
    Button("Restablecer ajustes de papel") {
      let config = studio.settings
      var reset = Settings()
      reset.language = config.language
      reset.system = config.system
      reset.schedule = config.schedule
      studio.settings = reset
    }.foregroundStyle(Palette.accent).buttonStyle(.plain)
  }
  @ViewBuilder var schedule: some View {
    Toggle(
      "Cambiar según la hora",
      isOn: Binding(get: { studio.settings.schedule.automatic }, set: studio.toggleSchedule))
    Divider()
    ForEach(studio.settings.schedule.phases.indices, id: \.self) { i in
      HStack {
        Text(LocalizedStringKey(["Día", "Tarde", "Noche"][i]))
        Spacer()
        Picker("Tono", selection: $studio.settings.schedule.phases[i].tone) {
          ForEach(Tone.allCases) { t in Text(LocalizedStringKey(t.rawValue)).tag(t) }
        }.labelsHidden().frame(width: 110)
        DatePicker("Hora", selection: time(i), displayedComponents: .hourAndMinute).labelsHidden()
          .fixedSize()
      }.padding(.vertical, 4)
    }
    Divider()
    Text(
      "Cada tono se mantiene hasta el siguiente cambio. Elegir un tono en la pantalla principal activa el modo manual."
    ).font(.callout).foregroundStyle(Palette.muted)
  }
  func time(_ i: Int) -> Binding<Date> {
    let start = Calendar.current.startOfDay(for: Date(timeIntervalSinceReferenceDate: 500000))
    return Binding(
      get: {
        start.addingTimeInterval(Double(studio.settings.schedule.phases[i].minute * 60))
      },
      set: { date in
        let phases = studio.settings.schedule.phases
        let low = i == 0 ? 0 : phases[i - 1].minute + 1
        let high = i == phases.count - 1 ? 1439 : phases[i + 1].minute - 1
        studio.settings.schedule.phases[i].minute = max(low, min(high, date.minuteOfDay))
      })
  }
}

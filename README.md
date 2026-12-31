# Tinta for macOS

[Español](README.es.md) · [MIT license](LICENSE)

Tinta gives your Mac a paper-like display across apps. Choose a warm white point, soften bright backgrounds, and add a fine, stationary grain. Press **Control + Option + Command + Esc** anywhere to switch back to your original colors.

[![Tinta switches from Paper to Sunset, Amber, Ember, Red and grayscale over a mountain landscape](docs/tinta.webp)](docs/tinta.mp4?raw=true)

[▶ Watch the 12-second demo](docs/tinta.mp4?raw=true) · MP4 · 1600 × 1000

## Build and run

Use macOS 14 or later and the full Xcode installation. The app builds with Apple frameworks and local ad hoc signing. No developer account or third-party packages are needed.

Open `Tinta.xcodeproj`, select **Tinta → My Mac**, and press **⌘R**. Alternatively, run these commands from the repository root.

```sh
./build.sh
open build/Build/Products/Release/Tinta.app
```

For regular use, quit the development build and copy the resulting app to Applications. Run only one copy at a time.

## Make it yours

Choose a swatch below **Texture** or open **Material** from the sun in the menu bar. **Cotton** has soft fibres, **Linen** a woven pattern, **Rice Paper** a pattern of small pressed squares, **Book** a coarser pulp and **Watercolor** an embossed surface. The swatches magnify the actual patterns so you can compare them.

Start with **Reading** for warm grayscale or **Work** to keep color. The first preset you try saves your previous configuration. Choose **Presets → Restore my settings** to return to it.

| Control | Effect |
| --- | --- |
| Paper, Sunset, Amber, Ember, Red | Pick a tone. Tinta remembers its warmth separately. |
| Brightness | Dim the image in software while leaving the hardware backlight alone. |
| Warmth | Adjust the selected tone on the main screen. Red starts at 79%. |
| Matte | Reduce peak whites and soften shadows. |
| Texture | Adjust the strength of the selected material. Zero removes the grain. Picking a swatch at zero sets it to 50%. |
| Schedule | Set separate times and tones for day, evening, and night. Picking a tone manually pauses the schedule. |

Closing the window keeps the filter running. Use the sun in the menu bar to reopen the window or quit. Quitting restores the saved display curves. Settings offers English, Spanish, or the system language.

## Privacy and compatibility

Preferences stay in local macOS defaults. Tinta has no telemetry, server, screen recording, or network requests. Its global shortcut uses the macOS hotkey API.

Tinta uses Core Graphics display tables and a transparent, click-through Core Animation layer. Displays that reject table changes use an approximate overlay. Grayscale relies on private UniversalAccess functions loaded at runtime, which can change between macOS releases. If the switch is unavailable, check **System Settings → Accessibility → Display → Color Filters**. The paper effect is visual and does not change the panel coating or flicker behavior.

## Development

Run `./test-mac.sh` to check schedules, presets, saved settings, texture layers, display curves and translations. Add `--benchmark` to compare CPU time for drawing texture frames and updating layer properties. This benchmark excludes final GPU composition.

The five reference tints were sampled from the [Phos web demo](https://phosapp.co/). Tinta is an independent implementation. The lake illustration was generated for this project with OpenAI image generation.

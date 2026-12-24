# Deck for macOS

Switch directly to a window, even when several belong to the same app. Hold **⌘**, press **Tab**, then type part of a window title. Release **⌘** to switch or press **Esc** to cancel.

![Illustration of Deck filtering a sample list of windows by title](docs/classic.svg)

**macOS 14+ · Apple silicon and Intel · Swift, AppKit and SwiftUI**

## Pick your switcher

| Mode | How it works |
| --- | --- |
| Classic | A compact list with app names, window titles and letter hints. The default view. |
| Thumbnails | Choose a window visually. Previews are captured on demand and can appear asynchronously. |
| Sidebar | Point to a screen edge, organize groups, pin apps or jump to numbered windows. |
| Trackpad | Start with two fingers inside the same configured corner, slide and lift. Set the corner size, travel and feedback in Settings. |

Use **Shift** to cycle backwards. Use **⌘ + grave accent** to cycle within one app. Settings include customizable shortcuts, filters, search aliases, optional typo matching and a separate Option-Tab mode. The interface supports English, Russian and Romanian.

## Build and run

This is a source preview based on Deck 1.0.14. Use a Mac with a recent Swift toolchain and macOS SDK. Install Apple's command line tools with `xcode-select --install` if needed. From the repository root run

```sh
./build.sh
open release/Deck.app --args --settings
```

The build uses only Apple frameworks and tools. It produces a universal, locally signed app. No account, license key or personal signing certificate is required. For a cloud-synced checkout, build on a local volume with `DECK_BUILD_DIR="$HOME/DeckBuild" ./build.sh` and open that copy instead.

Quit any other window switcher before trying Deck. Choose one stable location for the app before granting permissions. Keep a backup if you already have a different Deck.app. This source edition uses its own preferences domain and does not migrate old installations. Rebuilding with an ad hoc signature can require granting permissions again.

## Permissions and troubleshooting

- **Accessibility** allows Deck to list and focus windows and respond to shortcuts. Enable it for your built copy in System Settings → Privacy & Security.
- **Screen Recording** is optional for previews. Classic works without it. If macOS requests a restart, relaunch Deck.
- **Login at startup** is opt-in under General. Open settings from the menu bar icon.
- **System switcher appears** — check Accessibility, conflicting shortcuts and the Deck status menu. macOS Secure Input can block global shortcuts while a password field is active. Leave that field and try again.
- **Gestures or Spaces stop working** — these features use undocumented macOS interfaces and may change after an OS update. Keep Classic available as a fallback.

See [privacy and removal](PRIVACY.md), [contributing and tests](CONTRIBUTING.md), [security reports](SECURITY.md) and [release notes](CHANGELOG.md).

## Support Deck

☕ [Buy me a coffee via PayPal](https://paypal.me/BearMD98)

Deck is free. Contributions are optional and help support development.

## License

[MIT](LICENSE) © 2026 Deck contributors.

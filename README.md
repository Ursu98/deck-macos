<h1 align="center"><a href="https://deck-macos.app/">Deck for macOS</a></h1>

<p align="center">
  <a href="https://deck-macos.app/"><strong>deck-macos.app</strong></a> · <a href="https://deck-macos.app/#studio">Try the interactive demo</a>
  <br><br>
  <a href="https://github.com/Ursu98/deck-macos/releases/download/v1.0.15/Deck-1.0.15-universal.dmg"><img src="download.svg" alt="Download Deck 1.0.15 for macOS (universal DMG)" width="328"></a>
  <br>
  <strong>1.0.15 · macOS 14+ · Apple silicon and Intel</strong>
  <br>
  <a href="#install-deck">Install</a> · <a href="#if-macos-blocks-deck">Blocked by macOS?</a> · <a href="https://github.com/Ursu98/deck-macos/releases/tag/v1.0.15">Release notes and SHA-256</a>
</p>

Switch directly to a window, even when several belong to the same app. Hold **⌘**, press **Tab**, then type part of a window title. Release **⌘** to switch or press **Esc** to cancel.

![Illustration of Deck filtering a sample list of windows by title](docs/classic.svg)

## Install Deck

1. Open the downloaded DMG. Quit other window switchers and back up any previous copy of Deck.
2. Drag **Deck** to **Applications**, eject the disk image, then open **Deck** from Applications.
3. In **System Settings → Privacy & Security → Accessibility**, enable Deck. Screen Recording is optional for thumbnails.
4. Look for Deck in the menu bar. Hold **⌘** and press **Tab** to try it.

## If macOS blocks Deck

This release is ad hoc signed and has not been notarized by Apple. If macOS says it cannot verify the developer or check Deck for malicious software, only continue if you trust the download from this repository.

1. Try opening Deck from **Applications** once, then dismiss the warning.
2. Open **System Settings → Privacy & Security**. Scroll down to **Security** and find the message about Deck.
3. Click **Open Anyway** next to Deck, authenticate if asked, then click **Open** in the confirmation dialog.

Leave Gatekeeper enabled. If macOS reports malware or says the app is damaged, stop and do not override that warning. See [Apple’s guide to opening apps safely](https://support.apple.com/en-us/102445).

## Pick your switcher

| Mode | How it works |
| --- | --- |
| Classic | A compact list with app names, window titles and letter hints. The default view. |
| Thumbnails | Choose a window visually. Previews are captured on demand and can appear asynchronously. |
| Sidebar | Point to a screen edge, organize groups, pin apps or jump to numbered windows. |
| Trackpad | Start with two fingers inside the same configured corner, slide and lift. Set the corner size, travel and feedback in Settings. |

Use **Shift** to cycle backwards. Use **⌘ + grave accent** to cycle within one app. Settings include customizable shortcuts, filters, search aliases, optional typo matching and a separate Option-Tab mode.

## Interface languages

Choose **Settings → General → Language** to switch between 13 languages without restarting Deck. The menu bar and settings window update immediately.

English, Russian, Romanian, German, Spanish, French, Italian, Brazilian Portuguese, Polish, Turkish, Simplified Chinese, Japanese and Korean.

## Build from source

Deck uses Swift, AppKit and SwiftUI. Use a Mac with a recent Swift toolchain and macOS SDK. Install Apple's command line tools with `xcode-select --install` if needed. From the repository root run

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

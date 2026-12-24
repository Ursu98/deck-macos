# Contributing to Deck

Start with a minimal reproduction. Discuss new permissions, shortcut defaults or private system interfaces before a large change. Keep the pull request focused and include tests for the changed behavior.

## Orientation

| Files | Responsibility |
| --- | --- |
| main.swift | App lifecycle, event tap, window catalog, Classic and selection |
| Modes.swift, Search.swift | Keyboard actions, filters, search and ranking |
| Sidebar.swift, Trackpad.swift | Screen edges, Spaces, login and touch handling |
| Thumbnails.swift | Capture and preview grid |
| Preferences.swift, Service.swift | Settings, translation and preference import/export |
| Icon.swift | Standalone icon drawing tool. Run in a scratch folder to regenerate the icon set. |

Keep UI text in English, Romanian and Russian. Test dark and light mode, Secure Input recovery, empty lists, multiple windows of one app and cancellation. Avoid changing defaults as a side effect.

## Local checks

Run `./build.sh` for a universal build. Run `./check` in a logged-in graphical session for smoke tests using synthetic entries. It briefly shows test panels. CI only compiles this harness since a hosted runner may lack a desktop.

For maintainers, `tests/functional/check.sh` launches a fixture app, manipulates real test windows, changes focus and checks touch handling. Use a dedicated test session with Accessibility permission and a built-in trackpad. Do not run on an active work desktop.

Run `./tests/run-ui.sh tap` or `./tests/run-ui.sh appearance` separately. The first temporarily attaches a test event tap. The second displays panels, may show running application names and saves images locally. Inspect images before sharing. Never submit personal screenshots or exported preference files.

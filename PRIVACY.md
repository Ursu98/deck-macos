# What runs on your Mac

Deck reads running app names and window information, including titles, through macOS Accessibility. A global event tap receives keyboard and mouse events for shortcuts, filtering and navigation. Optional corner gestures inspect touch positions. Deck does not send these events to a server. Do not share screenshots or logs that disclose private titles.

Thumbnail mode can capture sensitive window content. The normal switcher holds snapshots in memory for its session. The separate appearance test writes screenshots to its working directory. Run tests on a disposable desktop with no confidential content.

Settings, groups, aliases, filters and optional short-query learning are stored locally. Exported property lists may reveal app names or rules. Inspect them before sharing. This edition includes no analytics, cloud sync, payment SDK or automatic update installer.

To remove Deck, disable launch at login, quit it, revoke its permissions in System Settings and remove the app. To erase this edition's preferences as well, only after quitting, run `defaults delete org.deckwindow.switcher`. This cannot be undone. Remove any separately exported settings yourself.

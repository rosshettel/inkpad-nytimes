# InkPad Times

An unofficial New York Times reader for the **PocketBook InkPad Color 3** (PB743K3, Qt 6.8.2 firmware). Browse six sections, read paginated stories with photos, and reopen cached articles offline for up to 24 hours.

| Front page | Article with image |
|:---:|:---:|
| ![Five headlines and section tabs](screenshots/front-page.png) | ![A riverfront story with an illustration and adjustable type](screenshots/article.png) |

Desktop Qt screenshots using fictional stories and a sample illustration.

## Compatibility

Only the **InkPad Color 3** has been tested. Other ratings are estimates. The app relies on PocketBook’s Linux firmware with Qt 6 (built for 6.8.2) and Qt WebEngine for sign-in and article loading.

| Device | Compatibility |
|---|---|
| InkPad Color 3 (PB743K3) | ✅ Confirmed |
| Era Color (PB700K3) | 🟢 Strong candidate |
| Verse Pro Color (PB634K3) | 🟢 Strong candidate |
| InkPad Color 2 (PB743K2) | 🟡 Possible |
| InkPad 4 (PB743G) | 🟡 Possible |
| Era (PB700) | 🟡 Possible |
| Verse Pro (PB634) | 🟡 Possible |
| InkPad 3 / 3 Pro | 🔴 Unlikely |
| InkPad X Pro / Eo | 🔴 Incompatible (Android) |
| Kindle / Kobo | 🔴 Incompatible |

Tried another model? [Report your results](https://github.com/rosshettel/inkpad-nytimes/issues/new) with the model, firmware version, and whether headlines, sign-in, and articles worked.

## Install

1. Download [InkPadTimes.zip](https://github.com/rosshettel/inkpad-nytimes/releases/latest/download/InkPadTimes.zip) and unzip it on your computer.
2. Connect your reader by USB and select **PC Link**. Copy `applications/InkPadTimes.app` into the reader’s `applications` folder and `system/inkpad-nytimes` into its `system` folder. Keep the other files in both folders. On macOS, press **⌘⇧.** in Finder to show hidden folders.
3. Eject the reader, connect to Wi-Fi, and open **Applications → InkPadTimes** in portrait mode.
4. Tap **Sign in**, log in on the Times website, then tap **Done**. Some stories require a subscription.

Tap the right or left side to turn pages, **A− / A+** to resize text, and **Headlines** to return. If an article looks incomplete, use **Read on site** when available.

**Privacy:** The reader stores your session and cached content in `system/inkpad-nytimes`. To uninstall and clear that data, close the app and delete that folder and `applications/InkPadTimes.app`.

[Build and troubleshooting](DEVELOPMENT.md) · [MIT license](LICENSE). Independent project, unaffiliated with The New York Times. The license excludes third-party content and trademarks.

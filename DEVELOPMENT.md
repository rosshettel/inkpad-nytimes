# Building InkPad Times

The launcher uses the reader’s InkView and Qt libraries. To build with the [PocketBook Qt 6 SDK](https://github.com/fstanis/pocketbook-sdk-qt6), run these commands from the project root with Docker and Python 3 installed:

```sh
docker run --rm -v "$PWD:/src" -w /src ghcr.io/fstanis/pocketbook-sdk-qt6-builder \
  bash -c 'cmake -B build/sdk && cmake --build build/sdk'
python3 tools/package.py build/sdk/InkPadTimes.app
```

The result is `build/sdk/InkPadTimes.zip`. For QML or JavaScript changes, just rerun the packaging step. It converts `Extract.js` into `Script.js` for the browser callback. The launcher writes `Device.js` with the screen dimensions on startup.

The initial release uses `sh tools/offline/build.sh` on macOS with Xcode Command Line Tools and Python 3. This experimental build writes `build/InkPadTimes.zip` using minimal Qt 6.8 ARM declarations and a small ELF linker. It does not verify symbols against the device SDK.

Run `node tests/run.js` to check feed parsing, article extraction and pagination. For a desktop preview, copy `qml/` to a temporary folder, add `tests/Device.js` there and open `Main.qml` with Qt 6.8’s `qml` tool.

## Optional launcher icon

After installation, run `python3 tools/install_icon.py "/Volumes/YOUR_READER"` from the source directory with the actual mount path. This adds **InkPad Times** to the launcher and backs up its configuration to `system/config/desktop/view.json.before-InkPadTimes`. Eject and restart the reader.

## Troubleshooting

- **Startup:** Check `system/inkpad-nytimes/startup.log` for Qt warnings. The older PB740 uses different firmware.
- **Sign-in:** Check Wi-Fi, the device clock and Qt WebEngine availability. Use the Times email login; third-party pop-ups may fail.
- **Missing content:** Interactive graphics, videos and live blogs may not render. Changes to the Times website can affect article extraction.
- **Local data:** Close the app before removing `profile/` (cookies), `edition.ini` (headlines, text and settings), or `photos.ini` and `photo-*.ini` (images). Cached stories may remain on disk after they expire. Keep these files private and review logs before sharing.

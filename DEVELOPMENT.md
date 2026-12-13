# Building InkPad Times

The launcher uses the reader’s InkView and Qt libraries. To build with the [PocketBook Qt 6 SDK](https://github.com/fstanis/pocketbook-sdk-qt6), run these commands from the project root with Docker and Python 3 installed:

```sh
docker run --rm -v "$PWD:/src" -w /src ghcr.io/fstanis/pocketbook-sdk-qt6-builder \
  bash -c 'cmake -B build/sdk && cmake --build build/sdk'
python3 tools/package.py build/sdk/InkPadTimes.app
```

The result is `build/sdk/InkPadTimes.zip`. For QML or JavaScript changes, just rerun the packaging step. It converts `Extract.js` into `Script.js` for the browser callback. The launcher writes `Device.js` with the screen dimensions on startup.

Use the SDK build for the native Wi-Fi manager. The historical `tools/offline` linker lacks Qt's meta-object compiler and cannot build this version. If Docker on macOS reports a Git unstash error after fetching the SDK on a case-insensitive volume, configure again with `cmake -B build/sdk -DFETCHCONTENT_SOURCE_DIR_POCKETBOOK-SDK-QT6=/src/build/sdk/_deps/pocketbook-sdk-qt6-src` inside the container.

Run `node tests/run.js` to check feed parsing, article extraction and pagination. For a desktop preview, copy `qml/` to a temporary folder, add `tests/Device.js` there and open `Main.qml` with Qt 6.8’s `qml` tool.

## Related project

`rosshettel/kobo-nytimes` shares the UI, pagination and article extraction code. Keep portable fixes in separate commits from platform changes and release artifacts so they can be shared with `git cherry-pick -x`. `qml/Platform.js` holds the app name and storage paths; the launcher generates `Device.js` for screen dimensions and demo mode.

## Wi-Fi

`NetworkRequest.qml` holds a native `Network` lease for a GET or a WebEngine session. The worker serializes InkView calls, checks the IPv4 default route and resolves the destination. Qt stops the single 30-second keep-alive when the last lease is released or the app leaves the foreground. No Wi-Fi disconnect is issued. Chromium handles redirects, forms and embedded requests within a session. Only transient GET failures are retried, once. The 25-second UI connection deadline cancels the lease; a blocking InkView or libc call may still need to return before the worker can serve another request.

After SDK configuration, run `sh tests/network.sh` on Linux with Qt 6 development tools, `pkg-config` and g++. It mocks InkView, routes and carrier state, resolves localhost, exercises the real timers and takes about a minute. Run `sh tests/network.sh -DWITHOUT_PING` to simulate older firmware.

For app handoff, connect in another app and switch directly to InkPad Times. Expect “Getting headlines…” without a `NetConnect` call. The PB743K3 uses `eth0` for Wi-Fi. If InkView hasn't caught up, the manager accepts a default route on a wireless interface with carrier, still verifies DNS, and logs the fallback. Without either indication of connectivity it rechecks for 450 ms before powering on.

On a reader, start with Wi-Fi disabled, refresh, leave sign-in open for over a minute, interrupt the access point, then suspend and resume. Check `system/inkpad-nytimes/startup.log` for `Wi-Fi:` messages. Open a cached story and verify pings stop after any visible photos finish. Close during connection and check that user-enabled Wi-Fi remains available.

## Optional launcher icon

After installation, run `python3 tools/install_icon.py "/Volumes/YOUR_READER"` from the source directory with the actual mount path. This adds **InkPad Times** to the launcher and backs up its configuration to `system/config/desktop/view.json.before-InkPadTimes`. Eject and restart the reader.

## Troubleshooting

- **Startup:** Check `system/inkpad-nytimes/startup.log` for Qt warnings. The older PB740 uses different firmware.
- **Sign-in:** Check Wi-Fi, the device clock and Qt WebEngine availability. Use the Times email login; third-party pop-ups may fail.
- **Missing content:** Interactive graphics, videos and live blogs may not render. Changes to the Times website can affect article extraction.
- **Local data:** Close the app before removing `profile/` (cookies), `edition.ini` (headlines, text and settings), or `photos.ini` and `photo-*.ini` (images). Cached stories may remain on disk after they expire. Keep these files private and review logs before sharing.

# Install on the Apple TV

## Once
1. Put the Apple TV and the Mac on the same Wi-Fi network.
2. On the Apple TV, open Settings > Remotes and Devices > Remote App and Devices. Stay on that screen.
3. On the Mac, open Xcode, then Window > Devices and Simulators. Select the Apple TV under Discovered and click Pair.
4. Type the code shown on the TV.
5. If the Apple TV shows Settings > Privacy & Security > Developer Mode, turn it on and restart.
6. In the project folder, create `.env.local` with one line: `DEVELOPMENT_TEAM=` and the 10-character team ID from the Apple developer account. Git ignores this file.

## Every time
Run `make device`. It builds, signs, installs, and opens the app.

The first run registers the Apple TV and the app's ID with the developer account.

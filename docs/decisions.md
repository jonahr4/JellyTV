# Decisions

## 2026-12-24
- **SwiftUI, tvOS 26 minimum.** Jonah believes he has the newest Apple TV. Confirm in Settings > General > About.
- **XcodeGen.** `project.yml` is the source of truth and the Xcode project is not committed.
- **No SDK dependency yet.** `jellyfin-sdk-swift` 3.3.0 matches the server version. It gets added with the first real server work in Phase 1.
- **Fake artwork is drawn in code.** This avoids licensing questions and downloads.
- **Dedicated simulator named "JellyTV Test".** Keeps this project from disturbing other simulators.
- **Public repo, hosted runners.** GitHub's standard `xcode-27` runner is free for public repos and has the same Xcode and tvOS versions as the MacBook. This replaces the plan to build on the Mac mini, which would be unsafe for a public repo.
- **Private notes stay local.** `docs/private/` and design reference images are ignored by git.
- **Plain HTTP is allowed.** The app connects straight to the server over a private network, so `App/Info.plist` sets `NSAllowsArbitraryLoads`. In the tvOS 27.2 simulator, `NSAllowsLocalNetworking` alone did not allow the connection. A narrower exception would put server details in this public repo. The tradeoff is that Apple's HTTPS requirement is off for every address, so the app should only contact the server typed in at sign-in. App Store review would ask for a justification.

## Open
- Which GitHub identity opens PRs

## Notes
- **Screenshots come from UI tests.** Launching the app separately and waiting a few seconds once captured the tvOS home screen instead of the app.

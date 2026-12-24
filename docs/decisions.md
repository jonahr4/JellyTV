# Decisions

## 2026-12-24
- **SwiftUI, tvOS 26 minimum.** Jonah believes he has the newest Apple TV. Confirm in Settings > General > About.
- **XcodeGen.** `project.yml` is the source of truth and the Xcode project is not committed.
- **No SDK dependency yet.** `jellyfin-sdk-swift` 3.3.0 matches the server version. It gets added with the first real server work in Phase 1.
- **Fake artwork is drawn in code.** This avoids licensing questions and downloads.
- **Dedicated simulator named "JellyTV Test".** Keeps this project from disturbing other simulators.
- **Sessions live in the Keychain.** They stay on one Apple TV and are never synced. The device ID is kept after signing out, so Jellyfin doesn't list the same Apple TV twice.
- **Simulator builds are signed locally.** The Keychain refuses unsigned apps. This needs no Apple account or signing files.
- **Public repo, hosted runners.** GitHub's standard `xcode-27` runner is free for public repos and has the same Xcode and tvOS versions as the MacBook. This replaces the plan to build on the Mac mini, which would be unsafe for a public repo.
- **Private notes stay local.** `docs/private/` and design reference images are ignored by git.

## Open
- Server address: HTTP exception for one address, or HTTPS
- Which GitHub identity opens PRs

## Notes
- **Screenshots come from UI tests.** Launching the app separately and waiting a few seconds once captured the tvOS home screen instead of the app.

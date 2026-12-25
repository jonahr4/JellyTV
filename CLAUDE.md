# NightFin

The app's name is NightFin. The project, repo, and app ID still say JellyTV, its first name.

A native tvOS app for one person's Jellyfin server. Full plan: `docs/plan.md`.

## Commands
- `make setup`: install XcodeGen and the tvOS simulator if missing
- `make verify`: generate, build, test, and take screenshots. Run before calling anything done.
- `make test`, `make screenshot`, `make clean`

`JellyTV.xcodeproj` is generated. Edit `project.yml`, never the project file.

## Architecture
- SwiftUI, Swift 6, tvOS 26 minimum
- `App/` entry point and tabs, `Features/` one folder per screen, `Services/` server access, `DesignSystem/` shared views, `Fixtures/` fake library
- Screens only use the `JellyfinService` protocol, never an SDK type
- `JELLYTV_FAKE=library|empty|offline` runs the app without a server

## Design
- Artwork carries the screen. Use system components, text styles, materials, and focus effects first.
- Focused items need room to grow, and returning to a row should restore focus.
- No purple or blue gradients, glows, blobs, emoji, sparkle icons, metadata pills, nested boxes, or filler copy.
- One exception, at Jonah's request: the movie page shows one line of technical details, with small badges for resolution and HDR.
- No Apple logos, branding, or artwork.

## Guardrails
- Never merge. Jonah merges.
- This repo is public. No secrets, server addresses or setup details, movie titles from the real library, or signing files in the repo, issues, PRs, or logs. Private notes go in `docs/private/`, which git ignores.
- Never add a self-hosted runner. Strangers could run code on it.
- Read-only toward the Jellyfin library, except the development user's own playback progress.
- Ask before adding a dependency, spending money, or submitting to Apple.
- Do not copy Swiftfin code (MPL-2.0) without telling Jonah.
- Say whether something was tested with fake data, in the simulator, or on the real Apple TV. The simulator does not prove playback, HDR, surround sound, or smooth scrolling.
- No em dashes in app copy, PRs, or anything written for Jonah.
- Record meaningful technical choices in `docs/decisions.md`.

# Decisions

## 2026-12-24
- **SwiftUI, tvOS 26 minimum.** The Apple TV is a 4K (3rd generation, AppleTV14,1) on tvOS 27.2.1, checked when it was paired.
- **XcodeGen.** `project.yml` is the source of truth and the Xcode project is not committed.
- **Jellyfin SDK.** `jellyfin-sdk-swift` is pinned to 3.3.0, which was generated for Jellyfin 12.1. It is MPL-2.0 and used unmodified. `Get`, which it already uses, is listed too so the app can read its status code errors. Packages they bring in are not pinned, because the lock file lives in the generated project.
- **Jellyfin 12.1 is the oldest supported server.** Newer versions are allowed so a server update doesn't lock the app out.
- **Fake artwork is drawn in code.** This avoids licensing questions and downloads. Real movies without artwork use it too.
- **Artwork is cached on the Apple TV.** Each picture is asked for at the size it is shown and kept until the server's tag for it changes, so there is nothing to refresh. Jellyfin serves pictures without a token, so none is saved with them. A small loader replaces SwiftUI's own, which reloads pictures as rows scroll.
- **Dedicated simulator named "JellyTV Test".** Keeps this project from disturbing other simulators.
- **Apple's own player.** Movies open in AVKit's standard tvOS player. Jellyfin gets an exact list of what Apple TV 4K can open and picks direct play when it can. The method used goes to the log, not the screen.
- **MKV plays through HLS.** Jellyfin repackages the file and copies the video as it is. Audio the Apple TV can't use, such as DTS, becomes another track or Dolby Digital Plus 5.1.
- **Progress goes to Jellyfin every 10 seconds,** and on start, pause, seek, and stop. Every report has a position, because Jellyfin marks a movie watched when a stop doesn't. Jellyfin decides when a movie counts as watched.
- **Audio menu.** Jellyfin puts one audio track in a prepared stream, so the player gets an extra menu that asks for another and keeps the position. Directly played files use the player's own menu.
- **Dolby first, then AAC.** With some files, Jellyfin's first piece of video is empty when the audio is AC3 or EAC3, and the player gives up. If a prepared stream fails before it starts, the app asks once more with AAC. That should keep 5.1 but loses Atmos. The cause on the server is not confirmed.
- **Text subtitles are requested as separate tracks.** The app asks for none to start with, and Jellyfin 12.1 then leaves them all out of the stream unless the address says `SubtitleMethod=Hls`.
- **Subtitle timing is corrected in the app.** Jellyfin marks every subtitle piece with a 10 second offset that fits MPEG-TS streams, not the fMP4 ones used here, so lines showed 10 seconds late. Apple's player showed nothing without the mark, and refuses subtitle text handed over by the app. So `StreamPlaylists` edits the playlist to ask for one piece counted from 10 seconds in, which cancels the offset. Tradeoffs: lines that end in the first 10 seconds are lost, and subtitles already stored as WebVTT may still be late, because Jellyfin doesn't shift those. Remove this if Jellyfin fixes the offset.
- **HDR needs an HDR screen.** For HDR movies, Jellyfin offers the original plus versions it re-encodes to SDR. The simulator can't show HDR, picks an SDR one, and fails with -12927, which seems to mean the picture is still HDR which happens when tone mapping is off in Jellyfin. Offering only the original (-11868) and hiding its HDR label (-12927) failed too, so the app leaves the list alone. HDR can only be tested on the real Apple TV, and a TV without HDR would probably need tone mapping turned on in Jellyfin.
- **Subtitle files next to a movie** make the app ask for a prepared stream, because the player can't see them otherwise. The video is still copied.
- **Picture subtitles are not offered.** They would have to be drawn onto the video, which means re-encoding it. That is slow for 4K, and HDR colors would be wrong without tone mapping.
- **HEVC must be tagged hvc1 or dvh1.** Apple's player refuses other tags. Jellyfin 12.1 fixes the tag without re-encoding.
- **Dolby Vision profile 7 plays as HDR10.** Apple TV can't use its second layer.
- **Sessions live in the Keychain.** They stay on one Apple TV and are never synced. The device ID is kept after signing out, so Jellyfin doesn't list the same Apple TV twice.
- **Simulator builds are signed locally.** The Keychain refuses unsigned apps. This needs no Apple account or signing files.
- **Public repo, hosted runners.** GitHub's standard `xcode-27` runner is free for public repos and has the same Xcode and tvOS versions as the MacBook. This replaces the plan to build on the Mac mini, which would be unsafe for a public repo.
- **Private notes stay local.** `docs/private/` and design reference images are ignored by git.
- **Plain HTTP is allowed.** The app connects straight to the server over a private network, so `App/Info.plist` sets `NSAllowsArbitraryLoads`. In the tvOS 27.2 simulator, `NSAllowsLocalNetworking` alone did not allow the connection. A narrower exception would put server details in this public repo. The tradeoff is that Apple's HTTPS requirement is off for every address, so the app should only contact the server typed in at sign-in. App Store review will ask for a justification, which is in `AppStore/review/notes.txt`.
- **Signing uses a local file.** `make device` reads the Apple team ID from `.env.local`, which git ignores, and passes it to Xcode. The project stays unsigned, so the simulator and GitHub builds need no account.
- **Home rows are put together in the app.** Jellyfin suggests rows from what was watched. The app mixes in genres, most watched first, and drops small rows and movies that just appeared in a row above. It reads the whole movie list to do this, which is fine for one person's library.
- **Quality choices only go down, and not for HDR.** Anything below Original makes the server re-encode the video. HDR colors would be wrong without tone mapping, and the app can't tell whether it is on. If a lower quality fails, the app returns to Original at the same place.
- **Movies start before their subtitles are ready.** The first time, Jellyfin reads the whole MKV to pull out its subtitles. One movie waited 65 seconds for that. The app starts the movie without them, asks the server to prepare them, and turns them on when they arrive.
- **Shows get their own tab and page.** The page lists one season at a time. Play picks the episode in progress, then Jellyfin's next one, then the first. An episode opens the same page a movie does, so the version, audio, and subtitle menus work for both.
- **The next episode starts by itself.** A button offers it 30 seconds before the end, and Settings can turn the automatic part off. Audio and subtitle choices carry over by language and name, because track numbers belong to one file. Specials only lead to other specials. There is no "still watching?" question, so a whole season can play on its own.
- **Shows were built with fake data.** The real library had none on December 26, 2026, so real episodes, their artwork, and Jellyfin's order for specials are untested.
- **No movie requests.** Seerr support was built, then taken out because Jonah decided the app didn't need it. It never got past connecting to the real server. The code is in PR #41 if it is wanted again.
- **The demo is part of the app.** "Try the Demo" opens the same made-up library the tests use. App Review needs a way in without a server, and it lets anyone look around first. Its artwork, clip, and music are made by code in this repo, so nothing needs a license.
- **App Store pictures only come from the demo.** `make store` never opens a real library, so a real title can't end up in public.
- **The listing doesn't say "iTunes" or "Made for Apple TV".** Jonah wanted to stress the native, iTunes-like feel. Apple's rules don't allow those words, so the message is "That movie store feel."
- **The privacy policy is one file.** `App/PrivacyPolicy.txt` is shown in Settings and used for the website and App Store Connect, so they can't disagree.
- **Build numbers count commits.** `make archive` sets it, because App Store Connect refuses a number it has seen.
- **Settings lists are built by hand.** SwiftUI's picker opened an empty page on tvOS 27, and its menu style leaves out the title.
- **The icon is drawn by a script.** `scripts/make-icon.swift` makes every size in three layers, so tvOS can tilt it. It is a play button shaped like a fin, in glass over a dark disc with gold light behind it.
- **The app is called NightFin.** Jonah picked it. No app or project with that name turned up on the US App Store or GitHub on December 25, 2026, which is not a trademark check. The project, repo, and app ID keep the old name, because a new ID would install a second app and sign people out.

## Open
- Which GitHub identity opens PRs

## Notes
- **Screenshots come from UI tests.** Launching the app separately and waiting a few seconds once captured the tvOS home screen instead of the app.

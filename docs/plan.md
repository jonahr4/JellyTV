# Plan

Condensed from the project handoff of December 24, 2026.

## Goal
A tvOS app for one person's Jellyfin server that could pass for something Apple made.

## Version 1
- Quick Connect sign-in, with username and password as the fallback
- Home: featured area, Continue Watching, Next Up, Recently Added, library rows
- Movie, show, season, and episode pages
- Playback with resume, audio and subtitle selection, and synced progress
- Search
- Requesting movies through Seerr, added at Jonah's request
- Clear loading, empty, and offline states

Not in version 1: live TV, music, photos, downloads, multiple servers, iPhone, Top Shelf. Top Shelf comes first afterward.

## What the app has to handle
- A server reached over a private network, possibly over plain HTTP
- MKV and MP4, mostly HEVC with some H.264, in SDR, HDR10, and Dolby Vision
- AAC, AC3, EAC3, Atmos in EAC3, and DTS-HD MA audio
- SRT and mov_text subtitles
- Missing title logos. Show screens rely on fake data for now.

## Phases
0. **Prove the pipeline:** an `@claude` issue produces a PR whose CI passes with a screenshot.
1. **Prove playback:** every title in `playback-tests.md` plays on the real Apple TV, or has a documented reason and a decision from Jonah.
2. **Make it beautiful:** `design/DESIGN.md`, Home, and one movie page, approved by Jonah from the couch.
3. **Finish the app:** shows, search, settings, error states. Jonah uses it for a week without his old app.
4. **Ship to himself:** icon, signing, TestFlight.
5. **Optional:** Top Shelf, Skip Intro, trailers, profiles, App Store.

## Automation
Builds and `@claude` jobs run on GitHub's hosted Macs, which are free because the repo is public. A public repo must never use a self-hosted runner.

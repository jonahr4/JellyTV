# Playback tests

Run on the real Apple TV. A simulator result does not count. Never write a movie title here, because this repo is public.
The matching titles are in `docs/private/playback-titles.md`, which exists only on Jonah's MacBook.

| # | Container | Video | Audio | Subtitles | Tests | Result |
|---|---|---|---|---|---|---|
| 1 | MP4 | HEVC Main 10 2160p, DV/HDR10+ | EAC3 Atmos | mov_text | Direct play | |
| 2 | MP4 | HEVC Main 10 2160p, DV/HDR10+ | EAC3 Atmos | mov_text | Direct play | |
| 3 | MKV | HEVC Main 10 2160p, HDR10 | DTS-HD MA, EAC3 | SRT | DTS and fallback track | |
| 4 | MKV | HEVC Main 10 2160p, DV/HDR | EAC3 5.1 | SRT | Dolby Vision in MKV | |
| 5 | MKV | HEVC Main 2160p SDR | AAC 5.1 | SRT | 4K SDR remux | |
| 6 | MKV | HEVC Main 2160p SDR | EAC3 5.1 | SRT | 4K SDR remux | |
| 7 | MKV | H.264 2160p SDR | EAC3 5.1 | SRT | 4K H.264 | |
| 8 | MKV | H.264 1080p SDR | AAC 5.1 | None | Simple case | |
| 9 | MKV | H.264 1080p | AC3 stereo | Check | Foreign-language subtitles | |
| 10 | MP4 | HEVC Main 10 1080p | AAC 5.1 | Check | HEVC in MP4 | |
| 11 | MKV | HEVC Main 10 1080p | EAC3 5.1 | Several SRT | Subtitle selection | |
| 12 | MKV | H.264 1080p | AAC 5.1 | Burned in | Burned-in subtitles | |

For each: starts, seeks, resumes, switches audio and subtitles, reports progress. Note direct play, remux, or transcode.

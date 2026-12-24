---
name: verify
description: Generate, build, test, and screenshot the tvOS app. Use before calling any change done.
---
1. Run `make verify`.
2. If it fails, fix the cause. Do not skip or weaken a test.
3. Open every image in `build/screenshots/` and check for clipping, unreadable text, a missing focus state, and the design rules in `CLAUDE.md`.
4. Report what passed, and state that this used fake data in the simulator.

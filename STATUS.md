# Status, Dec 24, 2026 (branch `fixes`)
**Found and fixed**
1. If a timer ran out while a watched app such as Zoom was open, Espresso treated it as you switching it off, and the Mac could sleep mid-call. Now it stays on until the app quits. The test for this failed first on a GitHub Mac.
2. If macOS refused to keep the Mac awake, the cup still showed as on. Now it stays off.

**Evidence:** GitHub's macOS runner runs the tests, checks the real power assertion with `pmset`, and builds the app.
**Not tested:** clicking the menu bar icon by hand, launch at login, and opening the unsigned app on a second Mac.
**For Barry:** install the build from this pull request, set a short timer with a watched app open, then merge.

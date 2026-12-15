# Agent guide

Personal iOS teleprompter for one user and one phone (iPhone 15). Keep it simple and solid. Read [ARCHITECTURE.md](ARCHITECTURE.md) before changing recording, speech or scrolling, and [PLAN.md](PLAN.md) for what is next.

## Commands

Build for iPhone, without signing:

```sh
xcodebuild -project Teleprompter.xcodeproj -scheme Teleprompter -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO build
```

Run the unit tests:

```sh
xcodebuild -project Teleprompter.xcodeproj -scheme Teleprompter -destination 'platform=iOS Simulator,name=iPhone 17' test
```

Run both before saying a change is done.

## Project rules

- New Swift files in `Teleprompter/` and `TeleprompterTests/` join the build by themselves. Don't edit `project.pbxproj` for that.
- Don't change the signing team or the bundle ID.
- Permission texts are in `Info.plist`. Some plist keys set as `INFOPLIST_KEY_*` build settings are silently ignored, so put new ones in the file and check the built app.
- No third-party packages unless the user agrees.
- A new setting needs its key and default value in `Setting` (`Settings.swift`). Don't repeat the default elsewhere.
- Use the writer and the current recording only on the capture queue.
- Speech recognition stays on the device. Never send audio or scripts to a server.
- Keep matching and format choice free of UI and camera objects, so they can be unit tested. Add a test when you change them.

## What can't be tested here

The simulator has no camera, so the recorder shows "No front camera found". Recording, saving to Photos and voice following need the real iPhone. Don't claim they work from a build or a simulator run: tell the user what to check on the device.

## After a change

- Update `PLAN.md` when an item is finished or a new problem is found.
- Update `ARCHITECTURE.md` when a decision or the data flow changes.

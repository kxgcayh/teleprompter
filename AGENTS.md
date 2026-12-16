# Agent guide

Personal iOS teleprompter for one user and one phone (iPhone 15). Keep it simple and solid. Read [ARCHITECTURE.md](ARCHITECTURE.md) before changing recording, speech or scrolling, and [PLAN.md](PLAN.md) for what is next.

## Think before coding

- Read the relevant code, tests, and docs first. State assumptions that affect the result.
- If different interpretations would change the solution, explain the tradeoff and ask one focused question. Make routine, reversible choices yourself.
- Point out a simpler approach when it would meet the same goal.

## Keep it simple

- Solve the requested problem with the smallest clear change. Prefer existing patterns and native Apple frameworks.
- Skip speculative features, unrequested settings, single-use abstractions, and checks for impossible states.

## Limit the diff

- Match the surrounding style. Leave unrelated code, comments, and formatting alone.
- Remove imports, variables, and functions your changes made unused. Mention unrelated problems or dead code without changing them.
- Review the final diff. Every changed line should serve the request.

## Define and verify success

- Decide how to tell the change works. For multi-step tasks, share a brief plan with a check for each step.
- For bugs, write a failing test when practical, then run it and related tests after the fix. For refactors, run affected tests before and after.
- Fix failures within scope and rerun the relevant checks. Report what passed and what still needs verification.

## Test by feature

During development, run only the suites for the features affected by the change. For documentation-only changes, review the diff and run `git diff --check`.

| Feature | Test suite |
| --- | --- |
| Script matching | `ScriptMatcherTests` |
| Camera format selection | `CaptureFormatTests` |
| Voice activity | `VoiceActivityTests` |
| Indonesian dictation | `IndonesianDictationTests` |
| Prompt strip | `PromptStripTests` |
| Recorder behavior | `RecorderPolishTests` |

For example, run the script matching tests with the command below. Replace the suite name as needed. Repeat `-only-testing` in the same command for each additional suite.

```sh
xcodebuild -project Teleprompter.xcodeproj -scheme Teleprompter \
  -destination 'platform=iOS Simulator,name=iPhone 17' \
  -only-testing:TeleprompterTests/ScriptMatcherTests test
```

## Before building the app

Run the full suite only before an app build. A feature change alone does not require a build. Compilation by the test runner does not trigger this rule.

```sh
xcodebuild -project Teleprompter.xcodeproj -scheme Teleprompter -destination 'platform=iOS Simulator,name=iPhone 17' test
```

Build for iPhone only after the full suite passes. For an unsigned build, run the following command.

```sh
xcodebuild -project Teleprompter.xcodeproj -scheme Teleprompter -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO build
```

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

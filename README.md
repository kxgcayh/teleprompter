# Teleprompter

Read your script just below the Dynamic Island while you record with the front camera. The text can follow your voice or scroll at a steady speed. When you stop, play back the take and decide whether to keep it in Photos or delete it.

Portrait only, iOS 26 or later, built for an iPhone 15. No accounts or server. The SwiftUI app uses a Kotlin Multiplatform library for recording decisions, voice following and scrolling. The Android target builds the library only.

![Scripts, editor, settings, text strip preview, recorder, countdown, voice following, paused scrolling and take review](Screenshots/overview.png)

[View full-size screenshots](Screenshots/). The simulator uses a black background for the camera and a blank sample video for playback. Recording states are simulated.

## Features

- Write and edit scripts on your phone. Swipe to delete a script.
- **Follow voice** dims words as you say them. Speech recognition runs on the phone, including for Indonesian once you download the language files.
- **Fixed speed** scrolls at the words per minute you choose. Pause or drag the text while the camera keeps recording.
- Preview the text strip in Settings and adjust its size, width, opacity and mirroring.
- Choose the recording format and lock exposure and focus where the camera supports them.

## Project layout

- `iosApp/` contains the SwiftUI app, its Xcode project, permissions and Swift tests.
- `shared/` contains the Kotlin Multiplatform library. Shared logic lives in `src/commonMain/kotlin/` and tests in `src/commonTest/kotlin/`.
- The Gradle wrapper and project settings live at the repository root.

## Run it on your iPhone

On an Apple silicon Mac, install Xcode, a JDK (Java development kit, 17 or later) and Android SDK platform 36 with Build Tools 36.0.0. Android Studio includes a JDK. Xcode uses it at the default installation path when `JAVA_HOME` is unset. Set `sdk.dir` in an untracked `local.properties` at the repository root if the SDK is unavailable to Xcode.

1. Run `./gradlew :shared:tasks` from the repository root to check setup. The first build downloads Gradle, Kotlin and native compiler tools.
2. Open `iosApp/Teleprompter.xcodeproj` in Xcode. Its build script compiles the shared framework.
3. Select the **Teleprompter** target > **Signing & Capabilities**, then pick your **Team**.
4. Connect the iPhone, select it, and press Run.

With a free Apple account the app stops opening after 7 days. Run it from Xcode again to renew it.

## Use it

For Indonesian, select **Settings → Voice → Language → Indonesian**. Tap **Download Indonesian** if shown. Wait for **Indonesian ready offline**, then use **Follow voice**. The download only supplies Apple's language files. Your speech and script stay on the phone.

1. Tap **+** to write a script, then tap the script to open the recorder.
2. When the picture looks right, tap the open padlock to hold exposure and focus. A yellow lock means the supported controls are locked. Tap again to return to automatic adjustment.
3. Tap the red button. Scrolling starts when recording starts. In **Follow voice**, words dim as the app recognizes them.
4. Tap the text strip to pause or resume scrolling. Recording continues.
5. Drag the text to move it by hand. Dragging before you record sets where the take starts.
6. The controls hide while recording. Tap the preview to show or hide them.
7. Tap Stop to review the take. Play it back, then choose **Keep in Photos** or **Delete**. Deleting requires confirmation.

If you leave the app during recording or a call interrupts the take, the app tries to save the recorded portion to Photos automatically. A take awaiting review stays in Files under **On My iPhone → Teleprompter**.

Drag the small handle under the text to resize the strip. To move your eyes less, lower **Text width** in Settings.

## If something goes wrong

| Problem | What to do |
| --- | --- |
| A language is missing in Settings | Use fixed speed if the app can't offer offline recognition for that language. |
| "Voice not recognized, fixed speed" | The app hears you but can't follow. It switches back when it finds your place. |
| Many dropped frames, or the phone gets hot | Choose 30 fps or 1080p in Settings. |
| The video is not in Photos | Look in the Files app: On My iPhone > Teleprompter. |

## More

- [PLAN.md](PLAN.md): what is done, what is next
- [ARCHITECTURE.md](ARCHITECTURE.md): how the code works and why
- [AGENTS.md](AGENTS.md): rules and commands for coding agents

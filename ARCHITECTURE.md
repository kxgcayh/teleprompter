# Architecture

SwiftUI app with one main object, `RecorderModel`, that connects the camera, the speech recognizer and the text strip.

```
front camera ──> CameraEngine ──> AVAssetWriter ──> Documents ──> Photos
microphone ───>      │
                     └─ same audio buffers ──> SpeechFollower
                                                    │ transcript
                                                    v
PromptTextView <── scroll position ── RecorderModel <──> ScriptMatcher
```

## Shared Kotlin library

The Gradle wrapper builds `:shared` for Android, iPhone and the Apple silicon simulator. The Xcode project in `iosApp/` runs `./gradlew :shared:embedAndSignAppleFrameworkForXcode` from the repository root before compiling Swift and links the static `TeleprompterCore` framework. Android has host tests but no app yet.

- Swift splits and normalizes text, keeping the original TextKit ranges. Kotlin's `WordMatcher` receives tokens and returns the last matched word index. Each script has its own matcher.
- `VoiceDetector` tracks noise per listening session using levels and durations. Audio buffers stay in Swift. `FormatSelection` returns an index into the original camera format list and a frame rate.
- `RecordingPhase` maps record taps to actions. `RecordingFlow` decides countdown duration and review eligibility. Swift holds dates, files and error messages and performs asynchronous camera and Photos operations.
- `PromptMotion` calculates per-frame movement and tracks the remaining first-line delay. TextKit supplies the geometry and applies the offset on the main thread.

## iOS files in `iosApp/Teleprompter/`

| File | Job |
| --- | --- |
| `ScriptViews.swift` | `Script` (SwiftData model), list and editor |
| `SettingsView.swift`, `Settings.swift` | Settings screen; AppStorage keys and default values |
| `RecorderView.swift` | Recorder screen and camera preview |
| `TakeReview.swift` | Review eligibility, local playback and confirmed deletion |
| `RecorderModel.swift` | Recording states, scrolling, fallback, saving to Photos |
| `CameraEngine.swift` | Capture session and file writing |
| `CaptureFormat.swift` | Maps camera formats to shared candidates |
| `SpeechFollower.swift` | Speech recognition and audio level measurement |
| `IndonesianDictation.swift` | Indonesian language files, audio conversion and streaming dictation |
| `ScriptMatcher.swift` | Tokenizes text and bridges the shared matcher |
| `PromptTextView.swift` | Shared strip layout and fades. The recorder tracks word positions and requests per-frame ticks. Settings uses a static sample without ticks. |

## Recording states

`preparing → ready → countdown → recording → saving → reviewing → saving → ready`

`unavailable` replaces `ready` when a permission is missing or the camera can't start.

After a normal Stop, the writer closes the file in Documents. The app stops camera and microphone capture during playback. Keep moves the file into Photos. Delete requires confirmation and removes only that take. Capture resumes after either choice. A failed deletion returns to review. A failed Photos save leaves the file in Documents.

Interruptions, background stops and writer errors bypass review and attempt to save the recorded portion immediately. If the app exits while reviewing, the file remains accessible in Files.

## Threads

| Where | What runs there |
| --- | --- |
| Main | UI, `RecorderModel`, `ScriptMatcher`, recognition results |
| `camera.session` queue | Session setup, start, stop and exposure/focus changes |
| `camera.capture` queue | All video and audio buffers, and everything about the writer |

`SpeechFollower.append` runs on the capture queue, so the data it shares with the main thread is behind a lock.

The padlock controls only modes that support both locking and continuous adjustment for the selected camera format. A new recorder session starts in automatic mode.

## Follow voice

Settings includes Indonesian when Apple's DictationTranscriber supports `id-ID`. AssetInventory checks and downloads the model. The older SFSpeechRecognizer reports no offline support for Indonesian on the test phone. Other languages continue using that recognizer with on-device recognition required.

For Indonesian, the capture queue copies microphone samples into a stream holding at most 64 buffers. SpeechAnalyzer consumes them in order, converting to its preferred audio format off the capture queue. Partial results go to the same matcher as the other languages. Stopping or dragging cancels the old session and invalidates pending results.

1. Each partial transcript goes to `ScriptMatcher`, which uses only the last 8 words, then the last 5 if that fails.
2. It compares them with the script from 60 words back to 80 words ahead, allowing for misheard, missing and extra words.
3. Nearby matches may contain mistakes. Jumps of more than 15 words ahead or 3 back need at least 5 words that match almost exactly.
4. The line with the next word to say moves to the top of the strip.

The matched word index also sets the end of the dimmed prefix. TextKit recolors only the changed range, including when the speaker goes back. Dragging, switching modes, falling back to fixed speed and stopping clear the dimming.

**Fallback to fixed speed** starts when recognition can't run, or after 3 seconds of speech with no new result, or 10 seconds of speech with no match. Only time with speech counts: in silence the text waits. The next match ends the fallback.

**Dragging the text** stops scrolling until the finger is lifted. Recognition then restarts and matching continues from the line at the top, so words heard before the drag can't pull the text back.

## Decisions

- **AVAssetWriter, not AVCaptureMovieFileOutput:** the same microphone buffers must feed the file and the recognizer.
- **Frames are rotated by the capture connection,** not by a transform in the file. The orientation is then right in every player, at some processing cost. If 4K 60 drops frames, look here first.
- **The saved video is not mirrored;** the preview is.
- **8-bit sRGB formats are preferred,** because they work with both HEVC and H.264.
- **Takes are written to Documents, not tmp,** so a video that fails to reach Photos can be found in the Files app. The file is also written in 5-second fragments, so it should stay playable if the app is killed.
- **Speed is in words per minute,** so changing the text size doesn't change the reading pace.
- **TextKit 1 in `PromptTextView`:** it gives the exact position of every line up front.
- **Swift 5 language mode:** the capture and speech callbacks come from other threads, and threading is handled by the queues above.

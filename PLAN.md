# Plan

## Kotlin Multiplatform

- [x] Add a shared Android and iOS library and link it to the existing SwiftUI app.
- [x] Share matching, voice detection, camera format selection, recording decisions and scroll calculations.
- [x] The user confirmed on December 16, 2026 that the Kotlin build passed iPhone 15 testing for English and Indonesian voice following, fixed-speed scrolling, dragging, recording, playback, saving and deletion.
- [ ] Verify countdown cancellation and interruption recovery with Kotlin linked.
- [x] Group the native Xcode project and tests under `iosApp/` alongside `shared/`.
- [ ] Build an Android app in `androidApp/` using the shared library.

## Indonesian voice following

- [x] Confirmed that Apple offers Indonesian through DictationTranscriber on the iPhone 15. Downloaded its offline model.
- [x] Streamed generated Indonesian speech through SpeechFollower on the phone. All 23 words matched, with the first match after about 1.1 seconds.
- [x] In a live iPhone 15 test, Indonesian voice following worked as well as English.
- [ ] Check Indonesian following after a pause, a skipped sentence and a drag.
- [ ] Check video, audio sync and dropped frames during a 4K60 take in Indonesian.

## iPhone test results

Build `d9f140e` on iPhone 15, iOS 27.2.1, December 16, 2026. Eleven checks passed. The Indonesian follow-up is above.

- [x] The English recording was upright, with audio in sync.
- [x] The saved video showed no text strip.
- [x] The recorder showed 4K at 60 fps.
- [x] During a five-minute take, the phone felt about as warm as when using Camera. No dropped frames were observed.
- [x] Voice following in English handled normal reading, a five-second silence, a skipped sentence and a repeated sentence.
- [x] Scrolling switched to fixed speed and returned to voice following.
- [x] Leaving the app during a take preserved the recorded portion.
- Indonesian was missing from this build’s language list despite being enabled in iOS.
- [x] Voice following resumed at the new sentence after dragging the text.
- [x] Dragging the text and resizing the strip felt natural.
- [x] The Settings preview matched the recorder, and the top line stayed readable while scrolling.
- [x] The app icon looked good on the Home Screen.

## UI polish

- [x] Soft fade at the strip edges
- [x] Live strip preview in Settings

## Recorder improvements

- [x] Dim spoken words in Follow voice
- [x] Review a take, then keep it in Photos or confirm deletion
- [x] Lock exposure and focus where supported

### Pending device checks

- [ ] Check dimming while repeating, dragging and switching scroll modes.
- [ ] Review audio and video, keep one take, delete another and verify interrupted takes still save.
- [ ] Check the lock under changing light and subject distance, then unlock and verify automatic adjustment resumes.

## Later: ideas

- [ ] Reading time in the script list

## Not planned

Landscape, iPad, video editing, accounts, sync, App Store release.

## Done

- [x] Version 1: scripts, recorder, both scroll modes, settings, saving to Photos
- [x] First polish round: drag the text, resize the strip, text width setting, controls hidden while recording, app icon

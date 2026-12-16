# Plan

## Now: investigate Indonesian voice following

Indonesian was listed in iOS Settings → General → Language & Region but was missing from the app’s voice language list. Check whether this iPhone supports on-device speech recognition for Indonesian before adding more features.

## iPhone test results

Build `d9f140e` on iPhone 15, iOS 27.2.1, December 16, 2026. Eleven checks passed and one issue remains open.

- [x] The English recording was upright, with audio in sync.
- [x] The saved video showed no text strip.
- [x] The recorder showed 4K at 60 fps.
- [x] During a five-minute take, the phone felt about as warm as when using Camera. No dropped frames were observed.
- [x] Voice following in English handled normal reading, a five-second silence, a skipped sentence and a repeated sentence.
- [x] Scrolling switched to fixed speed and returned to voice following.
- [x] Leaving the app during a take preserved the recorded portion.
- [ ] Indonesian was missing from the app’s language list. Voice following in Indonesian remains untested.
- [x] Voice following resumed at the new sentence after dragging the text.
- [x] Dragging the text and resizing the strip felt natural.
- [x] The Settings preview matched the recorder, and the top line stayed readable while scrolling.
- [x] The app icon looked good on the Home Screen.

## UI polish

- [x] Soft fade at the strip edges
- [x] Live strip preview in Settings

## Later: ideas

- [ ] Dim the words already said
- [ ] Review a take, then keep or delete it
- [ ] Lock exposure and focus
- [ ] Reading time in the script list

## Not planned

Landscape, iPad, video editing, accounts, sync, App Store release.

## Done

- [x] Version 1: scripts, recorder, both scroll modes, settings, saving to Photos
- [x] First polish round: drag the text, resize the strip, text width setting, controls hidden while recording, app icon

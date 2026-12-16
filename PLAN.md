# Plan

## Now: test on the iPhone

The app builds and its unit tests pass. None of this has been tested on a real device yet:

- [ ] The video is upright, and sound and lips match
- [ ] The text strip is not in the video
- [ ] The recorder shows the expected format (about 4K, 60 fps)
- [ ] A 5-minute take has few or no dropped frames, and the phone doesn't get too hot
- [ ] Follow voice: normal reading, a 5-second silence, a skipped sentence, a repeated sentence
- [ ] Fallback to fixed speed, and back to following
- [ ] Leaving the app during a take keeps the recorded part
- [ ] Is Indonesian in the language list in Settings?
- [ ] Follow voice: drag the text to another sentence and read from there. It should follow from the new place
- [ ] Dragging the text and the strip's bottom handle feels right with a finger
- [ ] Compare Settings → Text strip with the recorder and check that the top line stays readable while scrolling
- [ ] The app icon looks good on the home screen

Fix what fails here before adding more.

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

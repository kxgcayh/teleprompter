# Plan

## Now: test version 1 on the iPhone

The app builds and its unit tests pass. None of this has been tested on a real device yet:

- [ ] The video is upright, and sound and lips match
- [ ] The text strip is not in the video
- [ ] The recorder shows the expected format (about 4K, 60 fps)
- [ ] A 5-minute take has few or no dropped frames, and the phone doesn't get too hot
- [ ] Follow voice: normal reading, a 5-second silence, a skipped sentence, a repeated sentence
- [ ] Fallback to fixed speed, and back to following
- [ ] Leaving the app during a take keeps the recorded part
- [ ] Is Indonesian in the language list in Settings?

Fix what fails here before starting the next section.

## Next: first polish round (proposed)

- [ ] Drag the strip to move the text, for when voice following jumps to the wrong place
- [ ] Text width setting, so the eyes move less from side to side
- [ ] Hide the controls while recording, except the timer and Stop; tap the preview to show them
- [ ] App icon

## Later: ideas

- [ ] Dim the words already said
- [ ] Review a take, then keep or delete it
- [ ] Lock exposure and focus
- [ ] Reading time in the script list
- [ ] Soft fade at the strip edges
- [ ] Live strip preview in Settings

## Not planned

Landscape, iPad, video editing, accounts, sync, App Store release.

## Done

- [x] Version 1: scripts, recorder, both scroll modes, settings, saving to Photos

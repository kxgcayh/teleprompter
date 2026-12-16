# Teleprompter

A personal iPhone teleprompter. It records with the front camera while the script scrolls in a strip right below the Dynamic Island, so your eyes stay near the lens.

Portrait only, iOS 26 or later, built for an iPhone 15. No accounts, no server, no third-party packages.

![Teleprompter screens showing the script list, editor, settings, recording controls, and text strip preview](Screenshots/overview.png)

## Features

- Saved scripts: create, edit, swipe to delete
- **Follow voice**: the text follows what you say, using on-device speech recognition
- **Fixed speed**: the text scrolls at a set number of words per minute
- Records at the best 16:9 resolution and frame rate the front camera offers, and saves to Photos
- Settings for video format, scrolling, language, and the look of the strip

## Run it on your iPhone

1. Open `Teleprompter.xcodeproj` in Xcode.
2. Select the **Teleprompter** target > **Signing & Capabilities**, then pick your **Team**.
3. Connect the iPhone, select it, and press Run.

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

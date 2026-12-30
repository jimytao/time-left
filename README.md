# Time Left

A clock tells you what time it is. Time Left tells you how much of your day is left: a daily countdown to one moment you choose, 23:30 by default.

## Windows

A small desktop widget. It uses the .NET Framework that ships with Windows, so there is nothing to install.

Build it, then run `TimeLeft.exe` from the repository root:

```powershell
powershell -ExecutionPolicy Bypass -File windows\build.ps1
```

| To | Do this |
| --- | --- |
| Lock or unlock | Hover over the widget and click the small lock just outside its bottom-right corner |
| Move | Unlock (blue border), then drag |
| Resize | Unlock, then drag a corner (keeps proportions) or an edge |
| Open settings | Unlock, then double-click the widget or click the gear beside the lock |
| Find a covered widget | Start `TimeLeft.exe` again, or use the tray icon |

- **Placement:** on the desktop, below every window (it stays visible after Win+D), or always on top.
- **Locked** means clicks pass through to whatever is underneath, including the caption buttons of a maximised window.
- Settings are saved to `settings.json` next to the exe.

## iOS

Requires iOS 17. The countdown can appear in four places:

- **App:** the full countdown, plus as many other times as you like.
- **Dynamic Island and Lock Screen (Live Activity):** stays visible while you use other apps. Turn it on in the app. iOS ends it after 8 hours; turning it on again restarts it.
- **Home Screen widget:** small and medium.
- **Lock Screen widget:** circular, rectangular and inline.

To show the countdown whenever you open a video app, create an automation in Shortcuts: App > choose the app > Is Opened > Run Immediately, then add **Show Countdown**.

Widgets have their own target. Touch and hold a widget and choose Edit Widget to change it. This needs no App Group, so it also works with a free Apple ID, and two widgets can count to two different times.

### Build

Every push that touches `ios/` runs the tests on GitHub Actions and produces two artifacts: `TimeLeft-ipa` (unsigned) and `screenshots`. Install the `.ipa` with a tool that signs it with your own Apple ID, such as Sideloadly. With a free Apple ID the app expires after 7 days and has to be installed again.

On a Mac:

```sh
brew install xcodegen
cd ios && xcodegen generate && open TimeLeft.xcodeproj
```

## How time is counted

- The day starts at 0:00 and the bar shows how much of it is left.
- After the target, the widget shows how far past it you are, until the next day starts.
- For a target of midnight, enter `00:00`. It counts to the end of the day.
- For a target after midnight, such as 1:00, set "A new day starts at" to something like `06:00`.

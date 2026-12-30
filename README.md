# Time Left

A clock tells you what time it is. Time Left tells you how much of your day is left: a daily countdown to one moment you choose, 23:30 by default.

![Two Time Left widgets on Windows, dark and light](docs/windows.png)

It runs on Windows and iPhone. It is free, open source, and collects nothing: there is no network code in either app.

## Windows

A small desktop widget. It uses the .NET Framework that ships with Windows, so there is nothing to install.

Download `TimeLeft.exe` from the [latest release](https://github.com/jimytao/time-left/releases/latest) into a folder of its own and run it. The exe is not code-signed, so Windows SmartScreen may warn you the first time.

To build it yourself, which puts `TimeLeft.exe` in the repository root:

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
- Nothing is installed. To find it like any other app, turn on "Show in the Start menu" in settings.
- Settings are saved to `settings.json` next to the exe.

## iOS

<img src="docs/ios.png" width="280" alt="Small and medium Time Left widgets on an iPhone Home Screen">

A Home Screen widget, small or medium, plus round, rectangular and one-line widgets for the Lock Screen. Requires iOS 17.

The app is not in the App Store. Download `TimeLeft.ipa` from the [latest release](https://github.com/jimytao/time-left/releases/latest) and install it with a tool that signs it with your own Apple ID, such as Sideloadly. With a free Apple ID it expires after 7 days and has to be installed again.

Touch and hold an empty spot on the Home Screen, tap Edit, then Add Widget, and search for Time Left.

Each widget has its own target: touch and hold it and choose Edit Widget. This needs no App Group, so it also works with a free Apple ID, and two widgets can count to two different times. The app itself shows the full countdown with seconds and any other times you add.

### Build

Every push that touches `ios/` runs the tests on GitHub Actions and produces two artifacts: `TimeLeft-ipa` (unsigned) and `screenshots`.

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

## Versions

Both apps share one version number, kept in [`VERSION`](VERSION). Changes are listed in [CHANGELOG.md](CHANGELOG.md).

## License

[MIT](LICENSE)

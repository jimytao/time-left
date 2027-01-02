# Time Left

A clock tells you what time it is. Time Left tells you how much of your day is left: a daily countdown to one moment you choose, 23:30 by default.

![Two Time Left widgets on Windows, dark and light](docs/windows.png)

It runs on Windows, Mac, iPhone and Android. It is free, open source, and collects nothing: there is no network code in any of the apps.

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

## Mac

<img src="docs/mac.jpg" width="700" alt="The Time Left widget on a Mac: on the left always on top, in front of another app's window; on the right on the desktop, behind it">

A small widget that floats on the desktop, like the Windows one, with the time left in the menu bar too. Requires macOS 13 and runs natively on Apple silicon and Intel.

Download `TimeLeft-mac.zip` from the [latest release](https://github.com/jimytao/time-left/releases/latest), unzip it and move Time Left to Applications. The app is not signed with an Apple developer ID, so the first time you open it macOS says it cannot check it. Open System Settings, then Privacy & Security, scroll down and click Open Anyway next to Time Left. Or run this once in Terminal:

```sh
xattr -dr com.apple.quarantine "/Applications/Time Left.app"
```

| To | Do this |
| --- | --- |
| Lock or unlock | Use the hourglass in the menu bar, or right-click the widget |
| Move | Unlock (blue border), then drag |
| Resize | Unlock, then drag the bottom right corner (keeps proportions) |
| Open settings | Double-click the widget, choose Settings in the menu bar, or open the app again |

- **Placement:** always on top, or on the desktop below every window. Either way it shows on every desktop (Space), and on top also over full-screen apps.
- **Locked** means clicks pass through to whatever is underneath.
- It has no Dock icon. Settings has Open at login.

### Build

Every push that touches `mac/` runs the tests on GitHub Actions, starts the app next to another window to check which one is in front, and produces `TimeLeft-mac` (the app, zipped) and `screenshots-mac`.

On a Mac:

```sh
brew install xcodegen
cd mac && xcodegen generate && open TimeLeftMac.xcodeproj
```

## iOS

<img src="docs/ios.png" width="280" alt="Large and medium Time Left widgets on an iPhone Home Screen, each with four other times">

Home Screen widgets in three sizes, plus round, rectangular and one-line widgets for the Lock Screen. Requires iOS 17.

Set everything in the app: your daily target, and any other times you want to keep an eye on, such as dinner. The widgets follow.

| Size | Shows |
| --- | --- |
| Small | The target and the next of your other times |
| Medium | The target on the left, up to four other times on the right |
| Large | The target and up to five other times. With two or fewer, it also draws the day as blocks of one hour |

The app is not in the App Store. Download `TimeLeft.ipa` from the [latest release](https://github.com/jimytao/time-left/releases/latest) and install it with a tool that signs it with your own Apple ID, such as Sideloadly. With a free Apple ID it expires after 7 days and has to be installed again.

Touch and hold an empty spot on the Home Screen, tap Edit, then Add Widget, and search for Time Left.

To give one widget its own times, touch and hold it, choose Edit Widget and turn off "Same times as the app". Do the same if your sideloading tool does not support App Groups, which the widgets need to read the app's times. The app tells you when that is the case.

### Build

Every push that touches `ios/` runs the tests on GitHub Actions and produces `TimeLeft-ipa` (not signed with an Apple ID) and screenshots.

On a Mac:

```sh
brew install xcodegen
cd ios && xcodegen generate && open TimeLeft.xcodeproj
```

## Android

<img src="docs/android.png" width="280" alt="Time Left widgets on Android in three sizes">

A home screen widget you can resize freely, and an app to set your times. Requires Android 8.

Download `TimeLeft.apk` from the [latest release](https://github.com/jimytao/time-left/releases/latest) and open it on the phone. Android asks you to allow installs from the app you opened it with.

Open the app and tap "Add the widget", or touch and hold an empty spot on the home screen and choose Widgets. Touch and hold the widget to resize it: the larger it is, the more of your times it shows. Tap it to give it a target of its own, or to show seconds.

The widget redraws once a minute, and only while the phone is awake.

To build it, with the Android SDK installed:

```sh
cd android && ./gradlew assembleDebug
```

## How time is counted

- The day starts at 0:00 and the bar shows how much of it is left.
- After the target, the widget shows how far past it you are, until the next day starts.
- Your other times disappear once they have passed, and return when the next day starts.
- For a target of midnight, enter `00:00`. It counts to the end of the day.
- For a target after midnight, such as 1:00, set "A new day starts at" to something like `06:00`.

## Versions

All apps share one version number, kept in [`VERSION`](VERSION). Changes are listed in [CHANGELOG.md](CHANGELOG.md).

## License

[MIT](LICENSE)

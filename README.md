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

## How time is counted

- The day starts at 0:00 and the bar shows how much of it is left.
- After the target, the widget shows how far past it you are, until the next day starts.
- For a target of midnight, enter `00:00`. It counts to the end of the day.
- For a target after midnight, such as 1:00, set "A new day starts at" to something like `06:00`.

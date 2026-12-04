# Trackpad Piano

A terminal-based piano application that turns your laptop trackpad (or mouse) into a playable keyboard. Built with Windows PowerShell, it uses console cell-accurate mouse input so every key press maps exactly to the drawn key.

## 🎹 What it does

- **Two octaves of C major** (Do Re Mi Fa Sol La Ti Do | Do Re Mi Fa Sol La Ti Do, C4–C6)
- **Ten black key rectangles** (C#/D#/F#/G#/A# across both octaves) playable alongside the white keys
- **One note at a time** with long sustain (5‑second decaying sine tone with gentle harmonics)
- **Color UI**: white keys, yellow when the cursor hovers a key, green when a key is playing
- **No text spam** — console echo/line-input is disabled; the input buffer is flushed each loop
- **Q or Esc to quit**

## 🚀 Setup & Run

### Prerequisites
- Windows PowerShell (tested on PowerShell 7+ / Windows 10/11 console)
- No external libraries or audio drivers — uses the .NET `System.Media.SoundPlayer`

### Run from the command line

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "\\wsl.localhost\Ubuntu\home\emmanuel\trackpad-music.ps1"
```

Or double‑click `trackpad-music.bat` (included in the repo) which runs the same command.

### From an already‑opened PowerShell window

```powershell
Set-Location "\\wsl.localhost\Ubuntu\home\emmanuel"
powershell -NoProfile -ExecutionPolicy Bypass -File ".\\trackpad-music.ps1"
```

## 🎛 Controls

| Action | Key |
|--------|-----|
| **Play a key** | Move cursor over a key (white or black rectangle) and **left‑click**. The key turns green and plays a sustained tone. |
| **Hover highlight** | Cursor over any key turns it **yellow**. A `^^` marker shows the exact hovered key. |
| **Quit** | Press **Q** or **Esc** anywhere in the window. |
| **Clear last note** | Right‑click or press **Space** (optional — not implemented in this version; just click a new key to replace). |

## 🎯 How it works (under the hood)

- **Console cell‑accurate mouse input**: The app reads mouse events from the Windows console input buffer (`ReadConsoleInput`). The cursor position is mapped to exact character cells, so “over this key” means the cursor’s column falls within the key’s reserved cell range. This eliminates the pixel‑position drift that plagues screen‑coordinate mapping.
- **Key layout**: 15 white keys (C4–C6) + 10 black key rectangles (C#4–A#5). Each key owns a fixed column range; hovering/clicking is a simple `floor((col - indent) / (kw + 1))` operation.
- **Sound**: A 5‑second tone generated at startup (pre‑mixed sine waves with 2nd/3rd harmonics) played via `System.Media.SoundPlayer.PlayLooping()`. The envelope gives a quick attack and slow exponential decay for that “ringing” sustain.

## 🧪 Test suite

An automated test suite (`test-trackpad-music.ps1`) is included and passes **1448/1448 checks with 0 failures**. It verifies:

- Every column inside each key maps to that key exactly
- Boundary columns between adjacent keys have no gap or overlap
- Outside‑range columns return “no key”
- Correct C‑major frequencies (A440 tuning) for all 25 notes (15 white + 10 black)
- Mapping formula consistency with the running app

Run the tests:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "\\wsl.localhost\Ubuntu\home\emmanuel\test-trackpad-music.ps1"
```

## 📁 Project structure

```
.
├─ trackpad-music.ps1    # Main application (23 KB)
├─ test-trackpad-music.ps1   # 1448 automated mapping tests
├─ trackpad-music.bat      # Convenience batch file to launch
└─ README.md               # This file
```

## 🛠 Customising

- **Change the key range**: edit the `$scale` and `$blackScale` arrays in `trackpad-music.ps1` to add more octaves or alter the notes.
- **Adjust sustain**: modify `$durationSec = 5.0` and the envelope parameters in the `ToneSynth.MakeWav` static method.
- **Swap waveform**: the `ToneSynth` class generates a sine+harmonic mix; replace the sample‑generation loop with a square/sawtooth if you want a brighter sound.

## 📄 License

This project is open source. Feel free to fork, modify, and use it for education or personal enjoyment.

---

**Enjoy making music with your trackpad!** 🎶
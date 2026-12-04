# Trackpad Piano (terminal) - C major, 2 scales.
# Run: powershell -ExecutionPolicy Bypass -File .\trackpad-music.ps1
# Quit: Q or Esc

$ErrorActionPreference = 'Stop'

Add-Type @"
using System;
using System.Runtime.InteropServices;
public static class TM {
    [StructLayout(LayoutKind.Sequential)] public struct POINT { public int X; public int Y; }
    [StructLayout(LayoutKind.Sequential)] public struct RECT { public int Left; public int Top; public int Right; public int Bottom; }
    [StructLayout(LayoutKind.Sequential)] public struct COORD { public short X; public short Y; }
    [StructLayout(LayoutKind.Sequential)] public struct SMALL_RECT { public short Left; public short Top; public short Right; public short Bottom; }
    [StructLayout(LayoutKind.Sequential)] public struct CONSOLE_SCREEN_BUFFER_INFO {
        public COORD dwSize;
        public COORD dwCursorPosition;
        public short wAttributes;
        public SMALL_RECT srWindow;
        public COORD dwMaximumWindowSize;
    }
    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    public struct CONSOLE_FONT_INFOEX {
        public uint cbSize;
        public uint nFont;
        public COORD dwFontSize;
        public int FontFamily;
        public int FontWeight;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)]
        public string FaceName;
    }

    [DllImport("user32.dll")] public static extern bool GetCursorPos(out POINT p);
    [DllImport("user32.dll")] public static extern short GetAsyncKeyState(int vKey);
    [DllImport("user32.dll")] public static extern int GetSystemMetrics(int nIndex);
    [DllImport("kernel32.dll")] public static extern IntPtr GetConsoleWindow();
    [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr hWnd, out RECT lpRect);
    [DllImport("user32.dll")] public static extern bool ClientToScreen(IntPtr hWnd, ref POINT lpPoint);
    [DllImport("kernel32.dll")] public static extern IntPtr GetStdHandle(int n);
    [DllImport("kernel32.dll")] public static extern bool GetConsoleMode(IntPtr h, out int m);
    [DllImport("kernel32.dll")] public static extern bool SetConsoleMode(IntPtr h, int m);
    [DllImport("kernel32.dll")] public static extern bool FlushConsoleInputBuffer(IntPtr h);
    [DllImport("kernel32.dll")] public static extern bool GetCurrentConsoleFontEx(IntPtr hConsoleOutput, bool bMaximumWindow, ref CONSOLE_FONT_INFOEX lpConsoleCurrentFontEx);
    [DllImport("kernel32.dll")] public static extern bool GetConsoleScreenBufferInfo(IntPtr hConsoleOutput, out CONSOLE_SCREEN_BUFFER_INFO lpConsoleScreenBufferInfo);
}
"@

# Enable VT output + disable console echo/line input (prevents text spam on keypress)
try {
    $hOut = [TM]::GetStdHandle(-11)
    $modeOut = 0
    if ([TM]::GetConsoleMode($hOut, [ref]$modeOut)) {
        [void][TM]::SetConsoleMode($hOut, ($modeOut -bor 0x0004)) # ENABLE_VIRTUAL_TERMINAL_PROCESSING
    }
    $hIn = [TM]::GetStdHandle(-10)
    $modeIn = 0
    if ([TM]::GetConsoleMode($hIn, [ref]$modeIn)) {
        # disable ECHO_INPUT(0x4), LINE_INPUT(0x2), QUICK_EDIT(0x40)
        $newMode = $modeIn -band (-bnot 0x0004) -band (-bnot 0x0002) -band (-bnot 0x0040)
        # enable WINDOW_INPUT(0x8), MOUSE_INPUT(0x10), EXTENDED_FLAGS(0x80)
        $newMode = $newMode -bor 0x0008 -bor 0x0010 -bor 0x0080
        [void][TM]::SetConsoleMode($hIn, $newMode)
    }
} catch {}

Add-Type @"
using System;
using System.Runtime.InteropServices;
public static class ConsoleMouse {
    [StructLayout(LayoutKind.Sequential)] public struct COORD { public short X; public short Y; }

    [StructLayout(LayoutKind.Sequential)]
    public struct MOUSE_EVENT_RECORD {
        public COORD dwMousePosition;
        public uint dwButtonState;
        public uint dwControlKeyState;
        public uint dwEventFlags;
    }

    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    public struct KEY_EVENT_RECORD {
        public int bKeyDown;
        public ushort wRepeatCount;
        public ushort wVirtualKeyCode;
        public ushort wVirtualScanCode;
        public ushort UnicodeChar;
        public uint dwControlKeyState;
    }

    [StructLayout(LayoutKind.Explicit, CharSet = CharSet.Unicode)]
    public struct INPUT_RECORD {
        [FieldOffset(0)] public short EventType;
        [FieldOffset(4)] public KEY_EVENT_RECORD KeyEvent;
        [FieldOffset(4)] public MOUSE_EVENT_RECORD MouseEvent;
    }

    [DllImport("kernel32.dll", CharSet = CharSet.Unicode)]
    public static extern bool ReadConsoleInput(IntPtr hConsoleInput, [Out] INPUT_RECORD[] lpBuffer, uint nLength, out uint lpNumberOfEventsRead);
    [DllImport("kernel32.dll")]
    public static extern bool GetNumberOfConsoleInputEvents(IntPtr hConsoleInput, out uint lpcNumberOfEvents);
    [DllImport("kernel32.dll")] public static extern IntPtr GetStdHandle(int n);

    // returns [x, y, leftDown(0/1), quit(0/1), sawMouse(0/1)]
    public static int[] Poll(int lastX, int lastY, int lastLeft) {
        IntPtr hIn = GetStdHandle(-10);
        uint n = 0;
        if (!GetNumberOfConsoleInputEvents(hIn, out n) || n == 0) {
            return new int[] { lastX, lastY, lastLeft, 0, 0 };
        }
        INPUT_RECORD[] buf = new INPUT_RECORD[n];
        uint read = 0;
        if (!ReadConsoleInput(hIn, buf, n, out read)) {
            return new int[] { lastX, lastY, lastLeft, 0, 0 };
        }
        int x = lastX; int y = lastY; int left = lastLeft; int quit = 0; int sawMouse = 0;
        for (uint i = 0; i < read; i++) {
            if (buf[i].EventType == 0x0002) { // MOUSE_EVENT
                x = buf[i].MouseEvent.dwMousePosition.X;
                y = buf[i].MouseEvent.dwMousePosition.Y;
                left = ((buf[i].MouseEvent.dwButtonState & 0x01) != 0) ? 1 : 0;
                sawMouse = 1;
            } else if (buf[i].EventType == 0x0001) { // KEY_EVENT
                if (buf[i].KeyEvent.bKeyDown != 0) {
                    ushort vk = buf[i].KeyEvent.wVirtualKeyCode;
                    if (vk == 0x51 || vk == 0x1B) quit = 1; // Q or Esc
                }
            }
        }
        return new int[] { x, y, left, quit, sawMouse };
    }
}
"@

Add-Type @"
using System;
using System.IO;
public static class ToneSynth {
    public static MemoryStream MakeWav(double freq, int sampleRate, double durationSec) {
        int sampleCount = (int)(sampleRate * durationSec);
        int dataSize = sampleCount * 2;
        var ms = new MemoryStream(44 + dataSize);
        var bw = new BinaryWriter(ms);
        bw.Write(new char[] {'R','I','F','F'});
        bw.Write(36 + dataSize);
        bw.Write(new char[] {'W','A','V','E'});
        bw.Write(new char[] {'f','m','t',' '});
        bw.Write(16);
        bw.Write((short)1);
        bw.Write((short)1);
        bw.Write(sampleRate);
        bw.Write(sampleRate * 2);
        bw.Write((short)2);
        bw.Write((short)16);
        bw.Write(new char[] {'d','a','t','a'});
        bw.Write(dataSize);

        double amp = 0.30;
        double twoPi = 2.0 * Math.PI;
        double inc = twoPi * freq / sampleRate;
        int attack = 120; // samples

        for (int i = 0; i < sampleCount; i++) {
            double t = (double)i / sampleRate;
            // clear pitch with gentle harmonics
            double s = 1.0 * Math.Sin(inc * i);
            s += 0.10 * Math.Sin(2 * inc * i);
            s += 0.03 * Math.Sin(3 * inc * i);
            s = s / 1.13;

            // envelope: quick attack, long sustain/decay (major sustain)
            double env = 1.0;
            if (i < attack) {
                env = i / (double)attack;
            } else {
                // slow exponential decay over full duration
                double dt = (double)(i - attack) / (sampleCount - attack);
                env = Math.Pow(1.0 - dt, 1.6); // long ring-out
            }
            // keep a minimum sustain level for most of the note, then fade
            // blend: mostly sustained then decays
            double sustain = Math.Exp(-1.2 * t); // slow decay
            env = 0.25 * env + 0.75 * sustain;
            if (env > 1.0) env = 1.0;
            if (env < 0.0) env = 0.0;

            double val = s * amp * env;
            if (val > 1.0) val = 1.0;
            if (val < -1.0) val = -1.0;
            bw.Write((short)(val * 32767));
        }
        bw.Flush();
        ms.Position = 0;
        return ms;
    }
}
"@

# --- Two C major scales: Do Re Mi Fa Sol La Ti Do | Do Re Mi Fa Sol La Ti Do ---
$scale = @(
    @{ Name='C4'; Midi=60; Sol='Do'  }
    @{ Name='D4'; Midi=62; Sol='Re'  }
    @{ Name='E4'; Midi=64; Sol='Mi'  }
    @{ Name='F4'; Midi=65; Sol='Fa'  }
    @{ Name='G4'; Midi=67; Sol='Sol' }
    @{ Name='A4'; Midi=69; Sol='La'  }
    @{ Name='B4'; Midi=71; Sol='Ti'  }
    @{ Name='C5'; Midi=72; Sol='Do'  }
    @{ Name='D5'; Midi=74; Sol='Re'  }
    @{ Name='E5'; Midi=76; Sol='Mi'  }
    @{ Name='F5'; Midi=77; Sol='Fa'  }
    @{ Name='G5'; Midi=79; Sol='Sol' }
    @{ Name='A5'; Midi=81; Sol='La'  }
    @{ Name='B5'; Midi=83; Sol='Ti'  }
    @{ Name='C6'; Midi=84; Sol='Do'  }
)

$notes = @()
for ($i = 0; $i -lt $scale.Count; $i++) {
    $midi = $scale[$i].Midi
    $freq = 440.0 * [math]::Pow(2, ($midi - 69) / 12.0)
    $notes += @{ Index=$i; Name=$scale[$i].Name; Midi=$midi; Freq=$freq; Sol=$scale[$i].Sol }
}
$noteCount = $notes.Count

# Black keys (chromatic sharps) - playable, without changing white-key UI layout
$blackScale = @(
    @{ Name='C#4'; Midi=61; Sol='Di'  }
    @{ Name='D#4'; Midi=63; Sol='Ri'  }
    @{ Name='F#4'; Midi=66; Sol='Fi'  }
    @{ Name='G#4'; Midi=68; Sol='Si'  }
    @{ Name='A#4'; Midi=70; Sol='Li'  }
    @{ Name='C#5'; Midi=73; Sol='Di'  }
    @{ Name='D#5'; Midi=75; Sol='Ri'  }
    @{ Name='F#5'; Midi=78; Sol='Fi'  }
    @{ Name='G#5'; Midi=80; Sol='Si'  }
    @{ Name='A#5'; Midi=82; Sol='Li'  }
)
$blackNotes = @()
for ($i = 0; $i -lt $blackScale.Count; $i++) {
    $midi = $blackScale[$i].Midi
    $freq = 440.0 * [math]::Pow(2, ($midi - 69) / 12.0)
    $blackNotes += @{ Index=$i; Name=$blackScale[$i].Name; Midi=$midi; Freq=$freq; Sol=$blackScale[$i].Sol }
}
$blackCount = $blackNotes.Count

# For each white key slot: index into $blackNotes, or -1 if none
$blackAfterIndex = @(-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1)
# C4->C#4, D4->D#4, F4->F#4, G4->G#4, A4->A#4, C5->C#5, D5->D#5, F5->F#5, G5->G#5, A5->A#5
$blackAfterIndex[0] = 0
$blackAfterIndex[1] = 1
$blackAfterIndex[3] = 2
$blackAfterIndex[4] = 3
$blackAfterIndex[5] = 4
$blackAfterIndex[7] = 5
$blackAfterIndex[8] = 6
$blackAfterIndex[10] = 7
$blackAfterIndex[11] = 8
$blackAfterIndex[12] = 9

# Pre-generate WAVs (long sustain)
$sampleRate = 44100
$durationSec = 5.0
$streams = @{}
for ($i = 0; $i -lt $noteCount; $i++) {
    $streams[$i] = [ToneSynth]::MakeWav([double]$notes[$i].Freq, $sampleRate, $durationSec)
}
$blackStreams = @{}
for ($i = 0; $i -lt $blackCount; $i++) {
    $blackStreams[$i] = [ToneSynth]::MakeWav([double]$blackNotes[$i].Freq, $sampleRate, $durationSec)
}

$player = New-Object System.Media.SoundPlayer
$script:currentNote = -1
$script:currentIsBlack = $false
$script:lastPlayTime = [DateTime]::MinValue

function Play-Note([int]$idx, [bool]$isBlack) {
    if ($idx -lt 0) { return }
    $script:currentNote = $idx
    $script:currentIsBlack = $isBlack
    if ($isBlack) { $s = $blackStreams[$idx] } else { $s = $streams[$idx] }
    $s.Position = 0
    $player.Stream = $s
    $player.Play() # play once (long decaying note) = sustain after click
    $script:lastPlayTime = [DateTime]::UtcNow
}

function Is-Down($vk) { return (([TM]::GetAsyncKeyState([int]$vk) -band 0x8000) -ne 0) }

# --- Accurate mouse-to-key mapping relative to console window ---
# Drawn layout constants (must match Render)
$script:INDENT = 3
$script:KEYW = 8  # visible width per key in chars

function Get-KeyWidthChars() {
    # Fit keys to window width for accurate mapping
    $winChars = 120
    try { $winChars = $Host.UI.RawUI.WindowSize.Width } catch {}
    $available = $winChars - $script:INDENT - 2
    # each slot is (kw + 1) chars
    $kw = [int][math]::Floor(($available / $noteCount) - 1)
    if ($kw -lt 5) { $kw = 5 }
    if ($kw -gt 9) { $kw = 9 }
    return $kw
}

# Keyboard layout rows (0-based from Console.SetCursorPosition(0,0))
# Header: blank, title, subtitle, blank, now-playing, blank = 6 lines
$script:KBD_TOP = 6
$script:KBD_BLACK_ROW_START = 7   # top frame is 6, black key rows 7..10
$script:KBD_BLACK_ROW_END = 10
$script:KBD_WHITE_ROW_END = 14    # bottom frame is 15

# Pure mapping: console character column -> white note index (or -1 if outside keys).
# Exact boundary testable function.
function Get-NoteFromConsoleCol([int]$col, [int]$kw) {
    $slotW = $kw + 1
    $startCol = $script:INDENT
    $totalW = $noteCount * $slotW
    $offset = $col - $startCol
    if ($offset -lt 0) { return -1 }
    if ($offset -ge $totalW) { return -1 }
    $note = [int][math]::Floor($offset / $slotW)
    if ($note -lt 0) { return -1 }
    if ($note -ge $noteCount) { return -1 }
    return $note
}

# Returns the exact column range [startCol, endColExclusive) for a white key slot.
function Get-NoteColumnRange([int]$noteIndex, [int]$kw) {
    $slotW = $kw + 1
    $start = $script:INDENT + ($noteIndex * $slotW)
    return @{ Start = $start; End = ($start + $slotW); SlotW = $slotW }
}

# Returns black note index (0-based in $blackNotes) if col/row is on a black key, else -1.
function Get-BlackNoteFromCell([int]$col, [int]$row, [int]$kw) {
    if ($row -lt $script:KBD_BLACK_ROW_START -or $row -gt $script:KBD_BLACK_ROW_END) { return -1 }
    $slotW = $kw + 1
    $blkW = [Math]::Max(2, [int][math]::Floor($kw * 0.45))
    $whiteTop = $kw - $blkW
    $offset = $col - $script:INDENT
    if ($offset -lt 0) { return -1 }
    $slot = [int][math]::Floor($offset / $slotW)
    if ($slot -lt 0 -or $slot -ge $noteCount) { return -1 }
    $bIndex = $blackAfterIndex[$slot]
    if ($bIndex -lt 0) { return -1 }
    $colInSlot = $offset - ($slot * $slotW)
    # black key occupies right side of slot: [whiteTop, whiteTop+blkW)
    if ($colInSlot -ge $whiteTop -and $colInSlot -lt ($whiteTop + $blkW)) {
        return $bIndex
    }
    return -1
}

# --- Render ---
function Render($hoverIdx, $hoverBlackIdx, $playingIdx, $playingIsBlack) {
    $esc = [char]27
    $sb = [System.Text.StringBuilder]::new()
    try { [Console]::SetCursorPosition(0,0) } catch { [void]$sb.Append("$esc[H") }

    $WBG = "$esc[107m$esc[30m"  # white key
    $BBG = "$esc[40m$esc[97m"   # black key
    $ABG = "$esc[42m$esc[30m"   # active key: green
    $HBG = "$esc[103m$esc[30m"  # hover key: yellow
    $RST = "$esc[0m"

    $kw = Get-KeyWidthChars

    [void]$sb.AppendLine("")
    [void]$sb.AppendLine("   TRACKPAD PIANO  -  C MAJOR (2 scales)   Do Re Mi Fa Sol La Ti Do Re Mi Fa Sol La Ti Do          $RST")
    [void]$sb.AppendLine("   Move cursor over a key and LEFT CLICK to play.  Q/Esc = quit.                                   $RST")
    [void]$sb.AppendLine("")

    if ($playingIdx -ge 0 -and $playingIsBlack) {
        $pname = $blackNotes[$playingIdx].Name
        $psol  = $blackNotes[$playingIdx].Sol
        $pfreq = "$([int]$blackNotes[$playingIdx].Freq) Hz"
        $status = "PLAYING"
    } elseif ($playingIdx -ge 0) {
        $pname = $notes[$playingIdx].Name
        $psol  = $notes[$playingIdx].Sol
        $pfreq = "$([int]$notes[$playingIdx].Freq) Hz"
        $status = "PLAYING"
    } else {
        $pname = "---"; $psol = "---"; $pfreq = ""; $status = "(click a key)"
    }
    [void]$sb.AppendLine(("   NOW PLAYING:  {0,-5} {1,-4} {2,-10}  {3,-20}                                       $RST" -f $pname, $psol, $pfreq, $status))
    [void]$sb.AppendLine("")

    # Black keys after: Do(0),Re(1),Fa(3),Sol(4),La(5),Do(7),Re(8),Fa(10),Sol(11),La(12)
    $hasBlackAfter = @( $true, $true, $false, $true, $true, $true, $false, $true, $true, $false, $true, $true, $true, $false, $false )

    $blkW = [Math]::Max(2, [int][math]::Floor($kw * 0.45))
    $whiteTop = $kw - $blkW

    # Top frame
    $top = (" " * $script:INDENT) + "+"
    for ($i = 0; $i -lt $noteCount; $i++) { $top += ("-" * $kw) + "+" }
    [void]$sb.AppendLine($top + $RST)

    # Rows 1-4: upper part with black keys
    for ($row = 1; $row -le 4; $row++) {
        $line = (" " * $script:INDENT) + "|"
        for ($i = 0; $i -lt $noteCount; $i++) {
            $isActiveWhite = ($playingIdx -eq $i -and -not $playingIsBlack)
            $isHoverWhite = ($hoverIdx -eq $i -and $hoverBlackIdx -lt 0)
            $bg = if ($isActiveWhite) { $ABG } elseif ($isHoverWhite) { $HBG } else { $WBG }
            $bIndex = $blackAfterIndex[$i]
            if ($bIndex -ge 0) {
                $isActiveBlack = ($playingIsBlack -and $playingIdx -eq $bIndex)
                $isHoverBlack = ($hoverBlackIdx -eq $bIndex)
                $bbg = if ($isActiveBlack) { $ABG } elseif ($isHoverBlack) { $HBG } else { $BBG }
                $line += $bg + (" " * $whiteTop) + $RST
                $line += $bbg + (" " * $blkW) + $RST
            } else {
                $line += $bg + (" " * $kw) + $RST
            }
            $line += "|"
        }
        [void]$sb.AppendLine($line + $RST)
    }

    # Row 5: transition below black keys
    $line = (" " * $script:INDENT) + "|"
    for ($i = 0; $i -lt $noteCount; $i++) {
        $isActiveWhite = ($playingIdx -eq $i -and -not $playingIsBlack)
        $isHoverWhite = ($hoverIdx -eq $i -and $hoverBlackIdx -lt 0)
        $bg = if ($isActiveWhite) { $ABG } elseif ($isHoverWhite) { $HBG } else { $WBG }
        $bIndex = $blackAfterIndex[$i]
        if ($bIndex -ge 0) {
            $line += $bg + (" " * $whiteTop) + $RST
            $line += $bg + (" " * $blkW) + $RST
        } else {
            $line += $bg + (" " * $kw) + $RST
        }
        $line += "|"
    }
    [void]$sb.AppendLine($line + $RST)

    # Rows 6-8: lower white key area
    for ($row = 6; $row -le 8; $row++) {
        $line = (" " * $script:INDENT) + "|"
        for ($i = 0; $i -lt $noteCount; $i++) {
            $isActiveWhite = ($playingIdx -eq $i -and -not $playingIsBlack)
            $isHoverWhite = ($hoverIdx -eq $i -and $hoverBlackIdx -lt 0)
            $bg = if ($isActiveWhite) { $ABG } elseif ($isHoverWhite) { $HBG } else { $WBG }
            $content = " " * $kw
            if ($row -eq 7) {
                $label = $notes[$i].Sol
                $padL = [int][math]::Floor(($kw - $label.Length) / 2)
                $padR = $kw - $label.Length - $padL
                if ($padR -lt 0) { $padR = 0 }
                $content = (' ' * $padL) + $label + (' ' * $padR)
                if ($content.Length -gt $kw) { $content = $content.Substring(0, $kw) }
                if ($content.Length -lt $kw) { $content = $content + (' ' * ($kw - $content.Length)) }
            } elseif ($row -eq 8) {
                $label = $notes[$i].Name
                $padL = [int][math]::Floor(($kw - $label.Length) / 2)
                $padR = $kw - $label.Length - $padL
                if ($padR -lt 0) { $padR = 0 }
                $content = (' ' * $padL) + $label + (' ' * $padR)
                if ($content.Length -gt $kw) { $content = $content.Substring(0, $kw) }
                if ($content.Length -lt $kw) { $content = $content + (' ' * ($kw - $content.Length)) }
            }
            $line += $bg + $content + $RST
            $line += "|"
        }
        [void]$sb.AppendLine($line + $RST)
    }

    # Bottom frame
    $bottom = (" " * $script:INDENT) + "+"
    for ($i = 0; $i -lt $noteCount; $i++) { $bottom += ("-" * $kw) + "+" }
    [void]$sb.AppendLine($bottom + $RST)

    # Pointer row showing hover position
    $ptr = (" " * $script:INDENT) + " "
    for ($i = 0; $i -lt $noteCount; $i++) {
        $cell = " " * $kw
        if ($i -eq $hoverIdx -and $hoverBlackIdx -lt 0) {
            $label = "^^"
            $padL = [int][math]::Floor(($kw - $label.Length) / 2)
            $padR = $kw - $label.Length - $padL
            $cell = (' ' * $padL) + $label + (' ' * $padR)
        }
        $ptr += $cell + " "
    }
    [void]$sb.AppendLine($ptr + $RST)
    [void]$sb.AppendLine("")
    if ($hoverBlackIdx -ge 0) {
        $hname = $blackNotes[$hoverBlackIdx].Name
        $hsol  = $blackNotes[$hoverBlackIdx].Sol
    } else {
        $hname = $notes[$hoverIdx].Name
        $hsol  = $notes[$hoverIdx].Sol
    }
    [void]$sb.AppendLine(("   Hover key: {0,-5} ({1})  (yellow = cursor is over key, green = playing)                  $RST" -f $hname, $hsol))
    [void]$sb.AppendLine("   Black keys are playable too (click the black rectangles).                                  $RST")

    Write-Host $sb.ToString() -NoNewline
}

# --- Main ---
try {
    try { [Console]::CursorVisible = $false } catch {}
    try { [Console]::TreatControlCAsInput = $true } catch {}
    try {
        $raw = $Host.UI.RawUI
        $buf = $raw.BufferSize
        if ($buf.Width -lt 140) { $buf.Width = 140; $raw.BufferSize = $buf }
    } catch {}
    try { Clear-Host } catch {}

    $lastLeft = $false
    $lastHoverKey = ""
    $mouseCol = -1
    $mouseRow = -1
    $hoverWhite = 0
    $hoverBlack = -1
    $hoverIsBlack = $false

    while ($true) {
        # Read console mouse/key events (cell-accurate)
        $kw = Get-KeyWidthChars
        $polled = [ConsoleMouse]::Poll($mouseCol, $mouseRow, $(if($lastLeft){1}else{0}))
        $mouseCol = [int]$polled[0]
        $mouseRow = [int]$polled[1]
        $leftNow = ([int]$polled[2] -eq 1)
        $quit = ([int]$polled[3] -eq 1)

        # Also support quit via global key state as fallback
        if ($quit -or (Is-Down 0x51) -or (Is-Down 0x1B)) { break }

        # Prefer black key when cursor is on a black key rectangle, else white key by column.
        $mappedBlack = Get-BlackNoteFromCell -col $mouseCol -row $mouseRow -kw $kw
        $mappedWhite = Get-NoteFromConsoleCol -col $mouseCol -kw $kw
        if ($mappedBlack -ge 0) {
            $hoverBlack = $mappedBlack
            $hoverIsBlack = $true
            $hoverKey = "b:$mappedBlack"
        } elseif ($mappedWhite -ge 0) {
            $hoverWhite = $mappedWhite
            $hoverIsBlack = $false
            $hoverKey = "w:$mappedWhite"
        } else {
            $hoverKey = $lastHoverKey
        }

        # Click to play (on press). Slide while held triggers new notes.
        if ($leftNow -and -not $lastLeft -and $hoverKey -ne "") {
            if ($hoverIsBlack -and $hoverBlack -ge 0) { Play-Note $hoverBlack $true }
            elseif (-not $hoverIsBlack -and $hoverWhite -ge 0) { Play-Note $hoverWhite $false }
        }
        if ($leftNow -and $lastLeft -and $hoverKey -ne $lastHoverKey -and $hoverKey -ne "") {
            if ($hoverIsBlack -and $hoverBlack -ge 0) { Play-Note $hoverBlack $true }
            elseif (-not $hoverIsBlack -and $hoverWhite -ge 0) { Play-Note $hoverWhite $false }
        }

        Render -hoverIdx $hoverWhite -hoverBlackIdx $(if($hoverIsBlack){$hoverBlack}else{-1}) -playingIdx $script:currentNote -playingIsBlack $script:currentIsBlack

        $lastLeft = $leftNow
        $lastHoverKey = $hoverKey
        Start-Sleep -Milliseconds 16
    }
}
finally {
    try { $player.Stop() } catch {}
    try { $player.Dispose() } catch {}
    foreach ($k in @($streams.Keys)) { try { $streams[$k].Dispose() } catch {} }
    try { [Console]::CursorVisible = $true } catch {}
    try { [Console]::TreatControlCAsInput = $false } catch {}
    try { $hIn = [TM]::GetStdHandle(-10); [void][TM]::FlushConsoleInputBuffer($hIn) } catch {}
    try { Clear-Host } catch {}
    Write-Host "Trackpad Piano exited."
}

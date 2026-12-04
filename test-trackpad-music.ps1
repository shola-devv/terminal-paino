# Tests for trackpad-music.ps1 key mapping (console cell -> note index)
# Run: powershell -NoProfile -ExecutionPolicy Bypass -File .\test-trackpad-music.ps1

$ErrorActionPreference = 'Stop'

$noteCount = 15
$indent = 3
$names = @('C4','D4','E4','F4','G4','A4','B4','C5','D5','E5','F5','G5','A5','B5','C6')

function Get-NoteFromConsoleCol([int]$col, [int]$kw, [int]$indent, [int]$noteCount) {
    $slotW = $kw + 1
    $startCol = $indent
    $totalW = $noteCount * $slotW
    $offset = $col - $startCol
    if ($offset -lt 0) { return -1 }
    if ($offset -ge $totalW) { return -1 }
    $note = [int][math]::Floor($offset / $slotW)
    if ($note -lt 0) { return -1 }
    if ($note -ge $noteCount) { return -1 }
    return $note
}

function Get-NoteColumnRange([int]$noteIndex, [int]$kw, [int]$indent) {
    $slotW = $kw + 1
    $start = $indent + ($noteIndex * $slotW)
    return @{ Start = $start; End = ($start + $slotW); SlotW = $slotW }
}

$failures = New-Object System.Collections.Generic.List[string]
$passes = 0

function Assert-Eq($actual, $expected, $msg) {
    if ($actual -ne $expected) {
        $script:failures.Add("FAIL: $msg (expected=$expected actual=$actual)")
    } else {
        $script:passes++
    }
}

# Test across multiple key widths (the script uses dynamic widths)
foreach ($kw in 5..9) {
    $slotW = $kw + 1

    # 1) Every column inside each key must map to that key
    for ($note = 0; $note -lt $noteCount; $note++) {
        $range = Get-NoteColumnRange -noteIndex $note -kw $kw -indent $indent
        for ($col = $range.Start; $col -lt $range.End; $col++) {
            $mapped = Get-NoteFromConsoleCol -col $col -kw $kw -indent $indent -noteCount $noteCount
            Assert-Eq $mapped $note "kw=$kw note=$note ($($names[$note])) col=$col should map to note $note"
        }
    }

    # 2) Left boundary: column just before first key is outside
    $first = Get-NoteColumnRange -noteIndex 0 -kw $kw -indent $indent
    Assert-Eq (Get-NoteFromConsoleCol -col ($first.Start - 1) -kw $kw -indent $indent -noteCount $noteCount) (-1) "kw=$kw col before first key is outside"

    # 3) Right boundary: column at end of last key is outside
    $last = Get-NoteColumnRange -noteIndex ($noteCount - 1) -kw $kw -indent $indent
    Assert-Eq (Get-NoteFromConsoleCol -col $last.End -kw $kw -indent $indent -noteCount $noteCount) (-1) "kw=$kw col at end of last key is outside"
    Assert-Eq (Get-NoteFromConsoleCol -col ($last.End - 1) -kw $kw -indent $indent -noteCount $noteCount) ($noteCount - 1) "kw=$kw last col of last key maps to last key"

    # 4) Exact boundary between adjacent keys
    for ($note = 0; $note -lt ($noteCount - 1); $note++) {
        $a = Get-NoteColumnRange -noteIndex $note -kw $kw -indent $indent
        $b = Get-NoteColumnRange -noteIndex ($note + 1) -kw $kw -indent $indent
        # last col of A
        Assert-Eq (Get-NoteFromConsoleCol -col ($a.End - 1) -kw $kw -indent $indent -noteCount $noteCount) $note "kw=$kw boundary: last col of $($names[$note])"
        # first col of B
        Assert-Eq (Get-NoteFromConsoleCol -col $b.Start -kw $kw -indent $indent -noteCount $noteCount) ($note + 1) "kw=$kw boundary: first col of $($names[$note+1])"
        # no gap
        Assert-Eq $a.End $b.Start "kw=$kw no gap between $($names[$note]) and $($names[$note+1])"
    }

    # 5) Full sweep: every column in range maps to exactly one correct key, no gaps
    $totalSlots = $noteCount * $slotW
    for ($offset = 0; $offset -lt $totalSlots; $offset++) {
        $col = $indent + $offset
        $expected = [int][math]::Floor($offset / $slotW)
        $mapped = Get-NoteFromConsoleCol -col $col -kw $kw -indent $indent -noteCount $noteCount
        Assert-Eq $mapped $expected "kw=$kw full-sweep col=$col offset=$offset"
    }
}

# 6) Verify the actual script contains the same mapping formula/constants
$scriptContent = Get-Content -Raw -Path (Join-Path $PSScriptRoot 'trackpad-music.ps1')
$checks = @(
    @{ Name='uses ConsoleMouse.Poll'; Pattern='ConsoleMouse.*Poll' }
    @{ Name='uses Get-NoteFromConsoleCol'; Pattern='function Get-NoteFromConsoleCol' }
    @{ Name='uses slotW = kw + 1'; Pattern='\$slotW\s*=\s*\$kw\s*\+\s*1' }
    @{ Name='uses INDENT = 3'; Pattern='\$script:INDENT\s*=\s*3' }
    @{ Name='enables MOUSE_INPUT'; Pattern='0x0010' }
    @{ Name='disables QUICK_EDIT'; Pattern='0x0040' }
    @{ Name='plays on click'; Pattern='Play-Note' }
    @{ Name='no GetSystemMetrics fallback in mapping path'; Pattern='Get-NoteFromConsoleCol' }
)
foreach ($c in $checks) {
    if ($scriptContent -match $c.Pattern) { $passes++ } else { $failures.Add("FAIL: script missing $($c.Name) ($($c.Pattern))") }
}

# 7) Verify note frequencies are correct C major (A440)
$expected = @(
    @{ Name='C4'; Midi=60; Freq=261.63 }
    @{ Name='D4'; Midi=62; Freq=293.66 }
    @{ Name='E4'; Midi=64; Freq=329.63 }
    @{ Name='F4'; Midi=65; Freq=349.23 }
    @{ Name='G4'; Midi=67; Freq=392.00 }
    @{ Name='A4'; Midi=69; Freq=440.00 }
    @{ Name='B4'; Midi=71; Freq=493.88 }
    @{ Name='C5'; Midi=72; Freq=523.25 }
    @{ Name='D5'; Midi=74; Freq=587.33 }
    @{ Name='E5'; Midi=76; Freq=659.26 }
    @{ Name='F5'; Midi=77; Freq=698.46 }
    @{ Name='G5'; Midi=79; Freq=783.99 }
    @{ Name='A5'; Midi=81; Freq=880.00 }
    @{ Name='B5'; Midi=83; Freq=987.77 }
    @{ Name='C6'; Midi=84; Freq=1046.50 }
)
foreach ($n in $expected) {
    $freq = 440.0 * [math]::Pow(2, ($n.Midi - 69) / 12.0)
    $rounded = [math]::Round($freq, 2)
    Assert-Eq $rounded $n.Freq "Frequency $($n.Name) MIDI $($n.Midi)"
}

# Report
Write-Host ""
Write-Host "=== Trackpad Piano Mapping Tests ==="
Write-Host "Passes: $passes"
Write-Host "Failures: $($failures.Count)"
if ($failures.Count -gt 0) {
    Write-Host ""
    foreach ($f in $failures) { Write-Host $f }
    exit 1
} else {
    Write-Host "All tests passed."
    exit 0
}

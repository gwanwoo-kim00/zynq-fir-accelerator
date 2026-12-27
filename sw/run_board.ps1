# Opens the CH340 serial port, starts the board and shows what the ARM prints.
param([string]$Xsdb)
$kit = Split-Path -Parent $MyInvocation.MyCommand.Path
$log = Join-Path $kit "result.txt"

$dev = Get-CimInstance Win32_PnPEntity | Where-Object { $_.Name -match 'CH340.*\(COM(\d+)\)' } | Select-Object -First 1
if (-not $dev) {
    Write-Host "STOP: CH340 not found. Check the J2 cable and the CH340 driver."
    exit 1
}
$null = $dev.Name -match '\((COM\d+)\)'
$com = $Matches[1]
Write-Host "Serial port: $com"

$port = New-Object System.IO.Ports.SerialPort $com, 115200, None, 8, one
try { $port.Open() } catch {
    Write-Host "STOP: $com cannot be opened. Close Tera Term, PuTTY or the Vitis serial monitor."
    exit 1
}
$port.DiscardInBuffer()

try {
    & $Xsdb (Join-Path $kit "run_board.tcl")
    $text = ""
    $end = (Get-Date).AddSeconds(30)
    while ((Get-Date) -lt $end -and $text -notmatch '==== done ====') {
        $part = $port.ReadExisting()
        if ($part) { $text += $part; Write-Host -NoNewline $part }
        Start-Sleep -Milliseconds 100
    }
} finally { $port.Close() }

Set-Content -Path $log -Value $text
if ($text -match '==== done ====') { Write-Host "`nSaved: $log" }
elseif ($text) { Write-Host "`nSTOP: the program did not finish. Send this window." }
else { Write-Host "`nSTOP: nothing was received from the board. Send this window." }

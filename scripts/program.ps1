# program.ps1 - program the HaHa 3X board (MAX 10 10M50SAE144C8G) over JTAG with a .sof.
#
# Usage (from the project root, e.g. in the VS Code terminal):
#   powershell -ExecutionPolicy Bypass -File scripts\program.ps1 wm     (watermarked design, top_wm)
#   powershell -ExecutionPolicy Bypass -File scripts\program.ps1 orig   (original design,    top_orig)
#
# Only the volatile .sof is loaded into the FPGA (SRAM). Nothing is written to the internal
# flash (.pof), so the design is gone after power-off: just run this script again.
param(
    [Parameter(Position = 0)]
    [ValidateSet("wm", "orig", "stp")]
    [string]$Design = "wm"
)
. "$PSScriptRoot\env.ps1"

# 1) Which .sof?  wm -> quartus\top_wm\output_files\top_wm.sof, orig -> top_orig,
#    stp -> top_wm_stp (top_wm + Signal Tap logic analyzer)
$build = if ($Design -eq "stp") { "top_wm_stp" } else { "top_$Design" }
$sof   = Join-Path $PROJ_ROOT "quartus\$build\output_files\$build.sof"
if (-not (Test-Path $sof)) {
    Write-Host "ERROR: $sof not found. Build it first:  scripts\build.ps1 $build" -ForegroundColor Red
    exit 1
}
Write-Host "Design : $build"
Write-Host "File   : $sof"

# 2) Find the programming cable. "quartus_pgm -l" prints lines like
#    "1) FTDI USB Blaster v1.0 x64 [FTUSB-0]"; take the first one that looks like a Blaster.
$cables = & $QUARTUS_PGM -l 2>$null | ForEach-Object {
    if ($_ -match '^\s*\d+\)\s+(.+?)\s*$') { $Matches[1] }
}
$cable = $cables | Where-Object { $_ -match 'Blaster' } | Select-Object -First 1
if (-not $cable) { $cable = $cables | Select-Object -First 1 }
if (-not $cable) {
    Write-Host "ERROR: no JTAG cable found. Check the USB cable and that the board is powered." -ForegroundColor Red
    exit 1
}
Write-Host "Cable  : $cable"

# 3) Check that the FPGA answers on the JTAG chain (expect a 10M50SA device)
$chain = & "$QUARTUS_BIN\jtagconfig.exe" 2>$null
$chain | ForEach-Object { Write-Host "         $_" }
if (-not ($chain -match '10M50')) {
    Write-Host "ERROR: the cable is there but no 10M50 device answers on JTAG." -ForegroundColor Red
    Write-Host "       Check the board power (power switch / LED), re-plug the USB cable, then retry." -ForegroundColor Red
    exit 1
}

# 4) Program: p = program, JTAG mode, .sof only
& $QUARTUS_PGM -c "$cable" -m JTAG -o "p;$sof"
if ($LASTEXITCODE -eq 0) {
    Write-Host "SUCCESS: $build is running on the board." -ForegroundColor Green
} else {
    Write-Host "FAILED (quartus_pgm exit code $LASTEXITCODE). See the messages above." -ForegroundColor Red
    exit $LASTEXITCODE
}

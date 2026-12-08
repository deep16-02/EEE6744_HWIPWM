# signaltap_capture.ps1 - capture the watermark trigger + dump with Signal Tap and decode it.
# Usage:  powershell -ExecutionPolicy Bypass -File scripts\signaltap_capture.ps1
# Before: signaltap\stp1.stp exists, top_wm_stp is compiled (scripts\build.ps1 top_wm_stp)
#         and programmed (scripts\program.ps1 stp). Close the Signal Tap GUI (it holds the cable).
. "$PSScriptRoot\env.ps1"
Push-Location $PROJ_ROOT
try {
    & "$QUARTUS_BIN\quartus_stp.exe" -t scripts/signaltap_capture.tcl 2>&1 |
        Where-Object { "$_" -notmatch 'TBBmalloc' } | ForEach-Object { "$_" }
    if (Test-Path "$PROJ_ROOT\results\signaltap_capture.vcd") {
        Write-Host "`n--- Decoding the hardware capture ---"
        & $PYTHON "$PROJ_ROOT\scripts\decode_stp.py" "$PROJ_ROOT\results\signaltap_capture.vcd"
    }
}
finally { Pop-Location }

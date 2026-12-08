# signaltap_capture.tcl - run one Signal Tap capture from the command line and export it.
# Run with:  quartus_stp -t scripts/signaltap_capture.tcl     (see scripts\signaltap_capture.ps1)
# Needs: signaltap/stp1.stp (made in the GUI) and the board programmed with top_wm_stp.sof.
# Writes results/signaltap_capture.vcd and .csv.

set root [file normalize [file join [file dirname [info script]] ..]]
set stp  "$root/signaltap/stp1.stp"	;# made in the Signal Tap GUI

# Signal set and trigger names as the GUI saved them in the .stp
set fh [open $stp r]; set xml [read $fh]; close $fh
regexp {<signal_set[^>]*\sname="([^"]+)"} $xml -> sigset
regexp {<trigger[^>]*\sname="([^"]+)"} $xml -> trig

# JTAG cable and the FPGA on it
set hw  [lindex [get_hardware_names] 0]
set dev [lindex [get_device_names -hardware_name $hw] 0]
puts "Hardware   : $hw"
puts "Device     : $dev"
puts "Signal set : $sigset"
puts "Trigger    : $trig"

open_session -name $stp
puts ""
puts ">>> Waiting for the trigger (state = A). Do the trigger on the board NOW:"
puts ">>>   T0 + BTN1 -> A,  T1 + BTN1 -> d,  T2 + BTN1 -> 9,  T3 + BTN1 -> F, then wait."
puts ">>> (gives up after 10 minutes)"
if {[catch {run -instance auto_signaltap_0 -signal_set $sigset -trigger $trig \
        -hardware_name $hw -device_name $dev -data_log log_capture -timeout 600} err]} {
    puts "CAPTURE FAILED: $err"
    close_session
    exit 1
}
export_data_log -instance auto_signaltap_0 -signal_set $sigset -trigger $trig -data_log log_capture \
    -filename "$root/results/signaltap_capture.vcd" -format vcd
export_data_log -instance auto_signaltap_0 -signal_set $sigset -trigger $trig -data_log log_capture \
    -filename "$root/results/signaltap_capture.csv" -format csv
close_session
puts "CAPTURE DONE: results/signaltap_capture.vcd and .csv written"

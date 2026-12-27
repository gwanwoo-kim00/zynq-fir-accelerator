# Puts the circuit and the ARM program on the board (JTAG). Started by run_board.ps1
set out [file join [file dirname [file normalize [info script]]] out]
connect
after 1000
targets -set -nocase -filter {name =~ "APU*"}
rst -system
after 3000
targets -set -nocase -filter {name =~ "xc7z020*"}
puts "programming the FPGA..."
fpga -file [file join $out system.bit]
targets -set -nocase -filter {name =~ "APU*"}
configparams force-mem-access 1
source [file join $out ps7_init.tcl]
ps7_init
ps7_post_config
targets -set -nocase -filter {name =~ "*A9*#0"}
puts "starting the ARM program..."
dow [file join $out fir_app.elf]
configparams force-mem-access 0
con
puts "BOARD STARTED"
disconnect
exit

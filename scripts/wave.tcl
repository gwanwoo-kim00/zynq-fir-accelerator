# Shows the important signals of tb_fir_top_calc, 0 ~ 600 ns.
# Open the behavioral simulation first, then: Tools > Run Tcl Script...
set tb /tb_fir_top_calc
create_wave_config fir_wave
foreach s {aclk awvalid} { add_wave $tb/$s }
add_wave -radix unsigned $tb/awaddr
add_wave -radix dec      $tb/wdata
foreach s {in_valid in_ready} { add_wave $tb/$s }
add_wave -radix dec      $tb/sample
foreach s {out_valid out_ready} { add_wave $tb/$s }
add_wave -radix dec      $tb/out_data
add_wave $tb/out_last
restart
run 600 ns
puts "DONE: press Zoom Fit in the wave window"

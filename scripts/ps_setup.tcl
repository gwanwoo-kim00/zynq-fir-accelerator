# PZ7020-StarLite: set up the Zynq PS block in the open block design.
# Vivado menu: Tools > Run Tcl Script...
set ps [get_bd_cells -quiet -hierarchical -filter {VLNV =~ "*:processing_system7:*"}]
if {[llength $ps] != 1} {
    error "Open the block design and add one ZYNQ7 Processing System first."
}

set_property -dict [list \
    CONFIG.PCW_CRYSTAL_PERIPHERAL_FREQMHZ {33.333333} \
    CONFIG.PCW_PRESET_BANK0_VOLTAGE       {LVCMOS 3.3V} \
    CONFIG.PCW_PRESET_BANK1_VOLTAGE       {LVCMOS 1.8V} \
    CONFIG.PCW_UIPARAM_DDR_PARTNO         {MT41K256M16 RE-125} \
    CONFIG.PCW_UIPARAM_DDR_BUS_WIDTH      {16 Bit} \
    CONFIG.PCW_UART0_PERIPHERAL_ENABLE    {1} \
    CONFIG.PCW_UART0_UART0_IO             {MIO 10 .. 11} \
    CONFIG.PCW_FPGA0_PERIPHERAL_FREQMHZ   {100} \
    CONFIG.PCW_USE_M_AXI_GP0              {1} \
    CONFIG.PCW_USE_S_AXI_HP0              {1} \
] $ps

puts "---- PS settings ----"
foreach p {PCW_UIPARAM_DDR_PARTNO PCW_UIPARAM_DDR_BUS_WIDTH PCW_DDR_RAM_HIGHADDR
           PCW_UART0_UART0_IO PCW_PRESET_BANK1_VOLTAGE PCW_FPGA0_PERIPHERAL_FREQMHZ
           PCW_USE_M_AXI_GP0 PCW_USE_S_AXI_HP0} {
    puts "$p = [get_property CONFIG.$p $ps]"
}
puts "PCW_DDR_RAM_HIGHADDR must be 0x1FFFFFFF (512MB)."

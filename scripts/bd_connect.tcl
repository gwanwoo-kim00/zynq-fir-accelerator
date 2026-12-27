# Adds AXI DMA and fir_top to the open block design and connects everything.
# Run ps_setup.tcl first. Vivado menu: Tools > Run Tcl Script...
set ps [get_bd_cells -quiet -hierarchical -filter {VLNV =~ "*:processing_system7:*"}]
if {[llength $ps] != 1} {
    error "Open the block design with one ZYNQ7 Processing System first."
}
if {[llength [get_bd_cells -quiet {axi_dma_0 fir_top_0 rst_0 sc_ctrl sc_mem}]] != 0} {
    error "The blocks already exist. Delete everything except the ZYNQ7 block, then run again."
}

# 1. Blocks
create_bd_cell -type module -reference fir_top fir_top_0
create_bd_cell -type ip -vlnv xilinx.com:ip:axi_dma axi_dma_0
create_bd_cell -type ip -vlnv xilinx.com:ip:proc_sys_reset rst_0
create_bd_cell -type ip -vlnv xilinx.com:ip:smartconnect sc_ctrl
create_bd_cell -type ip -vlnv xilinx.com:ip:smartconnect sc_mem

# DMA: simple mode (no scatter gather), up to 8 MB per transfer
set_property -dict [list \
    CONFIG.c_include_sg              {0} \
    CONFIG.c_sg_include_stscntrl_strm {0} \
    CONFIG.c_sg_length_width         {23} \
] [get_bd_cells axi_dma_0]
set_property -dict [list CONFIG.NUM_SI {1} CONFIG.NUM_MI {2}] [get_bd_cells sc_ctrl]
set_property -dict [list CONFIG.NUM_SI {2} CONFIG.NUM_MI {1}] [get_bd_cells sc_mem]

# 2. Data path: DMA -> filter -> DMA
connect_bd_intf_net [get_bd_intf_pins axi_dma_0/M_AXIS_MM2S] [get_bd_intf_pins fir_top_0/s_axis]
connect_bd_intf_net [get_bd_intf_pins fir_top_0/m_axis] [get_bd_intf_pins axi_dma_0/S_AXIS_S2MM]

# 3. Control path: ARM -> DMA registers and filter coefficients
connect_bd_intf_net [get_bd_intf_pins $ps/M_AXI_GP0] [get_bd_intf_pins sc_ctrl/S00_AXI]
connect_bd_intf_net [get_bd_intf_pins sc_ctrl/M00_AXI] [get_bd_intf_pins axi_dma_0/S_AXI_LITE]
connect_bd_intf_net [get_bd_intf_pins sc_ctrl/M01_AXI] [get_bd_intf_pins fir_top_0/s_axi]

# 4. Memory path: DMA <-> DDR
connect_bd_intf_net [get_bd_intf_pins axi_dma_0/M_AXI_MM2S] [get_bd_intf_pins sc_mem/S00_AXI]
connect_bd_intf_net [get_bd_intf_pins axi_dma_0/M_AXI_S2MM] [get_bd_intf_pins sc_mem/S01_AXI]
connect_bd_intf_net [get_bd_intf_pins sc_mem/M00_AXI] [get_bd_intf_pins $ps/S_AXI_HP0]

# 5. One 100 MHz clock for everything
connect_bd_net [get_bd_pins $ps/FCLK_CLK0] \
    [get_bd_pins $ps/M_AXI_GP0_ACLK] [get_bd_pins $ps/S_AXI_HP0_ACLK] \
    [get_bd_pins rst_0/slowest_sync_clk] \
    [get_bd_pins sc_ctrl/aclk] [get_bd_pins sc_mem/aclk] \
    [get_bd_pins axi_dma_0/s_axi_lite_aclk] \
    [get_bd_pins axi_dma_0/m_axi_mm2s_aclk] [get_bd_pins axi_dma_0/m_axi_s2mm_aclk] \
    [get_bd_pins fir_top_0/aclk]

# 6. Reset
connect_bd_net [get_bd_pins $ps/FCLK_RESET0_N] [get_bd_pins rst_0/ext_reset_in]
connect_bd_net [get_bd_pins rst_0/peripheral_aresetn] \
    [get_bd_pins sc_ctrl/aresetn] [get_bd_pins sc_mem/aresetn] \
    [get_bd_pins axi_dma_0/axi_resetn] [get_bd_pins fir_top_0/aresetn]

# 7. Addresses, check, save
assign_bd_address
regenerate_bd_layout
puts "---- Address map ----"
foreach seg [get_bd_addr_segs -of_objects [get_bd_addr_spaces]] {
    puts "$seg  offset=[get_property OFFSET $seg]  range=[get_property RANGE $seg]"
}
validate_bd_design
save_bd_design
puts "DONE: bd_connect.tcl finished"

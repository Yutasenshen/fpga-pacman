# =====================================================================
# create_ip.tcl: creates the project IPs (clk_wiz_0, sprite_rom) and switches the constraints to pins.xdc in the repo
# Usage: open fpga_final_project.xpr in Vivado, then in the Tcl Console run
#       source ./create_ip.tcl
#       (if the path is wrong, cd to this folder first or use the full path)
# Safe to run again: existing IPs are skipped
# =====================================================================

# project folder (where the .xpr is)
set proj_dir [get_property DIRECTORY [current_project]]
set src_dir  "$proj_dir/fpga_final_project.srcs"

# ---------------------------------------------------------------------
# 1. Constraints: drop EGo1.xdc (path on a teammate's PC), use pins.xdc from the repo
# ---------------------------------------------------------------------
foreach f [get_files -quiet -of_objects [get_filesets constrs_1] *EGo1.xdc] {
    remove_files -fileset constrs_1 $f          ;# removed from the project only, the file is not deleted
}
set my_xdc [file normalize "$src_dir/constrs_1/new/pins.xdc"]
if {[llength [get_files -quiet $my_xdc]] == 0} {
    add_files -fileset constrs_1 $my_xdc
}
set_property target_constrs_file $my_xdc [get_filesets constrs_1]

# ---------------------------------------------------------------------
# 2. Clocking Wizard: 100 MHz -> 25 MHz (VGA pixel clock)
#    ports used in top.v: clk_in1 / reset (active high) / clk_out1 / locked
# ---------------------------------------------------------------------
if {[llength [get_ips -quiet clk_wiz_0]] == 0} {
    create_ip -name clk_wiz -vendor xilinx.com -library ip -module_name clk_wiz_0
    set_property -dict [list \
        CONFIG.PRIM_IN_FREQ                {100.000} \
        CONFIG.PRIM_SOURCE                 {Global_buffer} \
        CONFIG.CLKOUT1_REQUESTED_OUT_FREQ  {25.000} \
        CONFIG.USE_LOCKED                  {true} \
        CONFIG.USE_RESET                   {true} \
        CONFIG.RESET_TYPE                  {ACTIVE_HIGH} \
    ] [get_ips clk_wiz_0]
    # Why PRIM_SOURCE is Global_buffer:
    #   sys_clk_in feeds both clock.v (dividers) and this IP;
    #   an input buffer (IBUF) inside the IP would give IBUF driving IBUF, an implementation error
    generate_target all [get_ips clk_wiz_0]
}

# ---------------------------------------------------------------------
# 3. Block Memory Generator: sprite ROM (instantiated 3 times in render.v: Pac-Man, ghost 1, ghost 2)
#    single-port ROM, depth 2048, width 4 bits, contents from sprite.coe (made by tools/gen_sprite_coe.py)
#    output register off -> 1-cycle read latency (render.v is designed for 1 cycle)
# ---------------------------------------------------------------------
if {[llength [get_ips -quiet sprite_rom]] == 0} {
    create_ip -name blk_mem_gen -vendor xilinx.com -library ip -module_name sprite_rom
    set_property -dict [list \
        CONFIG.Memory_Type                                {Single_Port_ROM} \
        CONFIG.Write_Width_A                              {4} \
        CONFIG.Read_Width_A                               {4} \
        CONFIG.Write_Depth_A                              {2048} \
        CONFIG.Enable_A                                   {Always_Enabled} \
        CONFIG.Register_PortA_Output_of_Memory_Primitives {false} \
        CONFIG.Load_Init_File                             {true} \
        CONFIG.Coe_File                                   [file normalize "$src_dir/sources_1/new/sprite.coe"] \
    ] [get_ips sprite_rom]
    generate_target all [get_ips sprite_rom]
}

puts "create_ip.tcl done: now run Generate Bitstream"

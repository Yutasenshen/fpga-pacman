`timescale 1ns / 1ps
// =====================================================================
// sprite_rom_model.v: stand-in for the sprite_rom IP, for iverilog only
//   Do NOT add it to the Vivado project; Vivado uses the real IP from create_ip.tcl
//   same behavior as the IP: single-port ROM, depth 2048, width 4, 1-cycle read latency
//   contents from sprite_sim.mem (made by tools/gen_sprite_coe.py together with sprite.coe)
// =====================================================================
module sprite_rom(
    input clka,
    input [10:0] addra,
    output reg [3:0] douta
    );
    reg [3:0] mem [0:2047];
    initial $readmemh("sprite_sim.mem", mem);
    always @(posedge clka) douta <= mem[addra];   // address this cycle, data next cycle
endmodule

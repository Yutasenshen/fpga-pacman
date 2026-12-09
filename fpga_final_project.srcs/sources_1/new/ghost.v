`timescale 1ns / 1ps

module ghost(
    input clk,
    input reset,
    input [4:0]btn,
    input run,
    input respawn,//鬼抓到
    input [9:0]pacx,
    input [9:0]pacy,
    output reg[9:0]gx,//鬼的座標
    output reg[9:0]gy,
    output reg[1:0]gdir,
    output [4:0]grow,
    output [5:0]gcol,
    input  [3:0]gwall
    );
    
    
endmodule

`timescale 1ns / 1ps

module vga(
    input clk,
    input reset,
    output hsync,
    output vsync,
    output [9:0]xpos,
    output [9:0]ypos,
    output video_on
    );
    reg [9:0]xcnt;
    reg [9:0]ycnt;
    always @(posedge clk or negedge reset)begin
        if(!reset)begin
            xcnt<=10'd0;
        end
        else if(xcnt==10'd799)begin
            xcnt<=10'd0;
        end
        else begin
            xcnt<=xcnt+1'b1;
        end
    end
    always @(posedge clk or negedge reset)begin
        if(!reset)begin
            ycnt<=10'd0;
        end
        else if(xcnt==10'd799)begin
            if(ycnt==10'd524)begin
                ycnt<=10'd0;
            end
            else begin
                ycnt<=ycnt+1'b1;
            end
        end
    end
    assign hsync=(xcnt<10'd96)?1'b0:1'b1;
    assign vsync=(ycnt<10'd2)?1'b0:1'b1;
    assign video_on=(xcnt>=10'd144&&xcnt<=10'd783&&ycnt>=10'd35&&ycnt<=10'd514)?1'b1:1'b0;
    assign xpos=xcnt-10'd144;
    assign ypos=ycnt-10'd35;
endmodule

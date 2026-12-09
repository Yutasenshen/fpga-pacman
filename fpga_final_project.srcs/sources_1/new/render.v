`timescale 1ns / 1ps

module render(
    input clk,
    input reset,
    input [9:0]xpos,//現在座標
    input [9:0]ypos,
    input video_on,
    output [4:0]rrow,//在哪一個
    output [5:0]rcol,
    input rwall,
    input rbean,
    input [9:0]pacx,//小精靈左上角
    input [9:0]pacy,
    output reg[3:0]r,
    output reg[3:0]g,
    output reg[3:0]b
    );
    assign rrow=ypos[8:4];
    assign rcol=xpos[9:4];
    wire [3:0]xin=xpos[3:0];//格內
    wire [3:0]yin=ypos[3:0];
    wire iswall=rwall;
    wire isbean=rbean&&(xin>=4'd7)&&(xin<=4'd8)&&(yin>=4'd7)&&(yin<=4'd8);
    wire inpac=(xpos>=pacx)&&(xpos<pacx+10'd16)&&(ypos>=pacy)&&(ypos<pacy+10'd16);
    wire [3:0]lx=xpos-pacx;
    wire [3:0]ly=ypos-pacy;
    wire signed[4:0]dx={1'b0,lx}-5'sd8; // 離中心的 x：-8～7
    wire signed[4:0]dy={1'b0,ly}-5'sd8; // 離中心的 y：-8～7
    wire [7:0]d2=dx*dx+dy*dy;   // 距離平方：0～128
    wire ispac=inpac&&(d2<=8'd49); // 在方塊內，而且在半徑 7 的圓裡
    
    always @(posedge clk or negedge reset)begin
        if(!reset)begin
            r<=4'h0;g<=4'h0;b<=4'h0;
        end
        else if(!video_on)begin//balck
            r<=4'h0;g<=4'h0;b<=4'h0;
        end
        else if(ispac)begin//yellow
            r<=4'hf;g<=4'hf;b<=4'h0;
        end
        else if(isbean)begin//yellow
            r<=4'hf;g<=4'hc;b<=4'h8;
        end
        else if(iswall)begin//blue
            r<=4'h2;g<=4'h4;b<=4'hf;
        end
        else begin
            r<=4'h0;g<=4'h0;b<=4'h0;
        end
    end 
endmodule

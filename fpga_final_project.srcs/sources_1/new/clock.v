`timescale 1ns / 1ps

module clock(
    input clk,
    input reset,
    output reg clk_1k,
    output reg clk_1,
    output reg clk_60
    );
    
    reg [16:0]counter_1k;
    always @(posedge clk or negedge reset)begin
        if(!reset)begin
            counter_1k<=17'd0;
            clk_1k<=1'b0;
        end
        else if(counter_1k==17'd49999)begin
            counter_1k<=17'd0;
            clk_1k<=~clk_1k;
        end
        else begin
            counter_1k<=counter_1k+1'b1;
        end
    end
    
    reg [8:0]counter_1;
    always @(posedge clk_1k or negedge reset)begin
        if(!reset)begin
            counter_1<=9'd0;
            clk_1<=1'b0;
        end
        else if(counter_1==9'd499)begin
            counter_1<=9'd0;
            clk_1<=~clk_1;
        end
        else begin
            counter_1<=counter_1+1'b1;
        end
    end
    
    reg [19:0]counter_60;
    always @(posedge clk or negedge reset)begin
        if(!reset)begin
            counter_60<=20'd0;
            clk_60<=1'b0;
        end
        else if(counter_60==20'd833332)begin//100,000,000/2/60=~833333
            counter_60<=20'd0;
            clk_60<=~clk_60;
        end
        else begin
            counter_60<=counter_60+1'b1;
        end
    end
    
endmodule

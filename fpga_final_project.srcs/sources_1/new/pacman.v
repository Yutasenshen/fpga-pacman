`timescale 1ns / 1ps

module pacman(
    input clk,
    input reset,
    input [4:0]btn,
    input run,
    input respawn,//鬼抓到
    output reg[9:0]pacx,
    output reg[9:0]pacy,
    output reg[1:0]pacdir,
    output [4:0]prow,//目前方向的下一格
    output [5:0]pcol,
    input pwall,//check is wall or not
    output [4:0]p2row,//dir想走方向的下一格
    output [5:0]p2col,
    input pwall2,
    output eat,
    output [4:0]eatrow,
    output [5:0]eatcol
    );
    reg [1:0]dir;
    wire [5:0]col=pacx[9:4];
    wire [4:0]row=pacy[8:4];
    wire center=(pacx[3:0]==4'd0)&&(pacy[3:0]==4'd0);//在格子上
    always @(posedge clk or negedge reset)begin
        if(!reset)dir<=2'd0;
        else if(btn[0])dir<=2'd0;//right
        else if(btn[1])dir<=2'd1;//down
        else if(btn[3])dir<=2'd2;//left
        else if(btn[4])dir<=2'd3;//up
    end
    
    //next box 
    assign prow=(pacdir==2'd1)?row+1'b1:(pacdir==2'd3)?row-1'b1:row;
    assign pcol=(pacdir==2'd0)?col+1'b1:(pacdir==2'd2)?col-1'b1:col;
    assign p2row=(dir==2'd1)?row+1'b1:(dir==2'd3)?row-1'b1:row;
    assign p2col=(dir==2'd0)?col+1'b1:(dir==2'd2)?col-1'b1:col;
    
    wire door1=(prow==5'd12)&&((pcol==6'd19)||(pcol==6'd20));
    wire door2=(p2row==5'd12)&&((p2col==6'd19)||(p2col==6'd20));
    wire block1=pwall||door1;
    wire block2=pwall2||door2;
    
    wire [1:0]finaldir=(center&&!block2)?dir:pacdir;//能走且方向正確
    wire go=!center||!block1||!block2;
    
    parameter startx=10'd304;parameter starty=10'd368;
    always @(posedge clk or negedge reset)begin
        if(!reset)begin
            pacx<=startx;
            pacy<=starty;
            pacdir<=2'd0;
        end
        else if(respawn)begin
            pacx<=startx;
            pacy<=starty;
            pacdir<=2'd0;
        end
        else if(run&&go)begin
            pacdir<=finaldir;
            case(finaldir)
                2'd0:pacx<=pacx+1'b1;//right//down//left//up
                2'd1:pacy<=pacy+1'b1;
                2'd2:pacx<=pacx-1'b1;
                2'd3:pacy<=pacy-1'b1;
            endcase
        end
    end
    assign eat=run&&center;
    assign eatrow=row;
    assign eatcol=col;
endmodule

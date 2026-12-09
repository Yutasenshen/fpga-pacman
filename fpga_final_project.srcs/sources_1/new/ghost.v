`timescale 1ns / 1ps

module ghost#(parameter STARTX=10'd304,parameter STARTY=10'd176,parameter SEED=8'h5A)(
    input clk,
    input reset,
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
    
    assign grow=gy[8:4];
    assign gcol=gx[9:4];
    wire center=(gx[3:0]==4'd0)&&(gy[3:0]==4'd0);
    wire [1:0]back=gdir^2'd2;
    wire door=(grow==5'd11)&&(gcol==6'd19||gcol==6'd20);   //站在門正上方
    wire [3:0]ok;//哪些方向可以走
    assign ok[0]=!gwall[0]&&(back!=2'd0);
    assign ok[1]=!gwall[1]&&!door&&(back!=2'd1);
    assign ok[2]=!gwall[2]&&(back!=2'd2);
    assign ok[3]=!gwall[3]&&(back!=2'd3);

    //想往哪邊追
    wire [9:0]adx=(pacx>gx)?(pacx-gx):(gx-pacx);//|dx|
    wire [9:0]ady=(pacy>gy)?(pacy-gy):(gy-pacy);//|dy|
    wire [1:0]hdir=(pacx>gx)?2'd0:2'd2;
    wire [1:0]vdir=(pacy>gy)?2'd1:2'd3;
    reg [7:0]lfsr;//亂數
    wire crazy=(lfsr[1:0]==2'b00);
    wire [1:0]pref1=crazy?lfsr[3:2]:(adx>ady)?hdir:vdir;
    wire [1:0]pref2=(adx>ady)?vdir:hdir;

    //在格子中央選方向
    reg [1:0]newdir;
    always @(*)begin
        if(ok[pref1])newdir=pref1;
        else if(ok[pref2])newdir=pref2;
        else if(ok[gdir])newdir=gdir;
        else if(ok[0])newdir=2'd0;
        else if(ok[1])newdir=2'd1;
        else if(ok[2])newdir=2'd2;
        else if(ok[3])newdir=2'd3;
        else newdir=back;//死路才迴轉
    end
    wire [1:0]godir=center?newdir:gdir;//格子之間不改方向
    reg slow;
    always @(posedge clk or negedge reset)begin
        if (!reset)lfsr<=SEED;
        else lfsr<={lfsr[6:0],lfsr[7]^lfsr[5]^lfsr[4]^lfsr[3]};
    end

    //移動
    always @(posedge clk or negedge reset)begin
        if (!reset)begin
            gx<=STARTX;gy<=STARTY;gdir<=2'd2;slow<=1'b0;
        end
        else if(respawn)begin
            gx<=STARTX;gy<=STARTY;gdir<=2'd2;slow<=1'b0;
        end
        else if(run)begin
            slow<=~slow;
            if(slow)begin
                gdir<=godir;
                case(godir)
                    2'd0:gx<=gx+1'b1;
                    2'd1:gy<=gy+1'b1;
                    2'd2:gx<=gx-1'b1;
                    2'd3:gy<=gy-1'b1;
                endcase
            end
        end
    end
endmodule


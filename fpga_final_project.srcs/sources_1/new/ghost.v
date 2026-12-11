`timescale 1ns / 1ps

module ghost#(parameter STARTX=10'd304,parameter STARTY=10'd176,parameter SEED=8'h5A)(
    input clk,
    input reset,
    input run,
    input respawn,//鬼抓到
    input fright,//blue (power pellet): run away and slow down
    input eaten,//eaten by Pac-Man -> back to start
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
    //when blue, flee the opposite way (^2 = turn 180 degrees)
    wire [1:0]hgo=fright?(hdir^2'd2):hdir;
    wire [1:0]vgo=fright?(vdir^2'd2):vdir;
    reg [7:0]lfsr;//亂數
    wire crazy=fright?lfsr[0]:(lfsr[1:0]==2'b00);//random move: 1/4 normally, 1/2 when blue
    wire [1:0]pref1=crazy?lfsr[3:2]:(adx>ady)?hgo:vgo;
    wire [1:0]pref2=(adx>ady)?vgo:hgo;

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
    reg [1:0]tick;//tick counter: 1 px per 2 ticks normally, per 4 ticks when blue
    wire step=fright?(tick==2'd3):tick[0];
    reg fright_d;//fright of the previous tick, to detect the tick it turns blue
    wire turn=fright&&!fright_d;//just turned blue -> reverse at once (like the original game)
    always @(posedge clk or negedge reset)begin
        if (!reset)lfsr<=SEED;
        else lfsr<={lfsr[6:0],lfsr[7]^lfsr[5]^lfsr[4]^lfsr[3]};
    end
    always @(posedge clk or negedge reset)begin
        if (!reset)fright_d<=1'b0;
        else fright_d<=fright;
    end

    //移動
    always @(posedge clk or negedge reset)begin
        if (!reset)begin
            gx<=STARTX;gy<=STARTY;gdir<=2'd2;tick<=2'd0;
        end
        else if(respawn||eaten)begin//restart after a catch, or eaten -> back to start
            gx<=STARTX;gy<=STARTY;gdir<=2'd2;tick<=2'd0;
        end
        else if(run)begin
            tick<=tick+1'b1;
            if(turn)begin
                gdir<=back;//only change direction this tick; reversing mid-cell stays on the grid line
            end
            else if(step)begin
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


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
    output reg[3:0]b,
    input [1:0]pacdir,
    input [9:0]g1x,//鬼
    input [9:0]g1y,
    input [9:0]g2x,
    input [9:0]g2y,
    input [2:0]state,//遊戲狀態
    input [1:0]lives//命數
    );
    localparam IDLE=3'd0,READY=3'd1,PLAY=3'd2,PAUSE=3'd3,DEAD=3'd4,WIN=3'd5,OVER=3'd6;
    assign rrow=ypos[8:4];
    assign rcol=xpos[9:4];
    wire [3:0]xin=xpos[3:0];//格內
    wire [3:0]yin=ypos[3:0];
    wire iswall=rwall;
    wire isbean=rbean&&(xin>=4'd7)&&(xin<=4'd8)&&(yin>=4'd7)&&(yin<=4'd8);    
    reg [5:0] frame;
    always @(posedge clk or negedge reset)begin
        if (!reset)frame<=6'd0;
        else if(xpos==10'd0&&ypos==10'd0)frame<=frame+1'b1;
    end
    wire blink=frame[4];

    //小精靈＋嘴巴
    wire inpac=(xpos>=pacx)&&(xpos<pacx+10'd16)&&(ypos>=pacy)&&(ypos<pacy+10'd16);
    wire [3:0]lx=xpos-pacx;
    wire [3:0]ly=ypos-pacy;
    wire signed[4:0]dx={1'b0,lx}-5'sd8;
    wire signed[4:0]dy={1'b0,ly}-5'sd8;
    wire [7:0]d2=dx*dx+dy*dy;
    wire [3:0]ax=dx[4]?-dx:dx;     // |dx|
    wire [3:0]ay=dy[4]?-dy:dy;     // |dy|
    wire open=pacx[2]^pacy[2];     // 每走 4 px 開／合一次，停下來就不動
    reg mouth;
    always @(*)begin
        case(pacdir)
            2'd0:mouth=!dx[4]&&(ay<ax);//右：右邊的扇形
            2'd1:mouth=!dy[4]&&(ax<ay);//下
            2'd2:mouth=dx[4]&&(ay<ax);//左
            2'd3:mouth=dy[4]&&(ax<ay);//上
        endcase
    end
    wire ispac = inpac && (d2<=8'd52) && !(open && mouth);

    //鬼 1
    wire in1=(xpos>=g1x)&&(xpos<g1x+10'd16)&&(ypos>=g1y)&&(ypos<g1y+10'd16);
    wire [3:0]gx1=xpos-g1x;
    wire [3:0]gy1=ypos-g1y;
    wire signed[4:0]ex1={1'b0,gx1}-5'sd8;
    wire signed[4:0]ey1={1'b0,gy1}-5'sd8;
    wire [7:0]e21=ex1*ex1+ey1*ey1;
    wire body1=(gy1<4'd8)?(e21<=8'd52)                 // 頭：上半圓
               :(gy1<4'd14)?(gx1>=4'd1&&gx1<=4'd14)   // 身體：長方形
               :(gx1>=4'd1&&gx1<=4'd14&&gx1[1]==1'b0); // 裙擺：一格有一格沒有
    wire eye1=(gy1>=4'd4&&gy1<=4'd8)&&((gx1>=4'd3&&gx1<=4'd6)||(gx1>=4'd9&&gx1<=4'd12));
    wire pupil1=(gy1>=4'd6&&gy1<=4'd8)&&((gx1>=4'd5&&gx1<=4'd6)||(gx1>=4'd11&&gx1<=4'd12));
    wire isg1=in1&&body1;

    //鬼 2
    wire in2=(xpos>=g2x)&&(xpos<g2x+10'd16)&&(ypos>=g2y)&&(ypos<g2y+10'd16);
    wire [3:0]gx2=xpos-g2x;
    wire [3:0]gy2=ypos-g2y;
    wire signed[4:0]ex2={1'b0,gx2}-5'sd8;
    wire signed[4:0]ey2={1'b0,gy2}-5'sd8;
    wire [7:0]e22=ex2*ex2+ey2*ey2;
    wire body2=(gy2<4'd8)?(e22<=8'd52)
               :(gy2<4'd14)?(gx2>=4'd1&&gx2<=4'd14)
               :(gx2>=4'd1&&gx2<=4'd14&&gx2[1]==1'b0);
    wire eye2=(gy2>=4'd4&&gy2<=4'd8)&&((gx2>=4'd3&&gx2<=4'd6)||(gx2>=4'd9&&gx2<=4'd12));
    wire pupil2=(gy2>=4'd6&&gy2<=4'd8)&&((gx2>=4'd5&&gx2<=4'd6)||(gx2>=4'd11&&gx2<=4'd12));
    wire isg2=in2&&body2;
 
    // 小圓放在 y=8~23，x 從 16 開始，每 32 px 一個
    wire [9:0]hx=xpos-10'd16;
    wire [9:0]hy=ypos-10'd8;
    wire signed[4:0]hdx={1'b0,hx[3:0]}-5'sd8;
    wire signed[4:0]hdy={1'b0,hy[3:0]}-5'sd8;
    wire [7:0]hd2 = hdx*hdx + hdy*hdy;
    wire islife=(ypos>=10'd8)&&(ypos<10'd24)&&(xpos>=10'd16)
               && (hx[4]==1'b0)// 每 32 px 只畫前 16 px
               && (hx[9:5] < lives)// 第 0、1、2 個 → 只畫 lives 個
               && (hd2 <= 8'd40);

    // 依狀態決定顯示
    wire show_pac=!(state==IDLE)&&!(state==READY&&blink)&&!(state==OVER);
    wire show_ghost=(state==PLAY)||(state==PAUSE)||(state==READY);
    wire wallred=(state==OVER);                 // Game Over：牆變紅
    wire wallwhite=(state==WIN)&&blink;         // 過關：牆閃白
    wire dim=(state==PAUSE)||(state==IDLE); // 暫停／開機：畫面變暗
    reg [3:0] rr,gg,bb;
    always @(*)begin
        if (islife)begin rr=4'hf;gg=4'hf;bb=4'h0;end
        else if(show_ghost&&in1&&pupil1)begin rr=4'h0;gg=4'h0;bb=4'hf; end
        else if(show_ghost&&in1&&eye1)begin rr=4'hf;gg=4'hf;bb=4'hf; end
        else if(show_ghost&&isg1)begin rr=4'hf;gg=4'h0;bb=4'h0; end  // 紅鬼
        else if(show_ghost&&in2&&pupil2)begin rr=4'h0;gg=4'h0;bb=4'hf; end
        else if(show_ghost&&in2&&eye2)begin rr=4'hf;gg=4'hf;bb=4'hf; end
        else if(show_ghost&&isg2)begin rr=4'hf;gg=4'h8;bb=4'hc; end  // 粉紅鬼
        else if(show_pac&&ispac)begin rr=4'hf;gg=4'hf;bb=4'h0; end
        else if(isbean)begin rr=4'hf;gg=4'hc;bb=4'h8; end
        else if(iswall&&wallred)begin rr=4'hf;gg=4'h0;bb=4'h0; end
        else if(iswall&&wallwhite)begin rr=4'hf;gg=4'hf;bb=4'hf; end
        else if(iswall)begin rr=4'h2;gg=4'h4;bb=4'hf; end
        else begin rr=4'h0;gg=4'h0;bb=4'h0; end
    end

    always @(posedge clk or negedge reset)begin
        if (!reset)begin
            r<=4'h0;g<=4'h0;b<=4'h0;
        end
        else if(!video_on)begin
            r<=4'h0;g<=4'h0;b<=4'h0;
        end
        else if(dim)begin// 變暗
            r<={1'b0,rr[3:1]};g<={1'b0,gg[3:1]};b<={1'b0,bb[3:1]};
        end
        else begin
            r<=rr;g<=gg;b<=bb;
        end
    end
endmodule

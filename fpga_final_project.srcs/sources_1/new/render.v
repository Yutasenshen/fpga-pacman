`timescale 1ns / 1ps

// USE_ROM=1: Pac-Man and ghosts come from the sprite ROM (Block Memory Generator, sprite.coe)
// USE_ROM=0: original procedural drawing (no sprite_rom IP needed)
module render#(parameter USE_ROM=1)(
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
    input [1:0]lives,//命數
    input rpower,//this cell is a power pellet
    input fright1,//ghost 1 is blue
    input fright2,//ghost 2 is blue
    input pwarn//power pellet ending -> blue ghosts flash white
    );
    localparam IDLE=3'd0,READY=3'd1,PLAY=3'd2,PAUSE=3'd3,DEAD=3'd4,WIN=3'd5,OVER=3'd6;
    assign rrow=ypos[8:4];
    assign rcol=xpos[9:4];
    wire [3:0]xin=xpos[3:0];//格內
    wire [3:0]yin=ypos[3:0];
    wire iswall=rwall;
    wire isbean=rbean&&!rpower&&(xin>=4'd7)&&(xin<=4'd8)&&(yin>=4'd7)&&(yin<=4'd8);
    reg [5:0] frame;
    always @(posedge clk or negedge reset)begin
        if (!reset)frame<=6'd0;
        else if(xpos==10'd0&&ypos==10'd0)frame<=frame+1'b1;
    end
    wire blink=frame[4];

    //power pellet: blinking circle at the cell center (7.5, 7.5), radius about 3.5 px
    //coordinate*2-15 puts the center between two pixels, so the circle is symmetric
    wire signed[5:0]px={1'b0,xin,1'b0}-6'sd15;
    wire signed[5:0]py={1'b0,yin,1'b0}-6'sd15;
    wire [9:0]pd2=px*px+py*py;
    wire ispower=rpower&&(pd2<=10'd50)&&!blink;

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

    //===================== sprite ROM (used only when USE_ROM=1) =====================
    //single-port ROM: address this cycle, data on the next cycle
    //so the address uses the next pixel nx=xpos+1; the data then lines up with the current xpos
    //address = {sprite_id[2:0], y[3:0], x[3:0]}, data = palette index (0 = transparent)
    wire [9:0]nx=xpos+10'd1;

    //the ROM images are computed from the drawing formulas above (tools/gen_sprite_coe.py), so both modes look identical
    //Pac-Man: only the right-facing image is stored; other directions swap/mirror the coordinates
    //  the circle center is (8,8), so mirroring uses 0-x (= 16-x) instead of 15-x to match exactly
    wire [3:0]nlx=nx-pacx;//x of the next pixel inside Pac-Man's 16x16 box (same row, so y is ly)
    reg [3:0]psx,psy;//coordinates on the right-facing image
    always @(*)begin
        case(pacdir)
            2'd0:begin psx=nlx;     psy=ly;  end//right: as stored
            2'd1:begin psx=ly;      psy=nlx; end//down: swap x and y -> mouth moves from right to bottom
            2'd2:begin psx=4'd0-nlx;psy=ly;  end//left: mirror horizontally
            2'd3:begin psx=4'd0-ly; psy=nlx; end//up: swap then mirror -> mouth on top
        endcase
    end
    wire [2:0]pid=open?3'd0:3'd1;//image 0 mouth open, image 1 closed (same open signal as the procedural drawing)

    //ghosts: image 2 normal, image 3 blue
    wire [2:0]g1id=fright1?3'd3:3'd2;
    wire [2:0]g2id=fright2?3'd3:3'd2;
    wire [3:0]ngx1=nx-g1x;//x of the next pixel inside ghost 1
    wire [3:0]ngx2=nx-g2x;

    wire [3:0]cp,c1,c2;//palette indexes from the three ROMs
    generate
        if(USE_ROM)begin:g_rom
            //the three sprites may overlap, so each has its own ROM (same IP instantiated 3 times)
            sprite_rom u_rom_pac(.clka(clk),.addra({pid,psy,psx}),.douta(cp));
            sprite_rom u_rom_g1(.clka(clk),.addra({g1id,gy1,ngx1}),.douta(c1));
            sprite_rom u_rom_g2(.clka(clk),.addra({g2id,gy2,ngx2}),.douta(c2));
        end
        else begin:g_norom
            assign cp=4'd0;assign c1=4'd0;assign c2=4'd0;
        end
    endgenerate
 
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

    // blue ghost (power pellet): dark blue body, peach eyes; last 1.5 s flashes white body / red eyes
    wire fwhite=pwarn&&blink;
    wire [3:0]fb_r=fwhite?4'hf:4'h1;   // body color
    wire [3:0]fb_g=fwhite?4'hf:4'h1;
    wire [3:0]fb_b=fwhite?4'hf:4'hc;
    wire [3:0]fe_r=4'hf;               // eye color
    wire [3:0]fe_g=fwhite?4'h0:4'hb;
    wire [3:0]fe_b=fwhite?4'h0:4'h8;

    //ROM palette (ghosts): index -> color, body color differs per ghost
    function [11:0]gpal;
        input [3:0]c;       // index read from the ROM
        input fr;           // is this ghost blue
        input [11:0]body;   // normal body color
        input [11:0]fbody;  // blue ghost body color
        input [11:0]fface;  // blue ghost face color
        begin
            case(c)
                4'd1:gpal=fr?fbody:body;   // body
                4'd2:gpal=12'hfff;          // eye white
                4'd3:gpal=12'h00f;          // pupil
                4'd5:gpal=fface;            // blue ghost eyes
                default:gpal=12'h000;
            endcase
        end
    endfunction
    wire [11:0]fbody={fb_r,fb_g,fb_b};
    wire [11:0]fface={fe_r,fe_g,fe_b};

    reg [3:0] rr,gg,bb;
    always @(*)begin
        if (islife)begin rr=4'hf;gg=4'hf;bb=4'h0;end
        // ----- ROM sprites (USE_ROM=1): index 0 is transparent, fall through to what is behind -----
        else if(USE_ROM&&show_ghost&&in1&&c1!=4'd0)begin {rr,gg,bb}=gpal(c1,fright1,12'hf00,fbody,fface); end // red ghost
        else if(USE_ROM&&show_ghost&&in2&&c2!=4'd0)begin {rr,gg,bb}=gpal(c2,fright2,12'hf8c,fbody,fface); end // pink ghost
        else if(USE_ROM&&show_pac&&inpac&&cp!=4'd0)begin rr=4'hf;gg=4'hf;bb=4'h0; end
        // ----- procedural drawing (USE_ROM=0) -----
        else if(!USE_ROM&&show_ghost&&fright1&&in1&&pupil1)begin rr=fe_r;gg=fe_g;bb=fe_b; end  // blue ghost 1: eyes
        else if(!USE_ROM&&show_ghost&&fright1&&isg1)begin rr=fb_r;gg=fb_g;bb=fb_b; end         // blue ghost 1: body
        else if(!USE_ROM&&show_ghost&&in1&&pupil1)begin rr=4'h0;gg=4'h0;bb=4'hf; end
        else if(!USE_ROM&&show_ghost&&in1&&eye1)begin rr=4'hf;gg=4'hf;bb=4'hf; end
        else if(!USE_ROM&&show_ghost&&isg1)begin rr=4'hf;gg=4'h0;bb=4'h0; end  // 紅鬼
        else if(!USE_ROM&&show_ghost&&fright2&&in2&&pupil2)begin rr=fe_r;gg=fe_g;bb=fe_b; end  // blue ghost 2: eyes
        else if(!USE_ROM&&show_ghost&&fright2&&isg2)begin rr=fb_r;gg=fb_g;bb=fb_b; end         // blue ghost 2: body
        else if(!USE_ROM&&show_ghost&&in2&&pupil2)begin rr=4'h0;gg=4'h0;bb=4'hf; end
        else if(!USE_ROM&&show_ghost&&in2&&eye2)begin rr=4'hf;gg=4'hf;bb=4'hf; end
        else if(!USE_ROM&&show_ghost&&isg2)begin rr=4'hf;gg=4'h8;bb=4'hc; end  // 粉紅鬼
        else if(!USE_ROM&&show_pac&&ispac)begin rr=4'hf;gg=4'hf;bb=4'h0; end
        else if(isbean||ispower)begin rr=4'hf;gg=4'hc;bb=4'h8; end   // dots and power pellets share a color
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

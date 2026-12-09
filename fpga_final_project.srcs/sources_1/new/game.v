`timescale 1ns / 1ps
module game(
    input clk,
    input reset,
    input btn_center,
    input [9:0]pacx,
    input [9:0]pacy,
    input [9:0]g1x,
    input [9:0]g1y,
    input [9:0]g2x,
    input [9:0]g2y,
    input ate,
    input [8:0]beannum,
    output run,
    output reg respawn,
    output reg refill,
    output reg [2:0]state,
    output reg [1:0]lives,
    output reg [15:0]score
    );
    localparam IDLE=3'd0,READY=3'd1,PLAY=3'd2,PAUSE=3'd3,DEAD=3'd4,WIN=3'd5,OVER=3'd6;

    reg [1:0] c_sync;
    always @(posedge clk or negedge reset)begin
        if (!reset)c_sync<=2'b00;
        else       c_sync<={c_sync[0], btn_center};
    end
    wire press=c_sync[0]&&!c_sync[1];

    // 碰撞
    wire [9:0]dx1=(pacx>g1x)?(pacx-g1x):(g1x-pacx);
    wire [9:0]dy1=(pacy>g1y)?(pacy-g1y):(g1y-pacy);
    wire [9:0]dx2=(pacx>g2x)?(pacx-g2x):(g2x-pacx);
    wire [9:0]dy2=(pacy>g2y)?(pacy-g2y):(g2y-pacy);
    wire hit1=(dx1<10'd8)&&(dy1<10'd8);
    wire hit2=(dx2<10'd8)&&(dy2<10'd8);
    wire caught=hit1||hit2;

    assign run=(state==PLAY);//只有PLAY會動

    //狀態機
    reg [7:0]timer;
    always @(posedge clk or negedge reset)begin
        if (!reset)begin
            state<=IDLE;
            timer<=8'd0;
            lives<=2'd3;
            respawn<=1'b0;
            refill<=1'b0;
        end
        else begin
            respawn<=1'b0;    // 預設 0，需要時才設 1 → 自然變成一拍脈衝
            refill<=1'b0;
            case(state)
                IDLE:begin
                    if(press)begin
                        state<=READY;
                        timer<=8'd0;
                    end
                end
                READY:begin                     // 等 2 秒
                    if(timer==8'd119)begin
                        state<=PLAY;
                        timer<=8'd0;
                    end
                    else timer<=timer+1'b1;
                end
                PLAY:begin
                    if(caught)begin            // 被抓優先
                        state<=DEAD;
                        timer<=8'd0;
                        lives<=lives-1'b1;
                    end
                    else if(beannum==9'd0)begin
                        state<=WIN;
                        timer<=8'd0;
                    end
                    else if(press)begin
                        state<=PAUSE;
                    end
                end
                PAUSE:begin
                    if(press)state<=PLAY;
                end
                DEAD:begin                      // 停 1 秒
                    if(timer==8'd59)begin
                        timer<=8'd0;
                        respawn<=1'b1;
                        if(lives==2'd0)state<=OVER;
                        else state<=READY;
                    end
                    else timer<=timer+1'b1;
                end
                WIN:begin
                    if (timer==8'd119)begin
                        timer<=8'd0;
                        respawn<=1'b1;
                        refill<=1'b1;
                        state<=READY;
                    end
                    else timer<=timer+1'b1;
                end
                OVER:begin
                    if (press)begin
                        state<=IDLE;
                        lives<=2'd3;
                        respawn<=1'b1;
                        refill<=1'b1;
                    end
                end
                default:state<=IDLE;
            endcase
        end
    end

    //分數：吃一顆 +10
    always @(posedge clk or negedge reset)begin
        if (!reset)begin
            score<=16'h0000;
        end
        else if(state==OVER&&press)begin
            score<=16'h0000;           // 重新開始時歸零
        end
        else if(ate)begin
            if (score[7:4]!=4'd9)
                score[7:4]<=score[7:4]+1'b1;
            else begin
                score[7:4]<=4'd0;
                if (score[11:8]!=4'd9)
                    score[11:8]<=score[11:8]+1'b1;
                else begin
                    score[11:8]<=4'd0;
                    if (score[15:12]!=4'd9)
                        score[15:12]<=score[15:12]+1'b1;
                    else
                        score[15:12]<=4'd0;
                end
            end
        end
    end
endmodule

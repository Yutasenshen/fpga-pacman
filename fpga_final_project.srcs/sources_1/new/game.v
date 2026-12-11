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
    input atepower,//ate a power pellet (1-cycle pulse from maze)
    input [8:0]beannum,
    output run,
    output reg respawn,
    output reg refill,
    output reg [2:0]state,
    output reg [1:0]lives,
    output reg [15:0]score,
    output fright1,//ghost 1 is blue now (can be eaten)
    output fright2,//ghost 2 is blue now
    output pwarn,//less than 1.5 s of power left (render flashes white)
    output g1eaten,//ghost 1 eaten -> back to start (same cycle as g1back)
    output g2eaten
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

    //power pellet: ghosts turn blue for 5 s; touching a blue ghost eats it
    reg [8:0]ptimer;//ticks left (300 ticks of clk_60 = 5 s), 0 = no effect
    reg g1back,g2back;//already eaten during this pellet -> normal ghost after respawn
    wire power=(ptimer!=9'd0);
    assign fright1=power&&!g1back;
    assign fright2=power&&!g2back;
    assign pwarn=power&&(ptimer<9'd90);//90 ticks = 1.5 s
    wire kill1=hit1&&!fright1;//touching a normal ghost -> caught
    wire kill2=hit2&&!fright2;
    wire caught=kill1||kill2;
    wire eatg1=(state==PLAY)&&hit1&&fright1&&!caught;//touching a blue ghost -> eat it (dies if the other one catches at the same time)
    wire eatg2=(state==PLAY)&&hit2&&fright2&&!caught;
    //must not be delayed by a cycle: g1back becomes 1 in the same cycle (ghost turns normal),
    //if the ghost moved back one cycle later it would still overlap Pac-Man -> wrongly counted as caught
    assign g1eaten=eatg1;
    assign g2eaten=eatg2;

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

    //power pellet timer (frozen during PAUSE)
    always @(posedge clk or negedge reset)begin
        if(!reset)begin
            ptimer<=9'd0;g1back<=1'b0;g2back<=1'b0;
        end
        else if(state!=PLAY&&state!=PAUSE)begin   // dead / win / game over -> cancel the effect
            ptimer<=9'd0;g1back<=1'b0;g2back<=1'b0;
        end
        else if(state==PLAY)begin
            if(atepower)begin                     // pellet eaten (again) -> restart 5 s, both ghosts blue
                ptimer<=9'd300;g1back<=1'b0;g2back<=1'b0;
            end
            else begin
                if(power)ptimer<=ptimer-1'b1;
                if(eatg1)g1back<=1'b1;            // an eaten ghost is normal after respawn
                if(eatg2)g2back<=1'b1;
            end
        end
    end

    //score (BCD): dot +10, power pellet +50, ghost +200
    //the ones digit score[3:0] is always 0, so adding starts at the tens digit
    wire [3:0]add_t=atepower?4'd5:ate?4'd1:4'd0;                     // amount added to the tens digit
    wire [3:0]add_h=(eatg1&&eatg2)?4'd4:(eatg1||eatg2)?4'd2:4'd0;    // amount added to the hundreds digit (one ghost = 2)
    wire [4:0]sum_t=score[7:4]+add_t;                                // tens sum (max 9+5=14)
    wire c_t=(sum_t>5'd9);                                           // tens carry
    wire [4:0]new_t=c_t?(sum_t-5'd10):sum_t;
    wire [4:0]sum_h=score[11:8]+add_h+c_t;                           // hundreds sum (max 9+4+1=14)
    wire c_h=(sum_h>5'd9);                                           // hundreds carry
    wire [4:0]new_h=c_h?(sum_h-5'd10):sum_h;
    wire [4:0]sum_k=score[15:12]+c_h;                                // thousands
    wire [4:0]new_k=(sum_k>5'd9)?5'd0:sum_k;                         // above 9990 -> thousands wraps to 0
    always @(posedge clk or negedge reset)begin
        if (!reset)begin
            score<=16'h0000;
        end
        else if(state==OVER&&press)begin
            score<=16'h0000;           // 重新開始時歸零
        end
        else if(add_t!=4'd0||add_h!=4'd0)begin
            score<={new_k[3:0],new_h[3:0],new_t[3:0],4'd0};
        end
    end
endmodule

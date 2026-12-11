`timescale 1ns / 1ps
// =====================================================================
// sound.v: sound effects (EGo1 audio_pwm_o -> on-board low-pass filter -> headphone jack)
//   How it works:
//     1. In the clk_60 domain, collect events: dot, power pellet, ghost, intro, death, win
//     2. Sync the events to 100 MHz (two flip-flops), detect rising edges -> start a sound
//     3. Each sound is a list of notes (lookup table): note = frequency (half period) + length (ms)
//     4. A counter counts the half period to make a square wave; a fast PWM lowers the volume
//   Only one sound plays at a time; a higher priority sound interrupts a lower one:
//     intro / death / win > ghost > power pellet > dot
// =====================================================================
module sound#(
    parameter MS_COUNT=17'd100000,  // 100 MHz cycles per 1 ms (make it smaller to speed up simulation)
    parameter VOLUME=8'd64          // volume: 0~255 (64 = 25%)
    )(
    input clk,                      // 100 MHz (sys_clk_in)
    input clk60,                    // clk_60 of the game logic
    input reset,
    input [2:0]state,               // game state (from game)
    input ate,                      // ate a dot (maze)
    input atepower,                 // ate a power pellet (maze)
    input geaten,                   // ate a ghost (g1eaten | g2eaten from game)
    output audio_pwm_o,             // to pin T1
    output audio_sd_o               // to pin M6: amp shutdown, active low -> drive 1 to keep the amp on
    );
    localparam IDLE=3'd0,READY=3'd1,PLAY=3'd2,PAUSE=3'd3,DEAD=3'd4,WIN=3'd5,OVER=3'd6;
    localparam S_WAKA_A=3'd0,S_WAKA_B=3'd1,S_POWER=3'd2,S_GHOST=3'd3,S_DEATH=3'd4,S_INTRO=3'd5,S_WIN=3'd6;
    assign audio_sd_o=1'b1;

    //===================== 1. clk_60 side: collect events =====================
    reg [2:0]state_d;//state of the previous tick, to detect entering a state
    reg [5:0]ev60;//{intro, death, win, ghost, pellet, dot}; registered so there are no glitches
    always @(posedge clk60 or negedge reset)begin
        if(!reset)begin
            state_d<=IDLE;ev60<=6'd0;
        end
        else begin
            state_d<=state;
            ev60[5]<=(state==READY)&&(state_d==IDLE);   // game start (IDLE -> READY)
            ev60[4]<=(state==DEAD)&&(state_d!=DEAD);    // just caught
            ev60[3]<=(state==WIN)&&(state_d!=WIN);      // just won
            ev60[2]<=geaten;
            ev60[1]<=atepower;
            ev60[0]<=ate&&!atepower;                    // a pellet also sets ate=1, count it only once
        end
    end

    //===================== 2. sync to 100 MHz, detect rising edges =====================
    //one clk_60 tick lasts 16.7 ms so 100 MHz always sees it; two flip-flops avoid metastability
    reg [5:0]s1,s2,s3;
    always @(posedge clk or negedge reset)begin
        if(!reset)begin s1<=6'd0;s2<=6'd0;s3<=6'd0;end
        else begin s1<=ev60;s2<=s1;s3<=s2;end
    end
    wire [5:0]rise=s2&~s3;//the cycle where it goes 0 -> 1

    //===================== 3. note table: {sound id, note index} -> {last, length ms, half period} =====================
    //half period = 100,000,000 / (2 x frequency), e.g. 500 Hz -> 100000; 0 = rest (silent)
    function [29:0]note;
        input [2:0]sid;
        input [3:0]step;
        begin
            case({sid,step})
            // ---- 0: WAKA_A, dot "wa": sliding down ----
            {3'd0,4'd0 }:note={1'b0,10'd20 ,19'd100000};  // 500 Hz, 20 ms
            {3'd0,4'd1 }:note={1'b0,10'd20 ,19'd119048};  // 420 Hz, 20 ms
            {3'd0,4'd2 }:note={1'b1,10'd20 ,19'd142857};  // 350 Hz, 20 ms, last
            // ---- 1: WAKA_B, dot "ka": sliding up (alternates with WAKA_A) ----
            {3'd1,4'd0 }:note={1'b0,10'd20 ,19'd142857};  // 350 Hz, 20 ms
            {3'd1,4'd1 }:note={1'b0,10'd20 ,19'd119048};  // 420 Hz, 20 ms
            {3'd1,4'd2 }:note={1'b1,10'd20 ,19'd100000};  // 500 Hz, 20 ms, last
            // ---- 2: POWER, power pellet: four rising notes ----
            {3'd2,4'd0 }:note={1'b0,10'd40 ,19'd83333 };  // 600 Hz, 40 ms
            {3'd2,4'd1 }:note={1'b0,10'd40 ,19'd62500 };  // 800 Hz, 40 ms
            {3'd2,4'd2 }:note={1'b0,10'd40 ,19'd50000 };  // 1000 Hz, 40 ms
            {3'd2,4'd3 }:note={1'b1,10'd60 ,19'd41667 };  // 1200 Hz, 60 ms, last
            // ---- 3: GHOST, ate a ghost: 300 Hz rising to 1500 Hz ----
            {3'd3,4'd0 }:note={1'b0,10'd25 ,19'd166667};  // 300 Hz, 25 ms
            {3'd3,4'd1 }:note={1'b0,10'd25 ,19'd125000};  // 400 Hz, 25 ms
            {3'd3,4'd2 }:note={1'b0,10'd25 ,19'd100000};  // 500 Hz, 25 ms
            {3'd3,4'd3 }:note={1'b0,10'd25 ,19'd83333 };  // 600 Hz, 25 ms
            {3'd3,4'd4 }:note={1'b0,10'd25 ,19'd71429 };  // 700 Hz, 25 ms
            {3'd3,4'd5 }:note={1'b0,10'd25 ,19'd62500 };  // 800 Hz, 25 ms
            {3'd3,4'd6 }:note={1'b0,10'd25 ,19'd55556 };  // 900 Hz, 25 ms
            {3'd3,4'd7 }:note={1'b0,10'd25 ,19'd50000 };  // 1000 Hz, 25 ms
            {3'd3,4'd8 }:note={1'b0,10'd25 ,19'd45455 };  // 1100 Hz, 25 ms
            {3'd3,4'd9 }:note={1'b0,10'd25 ,19'd41667 };  // 1200 Hz, 25 ms
            {3'd3,4'd10}:note={1'b0,10'd25 ,19'd38462 };  // 1300 Hz, 25 ms
            {3'd3,4'd11}:note={1'b0,10'd25 ,19'd35714 };  // 1400 Hz, 25 ms
            {3'd3,4'd12}:note={1'b1,10'd25 ,19'd33333 };  // 1500 Hz, 25 ms, last
            // ---- 4: DEATH, caught: 900 Hz falling to 200 Hz, then one low note ----
            {3'd4,4'd0 }:note={1'b0,10'd50 ,19'd55556 };  // 900 Hz, 50 ms
            {3'd4,4'd1 }:note={1'b0,10'd50 ,19'd58824 };  // 850 Hz, 50 ms
            {3'd4,4'd2 }:note={1'b0,10'd50 ,19'd62500 };  // 800 Hz, 50 ms
            {3'd4,4'd3 }:note={1'b0,10'd50 ,19'd66667 };  // 750 Hz, 50 ms
            {3'd4,4'd4 }:note={1'b0,10'd50 ,19'd71429 };  // 700 Hz, 50 ms
            {3'd4,4'd5 }:note={1'b0,10'd50 ,19'd76923 };  // 650 Hz, 50 ms
            {3'd4,4'd6 }:note={1'b0,10'd50 ,19'd83333 };  // 600 Hz, 50 ms
            {3'd4,4'd7 }:note={1'b0,10'd50 ,19'd90909 };  // 550 Hz, 50 ms
            {3'd4,4'd8 }:note={1'b0,10'd50 ,19'd100000};  // 500 Hz, 50 ms
            {3'd4,4'd9 }:note={1'b0,10'd50 ,19'd111111};  // 450 Hz, 50 ms
            {3'd4,4'd10}:note={1'b0,10'd50 ,19'd125000};  // 400 Hz, 50 ms
            {3'd4,4'd11}:note={1'b0,10'd50 ,19'd142857};  // 350 Hz, 50 ms
            {3'd4,4'd12}:note={1'b0,10'd50 ,19'd166667};  // 300 Hz, 50 ms
            {3'd4,4'd13}:note={1'b0,10'd50 ,19'd200000};  // 250 Hz, 50 ms
            {3'd4,4'd14}:note={1'b0,10'd50 ,19'd250000};  // 200 Hz, 50 ms
            {3'd4,4'd15}:note={1'b1,10'd100,19'd333333};  // 150 Hz, 100 ms, last
            // ---- 5: INTRO, game start (our own short tune) ----
            {3'd5,4'd0 }:note={1'b0,10'd120,19'd95557 };  // C5 523 Hz, 120 ms
            {3'd5,4'd1 }:note={1'b0,10'd120,19'd75843 };  // E5 659 Hz, 120 ms
            {3'd5,4'd2 }:note={1'b0,10'd120,19'd63776 };  // G5 784 Hz, 120 ms
            {3'd5,4'd3 }:note={1'b0,10'd240,19'd47778 };  // C6 1046 Hz, 240 ms
            {3'd5,4'd4 }:note={1'b0,10'd60 ,19'd0     };  // rest, 60 ms
            {3'd5,4'd5 }:note={1'b0,10'd120,19'd63776 };  // G5 784 Hz, 120 ms
            {3'd5,4'd6 }:note={1'b0,10'd120,19'd47778 };  // C6 1046 Hz, 120 ms
            {3'd5,4'd7 }:note={1'b1,10'd360,19'd37922 };  // E6 1319 Hz, 360 ms, last
            // ---- 6: WIN, level clear (our own short tune) ----
            {3'd6,4'd0 }:note={1'b0,10'd100,19'd63776 };  // G5 784 Hz, 100 ms
            {3'd6,4'd1 }:note={1'b0,10'd100,19'd47778 };  // C6 1046 Hz, 100 ms
            {3'd6,4'd2 }:note={1'b0,10'd100,19'd37922 };  // E6 1319 Hz, 100 ms
            {3'd6,4'd3 }:note={1'b0,10'd300,19'd31888 };  // G6 1568 Hz, 300 ms
            {3'd6,4'd4 }:note={1'b0,10'd100,19'd0     };  // rest, 100 ms
            {3'd6,4'd5 }:note={1'b0,10'd100,19'd37922 };  // E6 1319 Hz, 100 ms
            {3'd6,4'd6 }:note={1'b1,10'd400,19'd31888 };  // G6 1568 Hz, 400 ms, last
            default:note={1'b1,10'd1,19'd0};
            endcase
        end
    endfunction

    //priority of each sound (larger can interrupt smaller)
    function [1:0]prio;
        input [2:0]sid;
        begin
            case(sid)
                S_WAKA_A,S_WAKA_B:prio=2'd0;
                S_POWER:prio=2'd1;
                S_GHOST:prio=2'd2;
                default:prio=2'd3;   // intro, death, win
            endcase
        end
    endfunction

    //===================== player: step through the notes =====================
    reg [16:0]mscnt;//reaching MS_COUNT = 1 ms
    wire mstick=(mscnt==MS_COUNT-1'b1);
    always @(posedge clk or negedge reset)begin
        if(!reset)mscnt<=17'd0;
        else if(mstick)mscnt<=17'd0;
        else mscnt<=mscnt+1'b1;
    end

    reg playing;//a sound is playing
    reg [2:0]sid;//which sound is playing
    reg [3:0]step;//note index
    reg [9:0]msleft;//ms left for this note
    reg [18:0]half;//half period of this note (0 = rest)
    reg last;//is this the last note
    reg waka;//dot sound alternates "wa" / "ka"

    //start a new sound this cycle? which one?
    reg start;
    reg [2:0]newsid;
    always @(*)begin
        start=1'b1;
        if(rise[5])newsid=S_INTRO;
        else if(rise[4])newsid=S_DEATH;
        else if(rise[3])newsid=S_WIN;
        else if(rise[2])newsid=S_GHOST;
        else if(rise[1])newsid=S_POWER;
        else if(rise[0])newsid=waka?S_WAKA_B:S_WAKA_A;
        else begin newsid=S_WAKA_A;start=1'b0;end
        if(playing&&(prio(newsid)<prio(sid)))start=1'b0;   // a more important sound is playing -> do not interrupt
    end

    wire [29:0]first=note(newsid,4'd0);//first note of the new sound
    wire [29:0]next=note(sid,step+1'b1);//next note of the current sound
    always @(posedge clk or negedge reset)begin
        if(!reset)begin
            playing<=1'b0;sid<=S_WAKA_A;step<=4'd0;msleft<=10'd0;half<=19'd0;last<=1'b0;waka<=1'b0;
        end
        else if(start)begin                                // start a new sound: load its first note
            playing<=1'b1;sid<=newsid;step<=4'd0;
            {last,msleft,half}<=first;
            if(newsid==S_WAKA_A||newsid==S_WAKA_B)waka<=~waka;
        end
        else if(playing&&mstick)begin                      // check once every 1 ms
            if(msleft!=10'd1)msleft<=msleft-1'b1;          // note not finished yet
            else if(last)begin playing<=1'b0;half<=19'd0;end   // last note finished -> stop
            else begin                                     // go to the next note
                step<=step+1'b1;
                {last,msleft,half}<=next;
            end
        end
    end

    //===================== 4. square wave + volume =====================
    reg [18:0]tcnt;//half period counter
    reg sq;//square wave
    always @(posedge clk or negedge reset)begin
        if(!reset)begin tcnt<=19'd0;sq<=1'b0;end
        else if(!playing||half==19'd0)begin tcnt<=19'd0;sq<=1'b0;end   // not playing / rest
        else if(tcnt>=half-1'b1)begin tcnt<=19'd0;sq<=~sq;end           // half period reached -> toggle
        else tcnt<=tcnt+1'b1;
    end
    //volume: while the square wave is 1, a 100 MHz / 256 = ~390 kHz PWM outputs 1 only VOLUME/256 of the time
    //390 kHz is far above the on-board filter cutoff, so after filtering the amplitude is smaller
    reg [7:0]pcnt;
    always @(posedge clk or negedge reset)begin
        if(!reset)pcnt<=8'd0;
        else pcnt<=pcnt+1'b1;
    end
    assign audio_pwm_o=playing&&sq&&(pcnt<VOLUME);
endmodule

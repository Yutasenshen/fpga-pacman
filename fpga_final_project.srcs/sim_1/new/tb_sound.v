`timescale 1ns / 1ps
// =====================================================================
// tb_sound: sound test
//   u_fast: MS_COUNT=100 (1 ms = 100 cycles, 1000x faster) -> order, priority, note lengths
//           each note start writes a line to sound_log.txt (time ms, sound id, note index, half period)
//   u_real: real 1 ms -> measures the first dot note (500 Hz) and the volume PWM duty (64/256)
// =====================================================================
module tb_sound;
    reg clk=0, clk60=0, reset=0;
    always #5 clk=~clk;                 // 100 MHz
    always #500 clk60=~clk60;           // clk_60 sped up too (1 us); events are still one tick
    localparam IDLE=3'd0,READY=3'd1,PLAY=3'd2,PAUSE=3'd3,DEAD=3'd4,WIN=3'd5,OVER=3'd6;

    reg [2:0] state=IDLE;
    reg ate=0, atepower=0, geaten=0;
    wire pwm_f, sd_f, pwm_r, sd_r;
    sound #(.MS_COUNT(17'd100)) u_fast(.clk(clk),.clk60(clk60),.reset(reset),.state(state),
        .ate(ate),.atepower(atepower),.geaten(geaten),.audio_pwm_o(pwm_f),.audio_sd_o(sd_f));
    // u_real runs in real time and gets one dot event only (longer sounds would take too long)
    reg ate_r=0;
    sound u_real(.clk(clk),.clk60(clk60),.reset(reset),.state(IDLE),
        .ate(ate_r),.atepower(1'b0),.geaten(1'b0),.audio_pwm_o(pwm_r),.audio_sd_o(sd_r));

    integer errors=0;
    `define FAIL(m) begin errors=errors+1; $display("[FAIL] t=%0t ", $time, m); end

    // ----- send a one-tick event on clk_60 -----
    task ev_ate;   begin @(negedge clk60); ate=1;              @(negedge clk60); ate=0; end endtask
    task ev_power; begin @(negedge clk60); ate=1; atepower=1;  @(negedge clk60); ate=0; atepower=0; end endtask
    task ev_ghost; begin @(negedge clk60); geaten=1;           @(negedge clk60); geaten=0; end endtask
    task wait_ms(input integer n); begin #(n*1000); end endtask   // 1 ms of u_fast = 1000 ns

    // ----- log every note played by u_fast -----
    integer f;
    reg [2:0] start_sid [0:15]; integer nstart=0;
    always @(posedge clk) if(reset) begin
        if(u_fast.start) begin
            start_sid[nstart]=u_fast.newsid; nstart=nstart+1;
            $fwrite(f,"%0d %0d 0 %0d\n", $time/1000, u_fast.newsid, u_fast.first[18:0]);
        end
        else if(u_fast.playing && u_fast.mstick && u_fast.msleft==1 && !u_fast.last)
            $fwrite(f,"%0d %0d %0d %0d\n", $time/1000+1, u_fast.sid, u_fast.step+1, u_fast.next[18:0]);
        else if(u_fast.playing && u_fast.mstick && u_fast.msleft==1 && u_fast.last)
            $fwrite(f,"%0d -1 0 0\n", $time/1000+1);
    end

    // ----- u_real: measure square wave period and PWM duty -----
    integer t_last=0, per=0, n_edge=0, hi=0, on=0;
    always @(posedge u_real.sq) begin
        if(t_last!=0 && n_edge<3) begin per=$time-t_last; n_edge=n_edge+1; end
        t_last=$time;
    end
    always @(posedge clk) if(u_real.sq) begin on=on+1; if(pwm_r) hi=hi+1; end

    integer i;
    reg [2:0] expect_sid [0:7];
    initial begin
        f=$fopen("sound_log.txt","w");
        repeat(3) @(posedge clk); reset=1;
        if(sd_f!==1'b1) `FAIL("audio_sd_o should always be 1")

        // intro: IDLE -> READY; a dot during the intro must not interrupt it
        @(negedge clk60); state=READY;
        wait_ms(300); ev_ate;
        wait_ms(1100); @(negedge clk60); state=PLAY;
        // two dots: "wa" then "ka"
        wait_ms(100); ev_ate; wait_ms(100); ev_ate; wait_ms(100);
        // power pellet, then a ghost halfway -> ghost sound interrupts
        ev_power; wait_ms(80); ev_ghost; wait_ms(400);
        // caught
        @(negedge clk60); state=DEAD; wait_ms(1000);
        @(negedge clk60); state=READY; wait_ms(100);  // DEAD -> READY is not a game start, no sound
        @(negedge clk60); state=PLAY; wait_ms(100);
        // level clear
        @(negedge clk60); state=WIN; wait_ms(1300);
        $fclose(f);

        expect_sid[0]=5; expect_sid[1]=0; expect_sid[2]=1; expect_sid[3]=2;
        expect_sid[4]=3; expect_sid[5]=4; expect_sid[6]=6;
        $display("sounds started (%0d):", nstart);
        for(i=0;i<nstart;i=i+1) $display("   %0d: sound %0d", i, start_sid[i]);
        if(nstart!=7) `FAIL("wrong number of sounds (expected 7: intro, wa, ka, pellet, ghost, death, win)")
        for(i=0;i<7 && i<nstart;i=i+1) if(start_sid[i]!=expect_sid[i]) `FAIL("wrong sound order")

        // real time: first dot note is 500 Hz -> period 2 ms
        @(negedge clk60); ate_r=1; @(negedge clk60); ate_r=0;
        wait(n_edge==3);
        $display("u_real: period = %0d ns (expect 2000000), PWM duty = %0d/%0d = ~%0d%% (expect 25%%)", per, hi, on, hi*100/on);
        if(per!=2000000) `FAIL("wrong square wave frequency")
        if(hi*256/on<63 || hi*256/on>65) `FAIL("wrong volume PWM duty")
        if(errors==0) $display("PASS: all checks passed"); else $display("FAIL: %0d errors", errors);
        $finish;
    end
endmodule

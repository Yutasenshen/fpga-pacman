`timescale 1ns / 1ps
// =====================================================================
// tb_power: power pellet test (maze + pacman + 2 ghosts + game, no render)
//   Part 1: fixed steps
//     1. Start, walk to the bottom-left pellet -> score +50, ghosts blue, timer 300
//     2. Ghost 1 touches Pac-Man while blue -> eaten, back to start, +200, no life lost
//     3. At 90 ticks left -> pwarn; at 0 -> ghosts normal again
//     4. Normal ghost 2 touches Pac-Man -> caught, one life lost
//   Part 2: random buttons for 200000 ticks, checking continuously:
//     no wall crossing, score is valid BCD, score = 10 x dots + 50 x pellets + 200 x ghosts
// clk is 10 ns here instead of clk_60 (faster simulation, same logic)
// =====================================================================
module tb_power;
    reg clk=0, reset=0;
    reg [4:0] btn=0;
    always #5 clk=~clk;

    // ----- same wiring as top.v -----
    wire [9:0] pacx, pacy, g1x, g1y, g2x, g2y;
    wire [1:0] pacdir, g1dir, g2dir;
    wire [4:0] rrow, prow, p2row, eatrow, g1row, g2row;
    wire [5:0] rcol, pcol, p2col, eatcol, g1col, g2col;
    wire rwall, rbean, rpower, pwall, pwall2, eat, ate, atepower;
    wire [3:0] g1wall, g2wall;
    wire [8:0] beannum;
    wire run, respawn, refill;
    wire [2:0] state;
    wire [1:0] lives;
    wire [15:0] score;
    wire fright1, fright2, pwarn, g1eaten, g2eaten;
    assign rrow=5'd0; assign rcol=6'd0;

    maze u_maze(.clk(clk),.reset(reset),
        .rrow(rrow),.rcol(rcol),.rwall(rwall),.rbean(rbean),.rpower(rpower),
        .prow(prow),.pcol(pcol),.pwall(pwall),
        .eat(eat),.eatrow(eatrow),.eatcol(eatcol),.ate(ate),.atepower(atepower),
        .refill(refill),.beannum(beannum),
        .p2row(p2row),.p2col(p2col),.pwall2(pwall2),
        .g1row(g1row),.g1col(g1col),.g1wall(g1wall),
        .g2row(g2row),.g2col(g2col),.g2wall(g2wall));
    pacman u_pac(.clk(clk),.reset(reset),.btn(btn),.run(run),.respawn(respawn),
        .pacx(pacx),.pacy(pacy),.pacdir(pacdir),
        .prow(prow),.pcol(pcol),.pwall(pwall),
        .p2row(p2row),.p2col(p2col),.pwall2(pwall2),
        .eat(eat),.eatrow(eatrow),.eatcol(eatcol));
    ghost #(.STARTX(10'd304),.STARTY(10'd176),.SEED(8'h5A)) u_g1(.clk(clk),.reset(reset),
        .run(run),.respawn(respawn),.fright(fright1),.eaten(g1eaten),.pacx(pacx),.pacy(pacy),
        .gx(g1x),.gy(g1y),.gdir(g1dir),.grow(g1row),.gcol(g1col),.gwall(g1wall));
    ghost #(.STARTX(10'd320),.STARTY(10'd176),.SEED(8'hC3)) u_g2(.clk(clk),.reset(reset),
        .run(run),.respawn(respawn),.fright(fright2),.eaten(g2eaten),.pacx(pacx),.pacy(pacy),
        .gx(g2x),.gy(g2y),.gdir(g2dir),.grow(g2row),.gcol(g2col),.gwall(g2wall));
    game u_game(.clk(clk),.reset(reset),.btn_center(btn[2]),
        .pacx(pacx),.pacy(pacy),.g1x(g1x),.g1y(g1y),.g2x(g2x),.g2y(g2y),
        .ate(ate),.atepower(atepower),.beannum(beannum),
        .run(run),.respawn(respawn),.refill(refill),.state(state),.lives(lives),.score(score),
        .fright1(fright1),.fright2(fright2),.pwarn(pwarn),.g1eaten(g1eaten),.g2eaten(g2eaten));

    localparam IDLE=3'd0,READY=3'd1,PLAY=3'd2,PAUSE=3'd3,DEAD=3'd4,WIN=3'd5,OVER=3'd6;
    integer errors=0;
    // check failed: count the error and print the message
    `define FAIL(m) begin errors=errors+1; $display("[FAIL] t=%0t ", $time, m); end
    function integer bcd2int(input [15:0] s); bcd2int=s[15:12]*1000+s[11:8]*100+s[7:4]*10+s[3:0]; endfunction

    task press_center; begin btn[2]=1; @(posedge clk); @(posedge clk); btn[2]=0; @(posedge clk); end endtask

    integer i, s0, t, n_power=0, n_geat=0, n_dead=0, n_win=0, ref_score=0;
    reg checking=0;

    // ----- continuous checks: reference score model + walls + BCD -----
    always @(posedge clk) if(checking) begin
        // reference score model (looks at the same events as game.v)
        if(state==OVER && u_game.press) ref_score = 0;   // game.v uses the synced, edge-detected press
        else begin
            if(atepower) ref_score = ref_score + 50;
            else if(ate) ref_score = ref_score + 10;
            if(u_game.eatg1) ref_score = ref_score + 200;
            if(u_game.eatg2) ref_score = ref_score + 200;
            ref_score = ref_score % 10000;
        end
        if(atepower) n_power=n_power+1;
        if(g1eaten) n_geat=n_geat+1;
        if(g2eaten) n_geat=n_geat+1;
    end
    always @(negedge clk) if(checking) begin
        if(bcd2int(score)!=ref_score) begin `FAIL("score differs from the reference model") $display("   score=%h ref=%0d", score, ref_score); ref_score=bcd2int(score); end
        if(score[3:0]!=0 || score[7:4]>9 || score[11:8]>9 || score[15:12]>9) `FAIL("score is not valid BCD")
        // no wall crossing: the cells under the 16x16 sprite corners must not be walls
        if(u_maze.wallmap[pacy[8:4]][39-pacx[9:4]] || u_maze.wallmap[(pacy+15)>>4][39-((pacx+15)>>4)]) `FAIL("Pac-Man inside a wall")
        if(u_maze.wallmap[g1y[8:4]][39-g1x[9:4]] || u_maze.wallmap[(g1y+15)>>4][39-((g1x+15)>>4)]) `FAIL("ghost 1 inside a wall")
        if(u_maze.wallmap[g2y[8:4]][39-g2x[9:4]] || u_maze.wallmap[(g2y+15)>>4][39-((g2x+15)>>4)]) `FAIL("ghost 2 inside a wall")
        if(fright1 && !u_game.power) `FAIL("ghost is blue without a power pellet")
    end
    always @(posedge clk) if(checking) begin
        if(state==PLAY && u_game.caught) n_dead=n_dead+1;
        if(state==PLAY && beannum==0) n_win=n_win+1;
    end

    // safety net: stop and print the state if stuck too long
    initial begin #20000000 $display("[TIMEOUT] state=%0d pac=(%0d,%0d) btn=%b ptimer=%0d", state, pacx, pacy, btn, u_game.ptimer); $finish; end

    initial begin
        repeat(3) @(posedge clk); reset=1; @(posedge clk);
        checking=1;

        // ===== 1. start, walk to the bottom-left power pellet =====
        // park both ghosts top-right so they cannot interfere with part 1
        force u_g1.gx=10'd608; force u_g1.gy=10'd48;
        force u_g2.gx=10'd592; force u_g2.gy=10'd48;
        press_center;
        wait(state==PLAY);
        btn[3]=1;                                 // hold left
        wait(pacx==10'd16); @(posedge clk);
        btn[3]=0; btn[1]=1;                       // reached column 1 -> hold down
        wait(atepower==1); @(negedge clk);
        s0=bcd2int(score);                        // score updates on the next posedge, remember it first
        btn[1]=0;
        @(posedge clk); @(negedge clk);
        $display("1. power pellet eaten: pac at row %0d col %0d, ptimer=%0d fright1=%b fright2=%b", pacy>>4, pacx>>4, u_game.ptimer, fright1, fright2);
        if(bcd2int(score)-s0!=50) `FAIL("power pellet is not +50")
        if(!(fright1&&fright2)) `FAIL("ghosts did not turn blue")
        if(u_game.ptimer<9'd298) `FAIL("ptimer did not start at 300")
        if(u_maze.beanmap[28][39-1]!=0) `FAIL("power pellet still on the map")

        // ===== 2. blue ghost 1 touches Pac-Man -> eaten =====
        release u_g1.gx; release u_g1.gy;
        s0=bcd2int(score);
        // release right after force: the reg keeps the value, so the ghost's own logic can send it home on the next posedge
        @(negedge clk); force u_g1.gx=pacx; force u_g1.gy=pacy; #1 release u_g1.gx; release u_g1.gy;
        @(posedge clk); @(negedge clk);
        $display("2. ghost 1 eaten: state=%0d lives=%0d score added=%0d ghost 1 at (%0d,%0d) fright1=%b fright2=%b",
                 state, lives, bcd2int(score)-s0, g1x, g1y, fright1, fright2);
        if(state!=PLAY) `FAIL("not PLAY after eating a ghost")
        if(lives!=3) `FAIL("lost a life when eating a ghost")
        if(bcd2int(score)-s0!=200) `FAIL("ghost is not +200")
        if(!(g1x==304&&g1y==176)) `FAIL("ghost 1 not back at start")
        if(fright1) `FAIL("eaten ghost 1 should be normal")
        if(!fright2) `FAIL("ghost 2 should still be blue")

        // ===== 3. timer: pwarn and end =====
        wait(pwarn==1); $display("3. ptimer when pwarn turns on = %0d", u_game.ptimer);
        if(u_game.ptimer!=9'd89) `FAIL("pwarn did not start at 90 ticks left")
        t=0; while(fright2) begin @(posedge clk); t=t+1; end
        $display("   power pellet ended %0d ticks later, fright2=%b", t, fright2);

        // ===== 4. normal ghost 2 touches Pac-Man -> caught =====
        @(negedge clk); force u_g2.gx=pacx; force u_g2.gy=pacy; #1 release u_g2.gx; release u_g2.gy;
        @(posedge clk); @(negedge clk);
        $display("4. touched normal ghost 2: state=%0d (4=DEAD) lives=%0d", state, lives);
        if(state!=DEAD) `FAIL("not dead after touching a normal ghost")
        if(lives!=2) `FAIL("no life lost")
        wait(respawn==1); @(posedge clk); @(negedge clk);
        if(!(g2x==320&&g2y==176)) `FAIL("ghost 2 not at start after respawn")

        // ===== part 2: random buttons =====
        $display("--- random test, 200000 ticks ---");
        for(i=0;i<200000;i=i+1) begin
            @(negedge clk);
            if(i%40==0) begin btn=0; case($random%4) 0:btn[0]=1; 1:btn[1]=1; 2:btn[3]=1; default:btn[4]=1; endcase end
            if((state==OVER||state==IDLE) && i%200==0) btn[2]=1;   // game over / idle screen -> press center to restart
            if(i%200==2) btn[2]=0;
        end
        checking=0;
        $display("random part: %0d power pellets, %0d ghosts eaten, %0d times caught", n_power, n_geat, n_dead);
        if(errors==0) $display("PASS: all checks passed"); else $display("FAIL: %0d errors", errors);
        $finish;
    end
endmodule

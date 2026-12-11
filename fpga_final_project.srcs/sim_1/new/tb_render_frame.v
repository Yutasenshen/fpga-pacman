`timescale 1ns / 1ps
// =====================================================================
// tb_render_frame: save full 640x480 frames drawn by render as frame_X.ppm
//   frame A: PLAY, pellets on, ghost 1 blue, ghost 2 normal; Pac-Man facing right
//   frame B: blink=1 and pwarn=1 -> pellets off, blue ghost white; Pac-Man facing down
//   frame C: Pac-Man facing left    frame D: Pac-Man facing up
//   .ppm files open in GIMP, IrfanView or an online converter
//   for the ROM version in iverilog, also compile tools/iverilog/sprite_rom_model.v
//   and run in the folder with sprite_sim.mem; add -DNOROM to test USE_ROM=0
// =====================================================================
module tb_render_frame;
    reg clk=0, reset=0;
    always #20 clk=~clk;                          // 25 MHz

    wire hsync, vsync, video_on;
    wire [9:0] xpos, ypos;
    vga u_vga(.clk(clk),.reset(reset),.hsync(hsync),.vsync(vsync),.xpos(xpos),.ypos(ypos),.video_on(video_on));

    wire [4:0] rrow; wire [5:0] rcol;
    wire rwall, rbean, rpower;
    wire [3:0] dummy4; wire dummy;
    maze u_maze(.clk(clk),.reset(reset),
        .rrow(rrow),.rcol(rcol),.rwall(rwall),.rbean(rbean),.rpower(rpower),
        .prow(5'd0),.pcol(6'd0),.pwall(),
        .eat(1'b0),.eatrow(5'd0),.eatcol(6'd0),.ate(),.atepower(),
        .refill(1'b0),.beannum(),
        .p2row(5'd0),.p2col(6'd0),.pwall2(),
        .g1row(5'd5),.g1col(6'd5),.g1wall(),
        .g2row(5'd5),.g2col(6'd5),.g2wall());

    reg pwarn=0;
    // Pac-Man positions all have pacx[2]^pacy[2]=1 -> mouth open, so the mouth direction is tested
    reg [9:0] pacx=10'd308, pacy=10'd368;
    reg [1:0] pacdir=2'd0;
    wire [3:0] r, g, b;
`ifdef NOROM
    defparam u_render.USE_ROM=0;
`endif
    render u_render(.clk(clk),.reset(reset),
        .xpos(xpos),.ypos(ypos),.video_on(video_on),
        .rrow(rrow),.rcol(rcol),.rwall(rwall),.rbean(rbean),
        .pacx(pacx),.pacy(pacy),.pacdir(pacdir),
        .g1x(10'd96),.g1y(10'd368),.g2x(10'd480),.g2y(10'd368),  // both ghosts on row 23
        .state(3'd2),.lives(2'd3),                           // PLAY, 3 lives
        .rpower(rpower),.fright1(1'b1),.fright2(1'b0),.pwarn(pwarn),
        .r(r),.g(g),.b(b));

    // render output is 1 cycle late, so remember the previous coordinates
    reg [9:0] xp, yp; reg vo;
    always @(posedge clk) begin xp<=xpos; yp<=ypos; vo<=video_on; end
    reg [11:0] pix [0:640*480-1];
    always @(negedge clk) if(vo) pix[yp*640+xp] = {r,g,b};

    integer f, i;
    task save(input [8*16-1:0] name); begin
        f=$fopen(name,"w");
        $fwrite(f,"P3\n640 480\n15\n");
        for(i=0;i<640*480;i=i+1) $fwrite(f,"%0d %0d %0d\n", pix[i][11:8], pix[i][7:4], pix[i][3:0]);
        $fclose(f);
    end endtask

    initial begin
        repeat(3) @(posedge clk); reset=1;
        // frame A: wait for one whole frame (800x525 cycles)
        force u_render.frame=6'd0;                // blink=0
        repeat(800*525+10) @(posedge clk);
        save("frame_A.ppm");
        // frame B: blink=1 (frame[4]), pwarn=1, Pac-Man down
        force u_render.frame=6'd16; pwarn=1; pacx=10'd304; pacy=10'd372; pacdir=2'd1;
        repeat(800*525+10) @(posedge clk);
        save("frame_B.ppm");
        // frame C: Pac-Man left
        force u_render.frame=6'd0; pwarn=0; pacx=10'd300; pacy=10'd368; pacdir=2'd2;
        repeat(800*525+10) @(posedge clk);
        save("frame_C.ppm");
        // frame D: Pac-Man up
        pacx=10'd304; pacy=10'd364; pacdir=2'd3;
        repeat(800*525+10) @(posedge clk);
        save("frame_D.ppm");
        $display("frame_A..D.ppm written");
        $finish;
    end
endmodule

`timescale 1ns / 1ps
module top(
    input sys_clk_in,           // 100 MHz（P17）
    input sys_rst_n,            // 重置，按下 = 0（P15）
    input [4:0] btn_pin,        // [0]右 [1]下 [2]中 [3]左 [4]上
    output [7:0] seg_cs,
    output [7:0] seg_data_0,
    output [7:0] seg_data_1,
    output vga_hs_pin,
    output vga_vs_pin,
    output [3:0] vga_R_Data_pin,
    output [3:0] vga_G_Data_pin,
    output [3:0] vga_B_Data_pin,
    output audio_pwm_o,         // audio PWM (T1) -> on-board filter -> headphone jack
    output audio_sd_o           // audio amp shutdown (M6), 1 = on
    );

    // ===== 時脈 =====
    wire clk_25, clk_1k, clk_1, clk_60;

    clk_wiz_0 u_clk_wiz(                // IP：100 MHz → 25 MHz
        .clk_in1(sys_clk_in),
        .reset(~sys_rst_n),             // IP 的 reset 是高電位有效，所以反相
        .clk_out1(clk_25),
        .locked()
    );

    clock u_clock(
        .clk(sys_clk_in),
        .reset(sys_rst_n),
        .clk_1k(clk_1k),
        .clk_1(clk_1),
        .clk_60(clk_60)
    );

    // ===== VGA 時序 =====
    wire [9:0] xpos, ypos;
    wire video_on;

    vga u_vga(
        .clk(clk_25),
        .reset(sys_rst_n),
        .hsync(vga_hs_pin),
        .vsync(vga_vs_pin),
        .xpos(xpos),
        .ypos(ypos),
        .video_on(video_on)
    );

    // ===== 模組之間的線 =====
    wire [9:0] pacx, pacy, g1x, g1y, g2x, g2y;
    wire [1:0] pacdir, g1dir, g2dir;
    wire [4:0] rrow, prow, p2row, eatrow, g1row, g2row;
    wire [5:0] rcol, pcol, p2col, eatcol, g1col, g2col;
    wire rwall, rbean, pwall, pwall2, eat, ate;
    wire [3:0] g1wall, g2wall;
    wire [8:0] beannum;
    wire run, respawn, refill;
    wire [2:0] state;
    wire [1:0] lives;
    wire [15:0] score;
    wire rpower, atepower;              // power pellet: for render, eaten pulse
    wire fright1, fright2, pwarn;       // ghosts blue, flash white near the end
    wire g1eaten, g2eaten;              // ghost eaten -> back to start

    // ===== 迷宮 =====
    maze u_maze(
        .clk(clk_60),
        .reset(sys_rst_n),
        .rrow(rrow), .rcol(rcol), .rwall(rwall), .rbean(rbean), .rpower(rpower),
        .prow(prow), .pcol(pcol), .pwall(pwall),
        .eat(eat), .eatrow(eatrow), .eatcol(eatcol), .ate(ate), .atepower(atepower),
        .refill(refill), .beannum(beannum),
        .p2row(p2row), .p2col(p2col), .pwall2(pwall2),
        .g1row(g1row), .g1col(g1col), .g1wall(g1wall),
        .g2row(g2row), .g2col(g2col), .g2wall(g2wall)
    );

    // ===== 小精靈 =====
    pacman u_pacman(
        .clk(clk_60),
        .reset(sys_rst_n),
        .btn(btn_pin),
        .run(run),
        .respawn(respawn),
        .pacx(pacx), .pacy(pacy), .pacdir(pacdir),
        .prow(prow), .pcol(pcol), .pwall(pwall),
        .p2row(p2row), .p2col(p2col), .pwall2(pwall2),
        .eat(eat), .eatrow(eatrow), .eatcol(eatcol)
    );

    // ===== 鬼 ×2（起點、亂數種子不同） =====
    ghost #(.STARTX(10'd304), .STARTY(10'd176), .SEED(8'h5A)) u_ghost1(
        .clk(clk_60),
        .reset(sys_rst_n),
        .run(run),
        .respawn(respawn),
        .fright(fright1), .eaten(g1eaten),
        .pacx(pacx), .pacy(pacy),
        .gx(g1x), .gy(g1y), .gdir(g1dir),
        .grow(g1row), .gcol(g1col), .gwall(g1wall)
    );

    ghost #(.STARTX(10'd320), .STARTY(10'd176), .SEED(8'hC3)) u_ghost2(
        .clk(clk_60),
        .reset(sys_rst_n),
        .run(run),
        .respawn(respawn),
        .fright(fright2), .eaten(g2eaten),
        .pacx(pacx), .pacy(pacy),
        .gx(g2x), .gy(g2y), .gdir(g2dir),
        .grow(g2row), .gcol(g2col), .gwall(g2wall)
    );

    // ===== 遊戲流程 =====
    game u_game(
        .clk(clk_60),
        .reset(sys_rst_n),
        .btn_center(btn_pin[2]),
        .pacx(pacx), .pacy(pacy),
        .g1x(g1x), .g1y(g1y),
        .g2x(g2x), .g2y(g2y),
        .ate(ate),
        .atepower(atepower),
        .beannum(beannum),
        .run(run),
        .respawn(respawn),
        .refill(refill),
        .state(state),
        .lives(lives),
        .score(score),
        .fright1(fright1), .fright2(fright2), .pwarn(pwarn),
        .g1eaten(g1eaten), .g2eaten(g2eaten)
    );

    // ===== 畫面 =====
    render u_render(
        .clk(clk_25),
        .reset(sys_rst_n),
        .xpos(xpos), .ypos(ypos), .video_on(video_on),
        .rrow(rrow), .rcol(rcol), .rwall(rwall), .rbean(rbean),
        .pacx(pacx), .pacy(pacy), .pacdir(pacdir),
        .g1x(g1x), .g1y(g1y), .g2x(g2x), .g2y(g2y),
        .state(state), .lives(lives),
        .rpower(rpower), .fright1(fright1), .fright2(fright2), .pwarn(pwarn),
        .r(vga_R_Data_pin), .g(vga_G_Data_pin), .b(vga_B_Data_pin)
    );

    // ===== 七段顯示器 =====
    segdisplay u_seg(
        .clk(clk_1k),
        .reset(sys_rst_n),
        .lives(lives),
        .score(score),
        .seg_cs(seg_cs),
        .seg_data_0(seg_data_0),
        .seg_data_1(seg_data_1)
    );

    // ===== sound =====
    sound u_sound(
        .clk(sys_clk_in),               // 100 MHz for tone generation
        .clk60(clk_60),                 // game events come from clk_60
        .reset(sys_rst_n),
        .state(state),
        .ate(ate), .atepower(atepower),
        .geaten(g1eaten | g2eaten),
        .audio_pwm_o(audio_pwm_o),
        .audio_sd_o(audio_sd_o)
    );
endmodule

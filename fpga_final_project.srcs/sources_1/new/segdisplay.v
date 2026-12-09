`timescale 1ns / 1ps
// 七段顯示器：8 位數輪流掃描（clk_1k，每位亮 1 ms）
//   最左邊第 0 位：剩幾條命
//   最右邊 4 位  ：分數（BCD）
//   其他位數不亮
module segdisplay(
    input clk,                  // clk_1k
    input reset,
    input [1:0] lives,
    input [15:0] score,         // BCD：千 百 十 個
    output reg [7:0] seg_cs,    // 哪一位亮（1 = 亮）
    output [7:0] seg_data_0,    // 左邊 4 位的段
    output [7:0] seg_data_1     // 右邊 4 位的段
    );
    reg [2:0] pos;              // 現在掃到第幾位：0~7
    reg [4:0] num;              // 要顯示的數字，5'd16 = 不亮

    // ① 每 1 ms 換下一位
    always @(posedge clk or negedge reset) begin
        if (!reset) pos <= 3'd0;
        else        pos <= pos + 1'b1;      // 7 再 +1 自動回到 0
    end

    // ② 這一位要亮哪個數字
    always @(*) begin
        case (pos)
            3'd0: begin seg_cs = 8'b0000_0001; num = {3'b000, lives};      end
            3'd4: begin seg_cs = 8'b0001_0000; num = {1'b0, score[15:12]}; end
            3'd5: begin seg_cs = 8'b0010_0000; num = {1'b0, score[11:8]};  end
            3'd6: begin seg_cs = 8'b0100_0000; num = {1'b0, score[7:4]};   end
            3'd7: begin seg_cs = 8'b1000_0000; num = {1'b0, score[3:0]};   end
            default: begin seg_cs = 8'b0000_0000; num = 5'd16;             end
        endcase
    end

    // ③ 數字 → 七段（1 = 亮），位元順序 {dp, g, f, e, d, c, b, a}
    reg [7:0] seg;
    always @(*) begin
        case (num)
            5'd0: seg = 8'b0011_1111;
            5'd1: seg = 8'b0000_0110;
            5'd2: seg = 8'b0101_1011;
            5'd3: seg = 8'b0100_1111;
            5'd4: seg = 8'b0110_0110;
            5'd5: seg = 8'b0110_1101;
            5'd6: seg = 8'b0111_1101;
            5'd7: seg = 8'b0000_0111;
            5'd8: seg = 8'b0111_1111;
            5'd9: seg = 8'b0110_1111;
            default: seg = 8'b0000_0000;   // 不亮
        endcase
    end

    // 同一時間只有一位亮，左右兩組接同一個段碼就好
    assign seg_data_0 = seg;
    assign seg_data_1 = seg;
endmodule
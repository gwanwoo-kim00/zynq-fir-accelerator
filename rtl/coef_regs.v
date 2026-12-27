module coef_regs (
    input  wire               clk,
    input  wire               rst,
    input  wire               wr_en,     // 1이면 저장
    input  wire        [5:0]  wr_addr,   // 0, 4, 8, ... 28
    input  wire        [31:0] wr_data,   // 저장할 값
    output reg  signed [15:0] c0, c1, c2, c3, c4, c5, c6, c7
);

    always @(posedge clk) begin
        if (rst) begin
            c0 <= 0;
            c1 <= 0;
            c2 <= 0;
            c3 <= 0;
            c4 <= 0;
            c5 <= 0;
            c6 <= 0;
            c7 <= 0;
        end else if (wr_en) begin
            case (wr_addr[5:2])          // 주소 / 4 = 칸 번호
                4'd0: c0 <= wr_data[15:0];
                4'd1: c1 <= wr_data[15:0];
                4'd2: c2 <= wr_data[15:0];
                4'd3: c3 <= wr_data[15:0];
                4'd4: c4 <= wr_data[15:0];
                4'd5: c5 <= wr_data[15:0];
                4'd6: c6 <= wr_data[15:0];
                4'd7: c7 <= wr_data[15:0];
            endcase
        end
    end

endmodule

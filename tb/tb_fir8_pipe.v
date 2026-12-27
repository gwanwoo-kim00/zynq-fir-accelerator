`timescale 1ns/1ps

module tb_fir8_pipe;

    reg                clk, rst, in_valid;
    reg  signed [15:0] in_data;
    reg  signed [15:0] c0, c1, c2, c3, c4, c5, c6, c7;
    wire               out_valid;
    wire signed [34:0] y;

    fir8_pipe dut (
        .clk(clk), .rst(rst),
        .in_valid(in_valid), .in_data(in_data),
        .c0(c0), .c1(c1), .c2(c2), .c3(c3),
        .c4(c4), .c5(c5), .c6(c6), .c7(c7),
        .out_valid(out_valid), .y(y)
    );

    initial clk = 0;
    always #5 clk = ~clk;

    initial begin
        // Test 1: put in 1, then 0. y must show c0 ~ c7 in order.
        c0 = 1; c1 = 2; c2 = 3; c3 = 4;
        c4 = 5; c5 = 6; c6 = 7; c7 = 8;
        rst = 1; in_valid = 0; in_data = 0;
        #20 rst = 0;
        in_valid = 1;
        in_data = 1; #10;
        in_data = 0; #70;
        in_valid = 0;
        #60;

        // Test 2: largest value. last y must be 8589934592.
        $display("--- max test ---");
        c0 = -32768; c1 = -32768; c2 = -32768; c3 = -32768;
        c4 = -32768; c5 = -32768; c6 = -32768; c7 = -32768;
        in_valid = 1;
        in_data = -32768; #80;
        in_valid = 0;
        #50 $finish;
    end

    always @(negedge clk)
        if (out_valid) $display("y = %0d", y);

endmodule

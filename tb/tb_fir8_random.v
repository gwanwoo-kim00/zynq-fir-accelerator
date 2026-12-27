`timescale 1ns/1ps

module tb_fir8_random;

    reg                clk, rst, in_valid;
    reg  signed [15:0] in_data;
    wire               out_valid;
    wire signed [34:0] y;

    reg signed [15:0] coef     [0:7];
    reg signed [15:0] x        [0:999];
    reg signed [34:0] expected [0:999];

    integer i, n, errors;

    fir8 dut (
        .clk(clk), .rst(rst),
        .in_valid(in_valid), .in_data(in_data),
        .c0(coef[0]), .c1(coef[1]), .c2(coef[2]), .c3(coef[3]),
        .c4(coef[4]), .c5(coef[5]), .c6(coef[6]), .c7(coef[7]),
        .out_valid(out_valid), .y(y)
    );

    initial clk = 0;
    always #5 clk = ~clk;

    initial begin
        $readmemh("coef.mem", coef);
        $readmemh("input.mem", x);
        $readmemh("expected.mem", expected);
        if (^coef[7] === 1'bx || ^x[999] === 1'bx || ^expected[999] === 1'bx) begin
            $display("FAIL: .mem file not found");
            $finish;
        end
        n = 0; errors = 0;
        rst = 1; in_valid = 0; in_data = 0;
        #20 rst = 0;

        for (i = 0; i < 1000; i = i + 1) begin
            in_valid = 1; in_data = x[i]; #10;
            if (i % 5 == 4) begin            // rest one clock
                in_valid = 0; #10;
            end
        end
        in_valid = 0;
        #50;

        if (n == 1000 && errors == 0) $display("PASS: 1000 / 1000");
        else $display("FAIL: outputs = %0d, errors = %0d", n, errors);
        $finish;
    end

    always @(negedge clk)
        if (out_valid) begin
            if (^y === 1'bx || y !== expected[n]) begin
                errors = errors + 1;
                if (errors <= 5)
                    $display("n = %0d: y = %0d, expected = %0d", n, y, expected[n]);
            end
            n = n + 1;
        end

endmodule

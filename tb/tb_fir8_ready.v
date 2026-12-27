`timescale 1ns/1ps

// Random stop test: input rests and output stops at random.
module tb_fir8_ready;

    reg                clk, rst, in_valid, out_ready;
    reg  signed [15:0] in_data;
    wire               in_ready, out_valid;
    wire signed [34:0] y;

    reg signed [15:0] coef     [0:7];
    reg signed [15:0] x        [0:999];
    reg signed [34:0] expected [0:999];

    integer sent, got, errors, cycles;

    fir8_ready dut (
        .clk(clk), .rst(rst),
        .in_valid(in_valid), .in_ready(in_ready), .in_data(in_data),
        .c0(coef[0]), .c1(coef[1]), .c2(coef[2]), .c3(coef[3]),
        .c4(coef[4]), .c5(coef[5]), .c6(coef[6]), .c7(coef[7]),
        .out_valid(out_valid), .out_ready(out_ready), .y(y)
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
        sent = 0; got = 0; errors = 0; cycles = 0;
        rst = 1; in_valid = 0; in_data = 0; out_ready = 0;
        #20 rst = 0;
    end

    // Change inputs on the falling edge. Keep in_valid high until accepted.
    always @(negedge clk) if (!rst) begin
        out_ready = ($random & 3) != 0;                       // stop 1 of 4
        if (!in_valid) in_valid = (sent < 1000) && (($random & 7) != 0);
        in_data = in_valid ? x[sent] : 16'sd999;
    end

    // Check on the rising edge.
    always @(posedge clk) if (!rst) begin
        cycles = cycles + 1;
        if (out_valid && out_ready) begin
            if (got >= 1000 || ^y === 1'bx || y !== expected[got]) begin
                errors = errors + 1;
                if (errors <= 5)
                    $display("n = %0d: y = %0d, expected = %0d", got, y, expected[got]);
            end
            got = got + 1;
        end
        if (in_valid && in_ready) begin
            sent = sent + 1;
            in_valid <= 0;
        end
        if (cycles == 3000) begin
            if (sent == 1000 && got == 1000 && errors == 0) $display("PASS: 1000 / 1000");
            else $display("FAIL: sent = %0d, got = %0d, errors = %0d", sent, got, errors);
            $finish;
        end
    end

endmodule

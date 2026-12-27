`timescale 1ns / 1ps
// Writes 8 different values, then checks reset, wr_en = 0 and an unused address.
module tb_coef_regs;
    reg                clk, rst, wr_en;
    reg         [5:0]  wr_addr;
    reg         [31:0] wr_data;
    wire signed [15:0] c0, c1, c2, c3, c4, c5, c6, c7;
    integer            i, errors;

    coef_regs dut (
        .clk(clk), .rst(rst), .wr_en(wr_en), .wr_addr(wr_addr), .wr_data(wr_data),
        .c0(c0), .c1(c1), .c2(c2), .c3(c3), .c4(c4), .c5(c5), .c6(c6), .c7(c7)
    );

    always #5 clk = ~clk;

    task write(input [5:0] addr, input [31:0] data, input en);
        begin
            @(negedge clk);
            wr_en = en; wr_addr = addr; wr_data = data;
            @(negedge clk);
            wr_en = 0;
        end
    endtask

    task check(input integer num, input signed [15:0] value, input signed [15:0] want);
        if (value !== want) begin
            errors = errors + 1;
            $display("c%0d = %0d, expected = %0d", num, value, want);
        end
    endtask

    // Every coefficient must be base * (number + 1).
    task check_all(input integer base);
        begin
            check(0, c0, base * 1); check(1, c1, base * 2);
            check(2, c2, base * 3); check(3, c3, base * 4);
            check(4, c4, base * 5); check(5, c5, base * 6);
            check(6, c6, base * 7); check(7, c7, base * 8);
        end
    endtask

    initial begin
        clk = 0; rst = 1; wr_en = 0; wr_addr = 0; wr_data = 0; errors = 0;
        repeat (2) @(negedge clk);
        rst = 0;
        $display("1. after reset: all 0");
        check_all(0);

        $display("2. write -100, -200, ... -800");
        for (i = 0; i < 8; i = i + 1) write(i * 4, -100 * (i + 1), 1);
        check_all(-100);

        $display("3. wr_en = 0: nothing changes");
        for (i = 0; i < 8; i = i + 1) write(i * 4, 7, 0);
        check_all(-100);

        $display("4. unused address 0x20: nothing changes");
        write(6'h20, 7, 1);
        check_all(-100);

        if (errors == 0) $display("PASS");
        else             $display("FAIL: errors = %0d", errors);
        $finish;
    end
endmodule

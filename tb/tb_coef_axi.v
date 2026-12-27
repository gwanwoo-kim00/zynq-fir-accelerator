`timescale 1ns / 1ps
// Writes 8 coefficients over AXI4-Lite, then reads them 200 times at random times.
module tb_coef_axi;
    localparam N = 200;

    reg                clk, rst;
    reg                awvalid, wvalid, bready;
    wire               awready, wready, bvalid;
    reg         [5:0]  awaddr;
    reg         [31:0] wdata;
    wire        [1:0]  bresp, rresp;
    reg                arvalid, rready, r_wait;
    wire               arready, rvalid;
    reg         [5:0]  araddr;
    wire        [31:0] rdata;
    reg         [31:0] r_old;
    wire signed [15:0] c0, c1, c2, c3, c4, c5, c6, c7;
    integer            i, ar_cnt, r_cnt, cycles, errors;
    reg                go;
    reg         [31:0] want [0:15];     // value of each address / 4
    reg         [31:0] expect;

    coef_axi dut (
        .clk(clk), .rst(rst),
        .awvalid(awvalid), .awready(awready), .awaddr(awaddr),
        .wvalid(wvalid), .wready(wready), .wdata(wdata),
        .bvalid(bvalid), .bready(bready), .bresp(bresp),
        .arvalid(arvalid), .arready(arready), .araddr(araddr),
        .rvalid(rvalid), .rready(rready), .rdata(rdata), .rresp(rresp),
        .c0(c0), .c1(c1), .c2(c2), .c3(c3), .c4(c4), .c5(c5), .c6(c6), .c7(c7)
    );

    always #5 clk = ~clk;

    // Reads: valid stays 1 until ready, read data must stay until rready
    always @(posedge clk) begin
        if (rst || !go) begin
            arvalid <= 0; rready <= 0; r_wait <= 0; araddr <= 0;
            ar_cnt <= 0; r_cnt <= 0;
        end else begin
            rready <= $random;
            if (arvalid && arready) begin
                expect  <= want[araddr[5:2]];
                ar_cnt  <= ar_cnt + 1;
                arvalid <= (ar_cnt + 1 < N) && ($random & 1);
                araddr  <= ($random & 15) * 4;
            end else if (!arvalid)
                arvalid <= (ar_cnt < N) && ($random & 1);

            if (rvalid && rready) begin
                r_cnt <= r_cnt + 1;
                if (rdata !== expect) begin
                    errors = errors + 1;
                    if (errors <= 5)
                        $display("read = %0d, expected = %0d", $signed(rdata), $signed(expect));
                end
            end
            r_wait <= rvalid && !rready;
            r_old  <= rdata;
            if (r_wait && (rvalid !== 1'b1 || rdata !== r_old)) begin
                errors = errors + 1;
                if (errors <= 5) $display("rvalid or rdata changed before rready");
            end
        end
    end

    initial begin
        clk = 0; rst = 1; go = 0; errors = 0; cycles = 0;
        awvalid = 0; wvalid = 0; bready = 1; awaddr = 0; wdata = 0;
        for (i = 0; i < 16; i = i + 1) want[i] = 0;
        repeat (3) @(negedge clk);
        rst = 0;

        for (i = 0; i < 8; i = i + 1) begin
            want[i] = (i % 2 == 0) ? 100 * (i + 1) : -100 * (i + 1);
            @(negedge clk);
            awvalid = 1; wvalid = 1; awaddr = i * 4; wdata = want[i];
            @(posedge clk);
            while (!(awready && wready) && cycles < 1000) begin
                cycles = cycles + 1;
                @(posedge clk);
            end
            @(negedge clk);
            awvalid = 0; wvalid = 0;
            repeat (2) @(negedge clk);
        end

        go = 1; cycles = 0;
        while (cycles < 5000 && r_cnt !== N) begin
            cycles = cycles + 1;
            @(negedge clk);
        end
        repeat (10) @(negedge clk);

        $display("requests = %0d, answers = %0d (each must be %0d)", ar_cnt, r_cnt, N);
        if (ar_cnt === N && r_cnt === N && errors === 0) $display("PASS");
        else $display("FAIL: errors = %0d", errors);
        $finish;
    end
endmodule

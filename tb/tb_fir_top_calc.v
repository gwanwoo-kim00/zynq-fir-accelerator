`timescale 1ns / 1ps
// Whole circuit: coefficients over AXI4-Lite, 1000 samples over AXI4-Stream.
// The expected value is calculated here, so no .mem files are needed.
// Output must be sum(coef * x) / 32768 (rounded down). Both sides stop at random.
module tb_fir_top_calc;
    localparam N = 1000;

    reg         aclk, aresetn;
    reg         awvalid, wvalid;
    wire        awready, wready, bvalid;
    reg  [5:0]  awaddr;
    reg  [31:0] wdata;
    reg         in_valid, out_ready, go;
    wire        in_ready, out_valid, out_last;
    wire [31:0] out_data;
    integer     i, k, sent, got, errors, cycles, first, last;

    reg signed [15:0] coef     [0:7];
    reg signed [15:0] x        [0:N-1];
    reg signed [34:0] expected [0:N-1];
    reg signed [34:0] sum;

    wire signed [34:0] want    = expected[got % N] >>> 15;
    wire signed [15:0] sample  = x[sent % N];

    fir_top dut (
        .aclk(aclk), .aresetn(aresetn),
        .s_axi_awvalid(awvalid), .s_axi_awready(awready), .s_axi_awaddr(awaddr),
        .s_axi_wvalid(wvalid), .s_axi_wready(wready), .s_axi_wdata(wdata),
        .s_axi_bvalid(bvalid), .s_axi_bready(1'b1), .s_axi_bresp(),
        .s_axi_arvalid(1'b0), .s_axi_arready(), .s_axi_araddr(6'd0),
        .s_axi_rvalid(), .s_axi_rready(1'b1), .s_axi_rdata(), .s_axi_rresp(),
        .s_axis_tvalid(in_valid), .s_axis_tready(in_ready),
        .s_axis_tdata({{16{sample[15]}}, sample}),
        .s_axis_tlast(sent % 250 == 249),
        .m_axis_tvalid(out_valid), .m_axis_tready(out_ready),
        .m_axis_tdata(out_data), .m_axis_tlast(out_last)
    );

    always #5 aclk = ~aclk;

    always @(posedge aclk) begin
        if (!go) begin
            in_valid <= 0; out_ready <= 0; sent <= 0; got <= 0; errors <= 0;
        end else begin
            out_ready <= $random;
            if (in_valid && in_ready) begin
                sent     <= sent + 1;
                in_valid <= (sent + 1 < N) && ($random & 1);
            end else if (!in_valid)
                in_valid <= (sent < N) && ($random & 1);

            if (out_valid && out_ready) begin
                got <= got + 1;
                if (got == 0) first <= $signed(out_data);
                last <= $signed(out_data);
                if (^out_data === 1'bx || out_data !== want[31:0] || out_last !== (got % 250 == 249)) begin
                    errors <= errors + 1;
                    if (errors < 5)
                        $display("n = %0d: out = %0d (expected %0d), last = %b",
                                 got, $signed(out_data), want, out_last);
                end
            end
        end
    end

    initial begin
        aclk = 0; aresetn = 0; go = 0; cycles = 0;
        awvalid = 0; wvalid = 0; awaddr = 0; wdata = 0;
        coef[0] = 287;  coef[1] = 1571; coef[2] = 5375; coef[3] = 9151;
        coef[4] = 9151; coef[5] = 5375; coef[6] = 1571; coef[7] = 287;

        // input: smallest, largest, zero, then random values
        for (i = 0; i < N; i = i + 1)
            if      (i < 20)  x[i] = -32768;
            else if (i < 40)  x[i] = 32767;
            else if (i < 100) x[i] = 0;
            else              x[i] = $random;

        for (i = 0; i < N; i = i + 1) begin
            sum = 0;
            for (k = 0; k < 8; k = k + 1)
                if (i >= k) sum = sum + coef[k] * x[i - k];
            expected[i] = sum;
        end
        repeat (3) @(negedge aclk);
        aresetn = 1;

        for (i = 0; i < 8; i = i + 1) begin
            @(negedge aclk);
            awvalid = 1; wvalid = 1; awaddr = i * 4; wdata = coef[i];
            @(posedge aclk);
            while (!(awready && wready) && cycles < 1000) begin
                cycles = cycles + 1;
                @(posedge aclk);
            end
            @(negedge aclk);
            awvalid = 0; wvalid = 0;
            repeat (2) @(negedge aclk);
        end

        go = 1; cycles = 0;
        while (cycles < 20000 && got !== N) begin
            cycles = cycles + 1;
            @(negedge aclk);
        end
        repeat (10) @(negedge aclk);

        if (got === N && errors === 0) $display("PASS: %0d / %0d (first = %0d, last = %0d)", got, N, first, last);
        else $display("FAIL: sent = %0d, got = %0d, errors = %0d", sent, got, errors);
        $finish;
    end
endmodule

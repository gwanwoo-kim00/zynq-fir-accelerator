module fir8_last (
    input wire clk,
    input wire rst,
    input wire in_valid,
    input wire signed [15:0] in_data,
    input wire signed [15:0] c0,
    c1,
    c2,
    c3,
    c4,
    c5,
    c6,
    c7,
    input wire in_last,
    output reg out_last,
    output wire in_ready,
    input wire out_ready,
    output reg out_valid,
    output reg signed [34:0] y
);

    reg signed [15:0] d0, d1, d2, d3, d4, d5, d6, d7;
    reg signed [31:0] m0, m1, m2, m3, m4, m5, m6, m7;
    reg signed [33:0] s0, s1;
    reg v1, v2, v3;
    reg o1, o2, o3;

    always @(posedge clk) begin
        if (rst) begin
            d0 <= 0;
            d1 <= 0;
            d2 <= 0;
            d3 <= 0;
            d4 <= 0;
            d5 <= 0;
            d6 <= 0;
            d7 <= 0;
        end else if (in_valid && in_ready) begin
            d0 <= in_data;
            d1 <= d0;
            d2 <= d1;
            d3 <= d2;
            d4 <= d3;
            d5 <= d4;
            d6 <= d5;
            d7 <= d6;
        end
    end

    always @(posedge clk) begin
        if (rst) begin
            m0 <= 0;
            m1 <= 0;
            m2 <= 0;
            m3 <= 0;
            m4 <= 0;
            m5 <= 0;
            m6 <= 0;
            m7 <= 0;

            s0 <= 0;
            s1 <= 0;

            y  <= 0;
        end else if (in_ready) begin
            m0 <= d0 * c0;
            m1 <= d1 * c1;
            m2 <= d2 * c2;
            m3 <= d3 * c3;
            m4 <= d4 * c4;
            m5 <= d5 * c5;
            m6 <= d6 * c6;
            m7 <= d7 * c7;

            s0 <= m0 + m1 + m2 + m3;
            s1 <= m4 + m5 + m6 + m7;

            y  <= s0 + s1;
        end
    end

    always @(posedge clk) begin
        if (rst) begin
            v1 <= 0;
            v2 <= 0;
            v3 <= 0;
            out_valid <= 0;
        end else if (in_ready) begin
            v1 <= in_valid;
            v2 <= v1;
            v3 <= v2;
            out_valid <= v3;
        end
    end

    always @(posedge clk) begin
        if (rst) begin
            o1 <= 0;
            o2 <= 0;
            o3 <= 0;
            out_last <= 0;
        end else if (in_ready) begin
            o1 <= in_last;
            o2 <= o1;
            o3 <= o2;
            out_last <= o3;
        end
    end

    wire en = out_ready || !out_valid;

    assign in_ready = en;

endmodule

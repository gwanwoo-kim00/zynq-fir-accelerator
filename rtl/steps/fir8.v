module fir8 (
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
    output reg out_valid,
    output reg signed [34:0] y
);

    reg signed [15:0] d0, d1, d2, d3, d4, d5, d6, d7;
    reg v1;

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
        end else if (in_valid) begin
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

    wire signed [31:0] m0 = d0 * c0;
    wire signed [31:0] m1 = d1 * c1;
    wire signed [31:0] m2 = d2 * c2;
    wire signed [31:0] m3 = d3 * c3;
    wire signed [31:0] m4 = d4 * c4;
    wire signed [31:0] m5 = d5 * c5;
    wire signed [31:0] m6 = d6 * c6;
    wire signed [31:0] m7 = d7 * c7;

    wire signed [34:0] sum = m0 + m1 + m2 + m3 + m4 + m5 + m6 + m7;

    always @(posedge clk) begin
        if (rst) begin
            y <= 0;
            v1 <= 0;
            out_valid <= 0;
        end else begin
            y <= sum;
            v1 <= in_valid;
            out_valid <= v1;
        end
    end

endmodule

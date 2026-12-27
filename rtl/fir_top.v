module fir_top (
    input  wire        aclk,
    input  wire        aresetn,

    // 1. ARM과 연결 (AXI4-Lite)
    input  wire        s_axi_awvalid,
    output wire        s_axi_awready,
    input  wire [5:0]  s_axi_awaddr,
    input  wire        s_axi_wvalid,
    output wire        s_axi_wready,
    input  wire [31:0] s_axi_wdata,
    output wire        s_axi_bvalid,
    input  wire        s_axi_bready,
    output wire [1:0]  s_axi_bresp,
    input  wire        s_axi_arvalid,
    output wire        s_axi_arready,
    input  wire [5:0]  s_axi_araddr,
    output wire        s_axi_rvalid,
    input  wire        s_axi_rready,
    output wire [31:0] s_axi_rdata,
    output wire [1:0]  s_axi_rresp,

    // DMA → 필터
    input  wire        s_axis_tvalid,
    output wire        s_axis_tready,
    input  wire [31:0] s_axis_tdata,
    input  wire        s_axis_tlast,

    // 필터 → DMA
    output wire        m_axis_tvalid,
    input  wire        m_axis_tready,
    output wire [31:0] m_axis_tdata,
    output wire        m_axis_tlast
);

    // 2. 안쪽 선
    wire rst = !aresetn;          // 0일 때 리셋 → 1일 때 리셋으로 뒤집기
    wire signed [15:0] c0, c1, c2, c3, c4, c5, c6, c7;
    wire signed [34:0] y;

    // 3. 계수 저장소
    coef_axi u_coef (
        .clk(aclk), .rst(rst),
        .awvalid(s_axi_awvalid), .awready(s_axi_awready), .awaddr(s_axi_awaddr),
        .wvalid(s_axi_wvalid),   .wready(s_axi_wready),   .wdata(s_axi_wdata),
        .bvalid(s_axi_bvalid),   .bready(s_axi_bready),   .bresp(s_axi_bresp),
        .arvalid(s_axi_arvalid), .arready(s_axi_arready), .araddr(s_axi_araddr),
        .rvalid(s_axi_rvalid),   .rready(s_axi_rready),
        .rdata(s_axi_rdata),     .rresp(s_axi_rresp),
        .c0(c0), .c1(c1), .c2(c2), .c3(c3),
        .c4(c4), .c5(c5), .c6(c6), .c7(c7)
    );

    // 4. 필터
    fir8_last u_fir (
        .clk(aclk), .rst(rst),
        .in_valid (s_axis_tvalid),
        .in_ready (s_axis_tready),
        .in_data  (s_axis_tdata[15:0]),
        .in_last  (s_axis_tlast),
        .out_valid(m_axis_tvalid),
        .out_ready(m_axis_tready),
        .out_last (m_axis_tlast),
        .y(y),
        .c0(c0), .c1(c1), .c2(c2), .c3(c3),
        .c4(c4), .c5(c5), .c6(c6), .c7(c7)
    );

    // 계수가 32768배 되어 있으므로 다시 32768(2의 15승)로 나눔
    assign m_axis_tdata = y >>> 15;

endmodule

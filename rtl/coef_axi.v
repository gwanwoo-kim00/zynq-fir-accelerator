module coef_axi (
    input  wire               clk,
    input  wire               rst,
    // 주소 (AW)
    input  wire               awvalid,
    output wire               awready,
    input  wire        [5:0]  awaddr,
    // 데이터 (W)
    input  wire               wvalid,
    output wire               wready,
    input  wire        [31:0] wdata,
    // 답장 (B)
    output reg                bvalid,
    input  wire               bready,
    output wire        [1:0]  bresp,
    // 읽기 주소 (AR)
    input  wire               arvalid,
    output wire               arready,
    input  wire        [5:0]  araddr,
    // 읽기 데이터 (R)
    output reg                rvalid,
    input  wire               rready,
    output reg         [31:0] rdata,
    output wire        [1:0]  rresp,
    // 필터로 나가는 계수
    output wire signed [15:0] c0, c1, c2, c3, c4, c5, c6, c7
);

    // ---------- 쓰기 ----------
    // 주소와 데이터가 둘 다 왔고, 밀린 답장이 없을 때 저장
    wire wr_en = awvalid && wvalid && !bvalid;

    assign awready = wr_en;
    assign wready  = wr_en;
    assign bresp   = 2'b00;      // 00 = 정상

    always @(posedge clk) begin
        if (rst)
            bvalid <= 0;
        else if (wr_en)          // 저장했으면 답장
            bvalid <= 1;
        else if (bready)         // ARM이 확인했으면 내림
            bvalid <= 0;
    end

    // 계수 저장소 연결
    coef_regs u_regs (
        .clk(clk), .rst(rst),
        .wr_en(wr_en), .wr_addr(awaddr), .wr_data(wdata),
        .c0(c0), .c1(c1), .c2(c2), .c3(c3),
        .c4(c4), .c5(c5), .c6(c6), .c7(c7)
    );

    // ---------- 읽기 ----------
    // 요청이 왔고, 밀린 답이 없을 때
    wire rd_en = arvalid && !rvalid;

    assign arready = rd_en;
    assign rresp   = 2'b00;

    always @(posedge clk) begin
        if (rst)
            rvalid <= 0;
        else if (rd_en)          // 요청을 받았으면 답
            rvalid <= 1;
        else if (rready)         // ARM이 값을 받아 갔으면 내림
            rvalid <= 0;
    end

    always @(posedge clk) begin
        if (rst)
            rdata <= 0;
        else if (rd_en) begin
            case (araddr[5:2])   // 칸 번호
                4'd0: rdata <= c0;
                4'd1: rdata <= c1;
                4'd2: rdata <= c2;
                4'd3: rdata <= c3;
                4'd4: rdata <= c4;
                4'd5: rdata <= c5;
                4'd6: rdata <= c6;
                4'd7: rdata <= c7;
                default: rdata <= 0;
            endcase
        end
    end

endmodule

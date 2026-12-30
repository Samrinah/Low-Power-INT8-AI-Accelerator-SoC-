module axil_slave (
    input  logic        clk,
    input  logic        rst_n,
    input  logic [ 7:0] awaddr,
    input  logic        awvalid,
    output logic        awready,
    input  logic [31:0] wdata,
    input  logic [ 3:0] wstrb,
    input  logic        wvalid,
    output logic        wready,
    output logic [ 1:0] bresp,
    output logic        bvalid,
    input  logic        bready,
    input  logic [ 7:0] araddr,
    input  logic        arvalid,
    output logic        arready,
    output logic [31:0] rdata,
    output logic [ 1:0] rresp,
    output logic        rvalid,
    input  logic        rready,
    output logic        wr_en,
    output logic [ 7:0] wr_addr,
    output logic [31:0] wr_data,
    output logic        rd_en,
    output logic [ 7:0] rd_addr,
    input  logic [31:0] rd_data
);

    logic rd_wait;
    logic rd_cap;

    assign wr_en   = awvalid && wvalid && !bvalid;
    assign awready = wr_en;
    assign wready  = wr_en;
    assign wr_addr = awaddr;
    assign bresp   = 2'b00;
    assign rresp   = 2'b00;
    assign rd_en   = arvalid && arready;
    assign arready = !rvalid && !rd_wait && !rd_cap;
    assign rd_addr = araddr;

    always_comb begin
        for (int i = 0; i < 4; i++) wr_data[8*i+:8] = wstrb[i] ? wdata[8*i+:8] : 8'd0;
    end

    logic [7:0] rd_addr_q;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            bvalid    <= 1'b0;
            rvalid    <= 1'b0;
            rdata     <= '0;
            rd_wait   <= 1'b0;
            rd_cap    <= 1'b0;
            rd_addr_q <= '0;
        end
        else begin
            if (wr_en) bvalid <= 1'b1;
            else if (bready) bvalid <= 1'b0;
            rd_wait <= rd_en;
            rd_cap  <= rd_wait;
            if (rd_en) rd_addr_q <= araddr;
            if (rd_cap) begin
                rvalid <= 1'b1;
                rdata  <= rd_data;
            end
            else if (rready) begin
                rvalid <= 1'b0;
            end
        end
    end

endmodule

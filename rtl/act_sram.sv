module act_sram #(
    parameter int AW = 4
) (
    input  logic          clk,
    input  logic [   3:0] we,
    input  logic [AW-1:0] waddr,
    input  logic [  31:0] wdata,
    input  logic          re,
    input  logic [AW-1:0] raddr,
    output logic [  31:0] rdata
);

    logic [7:0] bank_rdata[4];

    generate
        for (genvar i = 0; i < 4; i++) begin : BANKS
            sram_bank #(
                .W (8),
                .AW(AW)
            ) u_bank (
                .clk  (clk),
                .we   (we[i]),
                .re   (re),
                .waddr(waddr),
                .raddr(raddr),
                .wdata(wdata[8*i+:8]),
                .rdata(bank_rdata[i])
            );
        end

    endgenerate

    always_comb begin
        for (int i = 0; i < 4; i++) rdata[8*i+:8] = bank_rdata[i];
    end

endmodule

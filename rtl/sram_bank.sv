module sram_bank #(
    parameter int W  = 8,
    parameter int AW = 4
) (
    input  logic          clk,
    input  logic          we,
    input  logic          re,
    input  logic [AW-1:0] waddr,
    input  logic [AW-1:0] raddr,
    input  logic [ W-1:0] wdata,
    output logic [ W-1:0] rdata
);

    logic [W-1:0] mem[0:(2**AW)-1];

    always_ff @(posedge clk) begin
        if (we) mem[waddr] <= wdata;
        if (re) rdata <= mem[raddr];
    end

endmodule

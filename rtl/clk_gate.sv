module clk_gate (
    input  logic clk,
    input  logic en,
    input  logic test_en,
    output logic gclk
);
`ifdef SKY130

    sky130_fd_sc_hd__dlclkp_4 u_icg (
        .CLK (clk),
        .GATE(en | test_en),
        .GCLK(gclk)
    );
`else
    logic en_latch;

    always_latch begin
        if (!clk) en_latch = en | test_en;
    end

    assign gclk = clk & en_latch;
`endif

endmodule

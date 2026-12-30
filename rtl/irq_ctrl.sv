module irq_ctrl #(
    parameter int N = 4
) (
    input  logic         clk,
    input  logic         rst_n,
    input  logic [N-1:0] src,
    input  logic [N-1:0] enable,
    input  logic [N-1:0] clear,
    output logic [N-1:0] status,
    output logic         irq
);

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) status <= '0;
        else status <= (status & ~clear) | src;
    end

    assign irq = |(status & enable);

endmodule

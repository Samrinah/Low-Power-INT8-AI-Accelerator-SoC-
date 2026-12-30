module pe (
    input  logic               clk,
    input  logic               rst_n,
    input  logic               load_w,
    input  logic signed [ 7:0] w_in,
    input  logic signed [ 7:0] a_in,
    input  logic signed [31:0] sum_in,
    output logic signed [ 7:0] a_out,
    output logic signed [31:0] sum_out
);

    logic signed [ 7:0] w_q;
    logic signed [ 7:0] op_a;
    logic signed [ 7:0] op_w;
    logic signed [15:0] prod;
    logic               active;

    assign active = (a_in != 8'sd0) && (w_q != 8'sd0);
    assign op_a   = active ? a_in : 8'sd0;
    assign op_w   = active ? w_q : 8'sd0;
    assign prod   = op_a * op_w;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            w_q     <= '0;
            a_out   <= '0;
            sum_out <= '0;
        end
        else begin
            if (load_w) w_q <= w_in;
            a_out   <= a_in;
            sum_out <= sum_in + 32'(prod);
        end
    end

endmodule

module quant_unit (
    input  logic               clk,
    input  logic               rst_n,
    input  logic               in_valid,
    input  logic signed [31:0] in_data  [4],
    input  logic        [15:0] mult,
    input  logic        [ 4:0] shift,
    input  logic               relu,
    output logic               out_valid,
    output logic        [31:0] out_data
);

    logic [31:0] q_word;

    function automatic logic [7:0] quantize(input logic signed [31:0] x,
                                            input logic [15:0] m, input logic [4:0] s,
                                            input logic r);
        logic signed [48:0] p;
        logic signed [48:0] rnd;
        p   = x * $signed({1'b0, m});
        rnd = (s == 5'd0) ? 49'sd0 : (49'sd1 <<< (s - 5'd1));
        p   = (p + rnd) >>> s;
        if (r && p < 49'sd0) return 8'd0;
        if (p > 49'sd127) return 8'h7F;
        if (p < -49'sd128) return 8'h80;
        return p[7:0];
    endfunction

    always_comb begin
        for (int i = 0; i < 4; i++)
        q_word[8*i+:8] = quantize(in_data[i], mult, shift, relu);
    end

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            out_valid <= 1'b0;
            out_data  <= '0;
        end
        else begin
            out_valid <= in_valid;
            if (in_valid) out_data <= q_word;
        end
    end

endmodule

module array_top #(
    parameter int N = 4,
    parameter int DATA_WIDTH = 8,
    parameter int ACC_WIDTH = 32
) (
    input  logic                         clk,
    input  logic                         rst_n,
    input  logic                         in_valid,
    input  logic        [       N*N-1:0] load_w,
    input  logic signed [DATA_WIDTH-1:0] w_in,
    input  logic signed [DATA_WIDTH-1:0] a_in     [N],
    output logic                         out_valid,
    output logic signed [ ACC_WIDTH-1:0] sum_out  [N]
);

    logic signed [DATA_WIDTH-1:0] gated_a [N];
    logic signed [DATA_WIDTH-1:0] skewed_a[N];
    logic signed [ ACC_WIDTH-1:0] raw_sum [N];

    always_comb begin
        for (int r = 0; r < N; r++) gated_a[r] = in_valid ? a_in[r] : '0;
    end

    generate
        for (genvar r = 0; r < N; r++) begin : INPUT_SKEW
            if (r == 0) begin
                assign skewed_a[r] = gated_a[r];
            end
            else begin
                delay_line #(
                    .W(DATA_WIDTH),
                    .DEPTH(r)
                ) u_input_delay (
                    .clk  (clk),
                    .rst_n(rst_n),
                    .d    (gated_a[r]),
                    .q    (skewed_a[r])
                );
            end
        end

    endgenerate

    systolic_array #(
        .N(N)
    ) u_array (
        .clk    (clk),
        .rst_n  (rst_n),
        .load_w (load_w),
        .w_in   (w_in),
        .a_in   (skewed_a),
        .sum_out(raw_sum)
    );

    generate
        for (genvar c = 0; c < N; c++) begin : OUTPUT_DESKEW
            if (c == N - 1) begin
                assign sum_out[c] = raw_sum[c];
            end
            else begin
                delay_line #(
                    .W(ACC_WIDTH),
                    .DEPTH(N - 1 - c)
                ) u_output_delay (
                    .clk  (clk),
                    .rst_n(rst_n),
                    .d    (raw_sum[c]),
                    .q    (sum_out[c])
                );
            end
        end

    endgenerate

    localparam int TOTAL_LATENCY = 2 * (N - 1);

    logic [TOTAL_LATENCY:0] valid_pipe;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) valid_pipe <= '0;
        else valid_pipe <= {valid_pipe[TOTAL_LATENCY-1:0], in_valid};
    end

    assign out_valid = valid_pipe[TOTAL_LATENCY];

endmodule

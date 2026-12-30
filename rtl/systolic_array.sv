module systolic_array #(
    parameter int N = 4
) (
    input  logic                  clk,
    input  logic                  rst_n,
    input  logic        [N*N-1:0] load_w,
    input  logic signed [    7:0] w_in,
    input  logic signed [    7:0] a_in   [N],
    output logic signed [   31:0] sum_out[N]
);

    wire signed [ 7:0] a[  N][N+1];
    wire signed [31:0] s[N+1][  N];

    generate

        for (genvar i = 0; i < N; i++) begin : EDGES
            assign a[i][0]    = a_in[i];
            assign s[0][i]    = '0;
            assign sum_out[i] = s[N][i];
        end

        for (genvar r = 0; r < N; r++) begin : ROW
            for (genvar c = 0; c < N; c++) begin : COL
                pe u_pe (
                    .clk    (clk),
                    .rst_n  (rst_n),
                    .w_in   (w_in),
                    .load_w (load_w[r*N+c]),
                    .a_in   (a[r][c]),
                    .a_out  (a[r][c+1]),
                    .sum_in (s[r][c]),
                    .sum_out(s[r+1][c])
                );
            end
        end

    endgenerate

endmodule

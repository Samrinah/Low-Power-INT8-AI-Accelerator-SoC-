module accel_core (
    input  logic        clk,
    input  logic        rst_n,
    input  logic        test_en,
    input  logic        start,
    input  logic        keep_w,
    input  logic [ 4:0] nvec,
    input  logic [15:0] mult,
    input  logic [ 4:0] shift,
    input  logic        relu,
    output logic        busy,
    output logic        done,
    input  logic [ 3:0] act_we,
    input  logic [ 3:0] wgt_we,
    input  logic [ 3:0] host_waddr,
    input  logic [31:0] host_wdata,
    input  logic        res_re,
    input  logic [ 3:0] res_raddr,
    output logic [31:0] res_rdata
);

    typedef enum logic [2:0] {
        IDLE,
        LOAD,
        RUN,
        DRAIN,
        FLUSH
    } state_t;

    state_t             state;
    logic        [ 4:0] cnt;
    logic        [ 4:0] wcnt;
    logic        [ 4:0] n_q;
    logic               in_valid;
    logic               gclk;

    logic               wgt_re;
    logic               act_re;
    logic        [31:0] wgt_rdata;
    logic        [31:0] act_rdata;
    logic        [15:0] load_w;
    logic        [ 1:0] load_col;
    logic signed [ 7:0] w_in;
    logic signed [ 7:0] a_vec     [4];
    logic signed [31:0] sums      [4];
    logic               arr_valid;
    logic               q_valid;
    logic        [31:0] q_data;

    assign busy     = (state != IDLE);
    assign wgt_re   = (state == LOAD) && (cnt < 5'd16);
    assign act_re   = (state == RUN);
    assign load_col = 2'(cnt - 5'd1);
    assign w_in     = wgt_rdata[8*load_col+:8];

    always_comb begin
        load_w = '0;
        if (state == LOAD && cnt != 5'd0) load_w[4'(cnt-5'd1)] = 1'b1;
        for (int i = 0; i < 4; i++) a_vec[i] = act_rdata[8*i+:8];
    end

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state    <= IDLE;
            cnt      <= '0;
            wcnt     <= '0;
            n_q      <= '0;
            in_valid <= 1'b0;
            done     <= 1'b0;
        end
        else begin
            done     <= 1'b0;
            in_valid <= act_re;
            if (q_valid) wcnt <= wcnt + 5'd1;
            case (state)
                IDLE:
                if (start) begin
                    cnt   <= '0;
                    wcnt  <= '0;
                    n_q   <= (nvec == 5'd0) ? 5'd1 : (nvec > 5'd16) ? 5'd16 : nvec;
                    state <= keep_w ? RUN : LOAD;
                end
                LOAD:
                if (cnt == 5'd16) begin
                    cnt   <= '0;
                    state <= RUN;
                end
                else begin
                    cnt <= cnt + 5'd1;
                end
                RUN:
                if (cnt == n_q - 5'd1) begin
                    cnt   <= '0;
                    state <= DRAIN;
                end
                else begin
                    cnt <= cnt + 5'd1;
                end
                DRAIN:   if (wcnt == n_q) state <= FLUSH;
                FLUSH:
                if (cnt == 5'd8) begin
                    done  <= 1'b1;
                    state <= IDLE;
                end
                else begin
                    cnt <= cnt + 5'd1;
                end
                default: state <= IDLE;
            endcase
        end
    end

    act_sram #(
        .AW(4)
    ) u_wgt_sram (
        .clk  (clk),
        .we   (busy ? 4'b0 : wgt_we),
        .waddr(host_waddr),
        .wdata(host_wdata),
        .re   (wgt_re),
        .raddr({2'b00, cnt[3:2]}),
        .rdata(wgt_rdata)
    );

    act_sram #(
        .AW(4)
    ) u_act_sram (
        .clk  (clk),
        .we   (busy ? 4'b0 : act_we),
        .waddr(host_waddr),
        .wdata(host_wdata),
        .re   (act_re),
        .raddr(cnt[3:0]),
        .rdata(act_rdata)
    );

    clk_gate u_icg (
        .clk    (clk),
        .en     (busy),
        .test_en(test_en),
        .gclk   (gclk)
    );

    array_top u_array_top (
        .clk      (gclk),
        .rst_n    (rst_n),
        .in_valid (in_valid),
        .load_w   (load_w),
        .w_in     (w_in),
        .a_in     (a_vec),
        .out_valid(arr_valid),
        .sum_out  (sums)
    );

    quant_unit u_quant (
        .clk      (gclk),
        .rst_n    (rst_n),
        .in_valid (arr_valid),
        .in_data  (sums),
        .mult     (mult),
        .shift    (shift),
        .relu     (relu),
        .out_valid(q_valid),
        .out_data (q_data)
    );

    act_sram #(
        .AW(4)
    ) u_res_sram (
        .clk  (clk),
        .we   ({4{q_valid && (state == DRAIN || state == RUN)}}),
        .waddr(wcnt[3:0]),
        .wdata(q_data),
        .re   (res_re),
        .raddr(res_raddr),
        .rdata(res_rdata)
    );

endmodule

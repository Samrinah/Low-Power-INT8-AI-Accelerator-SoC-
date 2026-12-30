module uart (
    input  logic        clk,
    input  logic        rst_n,
    input  logic [15:0] div,
    input  logic        tx_start,
    input  logic [ 7:0] tx_data,
    output logic        tx_busy,
    output logic        txd,
    input  logic        rxd,
    output logic        rx_valid,
    output logic [ 7:0] rx_data
);

    logic [ 9:0] tx_sh;
    logic [ 3:0] tx_bits;
    logic [15:0] tx_cnt;
    logic [ 1:0] rx_s;
    logic        rx_act;
    logic [15:0] rx_cnt;
    logic [ 3:0] rx_bits;
    logic [ 7:0] rx_sh;

    assign tx_busy = (tx_bits != 4'd0);
    assign txd     = tx_busy ? tx_sh[0] : 1'b1;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            tx_sh   <= '1;
            tx_bits <= '0;
            tx_cnt  <= '0;
        end
        else if (!tx_busy) begin
            if (tx_start) begin
                tx_sh   <= {1'b1, tx_data, 1'b0};
                tx_bits <= 4'd10;
                tx_cnt  <= div - 16'd1;
            end
        end
        else if (tx_cnt == 16'd0) begin
            tx_sh   <= {1'b1, tx_sh[9:1]};
            tx_bits <= tx_bits - 4'd1;
            tx_cnt  <= div - 16'd1;
        end
        else begin
            tx_cnt <= tx_cnt - 16'd1;
        end
    end

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            rx_s     <= '1;
            rx_act   <= 1'b0;
            rx_cnt   <= '0;
            rx_bits  <= '0;
            rx_sh    <= '0;
            rx_valid <= 1'b0;
            rx_data  <= '0;
        end
        else begin
            rx_s     <= {rx_s[0], rxd};
            rx_valid <= 1'b0;
            if (!rx_act) begin
                if (!rx_s[1]) begin
                    rx_act  <= 1'b1;
                    rx_cnt  <= {1'b0, div[15:1]};
                    rx_bits <= '0;
                end
            end
            else if (rx_cnt == 16'd0) begin
                rx_cnt  <= div - 16'd1;
                rx_bits <= rx_bits + 4'd1;
                if (rx_bits == 4'd0) begin
                    if (rx_s[1]) rx_act <= 1'b0;
                end
                else if (rx_bits == 4'd9) begin
                    rx_act   <= 1'b0;
                    rx_valid <= rx_s[1];
                    rx_data  <= rx_sh;
                end
                else begin
                    rx_sh <= {rx_s[1], rx_sh[7:1]};
                end
            end
            else begin
                rx_cnt <= rx_cnt - 16'd1;
            end
        end
    end

endmodule

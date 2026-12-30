module spi_slave (
    input  logic       clk,
    input  logic       rst_n,
    input  logic       sclk,
    input  logic       cs_n,
    input  logic       mosi,
    output logic       miso,
    input  logic       tx_valid,
    input  logic [7:0] tx_data,
    output logic       tx_take,
    output logic       rx_valid,
    output logic [7:0] rx_data
);

    logic [2:0] sclk_s;
    logic [2:0] cs_s;
    logic [1:0] mosi_s;
    logic [2:0] bit_cnt;
    logic [7:0] rx_sh;
    logic [7:0] tx_sh;
    logic       loaded;
    logic       need_load;
    logic       rise;
    logic       fall;
    logic       active;

    assign rise   = (sclk_s[2:1] == 2'b01);
    assign fall   = (sclk_s[2:1] == 2'b10);
    assign active = !cs_s[1];
    assign miso   = tx_sh[7];

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            sclk_s    <= '0;
            cs_s      <= '1;
            mosi_s    <= '0;
            bit_cnt   <= '0;
            rx_sh     <= '0;
            tx_sh     <= '0;
            loaded    <= 1'b0;
            need_load <= 1'b0;
            rx_valid  <= 1'b0;
            rx_data   <= '0;
            tx_take   <= 1'b0;
        end
        else begin
            sclk_s   <= {sclk_s[1:0], sclk};
            cs_s     <= {cs_s[1:0], cs_n};
            mosi_s   <= {mosi_s[0], mosi};
            rx_valid <= 1'b0;
            tx_take  <= 1'b0;
            if (cs_s[2:1] == 2'b10) begin
                bit_cnt   <= '0;
                tx_sh     <= tx_valid ? tx_data : 8'd0;
                loaded    <= tx_valid;
                need_load <= 1'b0;
            end
            else if (active && rise) begin
                rx_sh   <= {rx_sh[6:0], mosi_s[1]};
                bit_cnt <= bit_cnt + 3'd1;
                if (bit_cnt == 3'd7) begin
                    rx_data   <= {rx_sh[6:0], mosi_s[1]};
                    rx_valid  <= 1'b1;
                    tx_take   <= loaded;
                    need_load <= 1'b1;
                end
            end
            else if (active && fall) begin
                if (need_load) begin
                    tx_sh     <= tx_valid ? tx_data : 8'd0;
                    loaded    <= tx_valid;
                    need_load <= 1'b0;
                end
                else begin
                    tx_sh <= {tx_sh[6:0], 1'b0};
                end
            end
        end
    end

endmodule

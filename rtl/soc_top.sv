module soc_top (
    input  logic        clk,
    input  logic        rst_n,
    input  logic        test_en,
    input  logic [ 7:0] s_axi_awaddr,
    input  logic        s_axi_awvalid,
    output logic        s_axi_awready,
    input  logic [31:0] s_axi_wdata,
    input  logic [ 3:0] s_axi_wstrb,
    input  logic        s_axi_wvalid,
    output logic        s_axi_wready,
    output logic [ 1:0] s_axi_bresp,
    output logic        s_axi_bvalid,
    input  logic        s_axi_bready,
    input  logic [ 7:0] s_axi_araddr,
    input  logic        s_axi_arvalid,
    output logic        s_axi_arready,
    output logic [31:0] s_axi_rdata,
    output logic [ 1:0] s_axi_rresp,
    output logic        s_axi_rvalid,
    input  logic        s_axi_rready,
    input  logic        spi_sclk,
    input  logic        spi_cs_n,
    input  logic        spi_mosi,
    output logic        spi_miso,
    input  logic        i2c_scl_i,
    input  logic        i2c_sda_i,
    output logic        i2c_scl_oe,
    output logic        i2c_sda_oe,
    input  logic        uart_rxd,
    output logic        uart_txd,
    output logic        irq
);

    logic rst_meta, rst_sync_n;
    logic wr_en, rd_en;
    logic [7:0] wr_addr, rd_addr, rd_addr_q;
    logic [31:0] wr_data, rd_data;

    logic [4:0] nvec;
    logic [15:0] mult, uart_div, i2c_div;
    logic [4:0] shift;
    logic       relu;
    logic [5:0] dma_base;
    logic [6:0] dma_len;
    logic [3:0] irq_en, irq_clr, irq_status;

    logic acc_start, acc_keep, acc_busy, acc_done;
    logic dma_start, dma_busy, dma_done;
    logic [3:0] act_we, wgt_we, host_waddr, dma_raddr, res_raddr;
    logic [31:0] host_wdata, res_rdata;
    logic dma_res_re, res_re, axi_res_re;

    logic spi_rx_valid, tx_valid, tx_take;
    logic [7:0] spi_rx_data, tx_data;

    logic uart_tx_start, uart_tx_busy, uart_rx_valid;
    logic [7:0] uart_rx_data, uart_rx_hold;

    logic i2c_start, i2c_busy, i2c_done, i2c_nack, i2c_rx_valid;
    logic [7:0] i2c_rdata;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            rst_meta   <= 1'b0;
            rst_sync_n <= 1'b0;
        end
        else begin
            rst_meta   <= 1'b1;
            rst_sync_n <= rst_meta;
        end
    end

    assign acc_start     = wr_en && wr_addr == 8'h00 && wr_data[0] && !dma_busy;
    assign acc_keep      = wr_data[1];
    assign dma_start     = wr_en && wr_addr == 8'h10 && wr_data[0] && !acc_busy;
    assign irq_clr       = (wr_en && wr_addr == 8'h1C) ? wr_data[3:0] : 4'd0;
    assign uart_tx_start = wr_en && wr_addr == 8'h28;
    assign i2c_start     = wr_en && wr_addr == 8'h30;
    assign axi_res_re    = rd_en && rd_addr[7:6] == 2'b01;
    assign res_re        = dma_res_re | axi_res_re;
    assign res_raddr     = axi_res_re ? rd_addr[5:2] : dma_raddr;

    always_ff @(posedge clk or negedge rst_sync_n) begin
        if (!rst_sync_n) begin
            nvec         <= 5'd1;
            mult         <= 16'd1;
            shift        <= '0;
            relu         <= 1'b0;
            dma_base     <= '0;
            dma_len      <= '0;
            irq_en       <= '0;
            uart_div     <= 16'd868;
            i2c_div      <= 16'd249;
            rd_addr_q    <= '0;
            uart_rx_hold <= '0;
        end
        else begin
            if (rd_en) rd_addr_q <= rd_addr;
            if (uart_rx_valid) uart_rx_hold <= uart_rx_data;
            if (wr_en) begin
                case (wr_addr)
                    8'h08: nvec <= wr_data[4:0];
                    8'h0C:
                    {relu, shift, mult} <= {wr_data[24], wr_data[20:16], wr_data[15:0]};
                    8'h14: dma_base <= wr_data[5:0];
                    8'h18: dma_len <= wr_data[6:0];
                    8'h20: irq_en <= wr_data[3:0];
                    8'h24: uart_div <= wr_data[15:0];
                    8'h2C: i2c_div <= wr_data[15:0];
                    default: ;
                endcase
            end
        end
    end

    always_comb begin
        rd_data = '0;
        if (rd_addr_q[7:6] == 2'b01) begin
            rd_data = res_rdata;
        end
        else begin
            case (rd_addr_q)
                8'h04:
                rd_data = 32'({uart_tx_busy, i2c_nack, i2c_busy, dma_busy, acc_busy});
                8'h08: rd_data = 32'(nvec);
                8'h0C: rd_data = {7'd0, relu, 3'd0, shift, mult};
                8'h14: rd_data = 32'(dma_base);
                8'h18: rd_data = 32'(dma_len);
                8'h1C: rd_data = 32'(irq_status);
                8'h20: rd_data = 32'(irq_en);
                8'h24: rd_data = 32'(uart_div);
                8'h28: rd_data = 32'(uart_rx_hold);
                8'h2C: rd_data = 32'(i2c_div);
                8'h34: rd_data = 32'(i2c_rdata);
                default: rd_data = '0;
            endcase
        end
    end

    axil_slave u_axil (
        .clk    (clk),
        .rst_n  (rst_sync_n),
        .awaddr (s_axi_awaddr),
        .awvalid(s_axi_awvalid),
        .awready(s_axi_awready),
        .wdata  (s_axi_wdata),
        .wstrb  (s_axi_wstrb),
        .wvalid (s_axi_wvalid),
        .wready (s_axi_wready),
        .bresp  (s_axi_bresp),
        .bvalid (s_axi_bvalid),
        .bready (s_axi_bready),
        .araddr (s_axi_araddr),
        .arvalid(s_axi_arvalid),
        .arready(s_axi_arready),
        .rdata  (s_axi_rdata),
        .rresp  (s_axi_rresp),
        .rvalid (s_axi_rvalid),
        .rready (s_axi_rready),
        .wr_en  (wr_en),
        .wr_addr(wr_addr),
        .wr_data(wr_data),
        .rd_en  (rd_en),
        .rd_addr(rd_addr),
        .rd_data(rd_data)
    );

    accel_core u_accel (
        .clk       (clk),
        .rst_n     (rst_sync_n),
        .test_en   (test_en),
        .start     (acc_start),
        .keep_w    (acc_keep),
        .nvec      (nvec),
        .mult      (mult),
        .shift     (shift),
        .relu      (relu),
        .busy      (acc_busy),
        .done      (acc_done),
        .act_we    (act_we),
        .wgt_we    (wgt_we),
        .host_waddr(host_waddr),
        .host_wdata(host_wdata),
        .res_re    (res_re),
        .res_raddr (res_raddr),
        .res_rdata (res_rdata)
    );

    dma_controller u_dma (
        .clk         (clk),
        .rst_n       (rst_sync_n),
        .start       (dma_start),
        .dir         (wr_data[1]),
        .src_i2c     (wr_data[2]),
        .to_wgt      (wr_data[3]),
        .base        (dma_base),
        .len         (dma_len),
        .busy        (dma_busy),
        .done        (dma_done),
        .spi_rx_valid(spi_rx_valid),
        .spi_rx_data (spi_rx_data),
        .i2c_rx_valid(i2c_rx_valid),
        .i2c_rx_data (i2c_rdata),
        .tx_valid    (tx_valid),
        .tx_data     (tx_data),
        .tx_take     (tx_take),
        .act_we      (act_we),
        .wgt_we      (wgt_we),
        .waddr       (host_waddr),
        .wdata       (host_wdata),
        .res_re      (dma_res_re),
        .res_raddr   (dma_raddr),
        .res_rdata   (res_rdata)
    );

    spi_slave u_spi (
        .clk     (clk),
        .rst_n   (rst_sync_n),
        .sclk    (spi_sclk),
        .cs_n    (spi_cs_n),
        .mosi    (spi_mosi),
        .miso    (spi_miso),
        .tx_valid(tx_valid),
        .tx_data (tx_data),
        .tx_take (tx_take),
        .rx_valid(spi_rx_valid),
        .rx_data (spi_rx_data)
    );

    uart u_uart (
        .clk     (clk),
        .rst_n   (rst_sync_n),
        .div     (uart_div),
        .tx_start(uart_tx_start),
        .tx_data (wr_data[7:0]),
        .tx_busy (uart_tx_busy),
        .txd     (uart_txd),
        .rxd     (uart_rxd),
        .rx_valid(uart_rx_valid),
        .rx_data (uart_rx_data)
    );

    i2c_master u_i2c (
        .clk     (clk),
        .rst_n   (rst_sync_n),
        .div     (i2c_div),
        .start   (i2c_start),
        .rw      (wr_data[0]),
        .dev     (wr_data[7:1]),
        .reg_addr(wr_data[15:8]),
        .wdata   (wr_data[23:16]),
        .busy    (i2c_busy),
        .done    (i2c_done),
        .nack    (i2c_nack),
        .rx_valid(i2c_rx_valid),
        .rdata   (i2c_rdata),
        .scl_i   (i2c_scl_i),
        .sda_i   (i2c_sda_i),
        .scl_oe  (i2c_scl_oe),
        .sda_oe  (i2c_sda_oe)
    );

    irq_ctrl #(
        .N(4)
    ) u_irq (
        .clk   (clk),
        .rst_n (rst_sync_n),
        .src   ({uart_rx_valid, i2c_done, dma_done, acc_done}),
        .enable(irq_en),
        .clear (irq_clr),
        .status(irq_status),
        .irq   (irq)
    );

endmodule

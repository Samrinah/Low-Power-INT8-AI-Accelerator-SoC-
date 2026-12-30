module dma_controller (
    input  logic        clk,
    input  logic        rst_n,
    input  logic        start,
    input  logic        dir,
    input  logic        src_i2c,
    input  logic        to_wgt,
    input  logic [ 5:0] base,
    input  logic [ 6:0] len,
    output logic        busy,
    output logic        done,
    input  logic        spi_rx_valid,
    input  logic [ 7:0] spi_rx_data,
    input  logic        i2c_rx_valid,
    input  logic [ 7:0] i2c_rx_data,
    output logic        tx_valid,
    output logic [ 7:0] tx_data,
    input  logic        tx_take,
    output logic [ 3:0] act_we,
    output logic [ 3:0] wgt_we,
    output logic [ 3:0] waddr,
    output logic [31:0] wdata,
    output logic        res_re,
    output logic [ 3:0] res_raddr,
    input  logic [31:0] res_rdata
);

    typedef enum logic [2:0] {
        IDLE,
        RX,
        TXREQ,
        TXLAT,
        TXWAIT
    } state_t;

    state_t       state;
    logic   [5:0] addr;
    logic   [6:0] remain;
    logic         src_q;
    logic         wgt_q;
    logic         rx_valid;
    logic   [7:0] rx_data;
    logic         wr;

    assign rx_valid  = src_q ? i2c_rx_valid : spi_rx_valid;
    assign rx_data   = src_q ? i2c_rx_data : spi_rx_data;
    assign busy      = (state != IDLE);
    assign wr        = (state == RX) && rx_valid;
    assign act_we    = (wr && !wgt_q) ? (4'b0001 << addr[1:0]) : 4'b0;
    assign wgt_we    = (wr && wgt_q) ? (4'b0001 << addr[1:0]) : 4'b0;
    assign waddr     = addr[5:2];
    assign wdata     = {4{rx_data}};
    assign res_re    = (state == TXREQ);
    assign res_raddr = addr[5:2];
    assign tx_valid  = (state == TXWAIT);
    assign tx_data   = res_rdata[8*addr[1:0]+:8];

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state  <= IDLE;
            addr   <= '0;
            remain <= '0;
            src_q  <= 1'b0;
            wgt_q  <= 1'b0;
            done   <= 1'b0;
        end
        else begin
            done <= 1'b0;
            case (state)
                IDLE:
                if (start && len != 7'd0) begin
                    addr   <= base;
                    remain <= len;
                    src_q  <= src_i2c;
                    wgt_q  <= to_wgt;
                    state  <= dir ? TXREQ : RX;
                end
                RX:
                if (rx_valid) begin
                    addr   <= addr + 6'd1;
                    remain <= remain - 7'd1;
                    if (remain == 7'd1) begin
                        state <= IDLE;
                        done  <= 1'b1;
                    end
                end
                TXREQ:   state <= TXLAT;
                TXLAT:   state <= TXWAIT;
                TXWAIT:
                if (tx_take) begin
                    addr   <= addr + 6'd1;
                    remain <= remain - 7'd1;
                    if (remain == 7'd1) begin
                        state <= IDLE;
                        done  <= 1'b1;
                    end
                    else begin
                        state <= TXREQ;
                    end
                end
                default: state <= IDLE;
            endcase
        end
    end

endmodule

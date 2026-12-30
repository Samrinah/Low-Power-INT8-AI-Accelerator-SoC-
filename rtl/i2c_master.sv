module i2c_master (
    input  logic        clk,
    input  logic        rst_n,
    input  logic [15:0] div,
    input  logic        start,
    input  logic        rw,
    input  logic [ 6:0] dev,
    input  logic [ 7:0] reg_addr,
    input  logic [ 7:0] wdata,
    output logic        busy,
    output logic        done,
    output logic        nack,
    output logic        rx_valid,
    output logic [ 7:0] rdata,
    input  logic        scl_i,
    input  logic        sda_i,
    output logic        scl_oe,
    output logic        sda_oe
);

    typedef enum logic [2:0] {
        IDLE,
        START,
        SEND,
        RECV,
        RSTART,
        STOP
    } state_t;

    state_t        state;
    logic   [15:0] cnt;
    logic   [ 1:0] ph;
    logic   [ 3:0] bitn;
    logic   [ 7:0] sh;
    logic   [ 1:0] step;
    logic          rw_q;
    logic   [ 6:0] dev_q;
    logic   [ 7:0] reg_q;
    logic   [ 7:0] wd_q;
    logic   [ 1:0] scl_s;
    logic   [ 1:0] sda_s;
    logic          stretch;
    logic          tick;

    assign busy    = (state != IDLE);
    assign stretch = !scl_oe && !scl_s[1];
    assign tick    = busy && (cnt == 16'd0) && !stretch;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            scl_s <= '1;
            sda_s <= '1;
            cnt   <= '0;
        end
        else begin
            scl_s <= {scl_s[0], scl_i};
            sda_s <= {sda_s[0], sda_i};
            if (!busy || tick) cnt <= div;
            else if (cnt != 16'd0) cnt <= cnt - 16'd1;
        end
    end

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state    <= IDLE;
            ph       <= '0;
            bitn     <= '0;
            sh       <= '0;
            step     <= '0;
            rw_q     <= 1'b0;
            dev_q    <= '0;
            reg_q    <= '0;
            wd_q     <= '0;
            done     <= 1'b0;
            nack     <= 1'b0;
            rx_valid <= 1'b0;
            rdata    <= '0;
            scl_oe   <= 1'b0;
            sda_oe   <= 1'b0;
        end
        else begin
            done     <= 1'b0;
            rx_valid <= 1'b0;
            if (state == IDLE) begin
                if (start) begin
                    rw_q  <= rw;
                    dev_q <= dev;
                    reg_q <= reg_addr;
                    wd_q  <= wdata;
                    nack  <= 1'b0;
                    ph    <= '0;
                    step  <= '0;
                    state <= START;
                end
            end
            else if (tick) begin
                ph <= ph + 2'd1;
                case (state)
                    START, RSTART:
                    case (ph)
                        2'd0: sda_oe <= 1'b0;
                        2'd1: scl_oe <= 1'b0;
                        2'd2: sda_oe <= 1'b1;
                        default: begin
                            scl_oe <= 1'b1;
                            bitn   <= '0;
                            sh     <= {dev_q, state == RSTART};
                            if (state == RSTART) step <= 2'd3;
                            state <= SEND;
                        end
                    endcase
                    SEND:
                    case (ph)
                        2'd0: sda_oe <= (bitn < 4'd8) ? ~sh[7] : 1'b0;
                        2'd1: scl_oe <= 1'b0;
                        2'd2: if (bitn == 4'd8 && sda_s[1]) nack <= 1'b1;
                        default: begin
                            scl_oe <= 1'b1;
                            if (bitn < 4'd8) begin
                                sh   <= {sh[6:0], 1'b0};
                                bitn <= bitn + 4'd1;
                            end
                            else begin
                                bitn <= '0;
                                if (nack) state <= STOP;
                                else
                                    case (step)
                                        2'd0: begin
                                            sh   <= reg_q;
                                            step <= 2'd1;
                                        end
                                        2'd1:
                                        if (rw_q) state <= RSTART;
                                        else begin
                                            sh   <= wd_q;
                                            step <= 2'd2;
                                        end
                                        2'd2: state <= STOP;
                                        default: state <= RECV;
                                    endcase
                            end
                        end
                    endcase
                    RECV:
                    case (ph)
                        2'd0: sda_oe <= 1'b0;
                        2'd1: scl_oe <= 1'b0;
                        2'd2: if (bitn < 4'd8) sh <= {sh[6:0], sda_s[1]};
                        default: begin
                            scl_oe <= 1'b1;
                            if (bitn == 4'd8) begin
                                rdata    <= sh;
                                rx_valid <= 1'b1;
                                state    <= STOP;
                            end
                            else begin
                                bitn <= bitn + 4'd1;
                            end
                        end
                    endcase
                    STOP:
                    case (ph)
                        2'd0: sda_oe <= 1'b1;
                        2'd1: scl_oe <= 1'b0;
                        2'd2: sda_oe <= 1'b0;
                        default: begin
                            done  <= 1'b1;
                            state <= IDLE;
                        end
                    endcase
                    default: state <= IDLE;
                endcase
            end
        end
    end

endmodule

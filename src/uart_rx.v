module uart_rx #(
    parameter CLK_FREQ = 50_000_000,
    parameter BAUD     = 115_200
)(
    input  wire       clk,
    input  wire       rst,       // synchronous, active high
    input  wire       rx,        // serial input (async)
    output reg  [7:0] data,
    output reg        valid      // 1-cycle pulse when a byte is received
);
    localparam CLKS_PER_BIT = CLK_FREQ / BAUD;

    localparam IDLE  = 2'd0,
               START = 2'd1,
               DATA  = 2'd2,
               STOP  = 2'd3;

    // 2-FF synchronizer for the asynchronous rx pin
    reg [1:0] sync;
    wire rx_s = sync[1];
    reg rx_prev;
    always @(posedge clk) begin
        sync <= {sync[0], rx};
        rx_prev <= rx_s;
    end

    reg [1:0]  state;
    reg [15:0] cnt;
    reg [2:0]  bit_idx;
    reg [7:0]  shreg;

    always @(posedge clk) begin
        valid <= 1'b0;
        if (rst) begin
            state   <= IDLE;
            cnt     <= 0;
            bit_idx <= 3'd0;
            shreg   <= 8'b0;
            data    <= 8'b0;
        end else begin
            case (state)
                IDLE: begin
                    cnt <= 0;
                    if (rx_prev && !rx_s) state <= START;
                end

                START: begin                        // check middle of start bit
                    if (cnt == CLKS_PER_BIT/2 - 1) begin
                        cnt <= 0;
                        if (!rx_s) begin
                            bit_idx <= 0;
                            state   <= DATA;
                        end else
                            state <= IDLE;          // glitch, ignore
                    end else
                        cnt <= cnt + 1;
                end

                DATA: begin                         // sample every bit period (LSB first)
                    if (cnt == CLKS_PER_BIT - 1) begin
                        cnt   <= 0;
                        shreg <= {rx_s, shreg[7:1]};
                        if (bit_idx == 3'd7) state <= STOP;
                        else                 bit_idx <= bit_idx + 1;
                    end else
                        cnt <= cnt + 1;
                end

                STOP: begin
                    if (cnt == CLKS_PER_BIT - 1) begin
                        if (rx_s) begin
                            data  <= shreg;
                            valid <= 1'b1;
                        end
                        state <= IDLE;
                    end else
                        cnt <= cnt + 1;
                end
            endcase
        end
    end
endmodule

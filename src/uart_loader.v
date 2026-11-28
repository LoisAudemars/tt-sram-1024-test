module uart_loader #(
    parameter CLK_FREQ = 50_000_000,
    parameter BAUD     = 115_200
)(
    input  wire       clk,
    input  wire       rst,
    input  wire       rx,
    input  wire       prog_en,    // high = programming mode (e.g. a switch/jumper)

    output reg  [9:0] mem_addr,
    output reg  [7:0] mem_data,
    output reg        mem_we,     // 1-cycle write pulse
    output wire       loading     // use to hold the CPU in reset / mux the SRAM
);
    assign loading = prog_en;

    wire [7:0] rx_data;
    wire       rx_valid;

    uart_rx #(.CLK_FREQ(CLK_FREQ), .BAUD(BAUD)) u_rx (
        .clk(clk), .rst(rst || !prog_en), .rx(rx),
        .data(rx_data), .valid(rx_valid)
    );

    reg [10:0] ptr;               // 11 bits so we can detect "memory full"

    always @(posedge clk) begin
        mem_we <= 1'b0;
        if (rst || !prog_en) begin
            ptr <= 0;             // restart at address 0 each time programming begins
        end else if (rx_valid && !ptr[10]) begin
            mem_addr <= ptr[9:0];
            mem_data <= rx_data;
            mem_we   <= 1'b1;
            ptr      <= ptr + 1;
        end
    end
endmodule

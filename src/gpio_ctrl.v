`default_nettype none

module gpio_ctrl (
    input  wire       clk,
    input  wire       rst_n,
    input  wire       select_dir,
    input  wire       re,
    input  wire       we,
    input  wire [7:0] wdata,
    input  wire [7:0] uio_in,
    output reg  [7:0] rdata,
    output reg  [7:0] uio_out,
    output reg  [7:0] uio_oe
);
    reg [7:0] input_meta, input_sync;

    always @(posedge clk) begin
        input_meta <= uio_in;
        input_sync <= input_meta;
        if (re)
            rdata <= select_dir ? uio_oe : input_sync;
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            uio_out <= 8'b0;
            uio_oe <= 8'b0;
        end else if (we) begin
            if (select_dir)
                uio_oe <= wdata;
            else
                uio_out <= wdata;
        end
    end
endmodule

`default_nettype wire

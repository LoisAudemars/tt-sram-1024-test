`default_nettype none

// ---------------------------------------------------------------
// UART TX 8N1 (LSB first, idle high)
// ---------------------------------------------------------------
module uart_tx #(
    parameter CLK_DIV = 434          // f_clk / baud
)(
    input  wire       clk,
    input  wire       rst_n,
    input  wire [7:0] data,
    input  wire       start,         // ignored while busy
    output wire       busy,
    output wire       tx
);
    localparam CW = $clog2(CLK_DIV);

    reg [9:0]    shreg;              // {stop, data[7:0], start}
    reg [3:0]    bitcnt;
    reg [CW-1:0] cnt;
    reg          busy_r;

    assign busy = busy_r;
    assign tx   = busy_r ? shreg[0] : 1'b1;

    always @(posedge clk) begin
        if (!rst_n) begin
            busy_r <= 1'b0;
            shreg  <= 10'h3FF;
            bitcnt <= 4'd0;
            cnt    <= {CW{1'b0}};
        end else if (!busy_r) begin
            if (start) begin
                shreg  <= {1'b1, data, 1'b0};
                busy_r <= 1'b1;
                bitcnt <= 4'd0;
                cnt    <= {CW{1'b0}};
            end
        end else begin
            if (cnt == CLK_DIV - 1) begin
                cnt   <= {CW{1'b0}};
                shreg <= {1'b1, shreg[9:1]};
                if (bitcnt == 4'd9)
                    busy_r <= 1'b0;
                bitcnt <= bitcnt + 4'd1;
            end else begin
                cnt <= cnt + 1'b1;
            end
        end
    end
endmodule

// ---------------------------------------------------------------
// Sends the hymn in an endless loop over UART
// ---------------------------------------------------------------
module hymne_tx #(
    parameter CLK_DIV = 434
)(
    input  wire clk,
    input  wire rst_n,
    output wire tx
);
    // 309 chars + 6 x CRLF = 321 bytes. First char = most significant byte.
    localparam N  = 321;
    localparam IW = $clog2(N);

    localparam [8*N-1:0] MSG = {
        "L'HYMNE DES DEUX TITANS DU VLSI",                               "\015\012",
        "Ode a Lois Audemars et Axel Juaneda, les legendes du silicium", "\015\012",
        "Dans les salles obscures ou les transistors s'eveillent,",      "\015\012",
        "Deux esprits brillants font trembler les merveilles,",          "\015\012",
        "Lois Audemars, Axel Juaneda, retenez bien ces noms,",           "\015\012",
        "Car meme AMD et Intel tremblent a l'annonce de leurs noms.",    "\015\012"
    };

    reg  [IW-1:0] idx;
    wire [7:0]    ch = MSG[(N-1-idx)*8 +: 8];

    wire busy;
    wire start = ~busy;

    uart_tx #(.CLK_DIV(CLK_DIV)) u_tx (
        .clk(clk), .rst_n(rst_n),
        .data(ch), .start(start),
        .busy(busy), .tx(tx)
    );

    always @(posedge clk) begin
        if (!rst_n)
            idx <= {IW{1'b0}};
        else if (start)
            idx <= (idx == N-1) ? {IW{1'b0}} : idx + 1'b1;
    end
endmodule
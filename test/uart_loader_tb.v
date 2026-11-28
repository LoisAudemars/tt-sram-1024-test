`timescale 1ns/1ps

module tb_uart_loader;

    // Small ratio so simulation is fast; set to 50_000_000 / 115_200 for the real thing
    localparam CLK_FREQ     = 1_000_000;
    localparam BAUD         = 100_000;
    localparam CLKS_PER_BIT = CLK_FREQ / BAUD;
    localparam real HALF    = 1.0e9 / (2.0 * CLK_FREQ);   // half clock period in ns

    reg        clk = 0;
    reg        rst = 1;
    reg        rx  = 1;          // UART idle = high
    reg        prog_en = 0;

    wire [9:0] mem_addr;
    wire [7:0] mem_data;
    wire       mem_we;
    wire       loading;

    uart_loader #(.CLK_FREQ(CLK_FREQ), .BAUD(BAUD)) dut (
        .clk(clk), .rst(rst), .rx(rx), .prog_en(prog_en),
        .mem_addr(mem_addr), .mem_data(mem_data),
        .mem_we(mem_we), .loading(loading)
    );

    always #(HALF) clk = ~clk;

    // ------------------------------------------------------------
    // Behavioural SRAM model + write monitor
    // ------------------------------------------------------------
    reg [7:0] sram [0:1023];
    integer   write_count;
    integer   last_addr;
    integer   errors = 0;
    integer   i;

    always @(posedge clk) begin
        if (mem_we) begin
            sram[mem_addr] <= mem_data;
            write_count    <= write_count + 1;
            // writes must always be sequential
            if (mem_addr !== last_addr + 1) begin
                $display("ERROR @%0t: non-sequential write, addr=%0d (previous %0d)",
                         $time, mem_addr, last_addr);
                errors = errors + 1;
            end
            last_addr <= mem_addr;
        end
    end

    // ------------------------------------------------------------
    // Helpers
    // ------------------------------------------------------------
    // Send one 8N1 frame, LSB first
    task send_byte(input [7:0] b);
        integer k;
        begin
            rx = 0;                                   // start bit
            repeat (CLKS_PER_BIT) @(posedge clk);
            for (k = 0; k < 8; k = k + 1) begin
                rx = b[k];
                repeat (CLKS_PER_BIT) @(posedge clk);
            end
            rx = 1;                                   // stop bit
            repeat (CLKS_PER_BIT) @(posedge clk);
            repeat (2) @(posedge clk);                // small inter-byte gap
        end
    endtask

    task start_programming;
        begin
            prog_en = 0;
            repeat (4) @(posedge clk);
            write_count = 0;
            last_addr   = -1;
            prog_en = 1;
            repeat (4) @(posedge clk);
        end
    endtask

    task check_mem(input integer addr, input [7:0] expected);
        begin
            if (sram[addr] !== expected) begin
                $display("ERROR: sram[%0d] = %02h, expected %02h", addr, sram[addr], expected);
                errors = errors + 1;
            end
        end
    endtask

    task check_count(input integer expected);
        begin
            if (write_count !== expected) begin
                $display("ERROR: %0d writes, expected %0d", write_count, expected);
                errors = errors + 1;
            end
        end
    endtask

    // ------------------------------------------------------------
    // Tests
    // ------------------------------------------------------------
    reg [7:0] expected [0:1023];

    initial begin
        $dumpfile("tb_uart_loader.vcd");
        $dumpvars(0, tb_uart_loader);

        for (i = 0; i < 1024; i = i + 1) sram[i] = 8'h00;
        write_count = 0;
        last_addr   = -1;

        // Reset
        repeat (5) @(posedge clk);
        rst = 0;
        repeat (5) @(posedge clk);

        // ---- Test 1: simple program, 16 bytes ----
        $display("Test 1: 16 bytes");
        start_programming;
        for (i = 0; i < 16; i = i + 1) begin
            expected[i] = 8'hA0 + i * 7;
            send_byte(expected[i]);
        end
        check_count(16);
        for (i = 0; i < 16; i = i + 1) check_mem(i, expected[i]);

        // ---- Test 2: bytes sent while prog_en = 0 must be ignored ----
        $display("Test 2: bytes ignored when prog_en = 0");
        prog_en = 0;
        repeat (4) @(posedge clk);
        write_count = 0;
        send_byte(8'hFF);
        send_byte(8'hEE);
        check_count(0);
        check_mem(0, expected[0]);                    // unchanged

        // ---- Test 3: pointer restarts at 0 on a new programming session ----
        $display("Test 3: restart at address 0");
        start_programming;
        send_byte(8'h11);
        send_byte(8'h22);
        send_byte(8'h33);
        check_count(3);
        check_mem(0, 8'h11);
        check_mem(1, 8'h22);
        check_mem(2, 8'h33);
        check_mem(3, expected[3]);                    // untouched by the short load

        // ---- Test 4: edge values ----
        $display("Test 4: 0x00 and 0xFF");
        start_programming;
        send_byte(8'h00);
        send_byte(8'hFF);
        send_byte(8'h55);
        send_byte(8'hAA);
        check_count(4);
        check_mem(0, 8'h00);
        check_mem(1, 8'hFF);
        check_mem(2, 8'h55);
        check_mem(3, 8'hAA);

        // ---- Test 5: memory full, extra bytes are dropped ----
        $display("Test 5: overflow (1024 + 3 bytes)");
        start_programming;
        for (i = 0; i < 1027; i = i + 1) begin
            if (i < 1024) expected[i] = i[7:0] ^ 8'h5A;
            send_byte(i[7:0] ^ 8'h5A);
        end
        check_count(1024);
        for (i = 0; i < 1024; i = i + 1) check_mem(i, expected[i]);

        // ---- Summary ----
        repeat (10) @(posedge clk);
        if (errors == 0) $display("PASS: all tests passed");
        else             $display("FAIL: %0d error(s)", errors);
        $finish;
    end

    // Watchdog
    initial begin
        #(2_000_000_000);
        $display("FAIL: timeout");
        $finish;
    end

endmodule
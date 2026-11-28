`timescale 1ns/1ps
`default_nettype none

module rtl_tb;
    localparam integer UART_CYCLES_PER_BIT = 434;

    reg clk = 1'b0;
    reg rst_n = 1'b0;
    reg [7:0] ui_in = 8'b0;
    reg uart_loading = 1'b1;
    reg uart_rx = 1'b1;
    reg [7:0] gpio_inputs = 8'b0;
    wire [7:0] uo_out, uio_out, uio_oe;
    wire [7:0] gpio_pins = (gpio_inputs & ~uio_oe) | (uio_out & uio_oe);
    wire [7:0] uio_in = uart_loading ? {uart_rx, 7'b0} : gpio_pins;
    reg [7:0] program_bytes [0:1023];
    integer byte_count, cycle_limit, cycle, i;
    reg [7:0] prev_output, prev_direction;

    always #10 clk = ~clk;

    tt_um_loisaudemars_8bit_cpu dut (
        .clk(clk), .rst_n(rst_n), .ena(1'b1),
        .ui_in(ui_in), .uo_out(uo_out),
        .uio_in(uio_in), .uio_out(uio_out), .uio_oe(uio_oe)
    );

    task send_uart_byte(input [7:0] value);
        integer bit_index;
        begin
            uart_rx = 1'b0;
            repeat (UART_CYCLES_PER_BIT) @(negedge clk);
            for (bit_index = 0; bit_index < 8; bit_index = bit_index + 1) begin
                uart_rx = value[bit_index];
                repeat (UART_CYCLES_PER_BIT) @(negedge clk);
            end
            uart_rx = 1'b1;
            repeat (UART_CYCLES_PER_BIT) @(negedge clk);
        end
    endtask

    initial begin
        if (!$value$plusargs("bytes=%d", byte_count) || byte_count < 1 || byte_count > 1024)
            $fatal(1, "Invalid program length");
        if (!$value$plusargs("cycles=%d", cycle_limit) || cycle_limit < 1)
            $fatal(1, "Invalid cycle limit");
        if (!$value$plusargs("gpio=%h", gpio_inputs))
            gpio_inputs = 8'b0;
        $readmemh("program.mem", program_bytes, 0, byte_count - 1);

        repeat (4) @(negedge clk);
        rst_n = 1'b1;
        ui_in = 8'hC1;
        repeat (4) @(negedge clk);
        for (i = 0; i < byte_count; i = i + 1)
            send_uart_byte(program_bytes[i]);
        for (i = 0; i < byte_count; i = i + 1) begin
            if (dut.sram.i_SRAM_1P_behavioral_bm_bist.memory[i] !== program_bytes[i])
                $fatal(1, "UART load mismatch at SRAM address 0x%03h", i[9:0]);
        end

        if ($test$plusargs("wave")) begin
            $dumpfile("wave.vcd");
            $dumpvars(1, rtl_tb);
            $dumpvars(2, dut.cpu);
        end

        uart_loading = 1'b0;
        ui_in = 8'hC0;
        @(negedge clk);
        ui_in = 8'h00;
        cycle = 0;
        prev_output = uio_out;
        prev_direction = uio_oe;
        $display("SIM_GPIO %0d %02h %02h", cycle, uio_out, uio_oe);
        while (cycle < cycle_limit && dut.halt !== 1'b1) begin
            @(negedge clk);
            cycle = cycle + 1;
            if (uio_out !== prev_output || uio_oe !== prev_direction) begin
                $display("SIM_GPIO %0d %02h %02h", cycle, uio_out, uio_oe);
                prev_output = uio_out;
                prev_direction = uio_oe;
            end
        end

        $display("SIM_RESULT %0d %b %03h %02h %02h %b %b %02h %02h %02h",
                 cycle, dut.halt, dut.cpu.pc, dut.cpu.ir, dut.acc,
                 dut.flag_z, dut.flag_c, uio_out, uio_oe, gpio_pins);
        $writememh("sram.mem", dut.sram.i_SRAM_1P_behavioral_bm_bist.memory);
        $finish;
    end
endmodule

`default_nettype wire

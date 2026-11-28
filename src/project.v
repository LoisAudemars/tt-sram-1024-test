/*
 * Copyright (c) 2024 Uri Shkaed
 * SPDX-License-Identifier: Apache-2.0
 */

`default_nettype none

module tt_um_loisaudemars_8bit_cpu (
    input  wire [7:0] ui_in,    // Dedicated inputs
    output wire [7:0] uo_out,   // Dedicated outputs
    input  wire [7:0] uio_in,   // IOs: Input path
    output wire [7:0] uio_out,  // IOs: Output path
    output wire [7:0] uio_oe,   // IOs: Enable path (active high: 0=input, 1=output)
    input  wire       ena,      // always 1 when the design is powered, so you can ignore it
    input  wire       clk,      // clock
    input  wire       rst_n     // reset_n - low to reset
);

  assign uio_oe  = 8'b0;  // All bidirectional IOs are inputs
  assign uio_out = 8'b0;

  wire       wen = ui_in[7];
  wire       bank_select = ui_in[6];
  wire [5:0] addr_low = ui_in[5:0];
  reg  [3:0] addr_high_reg;
  wire [3:0] addr_high_in = uio_in[3:0];
  wire [9:0] host_addr = {bank_select ? addr_high_in : addr_high_reg, addr_low};
  wire       start = (ui_in == 8'hC0);
  reg        running;

  wire [9:0] cpu_addr;
  wire [7:0] cpu_wdata, acc, sram_rdata;
  wire       cpu_re, cpu_we, halt, flag_z, flag_c;
  reg        read_ready;

  wire [9:0] uart_addr;
  wire [7:0] uart_wdata;
  wire       uart_we, uart_loading;

  always @(posedge clk) begin
    if (!rst_n) begin
      addr_high_reg <= 4'b0;
      running <= 1'b0;
      read_ready <= 1'b0;
    end else begin
      if (!running) begin
        if (start)
          running <= 1'b1;
        else if (bank_select && !uart_loading)
          addr_high_reg <= addr_high_in;
      end
      // The SRAM samples the request on this edge. The CPU consumes DOUT
      // on the next edge, when read_ready also prevents a second read.
      read_ready <= running && cpu_re && !read_ready;
    end
  end

  assign uo_out = running ? (ui_in[0] ? {5'b0, flag_c, flag_z, halt} : acc)
                          : sram_rdata;

  uart_loader program_loader (
      .clk(clk),
      .rst(!rst_n),
      .rx(uio_in[7]),
      .prog_en(!running && (ui_in == 8'hC1)),
      .mem_addr(uart_addr),
      .mem_data(uart_wdata),
      .mem_we(uart_we),
      .loading(uart_loading)
  );

  cpu_core cpu (
      .clk(clk),
      .rst_n(rst_n),
      .run_enable(running),
      .mem_rdata(sram_rdata),
      .mem_ready(read_ready || cpu_we),
      .mem_addr(cpu_addr),
      .mem_wdata(cpu_wdata),
      .mem_re(cpu_re),
      .mem_we(cpu_we),
      .halt(halt),
      .acc(acc),
      .flag_z(flag_z),
      .flag_c(flag_c)
  );

  RM_IHPSG13_1P_1024x8_c2_bm_bist sram (
      .A_CLK(clk),
      .A_MEN(rst_n),
      .A_WEN(running ? cpu_we : (uart_loading ? uart_we : (wen && !bank_select))),
      .A_REN(running ? (cpu_re && !read_ready) : (!uart_loading && !wen)),
      .A_ADDR(running ? cpu_addr : (uart_loading ? uart_addr : host_addr)),
      .A_DIN(running ? cpu_wdata : (uart_loading ? uart_wdata : uio_in)),
      .A_DLY(1'b1),
      .A_DOUT(sram_rdata),
      .A_BM(8'b11111111),
      .A_BIST_CLK(1'b0),
      .A_BIST_EN(1'b0),
      .A_BIST_MEN(1'b0),
      .A_BIST_WEN(1'b0),
      .A_BIST_REN(1'b0),
      .A_BIST_ADDR(10'b0),
      .A_BIST_DIN(8'b0),
      .A_BIST_BM(8'b0)
  );

  wire _unused = &{ena, 1'b0};
endmodule

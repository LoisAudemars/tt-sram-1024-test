`default_nettype none

module cpu_core (
    input  wire       clk,
    input  wire       rst_n,
    input  wire       run_enable,
    input  wire [7:0] mem_rdata,
    input  wire       mem_ready,
    output wire [9:0] mem_addr,
    output wire [7:0] mem_wdata,
    output wire       mem_re,
    output wire       mem_we,
    output wire       halt,
    output wire [7:0] acc,
    output wire       flag_z,
    output wire       flag_c,
    output wire       mem_data_access
);
    wire [7:0] ir;
    wire [9:0] pc;
    reg [9:0] operand_addr;
    wire pc_inc, pc_load, ir_load, acc_load;
    wire addr_lo_load, addr_hi_load, use_operand_addr;
    wire [2:0] alu_op;

    assign mem_addr = use_operand_addr ? operand_addr : pc;
    assign mem_wdata = acc;
    assign mem_data_access = use_operand_addr;

    // Address operands encode the low byte first, then bits 9:8.
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            operand_addr <= 10'h000;
        else begin
            if (addr_lo_load)
                operand_addr[7:0] <= mem_rdata;
            if (addr_hi_load)
                operand_addr[9:8] <= mem_rdata[1:0];
        end
    end

    control_unit control (
        .clk(clk),
        .rst_n(rst_n),
        .run_enable(run_enable),
        .ir(ir),
        .mem_ready(mem_ready),
        .flag_z(flag_z),
        .mem_re(mem_re),
        .mem_we(mem_we),
        .use_operand_addr(use_operand_addr),
        .addr_lo_load(addr_lo_load),
        .addr_hi_load(addr_hi_load),
        .pc_inc(pc_inc),
        .pc_load(pc_load),
        .ir_load(ir_load),
        .acc_load(acc_load),
        .alu_op(alu_op),
        .halt(halt)
    );

    alu_and_regs datapath (
        .pc_next(operand_addr),
        .clk(clk),
        .rst_n(rst_n),
        .pc_inc(pc_inc),
        .pc_load(pc_load),
        .ir_load(ir_load),
        .acc_load(acc_load),
        .alu_op(alu_op),
        .mem_rdata(mem_rdata),
        .pc(pc),
        .ir(ir),
        .acc(acc),
        .flag_z(flag_z),
        .flag_c(flag_c)
    );
endmodule

`default_nettype wire

`default_nettype none

module alu_and_regs (
    input  wire       clk,
    input  wire       rst_n,
    input  wire       pc_inc,
    input  wire       pc_load,
    input  wire [9:0] pc_next,
    input  wire       ir_load,
    input  wire       acc_load,
    input  wire [2:0] alu_op,
    input  wire [7:0] mem_rdata,
    output reg  [9:0] pc,
    output reg  [7:0] ir,
    output reg  [7:0] acc,
    output reg        flag_z,
    output reg        flag_c
);
    wire [7:0] alu_result;
    wire alu_zero, alu_carry, alu_overflow;

    alu datapath_alu (
        .A(acc),
        .B(mem_rdata),
        .opcode(alu_op),
        .Y(alu_result),
        .zero(alu_zero),
        .carry(alu_carry),
        .overflow(alu_overflow)
    );

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            pc <= 10'h000;
            ir <= 8'h00;
            acc <= 8'h00;
            flag_z <= 1'b0;
            flag_c <= 1'b0;
        end else begin
            if (pc_load)
                pc <= pc_next;
            else if (pc_inc)
                pc <= pc + 10'd1;
            if (ir_load)
                ir <= mem_rdata;
            if (acc_load) begin
                acc <= alu_result;
                flag_z <= alu_zero;
                flag_c <= alu_carry;
            end
        end
    end

    wire _unused = &{alu_overflow, 1'b0};
endmodule

`default_nettype wire

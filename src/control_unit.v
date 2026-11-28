`default_nettype none

module control_unit (
    input  wire       clk,
    input  wire       rst_n,
    input  wire       run_enable,
    input  wire [7:0] ir,
    input  wire       mem_ready,
    input  wire       flag_z,
    output wire       mem_re,
    output wire       mem_we,
    output wire       use_operand_addr,
    output wire       addr_lo_load,
    output wire       addr_hi_load,
    output wire       pc_inc,
    output wire       pc_load,
    output wire       ir_load,
    output wire       acc_load,
    output wire [2:0] alu_op,
    output wire       halt
);
    localparam [7:0] OP_LDI  = 8'h10;
    localparam [7:0] OP_ADDI = 8'h11;
    localparam [7:0] OP_STA  = 8'h12;
    localparam [7:0] OP_LDA  = 8'h13;
    localparam [7:0] OP_SUBI = 8'h14;
    localparam [7:0] OP_JMP  = 8'h15;
    localparam [7:0] OP_JZ   = 8'h16;
    localparam [7:0] OP_HLT  = 8'hFF;

    localparam [3:0] WAIT_RUN  = 4'd0,
                     FETCH     = 4'd1,
                     DECODE    = 4'd2,
                     READ_IMM  = 4'd3,
                     HALTED    = 4'd4,
                     READ_LO   = 4'd5,
                     BEFORE_HI = 4'd6,
                     READ_HI   = 4'd7,
                     EXEC_ADDR = 4'd8,
                     WRITE     = 4'd9,
                     READ_DATA = 4'd10;

    reg [3:0] state;

    assign mem_re = rst_n && ((state == FETCH) || (state == READ_IMM) ||
                             (state == READ_LO) || (state == READ_HI) ||
                             (state == READ_DATA));
    assign mem_we = rst_n && (state == WRITE);
    assign use_operand_addr = (state == WRITE) || (state == READ_DATA);
    assign pc_inc = mem_re && mem_ready && (state != READ_DATA);
    assign ir_load = pc_inc && (state == FETCH);
    assign acc_load = mem_re && mem_ready &&
                      ((state == READ_IMM) || (state == READ_DATA));
    assign addr_lo_load = pc_inc && (state == READ_LO);
    assign addr_hi_load = pc_inc && (state == READ_HI);
    assign pc_load = (state == EXEC_ADDR) &&
                     ((ir == OP_JMP) || ((ir == OP_JZ) && flag_z));
    assign alu_op = ((ir == OP_LDI) || (ir == OP_LDA)) ? 3'b111 :
                    (ir == OP_SUBI) ? 3'b001 : 3'b000;
    assign halt = (state == HALTED);

    // WAIT_RUN, DECODE, BEFORE_HI and EXEC_ADDR separate consecutive memory requests.
    // Once started, an instruction completes even if run_enable drops.
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            state <= WAIT_RUN;
        else begin
            case (state)
                WAIT_RUN: if (run_enable) state <= FETCH;
                FETCH:    if (mem_ready) state <= DECODE;
                DECODE: begin
                    case (ir)
                        OP_LDI, OP_ADDI, OP_SUBI: state <= READ_IMM;
                        OP_STA, OP_LDA, OP_JMP, OP_JZ:  state <= READ_LO;
                        OP_HLT:          state <= HALTED;
                        default:         state <= HALTED;
                    endcase
                end
                READ_IMM: if (mem_ready) state <= WAIT_RUN;
                READ_LO:  if (mem_ready) state <= BEFORE_HI;
                BEFORE_HI:               state <= READ_HI;
                READ_HI:  if (mem_ready) state <= EXEC_ADDR;
                EXEC_ADDR: begin
                    case (ir)
                        OP_STA:  state <= WRITE;
                        OP_LDA:  state <= READ_DATA;
                        default: state <= WAIT_RUN;
                    endcase
                end
                READ_DATA: if (mem_ready) state <= WAIT_RUN;
                WRITE:    if (mem_ready) state <= WAIT_RUN;
                HALTED:   state <= HALTED;
                default:  state <= WAIT_RUN;
            endcase
        end
    end
endmodule

`default_nettype wire

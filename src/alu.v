
module alu (
    input  wire [7:0] A,
    input  wire [7:0] B,
    input  wire [2:0] opcode,

    output reg  [7:0] Y,
    output wire       zero,
    output reg        carry,
    output reg        overflow
);

    reg [8:0] temp;

    always @(*) begin

        Y        = 8'b0;
        carry    = 1'b0;
        overflow = 1'b0;
        temp     = 9'b0;

        case (opcode)

            // ADD: A + B
            3'b000: begin
                temp = {1'b0, A} + {1'b0, B};
                Y = temp[7:0];
                carry = temp[8];

                overflow =
                    (~(A[7] ^ B[7])) &
                    (A[7] ^ Y[7]);
            end

            // SUB: A - B
            3'b001: begin
                temp = {1'b0, A} - {1'b0, B};
                Y = temp[7:0];

                // Carry = 1 means NO borrow
                carry = ~temp[8];

                overflow =
                    (A[7] ^ B[7]) &
                    (A[7] ^ Y[7]);
            end

            // AND
            3'b010: begin
                Y = A & B;
            end

            // OR
            3'b011: begin
                Y = A | B;
            end

            // XOR
            3'b100: begin
                Y = A ^ B;
            end

            // NOT A
            3'b101: begin
                Y = ~A;
            end

            // PASS A
            3'b110: begin
                Y = A;
            end

            // PASS B
            3'b111: begin
                Y = B;
            end

        endcase
    end

    // Zero flag
    assign zero = (Y == 8'b0);

endmodule

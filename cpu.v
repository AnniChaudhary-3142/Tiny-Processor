// ============================================================================
// Tiny Processor 
// 4-bit PC, 16 instructions, 4 registers, 8-bit data
// ============================================================================
module program_counter (
    input  wire       clk,
    input  wire       rst,
    input  wire       halt,
    output reg  [3:0] pc
);
    always @(posedge clk or posedge rst) begin
        if (rst)
            pc <= 4'b0000;
        else if (!halt)
            pc <= pc + 4'b0001;
    end
endmodule

module instruction_memory (
    input  wire        clk,
    input  wire        wr_en,
    input  wire [3:0]  wr_addr,
    input  wire [9:0]  wr_data,
    input  wire [3:0]  rd_addr,
    output wire [9:0]  rd_data
);
    reg [9:0] mem [0:15];
    integer i;
    initial begin
        for (i = 0; i < 16; i = i + 1)
            mem[i] = 10'b1010_000000;
    end
    always @(posedge clk) begin
        if (wr_en)
            mem[wr_addr] <= wr_data;
    end
    assign rd_data = mem[rd_addr];
endmodule

module control_unit (
    input  wire [3:0] opcode,
    output reg        reg_write,
    output reg        reg_write2,
    output reg  [3:0] alu_op,
    output reg        is_load,
    output reg        is_store,
    output reg        is_halt,
    output reg        is_div
);
    always @(*) begin
        reg_write = 0; reg_write2 = 0; alu_op = 4'b0000;
        is_load = 0; is_store = 0; is_halt = 0; is_div = 0;
        case (opcode)
            4'b0000: begin reg_write=1; is_load=1;                           end
            4'b0001: begin reg_write=1; alu_op=4'b0001;                      end
            4'b0010: begin reg_write=1; alu_op=4'b0010;                      end
            4'b0011: begin reg_write=1; alu_op=4'b0011;                      end
            4'b0100: begin reg_write=1; reg_write2=1; alu_op=4'b0100; is_div=1; end
            4'b0101: begin reg_write=1; alu_op=4'b0101;                      end
            4'b0110: begin reg_write=1; alu_op=4'b0110;                      end
            4'b0111: begin reg_write=1; alu_op=4'b0111;                      end
            4'b1000: begin reg_write=1; alu_op=4'b1000;                      end
            4'b1001: begin is_store=1;                                       end
            4'b1010: begin is_halt=1;                                        end
            default: begin is_halt=1;                                        end
        endcase
    end
endmodule

module register_file (
    input  wire       clk,
    input  wire       rst,
    input  wire       we1,
    input  wire [1:0] wr_addr1,
    input  wire [7:0] wr_data1,
    input  wire       we2,
    input  wire [1:0] wr_addr2,
    input  wire [7:0] wr_data2,
    input  wire [1:0] rd_addr,
    input  wire [1:0] rs_addr,
    output wire [7:0] rd_data,
    output wire [7:0] rs_data
);
    reg [7:0] regs [0:3];
    integer i;
    always @(posedge clk or posedge rst) begin
        if (rst) begin
            for (i = 0; i < 4; i = i + 1)
                regs[i] <= 8'd0;
        end else begin
            if (we2) regs[wr_addr2] <= wr_data2;
            if (we1) regs[wr_addr1] <= wr_data1;
        end
    end
    assign rd_data = regs[rd_addr];
    assign rs_data = regs[rs_addr];
endmodule

module alu (
    input  wire [7:0] a,
    input  wire [7:0] b,
    input  wire [3:0] alu_op,
    output reg  [7:0] result,
    output reg  [7:0] remainder
);
    always @(*) begin
        result    = 8'd0;
        remainder = 8'd0;
        case (alu_op)
            4'b0001: result = a + b;
            4'b0010: result = a - b;
            4'b0011: result = a * b;
            4'b0100: begin
                if (b != 8'd0) begin
                    result    = a / b;
                    remainder = a % b;
                end else begin
                    result    = 8'hFF;
                    remainder = 8'hFF;
                end
            end
            4'b0101: result = a & b;
            4'b0110: result = a | b;
            4'b0111: result = ~b;
            4'b1000: result = b;
            default: result = 8'd0;
        endcase
    end
endmodule

module tiny_processor (
    input  wire       clk,
    input  wire       rst,
    output reg  [7:0] out,
    output wire       halted,
    input  wire        imem_wr_en,
    input  wire [3:0]  imem_wr_addr,
    input  wire [9:0]  imem_wr_data
);
    wire [3:0]  pc;
    wire [9:0]  instruction;
    wire [3:0] opcode  = instruction[9:6];
    wire [1:0] rd_addr = instruction[5:4];
    wire [1:0] rs_addr = instruction[3:2];
    wire [3:0] imm4    = instruction[3:0];
    wire       reg_write, reg_write2;
    wire [3:0] alu_op;
    wire       is_load, is_store, is_halt, is_div;
    wire [7:0] rd_data, rs_data;
    wire [7:0] alu_result, alu_remainder;
    wire [7:0] imm_value = {4'b0000, imm4};
    wire [7:0] wr_data1  = is_load ? imm_value : alu_result;
    wire [1:0] wr_addr2 = rd_addr + 2'b01;
    wire [7:0] wr_data2 = alu_remainder;

    reg halt_reg;
    always @(posedge clk or posedge rst) begin
        if (rst)          halt_reg <= 1'b0;
        else if (is_halt) halt_reg <= 1'b1;
    end
    assign halted = halt_reg;

    always @(posedge clk or posedge rst) begin
        if (rst)           out <= 8'd0;
        else if (is_store) out <= rd_data;
    end

    program_counter PC_UNIT (
        .clk(clk), .rst(rst), .halt(halt_reg), .pc(pc)
    );
    instruction_memory IMEM (
        .clk(clk),
        .wr_en(imem_wr_en), .wr_addr(imem_wr_addr), .wr_data(imem_wr_data),
        .rd_addr(pc), .rd_data(instruction)
    );
    control_unit CU (
        .opcode(opcode),
        .reg_write(reg_write), .reg_write2(reg_write2),
        .alu_op(alu_op),
        .is_load(is_load), .is_store(is_store), .is_halt(is_halt), .is_div(is_div)
    );
    register_file RF (
        .clk(clk), .rst(rst),
        .we1(reg_write & ~halt_reg), .wr_addr1(rd_addr), .wr_data1(wr_data1),
        .we2(reg_write2 & ~halt_reg), .wr_addr2(wr_addr2), .wr_data2(wr_data2),
        .rd_addr(rd_addr), .rs_addr(rs_addr),
        .rd_data(rd_data), .rs_data(rs_data)
    );
    alu ALU_UNIT (
        .a(rd_data), .b(rs_data), .alu_op(alu_op),
        .result(alu_result), .remainder(alu_remainder)
    );
endmodule

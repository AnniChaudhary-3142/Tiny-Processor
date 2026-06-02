module tiny_processor_tb;

    localparam R0 = 2'd0, R1 = 2'd1, R2 = 2'd2, R3 = 2'd3;

    reg         clk, rst;
    wire [7:0]  out;
    wire        halted;
    reg         imem_wr_en;
    reg  [3:0]  imem_wr_addr;
    reg  [9:0]  imem_wr_data;
    reg  [3:0]  load_pc;

    integer step_count;

    tiny_processor UUT (
        .clk(clk), .rst(rst), .out(out), .halted(halted),
        .imem_wr_en(imem_wr_en), .imem_wr_addr(imem_wr_addr),
        .imem_wr_data(imem_wr_data)
    );

    // Clock
    initial clk = 0;
    always #5 clk = ~clk;

    // Wave dump
    initial begin
        $dumpfile("tiny_processor.vcd");
        $dumpvars(0, tiny_processor_tb);
    end

    // ------------------------------------------------------------
    // Program loader: writes instructions into IMEM only
    // ------------------------------------------------------------
    task emit (input [9:0] instr);
        begin
            imem_wr_en   = 1'b1;
            imem_wr_addr = load_pc;
            imem_wr_data = instr;
            @(posedge clk); #1;
            load_pc = load_pc + 1;
        end
    endtask

    task LOAD_IMM (input [1:0] rd, input [3:0] imm);
        emit({4'b0000, rd, imm});
    endtask

    task ADD_RR (input [1:0] rd, input [1:0] rs);
        emit({4'b0001, rd, rs, 2'b00});
    endtask

    task SUB_RR (input [1:0] rd, input [1:0] rs);
        emit({4'b0010, rd, rs, 2'b00});
    endtask

    task MUL_RR (input [1:0] rd, input [1:0] rs);
        emit({4'b0011, rd, rs, 2'b00});
    endtask

    task DIV_RR (input [1:0] rd, input [1:0] rs);
        emit({4'b0100, rd, rs, 2'b00});
    endtask

    task AND_RR (input [1:0] rd, input [1:0] rs);
        emit({4'b0101, rd, rs, 2'b00});
    endtask

    task OR_RR (input [1:0] rd, input [1:0] rs);
        emit({4'b0110, rd, rs, 2'b00});
    endtask

    task NOT_RR (input [1:0] rd, input [1:0] rs);
        emit({4'b0111, rd, rs, 2'b00});
    endtask

    task MOV_RR (input [1:0] rd, input [1:0] rs);
        emit({4'b1000, rd, rs, 2'b00});
    endtask

    task STORE_R (input [1:0] rd);
        emit({4'b1001, rd, 4'b0000});
    endtask

    task HALT_OP;
        emit(10'b1010_000000);
    endtask

    // ------------------------------------------------------------
    // Pretty-printer for processor state
    // ------------------------------------------------------------
    task print_state;
        begin
            $display("T=%0t  STEP=%0d  PC=%0d  INSTR=%b  HALT=%b  OUT=%0d",
                     $time, step_count, UUT.PC_UNIT.pc, UUT.instruction, halted, out);
            $display("        R0=%0d  R1=%0d  R2=%0d  R3=%0d",
                     UUT.RF.regs[0], UUT.RF.regs[1],
                     UUT.RF.regs[2], UUT.RF.regs[3]);
        end
    endtask

    // ------------------------------------------------------------
    // Execution monitor: prints after each instruction executes
    // ------------------------------------------------------------
    always @(posedge clk) begin
        if (rst) begin
            step_count <= 0;
        end else begin
            #1;
            step_count = step_count + 1;
            print_state;
        end
    end

    // ------------------------------------------------------------
    // Single program:
    //   (7 + 3) * (9 - 5) = 40
    //   40 / 7 => quotient = 5, remainder = 5
    // ------------------------------------------------------------
    initial begin
        $display("");
        $display("============================================================");
        $display(" Tiny Processor — Single Program Run with Execution Trace");
        $display("============================================================");

        rst          = 1'b1;
        imem_wr_en   = 1'b0;
        imem_wr_addr = 4'd0;
        imem_wr_data = 10'd0;
        load_pc      = 4'd0;
        step_count   = 0;

        #20;

        // Build program into IMEM while reset is high
        LOAD_IMM(R0, 4'd7);   // R0 = 7
        LOAD_IMM(R1, 4'd3);   // R1 = 3
        ADD_RR  (R0, R1);     // R0 = 10
        LOAD_IMM(R2, 4'd9);   // R2 = 9
        LOAD_IMM(R3, 4'd5);   // R3 = 5
        SUB_RR  (R2, R3);     // R2 = 4
        MUL_RR  (R0, R2);     // R0 = 40
        STORE_R (R0);         // OUT = 40

        LOAD_IMM(R1, 4'd7);   // R1 = 7
        DIV_RR  (R0, R1);     // R0 = 5 (quotient), R1 = 5 (remainder)
        STORE_R (R0);         // OUT = 5
        HALT_OP();            // stop execution

        // Stop loading and start execution
        imem_wr_en = 1'b0;
        @(posedge clk);
        rst = 1'b0;

        // Wait until processor halts
        @(posedge halted);
        #2;

        $display("");
        $display("============================================================");
        $display(" Final Check");
        $display("============================================================");
        $display("Expected: R0=5, R1=5, OUT=5");
        $display("Actual  : R0=%0d, R1=%0d, OUT=%0d",
                 UUT.RF.regs[0], UUT.RF.regs[1], out);

        if (UUT.RF.regs[0] == 8'd5 &&
            UUT.RF.regs[1] == 8'd5 &&
            out            == 8'd5)
            $display("PASS");
        else
            $display("FAIL");

        #20;
        $finish;
    end

    // Safety timeout
    initial begin
        #20000;
        $display("TIMEOUT");
        $finish;
    end

endmodule

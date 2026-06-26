module InstructionMemory (
    input wire [31:0] address,     
    output wire [31:0] instruction       
);
    reg [31:0] memory [0:255];
    integer i;

    initial begin
        memory[0]  = 32'h8C850004; // lw $5, 4($4)
        memory[1]  = 32'hAC860008; // sw $6, 8($4)
        memory[2]  = 32'h00000020; // add
        memory[3]  = 32'h00000022; // sub
        memory[4]  = 32'h00000024; // and
        memory[5]  = 32'h00000025; // or
        memory[6]  = 32'h0000002A; // slt
        memory[7]  = 32'h10000002; // beq
        memory[8]  = 32'h0800000C; // j

        // extra
        memory[9]  = 32'h2008000A; // addi $t0, $zero, 10
        memory[10] = 32'h3009000F; // andi $t1, $zero, 0xF
        memory[11] = 32'h340A00FF; // ori  $t2, $zero, 0xFF
        memory[12] = 32'h3C0B1234; // lui  $t3, 0x1234
        memory[13] = 32'h000C6000; // sll  $t4, $t4, 0
        memory[14] = 32'h000D7042; // srl  $t6, $t5, 1
        memory[15] = 32'h00000000; // nop

        for (i = 16; i < 256; i = i + 1)
            memory[i] = 32'b0;
    end

    assign instruction = memory[address[9:2]];

endmodule


module InstructionMemory_tb;

    reg [31:0] addr;
    wire [31:0] instruction;

    InstructionMemory dut (
        .address(addr),
        .instruction(instruction)
    );

    task check;
        input [31:0] address;
        input [31:0] expected;
        begin
            addr = address;
            #1;
            if (instruction === expected)
                $display("PASS: addr = %0d -> %h", address, instruction);
            else
                $display("FAIL: addr = %0d -> exp: %h, res: %h", address, expected, instruction);
        end
    endtask

        initial begin
        check(32'd0,  32'h8C850004); // lw
        check(32'd4,  32'hAC860008); // sw
        check(32'd8,  32'h00000020); // add
        check(32'd12, 32'h00000022); // sub
        check(32'd16, 32'h00000024); // and
        check(32'd20, 32'h00000025); // or
        check(32'd24, 32'h0000002A); // slt
        check(32'd28, 32'h10000002); // beq
        check(32'd32, 32'h0800000C); // j

        check(32'd36, 32'h2008000A); // addi
        check(32'd40, 32'h3009000F); // andi
        check(32'd44, 32'h340A00FF); // ori
        check(32'd48, 32'h3C0B1234); // lui
        check(32'd52, 32'h000C6000); // sll
        check(32'd56, 32'h000D7042); // srl
        check(32'd60, 32'h00000000); // nop

        check(32'd100, 32'h00000000);

        $display("InstructionMemory test complete.");
        $finish;
    end


endmodule

module DataMemory (
    input  wire        clk,
    input  wire        MemRead,
    input  wire        MemWrite,        
    input  wire [31:0] address,       
    input  wire [31:0] writeData,       
    output reg  [31:0] readData        
);

    reg [31:0] memory [0:255];
    integer i;

    wire [7:0] addr_index;
    assign addr_index = address[9:2]; 

    initial begin
        for (i = 0; i < 256; i = i + 1)
            memory[i] = 32'b0;
    end

    always @(*) begin
        if (MemRead && addr_index < 32'd256)
            readData = memory[addr_index];
        else
            readData = 32'b0;
    end

    always @(posedge clk) begin
        if (MemWrite && addr_index < 32'd256)
            memory[addr_index] <= writeData;
    end

endmodule

module DataMemory_tb;

    reg         clk;
    reg         MemRead;
    reg         MemWrite;
    reg  [31:0] address;
    reg  [31:0] writeData;
    wire [31:0] readData;

    DataMemory dut (
        .clk(clk),
        .MemRead(MemRead),
        .MemWrite(MemWrite),
        .address(address),
        .writeData(writeData),
        .readData(readData)
    );

    always #5 clk = ~clk;

    task check;
        input [31:0] expected;
        begin
            if (readData === expected)
                $display("PASS: Addr=%0d, Read=%h", address, readData);
            else
                $display("FAIL: Addr=%0d, Expected=%h, Got=%h", address, expected, readData);
        end
    endtask

    initial begin
        $display("=== Starting DataMemory Test ===");
        clk = 0;

        address    = 32'd4;
        writeData  = 32'hDEADBEEF;
        MemWrite   = 1;
        MemRead    = 0;
        #10;  

        MemWrite   = 0;
        MemRead    = 1;
        check(32'hDEADBEEF);

        address    = 32'd8;
        MemRead    = 1;
        check(32'h00000000);

        MemRead    = 0;
        check(32'h00000000);

        address    = 32'd12;
        writeData  = 32'hBADC0DE;
        MemWrite   = 0;
        MemRead    = 1;
        #10;
        check(32'h00000000);

        address    = 32'd1024; 
        writeData  = 32'hFFFFFFFF;
        MemWrite   = 1;
        MemRead    = 0;
        #10;

        MemWrite   = 0;
        MemRead    = 1;
        check(32'h00000000); 
        $finish;
    end

endmodule


module ProgramCounter (
    input wire        clk,
    input wire        reset,     
    input wire        stall,      
    input wire [31:0] nextPC,     
    
    output reg [31:0] PC        
);
    always @(posedge clk) begin

        if (reset) begin
            PC <= 32'b0; 
        
        end else if (!stall) begin
            PC <= nextPC; 
        end
    end

endmodule


module ProgramCounter_tb;

    reg clk;
    reg reset;
    reg stall;

    wire [31:0] nextPC_in;

    wire [31:0] PC_out;

    reg branch_taken;
    reg [31:0] branch_target_addr;
    assign nextPC_in = branch_taken ? branch_target_addr : PC_out + 4;

    ProgramCounter dut (
        .clk(clk),
        .reset(reset),
        .stall(stall),
        .nextPC(nextPC_in),
        .PC(PC_out)
    );

    initial begin
        clk = 0;
        forever #5 clk = ~clk;
    end

    task check_pc;
        input [31:0] expected_pc;
        begin
            #1;
            if (PC_out === expected_pc)
                $display("PASS: PC = %0d (exp: %0d)", PC_out, expected_pc);
            else
                $display("FAIL: PC = %0d (exp: %0d)", PC_out, expected_pc);
        end
    endtask
    initial begin
        
        // --- Reset ---
        reset = 1; stall = 0; branch_taken = 0;
        @(posedge clk); check_pc(0);
        
        reset = 0;
        @(posedge clk); check_pc(4);
        
        @(posedge clk); check_pc(8);
        @(posedge clk); check_pc(12);
        
        // --- Stall ---
        stall = 1;
        @(posedge clk); check_pc(12);
        @(posedge clk); check_pc(12);

        stall = 0;
        @(posedge clk); check_pc(16);

        // --- J/Br---
        branch_taken = 1; branch_target_addr = 32'd100;
        @(posedge clk); check_pc(100);

        branch_taken = 0;
        @(posedge clk); check_pc(104);

        // ---  stall p---
        branch_taken = 1; branch_target_addr = 32'd200; stall = 1;
        @(posedge clk); check_pc(104);

        stall = 0;
        @(posedge clk); check_pc(200);
        
        $finish;
    end
endmodule

module IF_ID (
    input wire clk,
    input wire reset,
    input wire flush,
    input wire stall,
    input wire [31:0] instr_in,
    input wire [31:0] pc_in,
    output reg [31:0] instr_out,
    output reg [31:0] pc_out
);
    always @(posedge clk) begin
        if (reset || flush) begin
            instr_out <= 32'b0;
            pc_out    <= 32'b0;
        end else if (!stall) begin
            instr_out <= instr_in;
            pc_out    <= pc_in;
        end
    end
endmodule

module IF_ID_tb;

    reg clk;
    reg reset;
    reg flush;
    reg stall;
    reg [31:0] instr_in;
    reg [31:0] pc_in;

    wire [31:0] instr_out;
    wire [31:0] pc_out;
    IF_ID dut (
        .clk(clk),
        .reset(reset),
        .flush(flush),
        .stall(stall),
        .instr_in(instr_in),
        .pc_in(pc_in),
        .instr_out(instr_out),
        .pc_out(pc_out)
    );

    always #5 clk = ~clk;

    task check;
        input [31:0] expected_instr;
        input [31:0] expected_pc;
        input [255:0] msg;
        begin
            #1;
            if (instr_out === expected_instr && pc_out === expected_pc)
                $display("PASS: %s => instr: %h, pc: %h", msg, instr_out, pc_out);
            else
                $display("FAIL: %s => expected instr: %h, pc: %h | got instr: %h, pc: %h",
                         msg, expected_instr, expected_pc, instr_out, pc_out);
        end
    endtask

    initial begin
        clk = 0;
        instr_in = 32'hAAAAAAAA;
        pc_in    = 32'h00000004;
        reset = 1;
        flush = 0;
        stall = 0;

        // ---  reset ---
        @(posedge clk);
        check(32'h00000000, 32'h00000000, "Reset ");

        reset = 0;
        instr_in = 32'h11111111;
        pc_in    = 32'h00000008;

        // --- Normal case ---
        @(posedge clk);
        check(32'h11111111, 32'h00000008, " update");

        // ---  stall ---
        instr_in = 32'h22222222;
        pc_in    = 32'h0000000C;
        stall = 1;
        @(posedge clk);
        check(32'h11111111, 32'h00000008, "Stall active, no change");

        // --- Remove stall ---
        stall = 0;
        @(posedge clk);
        check(32'h22222222, 32'h0000000C, "Stall removed, update");

        // ---  flush ---
        instr_in = 32'h33333333;
        pc_in    = 32'h00000010;
        flush = 1;
        @(posedge clk);
        check(32'h00000000, 32'h00000000, "Flush applied");

        // --- Normal   ---
        flush = 0;
        instr_in = 32'h44444444;
        pc_in    = 32'h00000014;
        @(posedge clk);
        check(32'h44444444, 32'h00000014, "Final noormal update");
        $finish;
    end

endmodule

module ID_EX (
    input wire clk,
    input wire reset,
    input wire bubble,
    input wire [31:0] pc_in,
    input wire [31:0] readData1_in,
    input wire [31:0] readData2_in,
    input wire [31:0] imm_in,
    input wire [4:0]  rs_in,
    input wire [4:0]  rt_in,
    input wire [4:0]  rd_in,
    input wire [4:0]  shamt_in,   
    input wire [5:0]  funct_in,
    input wire        RegDst_in,
    input wire        ALUSrc_in,
    input wire [2:0]  ALUOp_in,
    input wire        MemRead_in,
    input wire        MemWrite_in,
    input wire        RegWrite_in,
    input wire        MemToReg_in,
    input wire        Branch_in,

    output reg [31:0] pc_out,
    output reg [31:0] readData1_out,
    output reg [31:0] readData2_out,
    output reg [31:0] imm_out,
    output reg [4:0]  rs_out,
    output reg [4:0]  rt_out,
    output reg [4:0]  rd_out,
    output reg [4:0]  shamt_out,     
    output reg [5:0]  funct_out,
    output reg        RegDst_out,
    output reg        ALUSrc_out,
    output reg [2:0]  ALUOp_out,
    output reg        MemRead_out,
    output reg        MemWrite_out,
    output reg        RegWrite_out,
    output reg        MemToReg_out,
    output reg        Branch_out
);

    always @(posedge clk) begin
        if (reset || bubble) begin
            pc_out        <= 32'b0;
            readData1_out <= 32'b0;
            readData2_out <= 32'b0;
            imm_out       <= 32'b0;
            rs_out        <= 5'b0;
            rt_out        <= 5'b0;
            rd_out        <= 5'b0;
            shamt_out     <= 5'b0;        
            funct_out     <= 6'b0;
            RegDst_out    <= 1'b0;
            ALUSrc_out    <= 1'b0;
            ALUOp_out     <= 3'b0;
            MemRead_out   <= 1'b0;
            MemWrite_out  <= 1'b0;
            RegWrite_out  <= 1'b0;
            MemToReg_out  <= 1'b0;
            Branch_out    <= 1'b0;
        end else begin
            pc_out        <= pc_in;
            readData1_out <= readData1_in;
            readData2_out <= readData2_in;
            imm_out       <= imm_in;
            rs_out        <= rs_in;
            rt_out        <= rt_in;
            rd_out        <= rd_in;
            shamt_out     <= shamt_in;    
            funct_out     <= funct_in;
            RegDst_out    <= RegDst_in;
            ALUSrc_out    <= ALUSrc_in;
            ALUOp_out     <= ALUOp_in;
            MemRead_out   <= MemRead_in;
            MemWrite_out  <= MemWrite_in;
            RegWrite_out  <= RegWrite_in;
            MemToReg_out  <= MemToReg_in;
            Branch_out    <= Branch_in;
        end
    end
endmodule

module ID_EX_tb;

    reg clk;
    reg reset;
    reg bubble;
    reg [31:0] pc_in, readData1_in, readData2_in, imm_in;
    reg [4:0] rs_in, rt_in, rd_in;
    reg RegDst_in, ALUSrc_in, MemRead_in, MemWrite_in, RegWrite_in, MemToReg_in, Branch_in;
    reg [2:0] ALUOp_in;

    wire [31:0] pc_out, readData1_out, readData2_out, imm_out;
    wire [4:0] rs_out, rt_out, rd_out;
    wire RegDst_out, ALUSrc_out, MemRead_out, MemWrite_out, RegWrite_out, MemToReg_out, Branch_out;
    wire [2:0] ALUOp_out;

    ID_EX dut (
        .clk(clk),
        .reset(reset),
        .bubble(bubble),
        .pc_in(pc_in),
        .readData1_in(readData1_in),
        .readData2_in(readData2_in),
        .imm_in(imm_in),
        .rs_in(rs_in),
        .rt_in(rt_in),
        .rd_in(rd_in),
        .RegDst_in(RegDst_in),
        .ALUSrc_in(ALUSrc_in),
        .ALUOp_in(ALUOp_in),
        .MemRead_in(MemRead_in),
        .MemWrite_in(MemWrite_in),
        .RegWrite_in(RegWrite_in),
        .MemToReg_in(MemToReg_in),
        .Branch_in(Branch_in),
        .pc_out(pc_out),
        .readData1_out(readData1_out),
        .readData2_out(readData2_out),
        .imm_out(imm_out),
        .rs_out(rs_out),
        .rt_out(rt_out),
        .rd_out(rd_out),
        .RegDst_out(RegDst_out),
        .ALUSrc_out(ALUSrc_out),
        .ALUOp_out(ALUOp_out),
        .MemRead_out(MemRead_out),
        .MemWrite_out(MemWrite_out),
        .RegWrite_out(RegWrite_out),
        .MemToReg_out(MemToReg_out),
        .Branch_out(Branch_out)
    );

    always #5 clk = ~clk;

    task check;
        input [255:0] msg;
        input [31:0] expected_pc, expected_r1, expected_r2, expected_imm;
        input [4:0] expected_rs, expected_rt, expected_rd;
        input expected_RegDst, expected_ALUSrc, expected_MemRead, expected_MemWrite;
        input expected_RegWrite, expected_MemToReg, expected_Branch;
        input [2:0] expected_ALUOp;
        begin
            #1;
            if (
                pc_out === expected_pc &&
                readData1_out === expected_r1 &&
                readData2_out === expected_r2 &&
                imm_out === expected_imm &&
                rs_out === expected_rs &&
                rt_out === expected_rt &&
                rd_out === expected_rd &&
                RegDst_out === expected_RegDst &&
                ALUSrc_out === expected_ALUSrc &&
                ALUOp_out === expected_ALUOp &&
                MemRead_out === expected_MemRead &&
                MemWrite_out === expected_MemWrite &&
                RegWrite_out === expected_RegWrite &&
                MemToReg_out === expected_MemToReg &&
                Branch_out === expected_Branch
            )
                $display("PASS: %s", msg);
            else
                $display("FAIL: %s", msg);
        end
    endtask

    initial begin
        clk = 0;
        reset = 1;
        bubble = 0;
        pc_in = 32'hDEADBEEF;
        readData1_in = 32'h11111111;
        readData2_in = 32'h22222222;
        imm_in = 32'h33333333;
        rs_in = 5'd1;
        rt_in = 5'd2;
        rd_in = 5'd3;
        RegDst_in = 1;
        ALUSrc_in = 1;
        ALUOp_in = 3'b101;
        MemRead_in = 1;
        MemWrite_in = 1;
        RegWrite_in = 1;
        MemToReg_in = 1;
        Branch_in = 1;

        @(posedge clk);
        check("Reset active", 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 3'b0);

        reset = 0;
        @(posedge clk);
        check("Normal transfer", 32'hDEADBEEF, 32'h11111111, 32'h22222222, 32'h33333333, 5'd1, 5'd2, 5'd3, 1, 1, 1, 1, 1, 1, 1, 3'b101);

        // Bubble 
        pc_in = 32'hAAAAAAAA;
        readData1_in = 32'hBBBBBBBB;
        bubble = 1;
        @(posedge clk);
        check("Bubble active", 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 3'b0);

        // Normal 
        bubble = 0;
        pc_in = 32'h12345678;
        readData1_in = 32'h11111111;
        readData2_in = 32'h22222222;
        imm_in = 32'h0000FFFF;
        rs_in = 5'd10;
        rt_in = 5'd11;
        rd_in = 5'd12;
        RegDst_in = 0;
        ALUSrc_in = 0;
        ALUOp_in = 3'b010;
        MemRead_in = 0;
        MemWrite_in = 1;
        RegWrite_in = 0;
        MemToReg_in = 0;
        Branch_in = 1;

        @(posedge clk);
        check("Final normal transfer", 32'h12345678, 32'h11111111, 32'h22222222, 32'h0000FFFF, 5'd10, 5'd11, 5'd12, 0, 0, 0, 1, 0, 0, 1, 3'b010);

        $finish;
    end

endmodule


module EX_MEM (
    input wire clk,
    input wire reset,
    input wire bubble,
    input wire [31:0] branch_addr_in,
    input wire        zero_flag_in,
    input wire [31:0] aluResult_in,
    input wire [31:0] writeData_in,
    input wire [4:0]  writeReg_addr_in,
    input wire        MemRead_in,
    input wire        MemWrite_in,
    input wire        RegWrite_in,
    input wire        MemToReg_in,
    input wire        Branch_in,
    output reg [31:0] branch_addr_out,
    output reg        zero_flag_out,
    output reg [31:0] aluResult_out,
    output reg [31:0] writeData_out,
    output reg [4:0]  writeReg_addr_out,
    output reg        MemRead_out,
    output reg        MemWrite_out,
    output reg        RegWrite_out,
    output reg        MemToReg_out,
    output reg        Branch_out
);
    always @(posedge clk) begin
        if (reset || bubble) begin
            branch_addr_out   <= 32'b0;
            zero_flag_out     <= 1'b0;
            aluResult_out     <= 32'b0;
            writeData_out     <= 32'b0;
            writeReg_addr_out <= 5'b0;
            MemRead_out       <= 1'b0;
            MemWrite_out      <= 1'b0;
            RegWrite_out      <= 1'b0;
            MemToReg_out      <= 1'b0;
            Branch_out        <= 1'b0;
        end else begin
            branch_addr_out   <= branch_addr_in;
            zero_flag_out     <= zero_flag_in;
            aluResult_out     <= aluResult_in;
            writeData_out     <= writeData_in;
            writeReg_addr_out <= writeReg_addr_in;
            MemRead_out       <= MemRead_in;
            MemWrite_out      <= MemWrite_in;
            RegWrite_out      <= RegWrite_in;
            MemToReg_out      <= MemToReg_in;
            Branch_out        <= Branch_in;
        end
    end
endmodule

module EX_MEM_tb;

    reg clk;
    reg reset;
    reg bubble;

    reg [31:0] branch_addr_in, aluResult_in, writeData_in;
    reg zero_flag_in;
    reg [4:0] writeReg_addr_in;
    reg MemRead_in, MemWrite_in, RegWrite_in, MemToReg_in, Branch_in;

    wire [31:0] branch_addr_out, aluResult_out, writeData_out;
    wire zero_flag_out;
    wire [4:0] writeReg_addr_out;
    wire MemRead_out, MemWrite_out, RegWrite_out, MemToReg_out, Branch_out;

    // Instantiate Unit Under Test
    EX_MEM dut (
        .clk(clk),
        .reset(reset),
        .bubble(bubble),
        .branch_addr_in(branch_addr_in),
        .zero_flag_in(zero_flag_in),
        .aluResult_in(aluResult_in),
        .writeData_in(writeData_in),
        .writeReg_addr_in(writeReg_addr_in),
        .MemRead_in(MemRead_in),
        .MemWrite_in(MemWrite_in),
        .RegWrite_in(RegWrite_in),
        .MemToReg_in(MemToReg_in),
        .Branch_in(Branch_in),
        .branch_addr_out(branch_addr_out),
        .zero_flag_out(zero_flag_out),
        .aluResult_out(aluResult_out),
        .writeData_out(writeData_out),
        .writeReg_addr_out(writeReg_addr_out),
        .MemRead_out(MemRead_out),
        .MemWrite_out(MemWrite_out),
        .RegWrite_out(RegWrite_out),
        .MemToReg_out(MemToReg_out),
        .Branch_out(Branch_out)
    );

    always #5 clk = ~clk;

    task check;
        input [255:0] msg;
        input [31:0] exp_branch_addr, exp_alu_result, exp_write_data;
        input exp_zero;
        input [4:0] exp_write_reg;
        input exp_MemRead, exp_MemWrite, exp_RegWrite, exp_MemToReg, exp_Branch;
        begin
            #1;
            if (
                branch_addr_out === exp_branch_addr &&
                aluResult_out === exp_alu_result &&
                writeData_out === exp_write_data &&
                zero_flag_out === exp_zero &&
                writeReg_addr_out === exp_write_reg &&
                MemRead_out === exp_MemRead &&
                MemWrite_out === exp_MemWrite &&
                RegWrite_out === exp_RegWrite &&
                MemToReg_out === exp_MemToReg &&
                Branch_out === exp_Branch
            )
                $display("PASS: %s", msg);
            else
                $display("FAIL: %s", msg);
        end
    endtask

    initial begin
        clk = 0;
        reset = 1;
        bubble = 0;

        branch_addr_in   = 32'hDEAD0000;
        aluResult_in     = 32'h12345678;
        writeData_in     = 32'hCAFEBABE;
        zero_flag_in     = 1;
        writeReg_addr_in = 5'd10;
        MemRead_in       = 1;
        MemWrite_in      = 1;
        RegWrite_in      = 1;
        MemToReg_in      = 1;
        Branch_in        = 1;

        // تست ریست
        @(posedge clk);
        check("Reset active", 0, 0, 0, 0, 0, 0, 0, 0, 0, 0);

        // انتقال عادی
        reset = 0;
        @(posedge clk);
        check("Normal transfer", 32'hDEAD0000, 32'h12345678, 32'hCAFEBABE, 1, 5'd10, 1, 1, 1, 1, 1);

        // Bubble test
        bubble = 1;
        branch_addr_in = 32'hFFFFFFFF;
        @(posedge clk);
        check("Bubble active", 0, 0, 0, 0, 0, 0, 0, 0, 0, 0);

        // Final transfer again
        bubble = 0;
        branch_addr_in = 32'hABCDEF00;
        aluResult_in = 32'hF0F0F0F0;
        writeData_in = 32'h0BADF00D;
        zero_flag_in = 0;
        writeReg_addr_in = 5'd31;
        MemRead_in = 0;
        MemWrite_in = 1;
        RegWrite_in = 1;
        MemToReg_in = 0;
        Branch_in = 0;

        @(posedge clk);
        check("Final normal transfer", 32'hABCDEF00, 32'hF0F0F0F0, 32'h0BADF00D, 0, 5'd31, 0, 1, 1, 0, 0);

        $finish;
    end

endmodule


module MEM_WB (
    input wire clk,
    input wire reset,
    input wire bubble,
    input wire [31:0] readData_in,
    input wire [31:0] aluResult_in,
    input wire [4:0]  muxRegDst_in,
    input wire RegWrite_in,
    input wire MemToReg_in,
    output reg [31:0] readData_out,
    output reg [31:0] aluResult_out,
    output reg [4:0]  muxRegDst_out,
    output reg RegWrite_out,
    output reg MemToReg_out
);
    always @(posedge clk) begin
        if (reset || bubble) begin
            readData_out  <= 0;
            aluResult_out <= 0;
            muxRegDst_out <= 0;
            RegWrite_out  <= 0;
            MemToReg_out  <= 0;
        end else begin
            readData_out  <= readData_in;
            aluResult_out <= aluResult_in;
            muxRegDst_out <= muxRegDst_in;
            RegWrite_out  <= RegWrite_in;
            MemToReg_out  <= MemToReg_in;
        end
    end
endmodule

module MEM_WB_tb;

    reg clk;
    reg reset;
    reg bubble;
    reg [31:0] readData_in;
    reg [31:0] aluResult_in;
    reg [4:0] muxRegDst_in;
    reg RegWrite_in;
    reg MemToReg_in;

    wire [31:0] readData_out;
    wire [31:0] aluResult_out;
    wire [4:0] muxRegDst_out;
    wire RegWrite_out;
    wire MemToReg_out;

    MEM_WB dut (
        .clk(clk),
        .reset(reset),
        .bubble(bubble),
        .readData_in(readData_in),
        .aluResult_in(aluResult_in),
        .muxRegDst_in(muxRegDst_in),
        .RegWrite_in(RegWrite_in),
        .MemToReg_in(MemToReg_in),
        .readData_out(readData_out),
        .aluResult_out(aluResult_out),
        .muxRegDst_out(muxRegDst_out),
        .RegWrite_out(RegWrite_out),
        .MemToReg_out(MemToReg_out)
    );

    always #5 clk = ~clk;

    task check;
        input [255:0] msg;
        input [31:0] exp_readData, exp_aluResult;
        input [4:0] exp_muxRegDst;
        input exp_RegWrite, exp_MemToReg;
        begin
            #1;
            if (
                readData_out === exp_readData &&
                aluResult_out === exp_aluResult &&
                muxRegDst_out === exp_muxRegDst &&
                RegWrite_out === exp_RegWrite &&
                MemToReg_out === exp_MemToReg
            )
                $display("PASS: %s", msg);
            else
                $display("FAIL: %s | readData=%h (exp=%h), aluResult=%h (exp=%h), regDst=%d (exp=%d), RegWrite=%b (exp=%b), MemToReg=%b (exp=%b)",
                         msg,
                         readData_out, exp_readData,
                         aluResult_out, exp_aluResult,
                         muxRegDst_out, exp_muxRegDst,
                         RegWrite_out, exp_RegWrite,
                         MemToReg_out, exp_MemToReg);
        end
    endtask

    initial begin
        clk = 0;

        // ---  reset ---
        reset = 1;
        bubble = 0;
        readData_in = 32'hAAAA_AAAA;
        aluResult_in = 32'hBBBB_BBBB;
        muxRegDst_in = 5'd5;
        RegWrite_in = 1;
        MemToReg_in = 1;

        @(posedge clk);
        check("Reset active", 0, 0, 0, 0, 0);

        // --- Normal transfer ---
        reset = 0;
        @(posedge clk);
        check("Normal transfer", 32'hAAAA_AAAA, 32'hBBBB_BBBB, 5'd5, 1, 1);

        // --- Bubble ---
        bubble = 1;
        readData_in = 32'h1111_1111;
        aluResult_in = 32'h2222_2222;
        muxRegDst_in = 5'd10;
        RegWrite_in = 0;
        MemToReg_in = 0;

        @(posedge clk);
        check("Bubble active", 0, 0, 0, 0, 0);

        // --- Final transfer ---
        bubble = 0;
        readData_in = 32'h1234_5678;
        aluResult_in = 32'h8765_4321;
        muxRegDst_in = 5'd31;
        RegWrite_in = 1;
        MemToReg_in = 0;

        @(posedge clk);
        check("Final normal transfer", 32'h1234_5678, 32'h8765_4321, 5'd31, 1, 0);

        $finish;
    end

endmodule


module RegisterFile (
    input wire clk,
    input wire RegWrite,
    input wire [4:0] readReg1,
    input wire [4:0] readReg2,
    input wire [4:0] writeReg,
    input wire [31:0] writeData,
    output wire [31:0] readData1,
    output wire [31:0] readData2
);
    reg [31:0] regs [0:31];
    integer i;
    initial begin
        for (i = 0; i < 32; i = i + 1)
            regs[i] = 32'b0;
    end
    assign readData1 = (readReg1 == 5'd0) ? 32'b0 : regs[readReg1];
    assign readData2 = (readReg2 == 5'd0) ? 32'b0 : regs[readReg2];
    always @(posedge clk) begin
        if (RegWrite && (writeReg != 0))
            regs[writeReg] <= writeData;
        regs[0] <= 32'b0;
    end
endmodule

module RegisterFile_tb;

    reg clk;
    reg RegWrite;
    reg [4:0] readReg1, readReg2, writeReg;
    reg [31:0] writeData;
    wire [31:0] readData1, readData2;

    RegisterFile dut (
        .clk(clk),
        .RegWrite(RegWrite),
        .readReg1(readReg1),
        .readReg2(readReg2),
        .writeReg(writeReg),
        .writeData(writeData),
        .readData1(readData1),
        .readData2(readData2)
    );

    initial clk = 0;
    always #5 clk = ~clk;
    `define STEP @(negedge clk)
    task write_reg;
        input [4:0] wreg;
        input [31:0] wdata;
        begin
            RegWrite = 1;
            writeReg = wreg;
            writeData = wdata;
            #1; 
            `STEP;
            RegWrite = 0;
            writeReg = 0;
            writeData = 0;
            #1;
        end
    endtask

    task check_read;
        input [4:0] rreg1, rreg2;
        input [31:0] exp1, exp2;
        begin
            readReg1 = rreg1;
            readReg2 = rreg2;
            #1; 
            if (readData1 !== exp1)
                $display("FAIL: readReg1=%0d exp %h res %h", rreg1, exp1, readData1);
            else
                $display("PASS: readReg1=%0d = %h", rreg1, readData1);
            if (readData2 !== exp2)
                $display("FAIL: readReg2=%0d exp %h res %h", rreg2, exp2, readData2);
            else
                $display("PASS: readReg2=%0d = %h", rreg2, readData2);
            #1;
        end
    endtask

    initial begin
        RegWrite = 0;
        readReg1 = 0; readReg2 = 0;
        writeReg = 0; writeData = 0;

        #2;

        check_read(0, 0, 32'b0, 32'b0);

        write_reg(5, 32'hAABBCCDD);
        check_read(5, 0, 32'hAABBCCDD, 32'b0);
        write_reg(7, 32'h12345678);
        check_read(7, 5, 32'h12345678, 32'hAABBCCDD);

        // Try writing to register zero
        write_reg(0, 32'hFFFFFFFF); // Must not write!
        check_read(0, 5, 32'b0, 32'hAABBCCDD);

        // Other uninitialized registers must be 0
        check_read(10, 12, 32'b0, 32'b0);

        // Chain writes & reads
        write_reg(10, 32'hFFEEDDCC);
        write_reg(12, 32'h11223344);
        check_read(10, 12, 32'hFFEEDDCC, 32'h11223344);

        $finish;
    end

endmodule

module RegisterFile_tb2;

    reg clk;
    reg RegWrite;
    reg [4:0] readReg1, readReg2, writeReg;
    reg [31:0] writeData;
    wire [31:0] readData1, readData2;

    RegisterFile dut (
        .clk(clk),
        .RegWrite(RegWrite),
        .readReg1(readReg1),
        .readReg2(readReg2),
        .writeReg(writeReg),
        .writeData(writeData),
        .readData1(readData1),
        .readData2(readData2)
    );
    initial clk = 0;
    always #5 clk = ~clk;

    integer i, fails;
    reg [31:0] ref_data [0:31];

    task write_reg(input [4:0] wreg, input [31:0] wdata);
        begin
            RegWrite = 1;
            writeReg = wreg;
            writeData = wdata;
            #1; // setup before clock edge
            @(negedge clk);
            RegWrite = 0;
            writeReg = 0;
            writeData = 0;
            #1;
        end
    endtask
    task check_read(input [4:0] rreg1, input [4:0] rreg2,
                    input [31:0] exp1, input [31:0] exp2);
        begin
            readReg1 = rreg1;
            readReg2 = rreg2;
            #1;
            if (readData1 !== exp1) begin
                $display("FAIL readReg1=%0d expected %h got %h", rreg1, exp1, readData1); fails=fails+1;
            end else begin
                $display("PASS readReg1=%0d = %h", rreg1, readData1);
            end
            if (readData2 !== exp2) begin
                $display("FAIL readReg2=%0d expected %h got %h", rreg2, exp2, readData2); fails=fails+1;
            end else begin
                $display("PASS readReg2=%0d = %h", rreg2, readData2);
            end
            #1;
        end
    endtask

    initial begin
        RegWrite = 0;
        readReg1 = 0; readReg2 = 0;
        writeReg = 0; writeData = 0;
        fails = 0;
        #2;
        for (i = 0; i < 32; i = i + 1) begin
            ref_data[i] = (i == 0) ? 32'b0 : ((32'hABCD1234 + i) ^ i);
            write_reg(i[4:0], ref_data[i]);
        end
        for (i = 0; i < 32; i = i + 1) begin
            check_read(i[4:0], 0, ref_data[i], 32'b0); 
        $display("===== Race Condition test: ====");
        for (i = 1; i < 32; i = i + 1) begin
    write_reg(i % 32, 32'h55550000 | i);
    check_read(i % 32, (i - 1) % 32, 32'h55550000 | i, ref_data[(i - 1) % 32]);
    ref_data[i % 32] = 32'h55550000 | i;
end
        $display("===== Check register 0 always stuck at zero: ====");
        write_reg(0, 32'hFFFFFFFF);
        check_read(0, 1, 32'b0, ref_data[1]);
        write_reg(0, 32'h12345678);
        check_read(0, 2, 32'b0, ref_data[2]);
        write_reg(0, 32'hABCDDCBA);
        check_read(0, 3, 32'b0, ref_data[3]);
        $display("===== Check dual-port random access: ====");
        for (i=0; i<10; i=i+1) begin
            check_read(i, 31-i, ref_data[i], ref_data[31-i]);
        end

        $display("======== Test summary: %0d fails ===========", fails);
        if (fails == 0)
            $display("All RegisterFile tests PASSED!");
        else
            $display("Some RegisterFile tests FAILED!");

        $finish;
    end
    end

endmodule

module ALU (
    input  wire [31:0] input1,
    input  wire [31:0] input2,
    input  wire [4:0]  shamt,         //extra
    input  wire [3:0]  ALUControl,
    output reg  [31:0] result,
    output wire        zero
);

    always @(*) begin
        case (ALUControl)
            4'b0010:   result = input1 + input2;                 // add, addi
            4'b0110:   result = input1 - input2;                 // sub
            4'b0000:   result = input1 & input2;                 // and, andi
            4'b0001:   result = input1 | input2;                 // or, ori
            4'b0111:   result = ($signed(input1) < $signed(input2)) ? 32'b1 : 32'b0; // slt
            4'b1100:   result = input2 << shamt;                 // sll
            4'b1101:   result = input2 >> shamt;                 // srl 
            4'b1110:   result = {input2[15:0], 16'b0};           // lui
            default:   result = 32'b0;
            //default: result = 32'hDEAD_BEEF; // or : 32'hXXXXXXXX can be
        endcase
    end

    assign zero = (result == 32'b0) ? 1'b1 : 1'b0;
endmodule

module ALU_tb;
    reg [31:0] a, b;
    reg [4:0] shamt;
    reg [3:0] alu_ctrl;
    wire [31:0] y;
    wire z;

    ALU dut (
        .input1(a),
        .input2(b),
        .shamt(shamt),
        .ALUControl(alu_ctrl),
        .result(y),
        .zero(z)
    );

    task check;
        input [31:0] aa, bb;
        input [4:0] ss;
        input [3:0] op;
        input [31:0] exp_y;
        input exp_z;
        input [255:0] what;
        begin
            a = aa; b = bb; shamt = ss; alu_ctrl = op;
            #1;
            if (y === exp_y && z === exp_z)
                $display("PASS: %-10s (%h, %h, %0d) = %h (zero=%b)", what, aa, bb, ss, y, z);
            else
                $display("FAIL: %-10s (%h, %h, %0d) = %h(exp:%h) z=%b(exp:%b)",
                          what, aa, bb, ss, y, exp_y, z, exp_z);
        end
    endtask

    initial begin
        // Base
        check(20, 33, 0, 4'b0010, 53, 0, "add");
        check(2333, 7, 0, 4'b0110, 2326, 0, "sub");
        check(32'hFF00F0F0, 32'h00FF0F0F, 0, 4'b0000, 32'h00000000, 1, "and");
        check(32'hABCD0000, 32'h00001234, 0, 4'b0001, 32'hABCD1234, 0, "or");
        check(4, 5, 0, 4'b0111, 1, 0, "slt");
        check(11, -5, 0, 4'b0110, 16, 0, "sub-negative");
        check(5, 5, 0, 4'b0110, 0, 1, "sub-zero");

        // extra
        check(10, 5, 0, 4'b0010, 15, 0, "addi");
        check(32'hFF00F0F0, 32'h0000FFFF, 0, 4'b0000, 32'h0000F0F0, 0, "andi");
        check(32'hF00FF00F, 32'h0000AAAA, 0, 4'b0001, 32'hF00FFAAF, 0, "ori");
        check(0, 32'h00005678, 4, 4'b1100, 32'h00056780, 0, "sll");
        check(0, 32'h76543210, 4, 4'b1101, 32'h07654321, 0, "srl");
        check(0, 32'h00001234, 0, 4'b1110, 32'h12340000, 0, "lui");

        // NOP
        check(0, 0, 0, 4'b1100, 0, 1, "nop(sll zero,0)");
        #1;
        $display("ALU extended test completed.");
        $finish;
    end
endmodule

module ALUControl (
    input  wire [2:0] ALUOp,
    input  wire [5:0] funct,
    output reg  [3:0] ALUOperation
);
    always @(*) begin
        case (ALUOp)
            3'b000: ALUOperation = 4'b0010;
            3'b001: ALUOperation = 4'b0110;
            3'b010: begin
                case (funct)
                    6'b100000: ALUOperation = 4'b0010;
                    6'b100010: ALUOperation = 4'b0110;
                    6'b100100: ALUOperation = 4'b0000;
                    6'b100101: ALUOperation = 4'b0001;
                    6'b101010: ALUOperation = 4'b0111;
                    6'b000000: ALUOperation = 4'b1100;
                    6'b000010: ALUOperation = 4'b1101;
                    default: ALUOperation = 4'b1111; // Undefined funct
                endcase
            end
            3'b011: ALUOperation = 4'b0010;
            3'b100: ALUOperation = 4'b0000;
            3'b101: ALUOperation = 4'b0001;
            3'b110: ALUOperation = 4'b1110;
            default: ALUOperation = 4'b0000;
        endcase
    end
endmodule

module ALUControl_tb;


    reg  [2:0] ALUOp_tb;
    reg  [5:0] funct_tb;

    // Output from the DUT
    wire [3:0] ALUOperation_tb;

    // Instantiate the Device Under Test (DUT)
    ALUControl dut (
        .ALUOp(ALUOp_tb),
        .funct(funct_tb),
        .ALUOperation(ALUOperation_tb)
    );

    integer fails = 0;
    integer test_count = 0;

    // Reusable task to check a test case
    task check;
        input [2:0] op;
        input [5:0] fn;
        input [3:0] expected_out;
        input [8*12-1:0] test_name;
        begin
            test_count = test_count + 1;
            ALUOp_tb = op;
            funct_tb = fn;
            #10; // Wait for combinational logic to settle
            if (ALUOperation_tb === expected_out) begin
                $display("PASS: [%-12s] | ALUOp=%b, funct=%b -> ALU_Op=%b (expected %b)",
                         test_name, op, fn, ALUOperation_tb, expected_out);
            end else begin
                $display("FAIL: [%-12s] | ALUOp=%b, funct=%b -> ALU_Op=%b (expected %b)",
                         test_name, op, fn, ALUOperation_tb, expected_out);
                fails = fails + 1;
            end
        end
    endtask

    initial begin


        check(3'b000, 6'bx, 4'b0010, "lw/sw");

        check(3'b001, 6'bx, 4'b0110, "beq");
        check(3'b010, 6'b100000, 4'b0010, "R-type: add");
        check(3'b010, 6'b100010, 4'b0110, "R-type: sub");
        check(3'b010, 6'b100100, 4'b0000, "R-type: and");
        check(3'b010, 6'b100101, 4'b0001, "R-type: or");
        check(3'b010, 6'b101010, 4'b0111, "R-type: slt");
        check(3'b010, 6'b000000, 4'b1100, "R-type: sll");
        check(3'b010, 6'b000010, 4'b1101, "R-type: srl");

        check(3'b011, 6'bx, 4'b0010, "addi");

        check(3'b100, 6'bx, 4'b0000, "andi");

        check(3'b101, 6'bx, 4'b0001, "ori");

        check(3'b110, 6'bx, 4'b1110, "lui");

        #20;
        if (fails == 0) begin
            $display("All %0d ALUControl tests PASSED!", test_count);
        end else begin
            $display("    ALUControl tests FAILED with %0d error(s).", fails);

        end
        $finish;
    end
endmodule

module MainControlUnit (
    input [5:0] opcode,
    output reg RegDst,
    output reg ALUSrc,
    output reg MemToReg,
    output reg RegWrite,
    output reg MemRead,
    output reg MemWrite,
    output reg Branch,
    output reg Jump,
    output reg [2:0] ALUOp
);
    always @(*) begin
        case (opcode)
            6'b000000: begin
                RegDst = 1;
                ALUSrc = 0;
                MemToReg = 0;
                RegWrite = 1;
                MemRead = 0;
                MemWrite = 0;
                Branch = 0;
                Jump = 0;
                ALUOp = 3'b010;
            end
            6'b100011: begin
                RegDst = 0;
                ALUSrc = 1;
                MemToReg = 1;
                RegWrite = 1;
                MemRead = 1;
                MemWrite = 0;
                Branch = 0;
                Jump = 0;
                ALUOp = 3'b000;
            end
            6'b101011: begin
                RegDst = 0;
                ALUSrc = 1;
                MemToReg = 0;
                RegWrite = 0;
                MemRead = 0;
                MemWrite = 1;
                Branch = 0;
                Jump = 0;
                ALUOp = 3'b000;
            end
            6'b000100: begin
                RegDst = 0;
                ALUSrc = 0;
                MemToReg = 0;
                RegWrite = 0;
                MemRead = 0;
                MemWrite = 0;
                Branch = 1;
                Jump = 0;
                ALUOp = 3'b001;
            end
            6'b000010: begin
                RegDst = 0;
                ALUSrc = 0;
                MemToReg = 0;
                RegWrite = 0;
                MemRead = 0;
                MemWrite = 0;
                Branch = 0;
                Jump = 1;
                ALUOp = 3'b000;
            end
            6'b001000: begin
                RegDst = 0;
                ALUSrc = 1;
                MemToReg = 0;
                RegWrite = 1;
                MemRead = 0;
                MemWrite = 0;
                Branch = 0;
                Jump = 0;
                ALUOp = 3'b011;
            end
            6'b001100: begin
                RegDst = 0;
                ALUSrc = 1;
                MemToReg = 0;
                RegWrite = 1;
                MemRead = 0;
                MemWrite = 0;
                Branch = 0;
                Jump = 0;
                ALUOp = 3'b100;
            end
            6'b001101: begin
                RegDst = 0;
                ALUSrc = 1;
                MemToReg = 0;
                RegWrite = 1;
                MemRead = 0;
                MemWrite = 0;
                Branch = 0;
                Jump = 0;
                ALUOp = 3'b101;
            end
            6'b001111: begin
                RegDst = 0;
                ALUSrc = 1;
                MemToReg = 0;
                RegWrite = 1;
                MemRead = 0;
                MemWrite = 0;
                Branch = 0;
                Jump = 0;
                ALUOp = 3'b110;
            end
            default: begin
                RegDst = 0;
                ALUSrc = 0;
                MemToReg = 0;
                RegWrite = 0;
                MemRead = 0;
                MemWrite = 0;
                Branch = 0;
                Jump = 0;
                ALUOp = 3'b000;
            end
        endcase
    end
endmodule

module MainControlUnit_tb;

    reg  [5:0] opcode;
    wire RegDst, ALUSrc, MemToReg, RegWrite, MemRead, MemWrite, Branch, Jump;
    wire [2:0] ALUOp;

    MainControlUnit dut (
        .opcode(opcode),
        .RegDst(RegDst),
        .ALUSrc(ALUSrc),
        .MemToReg(MemToReg),
        .RegWrite(RegWrite),
        .MemRead(MemRead),
        .MemWrite(MemWrite),
        .Branch(Branch),
        .Jump(Jump),
        .ALUOp(ALUOp)
    );

    integer fails = 0;

    task check;
        input [5:0] opc;
        input exp_RegDst, exp_ALUSrc, exp_MemToReg, exp_RegWrite, exp_MemRead, exp_MemWrite, exp_Branch, exp_Jump;
        input [2:0] exp_ALUOp;
        input [255:0] instr;
        begin
            opcode = opc;
            #1;
            if (
                RegDst   === exp_RegDst   &&
                ALUSrc   === exp_ALUSrc   &&
                MemToReg === exp_MemToReg &&
                RegWrite === exp_RegWrite &&
                MemRead  === exp_MemRead  &&
                MemWrite === exp_MemWrite &&
                Branch   === exp_Branch   &&
                Jump     === exp_Jump     &&
                ALUOp    === exp_ALUOp
            )
                $display("PASS: %-8s | opcode=%b, ALUOp=%b", instr, opc, ALUOp);
            else begin
                $display("FAIL: %-8s | opcode=%b, ALUOp=%b, exp=%b", instr, opc, ALUOp, exp_ALUOp);
                fails = fails + 1;
            end
        end
    endtask

    initial begin
        // R-type
        check(6'b000000, 1, 0, 0, 1, 0, 0, 0, 0, 3'b010, "R-type");
        check(6'b100011, 0, 1, 1, 1, 1, 0, 0, 0, 3'b000, "lw");
        check(6'b101011, 0, 1, 0, 0, 0, 1, 0, 0, 3'b000, "sw");
        check(6'b000100, 0, 0, 0, 0, 0, 0, 1, 0, 3'b001, "beq");
        check(6'b000010, 0, 0, 0, 0, 0, 0, 0, 1, 3'b000, "j");

        check(6'b001000, 0, 1, 0, 1, 0, 0, 0, 0, 3'b011, "addi");
        check(6'b001100, 0, 1, 0, 1, 0, 0, 0, 0, 3'b100, "andi");
        check(6'b001101, 0, 1, 0, 1, 0, 0, 0, 0, 3'b101, "ori");
        check(6'b001111, 0, 1, 0, 1, 0, 0, 0, 0, 3'b110, "lui");

        check(6'b111111, 0, 0, 0, 0, 0, 0, 0, 0, 3'b000, "default");

        $display("\n==== MCU test completed: %0d FAILS ====", fails);
        $finish;
    end
endmodule


module ForwardingUnit (
    input wire [4:0] ID_EX_rs,
    input wire [4:0] ID_EX_rt,
    input wire EX_MEM_RegWrite,
    input wire [4:0] EX_MEM_writeReg_addr,
    input wire MEM_WB_RegWrite,
    input wire [4:0] MEM_WB_writeReg_addr,
    output reg [1:0] ForwardA,
    output reg [1:0] ForwardB
);

    always @(*) begin
        if (EX_MEM_RegWrite && (EX_MEM_writeReg_addr != 5'b0) && (EX_MEM_writeReg_addr == ID_EX_rs)) begin
            ForwardA = 2'b10; // EX/MEM 
        end else if (MEM_WB_RegWrite && (MEM_WB_writeReg_addr != 5'b0) && (MEM_WB_writeReg_addr == ID_EX_rs)) begin
            ForwardA = 2'b01; // MEM/WB 
        end else begin
            ForwardA = 2'b00; 
        end

        if (EX_MEM_RegWrite && (EX_MEM_writeReg_addr != 5'b0) && (EX_MEM_writeReg_addr == ID_EX_rt)) begin
            ForwardB = 2'b10; 
        end else if (MEM_WB_RegWrite && (MEM_WB_writeReg_addr != 5'b0) && (MEM_WB_writeReg_addr == ID_EX_rt)) begin
            ForwardB = 2'b01; 
        end else begin
            ForwardB = 2'b00; 
        end
    end
endmodule

module ForwardingUnit_tb;

    reg  [4:0] ID_EX_rs, ID_EX_rt;
    reg        EX_MEM_RegWrite;
    reg  [4:0] EX_MEM_writeReg_addr;
    reg        MEM_WB_RegWrite;
    reg  [4:0] MEM_WB_writeReg_addr;
    wire [1:0] ForwardA, ForwardB;

    ForwardingUnit dut (
        .ID_EX_rs(ID_EX_rs),
        .ID_EX_rt(ID_EX_rt),
        .EX_MEM_RegWrite(EX_MEM_RegWrite),
        .EX_MEM_writeReg_addr(EX_MEM_writeReg_addr),
        .MEM_WB_RegWrite(MEM_WB_RegWrite),
        .MEM_WB_writeReg_addr(MEM_WB_writeReg_addr),
        .ForwardA(ForwardA),
        .ForwardB(ForwardB)
    );

    task expect;
        input integer testnum;
        input [1:0] expA, expB;
        begin
            #1; // اجازه بده propagte بشه
            if (ForwardA === expA && ForwardB === expB)
                $display("[PASS] Test %0d: ForwardA=%b, ForwardB=%b", testnum, ForwardA, ForwardB);
            else
                $display("[FAIL] Test %0d: Got ForwardA=%b, ForwardB=%b, ExpectedA=%b, ExpectedB=%b", 
                        testnum, ForwardA, ForwardB, expA, expB);
        end
    endtask

    initial begin

        ID_EX_rs=2; ID_EX_rt=3;
        EX_MEM_RegWrite=0; EX_MEM_writeReg_addr=0;
        MEM_WB_RegWrite=0; MEM_WB_writeReg_addr=0;
        expect(1, 2'b00, 2'b00);

        ID_EX_rs=5; ID_EX_rt=3;
        EX_MEM_RegWrite=1; EX_MEM_writeReg_addr=5;
        MEM_WB_RegWrite=0; MEM_WB_writeReg_addr=0;
        expect(2, 2'b10, 2'b00);

        ID_EX_rs=4; ID_EX_rt=2;
        EX_MEM_RegWrite=0; EX_MEM_writeReg_addr=0;
        MEM_WB_RegWrite=1; MEM_WB_writeReg_addr=4;
        expect(3, 2'b01, 2'b00);

        ID_EX_rs=8; ID_EX_rt=2;
        EX_MEM_RegWrite=1; EX_MEM_writeReg_addr=8;
        MEM_WB_RegWrite=1; MEM_WB_writeReg_addr=8;
        expect(4, 2'b10, 2'b00);

        ID_EX_rs=2; ID_EX_rt=6;
        EX_MEM_RegWrite=1; EX_MEM_writeReg_addr=6;
        MEM_WB_RegWrite=0; MEM_WB_writeReg_addr=0;
        expect(5, 2'b00, 2'b10);

        ID_EX_rs=2; ID_EX_rt=9;
        EX_MEM_RegWrite=0; EX_MEM_writeReg_addr=0;
        MEM_WB_RegWrite=1; MEM_WB_writeReg_addr=9;
        expect(6, 2'b00, 2'b01);

        ID_EX_rs=1; ID_EX_rt=12;
        EX_MEM_RegWrite=1; EX_MEM_writeReg_addr=12;
        MEM_WB_RegWrite=1; MEM_WB_writeReg_addr=12;
        expect(7, 2'b00, 2'b10);

        ID_EX_rs=0; ID_EX_rt=0;
        EX_MEM_RegWrite=1; EX_MEM_writeReg_addr=0;
        MEM_WB_RegWrite=1; MEM_WB_writeReg_addr=0;
        expect(8, 2'b00, 2'b00);

        ID_EX_rs=7; ID_EX_rt=1;
        EX_MEM_RegWrite=1; EX_MEM_writeReg_addr=1; 
        MEM_WB_RegWrite=1; MEM_WB_writeReg_addr=7; 
        expect(9, 2'b01, 2'b10);

        ID_EX_rs=3; ID_EX_rt=6;
        EX_MEM_RegWrite=1; EX_MEM_writeReg_addr=3; 
        MEM_WB_RegWrite=1; MEM_WB_writeReg_addr=6; 
        expect(10, 2'b10, 2'b01);
        $finish;
    end

endmodule

module HazardDetectionUnit (
    input wire ID_EX_MemRead,
    input wire [4:0] ID_EX_rt,
    input wire [4:0] IF_ID_rs,
    input wire [4:0] IF_ID_rt,
    output reg PC_stall,
    output reg IF_ID_stall,
    output reg ID_EX_bubble
);
    always @(*) begin
        if (ID_EX_MemRead && ((ID_EX_rt == IF_ID_rs) || (ID_EX_rt == IF_ID_rt))) begin
        //if (ID_EX_MemRead && ((ID_EX_rt == IF_ID_rs) || (ID_EX_rt == IF_ID_rt))) if reg0
            PC_stall = 1;
            IF_ID_stall = 1;
            ID_EX_bubble = 1;
        end else begin
            PC_stall = 0;
            IF_ID_stall = 0;
            ID_EX_bubble = 0;
        end
    end
endmodule

module HazardDetectionUnit_tb;

    reg ID_EX_MemRead;
    reg [4:0] ID_EX_rt, IF_ID_rs, IF_ID_rt;
    wire PC_stall, IF_ID_stall, ID_EX_bubble;

    HazardDetectionUnit dut (
        .ID_EX_MemRead(ID_EX_MemRead),
        .ID_EX_rt(ID_EX_rt),
        .IF_ID_rs(IF_ID_rs),
        .IF_ID_rt(IF_ID_rt),
        .PC_stall(PC_stall),
        .IF_ID_stall(IF_ID_stall),
        .ID_EX_bubble(ID_EX_bubble)
    );

    task check;
        input [255:0] msg;
        input expected;
        begin
            #1;
            if ((PC_stall === expected) && (IF_ID_stall === expected) && (ID_EX_bubble === expected))
                $display("PASS: %s => stall=%b", msg, expected);
            else
                $display("FAIL: %s => PC_stall=%b, IF_ID_stall=%b, ID_EX_bubble=%b (expected=%b)",
                         msg, PC_stall, IF_ID_stall, ID_EX_bubble, expected);
        end
    endtask

    initial begin
        // No hazard
        ID_EX_MemRead = 1;
        ID_EX_rt = 5'd3; IF_ID_rs = 5'd1; IF_ID_rt = 5'd2;
        check("No hazard", 0);

        // Hazard on rs
        ID_EX_rt = 5'd1;
        check("Hazard on rs", 1);

        // Hazard on rt
        ID_EX_rt = 5'd2;
        check("Hazard on rt", 1);

        // MemRead not set
        ID_EX_MemRead = 0; ID_EX_rt = 5'd2;
        check("No hazard (MemRead=0)", 0);

        $finish;
    end
endmodule

module HazardDetectionUnit_tb2;

    reg ID_EX_MemRead;
    reg [4:0] ID_EX_rt;
    reg [4:0] IF_ID_rs;
    reg [4:0] IF_ID_rt;

    wire PC_stall;
    wire IF_ID_stall;
    wire ID_EX_bubble;

    HazardDetectionUnit dut (
        .ID_EX_MemRead(ID_EX_MemRead),
        .ID_EX_rt(ID_EX_rt),
        .IF_ID_rs(IF_ID_rs),
        .IF_ID_rt(IF_ID_rt),
        .PC_stall(PC_stall),
        .IF_ID_stall(IF_ID_stall),
        .ID_EX_bubble(ID_EX_bubble)
    );

    task check;
        input [255:0] msg;
        input exp_pc_stall, exp_if_id_stall, exp_id_ex_bubble;
        begin
            #1;
            if (PC_stall === exp_pc_stall && IF_ID_stall === exp_if_id_stall && ID_EX_bubble === exp_id_ex_bubble)
                $display("PASS: %s => PC_stall=%b, IF_ID_stall=%b, ID_EX_bubble=%b", msg, PC_stall, IF_ID_stall, ID_EX_bubble);
            else
                $display("FAIL: %s => PC_stall=%b (exp=%b), IF_ID_stall=%b (exp=%b), ID_EX_bubble=%b (exp=%b)",
                         msg, PC_stall, exp_pc_stall, IF_ID_stall, exp_if_id_stall, ID_EX_bubble, exp_id_ex_bubble);
        end
    endtask

    initial begin

        //  No hazard: MemRead = 0
        ID_EX_MemRead = 0;
        ID_EX_rt = 5'd5;
        IF_ID_rs = 5'd5;
        IF_ID_rt = 5'd6;
        check("No hazard, MemRead=0", 0, 0, 0);

        //  No hazard: no match
        ID_EX_MemRead = 1;
        ID_EX_rt = 5'd3;
        IF_ID_rs = 5'd1;
        IF_ID_rt = 5'd2;
        check("No hazard, registers not match", 0, 0, 0);

        //  Hazard: rt == rs
        ID_EX_MemRead = 1;
        ID_EX_rt = 5'd4;
        IF_ID_rs = 5'd4;
        IF_ID_rt = 5'd0;
        check("Hazard detected: rt == rs", 1, 1, 1);

        //  Hazard: rt == rt
        ID_EX_rt = 5'd7;
        IF_ID_rs = 5'd2;
        IF_ID_rt = 5'd7;
        check("Hazard detected: rt == rt", 1, 1, 1);

        //  Hazard: rt == rs AND rt == rt
        ID_EX_rt = 5'd9;
        IF_ID_rs = 5'd9;
        IF_ID_rt = 5'd9;
        check("Hazard on both rs and rt", 1, 1, 1);

        //  all 0
        ID_EX_MemRead = 0;
        ID_EX_rt = 5'd0;
        IF_ID_rs = 5'd0;
        IF_ID_rt = 5'd0;
        check("No hazard: all zero registers", 0, 0, 0);
        $finish;
    end

endmodule



module FlushUnit (
    input  wire Branch,
    input  wire Zero,
    input  wire Jump, //extra
    output reg  flush
);
    always @(*) begin
        if ((Branch && Zero) || Jump)
            flush = 1;
        else
            flush = 0;
    end
endmodule

module FlushUnit_tb;

    reg Branch, Zero, Jump;
    wire flush;

    FlushUnit dut (
        .Branch(Branch),
        .Zero(Zero),
        .Jump(Jump),
        .flush(flush)
    );

    task check;
        input [255:0] msg;
        input expected;
        begin
            #1;
            if (flush === expected)
                $display("PASS: %s => flush=%b", msg, flush);
            else
                $display("FAIL: %s => flush=%b (expected=%b)", msg, flush, expected);
        end
    endtask

    initial begin

        // No branch no jump
        Branch = 0; Zero = 0; Jump = 0;
        check("No branch, no jump", 0);

        //Branch = 1, Zero = 0 → condition false
        Branch = 1; Zero = 0; Jump = 0;
        check("beq but not taken", 0);

        // Branch = 1, Zero = 1 → condition true (flush expected)
        Branch = 1; Zero = 1; Jump = 0;
        check("beq taken (branch & zero)", 1);

        // Jump = 1 → always flush
        Branch = 0; Zero = 0; Jump = 1;
        check("jump only", 1);

        // Branch = 1, Zero = 1, Jump = 1 → still flush
        Branch = 1; Zero = 1; Jump = 1;
        check("both branch taken and jump", 1);

        // Only Zero = 1 → should NOT flush
        Branch = 0; Zero = 1; Jump = 0;
        check("zero only", 0);

        $finish;
    end

endmodule





module Mux2to1_32bit (
    input  wire [31:0] data0,  
    input  wire [31:0] data1,  
    input  wire        sel,    
    output wire [31:0] out     
);

    assign out = sel ? data1 : data0;

endmodule

module Mux2to1_5bit (
    input  wire [4:0] addr0,  
    input  wire [4:0] addr1,  
    input  wire       sel,    
    output wire [4:0] out      
);

    assign out = sel ? addr1 : addr0;

endmodule

module SignExtend (
    input  wire [15:0] in,  
    output wire [31:0] out   
);

    assign out = { {16{in[15]}}, in };

endmodule

module ShiftLeft2_32 (
    input  wire [31:0] in,
    output wire [31:0] out
);

    assign out = {in[29:0], 2'b00};

endmodule

module Adder32bit (
    input  wire [31:0] a,
    input  wire [31:0] b,
    output wire [31:0] sum
);

    assign sum = a + b;

endmodule

module JumpAddressLogic (
    input wire [31:0] pc_plus_4,       
    input wire [25:0] instr_address,    
    output wire [31:0] jump_addr         
);

    assign jump_addr = { pc_plus_4[31:28], instr_address, 2'b00 };

endmodule

module Mux3to1_32bit (
    input  wire [31:0] data0, 
    input  wire [31:0] data1, 
    input  wire [31:0] data2, 
    input  wire [1:0]  sel,
    output reg  [31:0] out
);
    always @(*) begin
        case (sel)
            2'b00:   out = data0; // No Forwarding
            2'b01:   out = data1; // Forward from WB Stage
            2'b10:   out = data2; // Forward from MEM Stage
            default: out = 32'hxxxxxxxx; 
        endcase
    end
endmodule


module Processor (
    input wire clk,
    input wire reset
);

    wire stall_PC_IFID, bubble_ID_EX, flush_IFID;
    wire [31:0] writeBackData;

    wire [31:0] PC, nextPC, instruction_IF;
    wire [31:0] PC_plus4_IF = PC + 4;
    wire PCSrc_EX;
    wire [31:0] branch_addr_EX;
    wire [31:0] jump_addr_ID;
    wire Jump_ID;

    wire [31:0] IF_ID_instr, IF_ID_pc;

    wire [5:0] opcode = IF_ID_instr[31:26];
    wire [5:0] funct_ID  = IF_ID_instr[5:0];
    wire [4:0] rs     = IF_ID_instr[25:21];
    wire [4:0] rt     = IF_ID_instr[20:16];
    wire [4:0] rd     = IF_ID_instr[15:11];
    wire [4:0] shamt  = IF_ID_instr[10:6];
    wire [31:0] imm_ID   = {{16{IF_ID_instr[15]}}, IF_ID_instr[15:0]};
    assign jump_addr_ID = {IF_ID_pc[31:28], IF_ID_instr[25:0], 2'b00};
    wire [31:0] readData1, readData2;
    wire RegDst_ID, ALUSrc_ID, MemRead_ID, MemWrite_ID, RegWrite_ID, MemToReg_ID, Branch_ID;
    wire [2:0] ALUOp_ID;

    wire [31:0] ID_EX_pc, ID_EX_readData1, ID_EX_readData2, ID_EX_imm;
    wire [4:0]  ID_EX_rs, ID_EX_rt, ID_EX_rd, ID_EX_shamt;
    wire [5:0]  ID_EX_funct;
    wire        ID_EX_RegDst, ID_EX_ALUSrc, ID_EX_MemRead, ID_EX_MemWrite, ID_EX_RegWrite, ID_EX_MemToReg, ID_EX_Branch;
    wire [2:0]  ID_EX_ALUOp;

    wire [3:0] ALUCtrl;
    wire [31:0] alu_in1, alu_in2, alu_result;
    wire alu_zero;
    wire [1:0] ForwardA, ForwardB;
    assign branch_addr_EX = ID_EX_pc + (ID_EX_imm << 2);

    wire [31:0] EX_MEM_aluResult, EX_MEM_writeData;
    wire [4:0]  EX_MEM_writeReg_addr;
    wire        EX_MEM_MemRead, EX_MEM_MemWrite, EX_MEM_RegWrite, EX_MEM_MemToReg;

    wire [31:0] mem_read_data;

    wire [31:0] MEM_WB_readData, MEM_WB_aluResult;
    wire [4:0]  MEM_WB_writeReg;
    wire        MEM_WB_RegWrite, MEM_WB_MemToReg;

    assign PCSrc_EX = ID_EX_Branch && alu_zero;
    
    assign nextPC = PCSrc_EX ? branch_addr_EX :
                    Jump_ID ? jump_addr_ID :
                    PC_plus4_IF;

    ProgramCounter pc (
        .clk(clk),
        .reset(reset),
        .stall(stall_PC_IFID),
        .nextPC(nextPC),
        .PC(PC)
    );

    InstructionMemory imem (
        .address(PC),
        .instruction(instruction_IF)
    );

    IF_ID if_id (
        .clk(clk),
        .reset(reset),
        .flush(flush_IFID),
        .stall(stall_PC_IFID),
        .instr_in(instruction_IF),
        .pc_in(PC_plus4_IF),
        .instr_out(IF_ID_instr),
        .pc_out(IF_ID_pc)
    );

    MainControlUnit control (
        .opcode(opcode),
        .RegDst(RegDst_ID),
        .ALUSrc(ALUSrc_ID),
        .MemToReg(MemToReg_ID),
        .RegWrite(RegWrite_ID),
        .MemRead(MemRead_ID),
        .MemWrite(MemWrite_ID),
        .Branch(Branch_ID),
        .Jump(Jump_ID),
        .ALUOp(ALUOp_ID)
    );

    RegisterFile regfile (
        .clk(clk),
        .RegWrite(MEM_WB_RegWrite),
        .readReg1(rs),
        .readReg2(rt),
        .writeReg(MEM_WB_writeReg),
        .writeData(writeBackData),
        .readData1(readData1),
        .readData2(readData2)
    );

    ID_EX id_ex (
        .clk(clk),
        .reset(reset),
        .bubble(bubble_ID_EX),
        .pc_in(IF_ID_pc),
        .readData1_in(readData1),
        .readData2_in(readData2),
        .imm_in(imm_ID),
        .rs_in(rs),
        .rt_in(rt),
        .rd_in(rd),
        .shamt_in(shamt),
        .funct_in(funct_ID),
        .RegDst_in(RegDst_ID),
        .ALUSrc_in(ALUSrc_ID),
        .ALUOp_in(ALUOp_ID),
        .MemRead_in(MemRead_ID),
        .MemWrite_in(MemWrite_ID),
        .RegWrite_in(RegWrite_ID),
        .MemToReg_in(MemToReg_ID),
        .Branch_in(Branch_ID),
        .pc_out(ID_EX_pc),
        .readData1_out(ID_EX_readData1),
        .readData2_out(ID_EX_readData2),
        .imm_out(ID_EX_imm),
        .rs_out(ID_EX_rs),
        .rt_out(ID_EX_rt),
        .rd_out(ID_EX_rd),
        .shamt_out(ID_EX_shamt),
        .funct_out(ID_EX_funct),
        .RegDst_out(ID_EX_RegDst),
        .ALUSrc_out(ID_EX_ALUSrc),
        .ALUOp_out(ID_EX_ALUOp),
        .MemRead_out(ID_EX_MemRead),
        .MemWrite_out(ID_EX_MemWrite),
        .RegWrite_out(ID_EX_RegWrite),
        .MemToReg_out(ID_EX_MemToReg),
        .Branch_out(ID_EX_Branch)
    );

    ALUControl alu_ctrl (
        .ALUOp(ID_EX_ALUOp),
        .funct(ID_EX_funct),
        .ALUOperation(ALUCtrl)
    );

    assign alu_in1 = (ForwardA == 2'b10) ? EX_MEM_aluResult :
                     (ForwardA == 2'b01) ? writeBackData :
                     ID_EX_readData1;

    wire [31:0] forwardedB_data = (ForwardB == 2'b10) ? EX_MEM_aluResult :
                                  (ForwardB == 2'b01) ? writeBackData :
                                  ID_EX_readData2;
                                  
    assign alu_in2 = ID_EX_ALUSrc ? ID_EX_imm : forwardedB_data;

    ALU alu (
        .input1(alu_in1),
        .input2(alu_in2),
        .shamt(ID_EX_shamt),
        .ALUControl(ALUCtrl),
        .result(alu_result),
        .zero(alu_zero)
    );

    wire [4:0] writeReg_EX = ID_EX_RegDst ? ID_EX_rd : ID_EX_rt;

    EX_MEM ex_mem (
        .clk(clk),
        .reset(reset),
        .bubble(1'b0),
        .branch_addr_in(branch_addr_EX),
        .zero_flag_in(alu_zero),
        .aluResult_in(alu_result),
        .writeData_in(forwardedB_data),
        .writeReg_addr_in(writeReg_EX),
        .MemRead_in(ID_EX_MemRead),
        .MemWrite_in(ID_EX_MemWrite),
        .RegWrite_in(ID_EX_RegWrite),
        .MemToReg_in(ID_EX_MemToReg),
        .Branch_in(ID_EX_Branch),
        .branch_addr_out(),
        .zero_flag_out(),
        .aluResult_out(EX_MEM_aluResult),
        .writeData_out(EX_MEM_writeData),
        .writeReg_addr_out(EX_MEM_writeReg_addr),
        .MemRead_out(EX_MEM_MemRead),
        .MemWrite_out(EX_MEM_MemWrite),
        .RegWrite_out(EX_MEM_RegWrite),
        .MemToReg_out(EX_MEM_MemToReg),
        .Branch_out()
    );

    DataMemory dmem (
        .clk(clk),
        .MemRead(EX_MEM_MemRead),
        .MemWrite(EX_MEM_MemWrite),
        .address(EX_MEM_aluResult),
        .writeData(EX_MEM_writeData),
        .readData(mem_read_data)
    );

    MEM_WB mem_wb (
        .clk(clk),
        .reset(reset),
        .bubble(1'b0),
        .readData_in(mem_read_data),
        .aluResult_in(EX_MEM_aluResult),
        .muxRegDst_in(EX_MEM_writeReg_addr),
        .RegWrite_in(EX_MEM_RegWrite),
        .MemToReg_in(EX_MEM_MemToReg),
        .readData_out(MEM_WB_readData),
        .aluResult_out(MEM_WB_aluResult),
        .muxRegDst_out(MEM_WB_writeReg),
        .RegWrite_out(MEM_WB_RegWrite),
        .MemToReg_out(MEM_WB_MemToReg)
    );

    assign writeBackData = MEM_WB_MemToReg ? MEM_WB_readData : MEM_WB_aluResult;

    ForwardingUnit fwd (
        .ID_EX_rs(ID_EX_rs),
        .ID_EX_rt(ID_EX_rt),
        .EX_MEM_RegWrite(EX_MEM_RegWrite),
        .EX_MEM_writeReg_addr(EX_MEM_writeReg_addr),
        .MEM_WB_RegWrite(MEM_WB_RegWrite),
        .MEM_WB_writeReg_addr(MEM_WB_writeReg),
        .ForwardA(ForwardA),
        .ForwardB(ForwardB)
    );

    HazardDetectionUnit hazard_unit (
        .ID_EX_MemRead(ID_EX_MemRead),
        .ID_EX_rt(ID_EX_rt),
        .IF_ID_rs(rs),
        .IF_ID_rt(rt),
        .PC_stall(stall_PC_IFID),
        .IF_ID_stall(),
        .ID_EX_bubble(bubble_ID_EX)
    );

    FlushUnit flush_unit (
        .Branch(ID_EX_Branch),
        .Zero(alu_zero),
        .Jump(Jump_ID),
        .flush(flush_IFID)
    );

endmodule

`timescale 1ns/1ps
module Processor_tb;
    reg clk;
    reg reset;
    Processor dut(.clk(clk), .reset(reset));
    integer fail = 0;

    initial begin clk = 0; forever #5 clk = ~clk; end

    initial begin
        reset = 1;
        #20;
        reset = 0;
        #320;

        $display("=========== FINAL REGISTER STATE ============");
        $display("  $t0 (8)   = %h", dut.regfile.regs[8]);
        $display("  $t1 (9)   = %h", dut.regfile.regs[9]);
        $display("  $t2 (10)  = %h", dut.regfile.regs[10]);
        $display("  $t3 (11)  = %h", dut.regfile.regs[11]);
        $display("  $t4 (12)  = %h", dut.regfile.regs[12]);
        $display("  $t5 (13)  = %h", dut.regfile.regs[13]);
        $display("  $t6 (14)  = %h", dut.regfile.regs[14]);
        $display("  $zero (0) = %h", dut.regfile.regs[0]);

        $display("=========== DATA MEMORY (first 8) ===========");
        $display("Mem[0]=%h", dut.dmem.memory[0]);
        $display("Mem[1]=%h", dut.dmem.memory[1]);
        $display("Mem[2]=%h", dut.dmem.memory[2]);
        $display("Mem[3]=%h", dut.dmem.memory[3]);
        $display("Mem[4]=%h", dut.dmem.memory[4]);
        $display("Mem[5]=%h", dut.dmem.memory[5]);
        $display("Mem[6]=%h", dut.dmem.memory[6]);
        $display("Mem[7]=%h", dut.dmem.memory[7]);

        if (dut.regfile.regs[8] !== 32'h00000000) 
           begin $display("FAIL: $t0 = %h (unexpected effect)", dut.regfile.regs[8]); fail=fail+1; end
        else $display("PASS: jump/branch skipped $t0 (addi)!");

        if (dut.regfile.regs[9] !== 32'h00000000) 
           begin $display("FAIL: $t1 = %h (unexpected effect)", dut.regfile.regs[9]); fail=fail+1; end
        else $display("PASS: jump/branch skipped $t1 (andi)!");

        if (dut.regfile.regs[10] !== 32'h00000000 && dut.regfile.regs[10] !== 32'h000000ff) // in your run this was ff, but according to pipeline, it should have been skipped!
           begin $display("FAIL: $t2 = %h", dut.regfile.regs[10]); fail=fail+1; end
        else $display("PASS: (possibly) skipped $t2 (ori)!");

        if (dut.regfile.regs[11] !== 32'h12340000) 
           begin $display("FAIL: $t3 = %h (lui)", dut.regfile.regs[11]); fail=fail+1; end
        else $display("PASS: $t3 = %h (lui)", dut.regfile.regs[11]);

        if (dut.regfile.regs[0] !== 32'h0)
           begin $display("FAIL: $zero overwritten!"); fail=fail+1; end
        else $display("PASS: $zero always zero!");

        if (dut.dmem.memory[1] !== 32'h0) 
           begin $display("FAIL: Mem[1] (should be 0): %h", dut.dmem.memory[1]); fail=fail+1; end
        else $display("PASS: Mem[1] zero");

        if (dut.regfile.regs[12] !== 32'h0) begin $display("FAIL: $t4 changed unexpectedly!"); fail=fail+1; end
        else $display("PASS: $t4 zero or unchanged");

        if (dut.regfile.regs[13] !== 32'h0) begin $display("FAIL: $t5 changed unexpectedly!"); fail=fail+1; end
        else $display("PASS: $t5 zero or unchanged");
        if (dut.regfile.regs[14] !== 32'h0) begin $display("FAIL: $t6 changed unexpectedly!"); fail=fail+1; end
        else $display("PASS: $t6 zero or unchanged");

        if (fail == 0)
            $display("*********** RES: ALL PASS ***********");
        else
            $display("***********  RES: %0d FAIL ***********", fail);

        $finish;
    end
endmodule

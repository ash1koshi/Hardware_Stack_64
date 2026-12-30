`timescale 1ns / 1ps
//============================================================================
// Testbench tu kiem tra (self-checking) cho stack_ip
//============================================================================
module tb_stack_ip;

    localparam DATA_WIDTH = 8;
    localparam ADDR_WIDTH = 6;
    localparam DEPTH      = 1 << ADDR_WIDTH;   // 64

    reg                   clk = 0;
    reg                   rst_n;
    reg                   push, pop, clr_err;
    reg  [DATA_WIDTH-1:0] din;
    wire [DATA_WIDTH-1:0] dout;
    wire                  dout_valid, full, empty, overflow, underflow;
    wire [ADDR_WIDTH:0]   count;

    stack_ip #(.DATA_WIDTH(DATA_WIDTH), .ADDR_WIDTH(ADDR_WIDTH)) dut (
        .clk(clk), .rst_n(rst_n),
        .push(push), .pop(pop), .din(din), .clr_err(clr_err),
        .dout(dout), .dout_valid(dout_valid),
        .full(full), .empty(empty),
        .overflow(overflow), .underflow(underflow),
        .count(count)
    );

    always #5 clk = ~clk;                       // 100 MHz

    integer errors = 0;
    integer i;

    // ---- tien ich kiem tra ----
    task check(input [8*64-1:0] name, input cond);
        begin
            if (cond) $display("[PASS] %0s", name);
            else begin
                $display("[FAIL] %0s  (t=%0t)", name, $time);
                errors = errors + 1;
            end
        end
    endtask

    // Phat 1 xung push (lay mau o suon len clk ke tiep)
    task do_push(input [DATA_WIDTH-1:0] d);
        begin
            @(negedge clk); push = 1; pop = 0; din = d;
            @(negedge clk); push = 0;
        end
    endtask

    task do_pop;
        begin
            @(negedge clk); pop = 1; push = 0;
            @(negedge clk); pop = 0;
        end
    endtask

    initial begin
        $dumpfile("tb_stack_ip.vcd");
        $dumpvars(0, tb_stack_ip);

        push = 0; pop = 0; din = 0; clr_err = 0; rst_n = 0;
        repeat (3) @(negedge clk);
        rst_n = 1;
        @(negedge clk);

        // ---------- Test 1: sau reset ----------
        check("T1 sau reset: empty=1",  empty === 1'b1);
        check("T1 sau reset: full=0",   full  === 1'b0);
        check("T1 sau reset: count=0",  count === 0);
        check("T1 sau reset: khong co loi", overflow === 0 && underflow === 0);

        // ---------- Test 2: push den day ----------
        for (i = 0; i < DEPTH; i = i + 1) do_push(i + 1);   // 1..64
        check("T2 push 64 lan: full=1",    full  === 1'b1);
        check("T2 push 64 lan: empty=0",   empty === 1'b0);
        check("T2 push 64 lan: count=64",  count === DEPTH);
        check("T2 chua overflow",          overflow === 1'b0);

        // ---------- Test 3: OVERFLOW ----------
        do_push(8'hAA);
        check("T3 push khi day: overflow=1", overflow === 1'b1);
        check("T3 push khi day: count van 64", count === DEPTH);

        // ---------- Test 4: xoa co ----------
        @(negedge clk); clr_err = 1;
        @(negedge clk); clr_err = 0;
        check("T4 clr_err: overflow=0", overflow === 1'b0);

        // ---------- Test 5: pop het, kiem tra thu tu LIFO ----------
        for (i = DEPTH; i >= 1; i = i - 1) begin
            do_pop;
            // sau 1 chu ky pop, dout phai la phan tu dinh (DEPTH..1)
            if (dout !== i[DATA_WIDTH-1:0]) begin
                $display("[FAIL] T5 LIFO: mong doi %0d, nhan %0d", i, dout);
                errors = errors + 1;
            end
        end
        check("T5 pop 64 lan: empty=1",   empty === 1'b1);
        check("T5 pop 64 lan: count=0",   count === 0);
        check("T5 chua underflow",        underflow === 1'b0);

        // ---------- Test 6: UNDERFLOW ----------
        do_pop;
        check("T6 pop khi rong: underflow=1", underflow === 1'b1);
        check("T6 pop khi rong: count van 0", count === 0);

        @(negedge clk); clr_err = 1;
        @(negedge clk); clr_err = 0;
        check("T6 clr_err: underflow=0", underflow === 1'b0);

        // ---------- Test 7: push + pop cung luc -> bo qua ----------
        do_push(8'h11);
        do_push(8'h22);
        @(negedge clk); push = 1; pop = 1; din = 8'h33;
        @(negedge clk); push = 0; pop = 0;
        check("T7 push+pop cung luc: count van 2", count === 2);

        // ---------- Test 8: dout_valid chi len 1 chu ky ----------
        @(negedge clk); pop = 1;
        @(posedge clk); #1;
        check("T8 dout_valid=1 ngay sau pop", dout_valid === 1'b1);
        check("T8 dout = 0x22 (phan tu dinh)", dout === 8'h22);
        @(negedge clk); pop = 0;
        @(posedge clk); #1;
        check("T8 dout_valid ve 0", dout_valid === 1'b0);

        // ---------- Ket qua ----------
        $display("==============================================");
        if (errors == 0) $display(" KET QUA: TAT CA TEST DEU PASS");
        else             $display(" KET QUA: %0d LOI", errors);
        $display("==============================================");
        $finish;
    end

    // Chong treo
    initial begin
        #200000;
        $display("[FAIL] Timeout");
        $finish;
    end
endmodule

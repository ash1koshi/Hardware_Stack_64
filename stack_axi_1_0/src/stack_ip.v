`timescale 1ns / 1ps
//============================================================================
// stack_ip : Ngan xep (LIFO) phan cung 64 muc, bao overflow / underflow
//----------------------------------------------------------------------------
//  - Du lieu rong DATA_WIDTH bit (mac dinh 8)
//  - So muc DEPTH = 2**ADDR_WIDTH (mac dinh 2**6 = 64)
//  - push : day din vao dinh stack      (neu day  -> overflow,  KHONG ghi)
//  - pop  : lay phan tu dinh ra dout    (neu rong -> underflow, KHONG lay)
//  - push va pop cung luc               -> bo qua ca hai (khong lam gi)
//  - overflow / underflow la co "dinh" (sticky): giu den khi clr_err = 1 hoac reset
//  - Dong bo theo suon len clk, reset dong bo muc thap (rst_n)
//============================================================================
module stack_ip #(
    parameter DATA_WIDTH = 8,
    parameter ADDR_WIDTH = 6                 // DEPTH = 2**6 = 64
)(
    input  wire                  clk,
    input  wire                  rst_n,      // reset dong bo, tich cuc muc thap
    // ---- dieu khien ----
    input  wire                  push,       // 1 xung = day 1 phan tu
    input  wire                  pop,        // 1 xung = lay 1 phan tu
    input  wire [DATA_WIDTH-1:0] din,        // du lieu can push
    input  wire                  clr_err,    // xoa co overflow / underflow
    // ---- trang thai / du lieu ra ----
    output reg  [DATA_WIDTH-1:0] dout,       // du lieu vua pop (giu den lan pop sau)
    output reg                   dout_valid, // =1 dung 1 chu ky khi dout moi hop le
    output wire                  full,       // stack day  (64/64)
    output wire                  empty,      // stack rong (0/64)
    output reg                   overflow,   // da push khi stack day
    output reg                   underflow,  // da pop khi stack rong
    output wire [ADDR_WIDTH:0]   count       // so phan tu hien co (0..64)
);

    localparam DEPTH = 1 << ADDR_WIDTH;

    // Bo nho 64 o va con tro stack (sp = so phan tu; o dinh la mem[sp-1])
    reg [DATA_WIDTH-1:0] mem [0:DEPTH-1];
    reg [ADDR_WIDTH:0]   sp;                 // can ADDR_WIDTH+1 bit de dem toi 64

    assign full  = (sp == DEPTH);
    assign empty = (sp == 0);
    assign count = sp;

    // Dia chi o dinh = sp - 1 (cat con ADDR_WIDTH bit)
    wire [ADDR_WIDTH-1:0] top_addr = sp[ADDR_WIDTH-1:0] - 1'b1;

    always @(posedge clk) begin
        if (!rst_n) begin
            sp         <= 0;
            dout       <= 0;
            dout_valid <= 1'b0;
            overflow   <= 1'b0;
            underflow  <= 1'b0;
        end else begin
            dout_valid <= 1'b0;              // mac dinh, chi len 1 khi pop thanh cong

            if (clr_err) begin
                overflow  <= 1'b0;
                underflow <= 1'b0;
            end

            if (push && !pop) begin
                if (full) begin
                    overflow <= 1'b1;        // OVERFLOW: stack day ma van push
                end else begin
                    mem[sp[ADDR_WIDTH-1:0]] <= din;
                    sp <= sp + 1'b1;
                end
            end
            else if (pop && !push) begin
                if (empty) begin
                    underflow <= 1'b1;       // UNDERFLOW: stack rong ma van pop
                end else begin
                    dout       <= mem[top_addr];
                    dout_valid <= 1'b1;
                    sp         <= sp - 1'b1;
                end
            end
            // push && pop cung luc, hoac khong co gi: giu nguyen
        end
    end

endmodule

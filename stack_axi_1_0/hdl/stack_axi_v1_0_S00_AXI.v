
`timescale 1 ns / 1 ps

	module stack_axi_v1_0_S00_AXI #
	(
		// Users to add parameters here

		// User parameters ends
		// Do not modify the parameters beyond this line

		// Width of S_AXI data bus
		parameter integer C_S_AXI_DATA_WIDTH	= 32,
		// Width of S_AXI address bus
		parameter integer C_S_AXI_ADDR_WIDTH	= 5
	)
	(
		// Users to add ports here

		// User ports ends
		// Do not modify the ports beyond this line

		// Global Clock Signal
		input wire  S_AXI_ACLK,
		// Global Reset Signal. This Signal is Active LOW
		input wire  S_AXI_ARESETN,
		// Write address (issued by master, acceped by Slave)
		input wire [C_S_AXI_ADDR_WIDTH-1 : 0] S_AXI_AWADDR,
		// Write channel Protection type. This signal indicates the
    		// privilege and security level of the transaction, and whether
    		// the transaction is a data access or an instruction access.
		input wire [2 : 0] S_AXI_AWPROT,
		// Write address valid. This signal indicates that the master signaling
    		// valid write address and control information.
		input wire  S_AXI_AWVALID,
		// Write address ready. This signal indicates that the slave is ready
    		// to accept an address and associated control signals.
		output wire  S_AXI_AWREADY,
		// Write data (issued by master, acceped by Slave) 
		input wire [C_S_AXI_DATA_WIDTH-1 : 0] S_AXI_WDATA,
		// Write strobes. This signal indicates which byte lanes hold
    		// valid data. There is one write strobe bit for each eight
    		// bits of the write data bus.    
		input wire [(C_S_AXI_DATA_WIDTH/8)-1 : 0] S_AXI_WSTRB,
		// Write valid. This signal indicates that valid write
    		// data and strobes are available.
		input wire  S_AXI_WVALID,
		// Write ready. This signal indicates that the slave
    		// can accept the write data.
		output wire  S_AXI_WREADY,
		// Write response. This signal indicates the status
    		// of the write transaction.
		output wire [1 : 0] S_AXI_BRESP,
		// Write response valid. This signal indicates that the channel
    		// is signaling a valid write response.
		output wire  S_AXI_BVALID,
		// Response ready. This signal indicates that the master
    		// can accept a write response.
		input wire  S_AXI_BREADY,
		// Read address (issued by master, acceped by Slave)
		input wire [C_S_AXI_ADDR_WIDTH-1 : 0] S_AXI_ARADDR,
		// Protection type. This signal indicates the privilege
    		// and security level of the transaction, and whether the
    		// transaction is a data access or an instruction access.
		input wire [2 : 0] S_AXI_ARPROT,
		// Read address valid. This signal indicates that the channel
    		// is signaling valid read address and control information.
		input wire  S_AXI_ARVALID,
		// Read address ready. This signal indicates that the slave is
    		// ready to accept an address and associated control signals.
		output wire  S_AXI_ARREADY,
		// Read data (issued by slave)
		output wire [C_S_AXI_DATA_WIDTH-1 : 0] S_AXI_RDATA,
		// Read response. This signal indicates the status of the
    		// read transfer.
		output wire [1 : 0] S_AXI_RRESP,
		// Read valid. This signal indicates that the channel is
    		// signaling the required read data.
		output wire  S_AXI_RVALID,
		// Read ready. This signal indicates that the master can
    		// accept the read data and response information.
		input wire  S_AXI_RREADY
	);

	// AXI4-Lite, one outstanding write and one outstanding read.
    reg aw_pending, w_pending, bvalid, rvalid;
    reg [C_S_AXI_ADDR_WIDTH-1:0] awaddr;
    reg [C_S_AXI_DATA_WIDTH-1:0] wdata, rdata;
    reg [C_S_AXI_DATA_WIDTH/8-1:0] wstrb;
    reg [7:0] data_in;
    reg pop_valid_saved;
    wire [7:0] dout;
    wire [6:0] count;
    wire full, empty, overflow, underflow, dout_valid;
    localparam ADDR_LSB = (C_S_AXI_DATA_WIDTH/32)+1;
    wire [2:0] wr_sel = awaddr[ADDR_LSB +: 3];
    wire [2:0] rd_sel = S_AXI_ARADDR[ADDR_LSB +: 3];
    wire commit = aw_pending && w_pending && !bvalid;
    wire command = commit && (wr_sel == 3'd0) && wstrb[0];
    wire push = command && wdata[0];
    wire pop = command && wdata[1];
    wire clr_err = command && wdata[2];

    assign S_AXI_AWREADY = S_AXI_ARESETN && !aw_pending && !bvalid;
    assign S_AXI_WREADY = S_AXI_ARESETN && !w_pending && !bvalid;
    assign S_AXI_BVALID = bvalid;
    assign S_AXI_BRESP = 2'b00;
    assign S_AXI_ARREADY = S_AXI_ARESETN && !rvalid;
    assign S_AXI_RVALID = rvalid;
    assign S_AXI_RRESP = 2'b00;
    assign S_AXI_RDATA = rdata;

    stack_ip #(.DATA_WIDTH(8), .ADDR_WIDTH(6)) stack_core_inst (
        .clk(S_AXI_ACLK), .rst_n(S_AXI_ARESETN),
        .push(push), .pop(pop), .clr_err(clr_err), .din(data_in),
        .dout(dout), .dout_valid(dout_valid), .full(full), .empty(empty),
        .overflow(overflow), .underflow(underflow), .count(count)
    );

    always @(posedge S_AXI_ACLK) begin
        if (!S_AXI_ARESETN) begin
            aw_pending <= 0; w_pending <= 0; bvalid <= 0;
            awaddr <= 0; wdata <= 0; wstrb <= 0; data_in <= 0;
            pop_valid_saved <= 0;
        end else begin
            if (S_AXI_AWREADY && S_AXI_AWVALID) begin
                awaddr <= S_AXI_AWADDR; aw_pending <= 1;
            end
            if (S_AXI_WREADY && S_AXI_WVALID) begin
                wdata <= S_AXI_WDATA; wstrb <= S_AXI_WSTRB; w_pending <= 1;
            end
            if (bvalid && S_AXI_BREADY) bvalid <= 0;
            if (dout_valid) pop_valid_saved <= 1;
            if (commit) begin
                aw_pending <= 0; w_pending <= 0; bvalid <= 1;
                if (wr_sel == 3'd1 && wstrb[0]) data_in <= wdata[7:0];
                if (pop && !push) pop_valid_saved <= !empty;
            end
        end
    end

    always @(posedge S_AXI_ACLK) begin
        if (!S_AXI_ARESETN) begin
            rvalid <= 0; rdata <= 0;
        end else begin
            if (rvalid && S_AXI_RREADY) rvalid <= 0;
            if (S_AXI_ARREADY && S_AXI_ARVALID) begin
                rvalid <= 1;
                case (rd_sel)
                    3'd1: rdata <= data_in;
                    3'd2: rdata <= dout;
                    3'd3: rdata <= {pop_valid_saved, underflow, overflow, full, empty};
                    3'd4: rdata <= count;
                    3'd5: rdata <= 32'd64;
                    default: rdata <= 0;
                endcase
            end
        end
    end
endmodule

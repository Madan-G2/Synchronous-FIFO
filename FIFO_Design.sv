// Synchronous FIFO
// Parameters : DEPTH      — number of entries (true capacity, no slot wasted)
//              DATA_WIDTH — bit width of each entry
// Reset      : active-low synchronous (rst=0 resets)

module syn_fifo #(
    parameter DEPTH      = 8,
    parameter DATA_WIDTH = 8
)(
    input  logic                  clk,
    input  logic                  rst,       // active-low synchronous reset
    input  logic                  w_en,
    input  logic                  r_en,
    input  logic [DATA_WIDTH-1:0] data_in,
    output logic [DATA_WIDTH-1:0] data_out,
    output logic                  full,
    output logic                  empty
);

    localparam ADDR_W = $clog2(DEPTH);

    // Extra-bit pointer scheme: pointers are (ADDR_W+1) bits wide.
    // The MSB is the wrap-count bit; the lower ADDR_W bits are the memory address.
    // This lets the FIFO hold exactly DEPTH entries without sacrificing a slot.
    //   empty : all bits equal
    //   full  : MSBs differ, lower bits equal (same address, different wrap count)
    logic [ADDR_W:0] wr_ptr, rd_ptr;

    logic [DATA_WIDTH-1:0] mem [0:DEPTH-1];

    assign empty = (wr_ptr == rd_ptr);
    assign full  = (wr_ptr[ADDR_W]     != rd_ptr[ADDR_W]) &&
                   (wr_ptr[ADDR_W-1:0] == rd_ptr[ADDR_W-1:0]);

    // Single always_ff block owns all registers — no multiple-driver issue.
    always_ff @(posedge clk) begin
        if (!rst) begin
            wr_ptr   <= '0;
            rd_ptr   <= '0;
            data_out <= '0;
        end else begin
            if (w_en && !full) begin
                mem[wr_ptr[ADDR_W-1:0]] <= data_in;
                wr_ptr                  <= wr_ptr + 1'b1;
            end
            if (r_en && !empty) begin
                data_out <= mem[rd_ptr[ADDR_W-1:0]];
                rd_ptr   <= rd_ptr + 1'b1;
            end
        end
    end

endmodule

`timescale 1ns / 1ps

module bram_circular_buffer (

    input  wire        clk_wr,
    input  wire        reset_wr,
    input  wire        we_a,
    input  wire        trigger_event,
    input  wire        frame_ready,
    input  wire [11:0] data_in,

    input  wire        clk_rd,
    input  wire        reset_rd,
    input  wire        v_blank,
    input  wire [9:0]  vga_x_offset,
    output reg  [11:0] sample_out
);

    (* ram_style = "block" *) reg [11:0] memory [0:2047];

    integer init_idx;
    initial begin
        for (init_idx = 0; init_idx < 2048; init_idx = init_idx + 1) begin
            memory[init_idx] = 12'd2048;
        end
    end

    reg       wr_bank        = 1'b0;
    reg [9:0] wr_ptr         = 10'd0;
    reg [9:0] wr_trig_ptr    = 10'd512;

    reg       latched_bank   = 1'b0;
    reg [9:0] latched_trig   = 10'd512;
    reg       frame_toggle_w = 1'b0;

    wire [10:0] wr_addr = {wr_bank, wr_ptr};

    always @(posedge clk_wr) begin
        if (reset_wr) begin
            wr_bank        <= 1'b0;
            wr_ptr         <= 10'd0;
            wr_trig_ptr    <= 10'd512;
            latched_bank   <= 1'b0;
            latched_trig   <= 10'd512;
            frame_toggle_w <= 1'b0;
        end else begin
            if (we_a) begin
                memory[wr_addr] <= data_in;
                wr_ptr          <= wr_ptr + 1'b1;
            end

            if (trigger_event) begin
                wr_trig_ptr <= wr_ptr;
            end

            if (frame_ready) begin
                latched_bank   <= wr_bank;
                latched_trig   <= wr_trig_ptr;
                wr_bank        <= ~wr_bank;
                frame_toggle_w <= ~frame_toggle_w;
            end
        end
    end

    (* ASYNC_REG = "TRUE" *) reg sync_tog_1 = 1'b0;
    (* ASYNC_REG = "TRUE" *) reg sync_tog_2 = 1'b0;
    reg sync_tog_prev = 1'b0;
    reg pending_swap  = 1'b0;

    reg       rd_bank     = 1'b1;
    reg [9:0] rd_trig_ptr = 10'd512;

    always @(posedge clk_rd) begin
        if (reset_rd) begin
            sync_tog_1    <= 1'b0;
            sync_tog_2    <= 1'b0;
            sync_tog_prev <= 1'b0;
            pending_swap  <= 1'b0;
            rd_bank       <= 1'b1;
            rd_trig_ptr   <= 10'd512;
        end else begin
            sync_tog_1    <= frame_toggle_w;
            sync_tog_2    <= sync_tog_1;
            sync_tog_prev <= sync_tog_2;

            if (sync_tog_2 != sync_tog_prev) begin
                pending_swap <= 1'b1;
            end

            if (pending_swap && v_blank) begin
                rd_bank      <= latched_bank;
                rd_trig_ptr  <= latched_trig;
                pending_swap <= 1'b0;
            end
        end
    end

    wire [9:0]  rd_offset_addr = rd_trig_ptr - 10'd250 + vga_x_offset;
    wire [10:0] rd_addr        = {rd_bank, rd_offset_addr};

    always @(posedge clk_rd) begin
        sample_out <= memory[rd_addr];
    end

endmodule

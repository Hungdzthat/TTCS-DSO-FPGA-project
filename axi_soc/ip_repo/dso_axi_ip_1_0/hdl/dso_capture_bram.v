`timescale 1ns / 1ps

module dso_capture_bram (
    input  wire        clk,
    input  wire        reset,
    input  wire        we_a,
    input  wire        trigger_event,
    input  wire        frame_ready,
    input  wire [11:0] data_in,
    input  wire        host_lock,
    input  wire [9:0]  rd_index,
    output reg  [11:0] sample_out,
    output reg  [11:0] disp_vmin,
    output reg  [11:0] disp_vmax,
    output reg  [11:0] frame_seq,
    output reg  [7:0]  trig_event_cnt
);

    (* ram_style = "block" *) reg [11:0] memory [0:2047];

    integer init_idx;
    initial begin
        for (init_idx = 0; init_idx < 2048; init_idx = init_idx + 1) begin
            memory[init_idx] = 12'd2048;
        end
    end

    reg        wr_bank      = 1'b0;
    reg [9:0]  wr_ptr       = 10'd0;
    reg [9:0]  wr_trig_ptr  = 10'd512;

    reg        latched_bank = 1'b0;
    reg [9:0]  latched_trig = 10'd512;
    reg [11:0] latched_vmin = 12'd2048;
    reg [11:0] latched_vmax = 12'd2048;
    reg        pending_swap = 1'b0;

    reg        disp_bank     = 1'b1;
    reg [9:0]  disp_trig_ptr = 10'd512;

    reg [11:0] run_vmin = 12'hFFF;
    reg [11:0] run_vmax = 12'h000;

    wire [10:0] wr_addr = {wr_bank, wr_ptr};
    wire [9:0]  rd_offset_addr = disp_trig_ptr - 10'd512 + rd_index;
    wire [10:0] rd_addr        = {disp_bank, rd_offset_addr};

    always @(posedge clk) begin
        if (reset) begin
            wr_bank        <= 1'b0;
            wr_ptr         <= 10'd0;
            wr_trig_ptr    <= 10'd512;
            latched_bank   <= 1'b0;
            latched_trig   <= 10'd512;
            latched_vmin   <= 12'd2048;
            latched_vmax   <= 12'd2048;
            pending_swap   <= 1'b0;
            disp_bank      <= 1'b1;
            disp_trig_ptr  <= 10'd512;
            disp_vmin      <= 12'd2048;
            disp_vmax      <= 12'd2048;
            run_vmin       <= 12'hFFF;
            run_vmax       <= 12'h000;
            frame_seq      <= 12'd0;
            trig_event_cnt <= 8'd0;
            sample_out     <= 12'd2048;
        end else begin

            if (we_a) begin
                memory[wr_addr] <= data_in;
                wr_ptr          <= wr_ptr + 10'd1;
                if (data_in < run_vmin)
                    run_vmin <= data_in;
                if (data_in > run_vmax)
                    run_vmax <= data_in;
            end

            if (trigger_event) begin
                wr_trig_ptr    <= wr_ptr;
                trig_event_cnt <= trig_event_cnt + 8'd1;
            end

            if (frame_ready) begin
                frame_seq <= frame_seq + 12'd1;
                wr_bank   <= ~wr_bank;
                run_vmin  <= 12'hFFF;
                run_vmax  <= 12'h000;

                if (!host_lock) begin
                    disp_bank     <= wr_bank;
                    disp_trig_ptr <= trigger_event ? wr_ptr : wr_trig_ptr;
                    disp_vmin     <= run_vmin;
                    disp_vmax     <= run_vmax;
                    pending_swap  <= 1'b0;
                end else begin
                    latched_bank <= wr_bank;
                    latched_trig <= trigger_event ? wr_ptr : wr_trig_ptr;
                    latched_vmin <= run_vmin;
                    latched_vmax <= run_vmax;
                    pending_swap <= 1'b1;
                end
            end else if (!host_lock && pending_swap) begin
                disp_bank     <= latched_bank;
                disp_trig_ptr <= latched_trig;
                disp_vmin     <= latched_vmin;
                disp_vmax     <= latched_vmax;
                pending_swap  <= 1'b0;
            end

            sample_out <= memory[rd_addr];
        end
    end

endmodule

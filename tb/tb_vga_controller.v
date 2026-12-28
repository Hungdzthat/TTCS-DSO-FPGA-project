`timescale 1ns / 1ps

module tb_vga_controller;

    reg         pixel_clk = 1'b0;
    reg         reset = 1'b1;
    reg  [11:0] sample_data = 12'd2048;
    reg  [11:0] trigger_level = 12'd2048;

    wire [9:0]  vga_x_offset;
    wire        v_blank;
    wire        hsync;
    wire        vsync;
    wire [3:0]  vga_r, vga_g, vga_b;

    vga_controller dut (
        .pixel_clk     (pixel_clk),
        .reset         (reset),
        .sample_data   (sample_data),
        .trigger_level (trigger_level),
        .vga_x_offset  (vga_x_offset),
        .v_blank       (v_blank),
        .hsync         (hsync),
        .vsync         (vsync),
        .vga_r         (vga_r),
        .vga_g         (vga_g),
        .vga_b         (vga_b)
    );

    always #19.865 pixel_clk = ~pixel_clk;

    integer pass_cnt = 0;
    integer fail_cnt = 0;

    task check_case(input [8*48-1:0] name, input cond);
        begin
            if (cond) begin
                pass_cnt = pass_cnt + 1;
                $display("[PASS] %0s", name);
            end else begin
                fail_cnt = fail_cnt + 1;
                $display("[FAIL] %0s", name);
            end
        end
    endtask

    wire [11:0] rgb = {vga_r, vga_g, vga_b};

    integer hsync_low_cnt = 0;
    integer vsync_low_lines = 0;
    integer vblank_lines = 0;
    integer blank_leak_px = 0;
    integer interp_wave_px = 0;
    integer col70_extra_px = 0;
    reg lookahead_ok = 1'b1;
    reg saw_wave_col = 1'b0;
    reg saw_trig_col = 1'b0;
    reg saw_axis_col = 1'b0;
    reg saw_grid_col = 1'b0;
    reg saw_bg_col   = 1'b0;
    reg saw_bdr_col  = 1'b0;
    reg saw_trig236  = 1'b0;

    reg [9:0] y0, y1024, y2048, y4071, y4095;
    integer frame_px;

    always @(posedge pixel_clk) begin
        if (reset) begin
            sample_data <= 12'd2048;
        end else begin
            if (vga_x_offset < 10'd50)
                sample_data <= 12'd0;
            else
                sample_data <= 12'd4071;
        end
    end

    initial begin
        $display("=== BAT DAU UNIT TESTBENCH: tb_vga_controller (9 CA) ===");

        reset = 1'b1;
        @(negedge pixel_clk); sample_data = 12'd0;    #1; y0    = dut.curr_y_plot;
        @(negedge pixel_clk); sample_data = 12'd1024; #1; y1024 = dut.curr_y_plot;
        @(negedge pixel_clk); sample_data = 12'd2048; #1; y2048 = dut.curr_y_plot;
        @(negedge pixel_clk); sample_data = 12'd4071; #1; y4071 = dut.curr_y_plot;
        @(negedge pixel_clk); sample_data = 12'd4095; #1; y4095 = dut.curr_y_plot;
        $display("[INFO] V04 Signed map: 0->%0d(368), 1024->%0d(304), 2048->%0d(240), 4071->%0d(114), 4095->%0d(113)",
                 y0, y1024, y2048, y4071, y4095);
        check_case("V04_SIGNED_ARITH_VERTICAL_MAPPING",
                   (y0 == 10'd368) && (y1024 == 10'd304) && (y2048 == 10'd240) &&
                   (y4071 == 10'd114) && (y4095 == 10'd113));

        trigger_level = 12'd2112;
        repeat (3) @(posedge pixel_clk);
        @(negedge pixel_clk); reset = 1'b0;

        for (frame_px = 0; frame_px < 420000; frame_px = frame_px + 1) begin
            @(posedge pixel_clk);
            #1;

            if (dut.v_count == 10'd0) begin
                if (hsync == 1'b0) hsync_low_cnt = hsync_low_cnt + 1;

                if (dut.h_count == 10'd69  && vga_x_offset !== 10'd0)   lookahead_ok = 1'b0;
                if (dut.h_count == 10'd70  && vga_x_offset !== 10'd1)   lookahead_ok = 1'b0;
                if (dut.h_count == 10'd568 && vga_x_offset !== 10'd499) lookahead_ok = 1'b0;
            end

            if (dut.h_count == 10'd10) begin
                if (vsync == 1'b0) vsync_low_lines = vsync_low_lines + 1;
                if (v_blank == 1'b1) vblank_lines = vblank_lines + 1;
            end

            if ((dut.h_count >= 10'd642 && dut.h_count <= 10'd798) ||
                (dut.v_count >= 10'd481 && dut.v_count <= 10'd523)) begin
                if (rgb !== 12'h000) blank_leak_px = blank_leak_px + 1;
            end

            if (dut.h_count == 10'd71 && dut.v_count >= 10'd240 && dut.v_count <= 10'd367) begin
                if (rgb == 12'hFE1) col70_extra_px = col70_extra_px + 1;
            end

            if (dut.h_count == 10'd121 && dut.v_count >= 10'd114 && dut.v_count <= 10'd368) begin
                if (rgb == 12'hFE1) interp_wave_px = interp_wave_px + 1;
            end

            if (dut.h_count == 10'd201 && dut.v_count == 10'd236 && rgb == 12'hE32)
                saw_trig236 = 1'b1;

            if (dut.v_count < 10'd480 && dut.h_count >= 10'd2 && dut.h_count < 10'd640) begin
                if (rgb == 12'hFE1) saw_wave_col = 1'b1;
                if (rgb == 12'hE32) saw_trig_col = 1'b1;
                if (rgb == 12'h267) saw_axis_col = 1'b1;
                if (rgb == 12'h234) saw_grid_col = 1'b1;
                if (rgb == 12'h001) saw_bg_col   = 1'b1;
                if (rgb == 12'h112) saw_bdr_col  = 1'b1;
            end
        end

        $display("[INFO] V01/V02 Timing: hsync_low=%0d(96) vsync_lines=%0d(2) vblank_lines=%0d(45)",
                 hsync_low_cnt, vsync_low_lines, vblank_lines);
        $display("[INFO] V05/V06/V09: col70_extra=%0d(0) interp_px=%0d(255) blank_leak=%0d(0)",
                 col70_extra_px, interp_wave_px, blank_leak_px);

        check_case("V01_VESA_HORIZONTAL_TIMING_800PX", (hsync_low_cnt == 96));
        check_case("V02_VESA_VERTICAL_TIMING_525LINES", (vsync_low_lines == 2) && (vblank_lines == 45));
        check_case("V03_BRAM_LOOKAHEAD_HCOUNT_69", lookahead_ok);
        check_case("V05_NO_ARTIFACT_AT_LEFT_EDGE_COL70", (col70_extra_px == 0));
        check_case("V06_VERTICAL_INTERPOLATION_255PX", (interp_wave_px == 255));
        check_case("V07_RGB444_6LAYER_PRIORITY",
                   saw_wave_col && saw_trig_col && saw_axis_col && saw_grid_col && saw_bg_col && saw_bdr_col);
        check_case("V08_TRIGGER_DASHED_LINE_SHIFT_Y236", saw_trig236);
        check_case("V09_ZERO_COLOR_LEAK_IN_BLANKING", (blank_leak_px == 0));

        $display("=== TONG KET tb_vga_controller: pass=%0d, fail=%0d ===", pass_cnt, fail_cnt);
        if (fail_cnt == 0 && pass_cnt == 9)
            $display("TB_VGA_CONTROLLER_PASS");
        else
            $display("TB_VGA_CONTROLLER_FAIL");
        $finish;
    end

endmodule

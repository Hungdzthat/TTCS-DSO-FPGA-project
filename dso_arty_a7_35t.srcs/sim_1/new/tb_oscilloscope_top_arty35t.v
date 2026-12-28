`timescale 1ns / 1ps

module tb_oscilloscope_top_arty35t;

    reg        clk_100m;
    reg        reset_n;
    reg        vauxp4;
    reg        vauxn4;
    reg  [1:0] sw_timebase;
    reg        sw_trigger_mode;
    reg        sw_trigger_edge;
    reg        btn_trig_up;
    reg        btn_trig_down;

    wire       vga_hs;
    wire       vga_vs;
    wire [3:0] vga_r;
    wire [3:0] vga_g;
    wire [3:0] vga_b;

    oscilloscope_top_arty35t #(
        .DEBOUNCE_LIMIT(20)
    ) uut (
        .clk_100m        (clk_100m),
        .reset_n         (reset_n),
        .vauxp4          (vauxp4),
        .vauxn4          (vauxn4),
        .sw_timebase     (sw_timebase),
        .sw_trigger_mode (sw_trigger_mode),
        .sw_trigger_edge (sw_trigger_edge),
        .btn_trig_up     (btn_trig_up),
        .btn_trig_down   (btn_trig_down),
        .vga_hs          (vga_hs),
        .vga_vs          (vga_vs),
        .vga_r           (vga_r),
        .vga_g           (vga_g),
        .vga_b           (vga_b)
    );

    always #5 clk_100m = ~clk_100m;

    integer adc_samples_cnt = 0;
    integer trig_fires_cnt  = 0;
    integer frame_ready_cnt = 0;
    integer wave_pixels_cnt = 0;
    integer vs_frame_cnt    = 0;
    reg     prev_vs         = 1'b1;
    reg     capturing_vga   = 1'b0;

    always @(posedge clk_100m) begin
        if (uut.xadc_valid)
            adc_samples_cnt = adc_samples_cnt + 1;
        if (uut.trigger_event)
            trig_fires_cnt = trig_fires_cnt + 1;
        if (uut.frame_ready)
            frame_ready_cnt = frame_ready_cnt + 1;
    end

    always @(posedge uut.pixel_clk) begin
        if (!uut.reset_pix) begin
            prev_vs <= vga_vs;
            if (prev_vs == 1'b1 && vga_vs == 1'b0) begin
                vs_frame_cnt = vs_frame_cnt + 1;
                if (vs_frame_cnt == 1)
                    capturing_vga <= 1'b1;
                else if (vs_frame_cnt == 2)
                    capturing_vga <= 1'b0;
            end
        end
    end

    reg prev_active = 1'b0;
    always @(posedge uut.pixel_clk) begin
        prev_active <= uut.u_vga.in_active_area;
        if (capturing_vga && prev_active && uut.u_vga.is_wave_pixel)
            wave_pixels_cnt = wave_pixels_cnt + 1;
    end

    initial begin
        $timeformat(-6, 3, " us", 10);
        $display("=== BAT DAU MO PHONG END-TO-END ARTY A7-35T (XC7A35T) ===");
        clk_100m        = 1'b0;
        reset_n         = 1'b0;
        vauxp4          = 1'b0;
        vauxn4          = 1'b0;
        sw_timebase     = 2'b00;
        sw_trigger_mode = 1'b0;
        sw_trigger_edge = 1'b0;
        btn_trig_up     = 1'b0;
        btn_trig_down   = 1'b0;

        #200;
        reset_n = 1'b1;
        #5000;
        btn_trig_up = 1'b1;
        #500;
        btn_trig_up = 1'b0;

        #34000000;
        $display("=== THONG KE ARTY A7-35T ===");
        $display("adc_samples=%0d, trig_fires=%0d, frame_ready=%0d, vs_frames=%0d, wave_pixels=%0d, trig_level=%0d",
                 adc_samples_cnt, trig_fires_cnt, frame_ready_cnt, vs_frame_cnt, wave_pixels_cnt, uut.trigger_level);
        if (adc_samples_cnt >= 2000 && trig_fires_cnt >= 1 && frame_ready_cnt >= 1 && vs_frame_cnt >= 2 && wave_pixels_cnt >= 400)
            $display("ARTY35T_TESTBENCH_PASS");
        else
            $display("ARTY35T_TESTBENCH_FAIL");
        $finish;
    end

endmodule

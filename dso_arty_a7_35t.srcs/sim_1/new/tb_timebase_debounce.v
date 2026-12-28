`timescale 1ns / 1ps

module tb_timebase_debounce;

    reg        clk_100m = 1'b0;
    reg        reset_n = 1'b0;
    reg        vauxp4 = 1'b0;
    reg        vauxn4 = 1'b0;
    reg  [1:0] sw_timebase = 2'b00;
    reg        sw_trigger_mode = 1'b0;
    reg        sw_trigger_edge = 1'b0;
    reg        btn_trig_up = 1'b0;
    reg        btn_trig_down = 1'b0;

    wire       vga_hs, vga_vs;
    wire [3:0] vga_r, vga_g, vga_b;

    oscilloscope_top_arty35t #(
        .DEBOUNCE_LIMIT(20)
    ) dut (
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

    integer pass_cnt = 0;
    integer fail_cnt = 0;

    task check_case(input [8*48-1:0] name, input cond);
        begin
            if (cond) begin
                pass_cnt = pass_cnt + 1;
                $display("[PASS] %0s", name);
            end else begin
                fail_cnt = fail_cnt + 1;
                $display("[FAIL] %0s (trig_lvl=%0d locked=%0b rst_pix=%0b)",
                         name, dut.trigger_level, dut.mmcm_locked, dut.reset_pix);
            end
        end
    endtask

    task measure_ratio(input [1:0] sw_val, input integer n_xadc, output integer n_ticks);
        integer seen_x;
        begin
            @(negedge clk_100m);
            sw_timebase = sw_val;

            reset_n = 1'b0;
            repeat (5) @(posedge clk_100m);
            reset_n = 1'b1;
            repeat (10) @(posedge clk_100m);
            seen_x  = 0;
            n_ticks = 0;
            while (seen_x < n_xadc) begin
                @(posedge clk_100m);
                if (dut.xadc_valid)  seen_x  = seen_x + 1;
                if (dut.sample_tick) n_ticks = n_ticks + 1;
            end

            repeat (2) begin
                @(posedge clk_100m);
                if (dut.sample_tick) n_ticks = n_ticks + 1;
            end
        end
    endtask

    task press_up(input integer hold_cycles);
        begin
            @(negedge clk_100m); btn_trig_up = 1'b1;
            repeat (hold_cycles) @(posedge clk_100m);
            @(negedge clk_100m); btn_trig_up = 1'b0;
            repeat (30) @(posedge clk_100m);
        end
    endtask

    task press_down(input integer hold_cycles);
        begin
            @(negedge clk_100m); btn_trig_down = 1'b1;
            repeat (hold_cycles) @(posedge clk_100m);
            @(negedge clk_100m); btn_trig_down = 1'b0;
            repeat (30) @(posedge clk_100m);
        end
    endtask

    integer t1, t5, t20, t100;
    integer k;
    reg rst_pix_while_unlocked;
    reg [11:0] lvl_after_glitch, lvl_after_hold, lvl_max, lvl_min;

    initial begin
        $display("=== BAT DAU UNIT TESTBENCH: tb_timebase_debounce (7 CA) ===");

        #50;
        rst_pix_while_unlocked = dut.reset_pix;
        reset_n = 1'b1;
        wait (dut.mmcm_locked == 1'b1);
        repeat (6) @(posedge dut.pixel_clk);
        check_case("C07_MMCM_LOCKED_AND_PIX_RESET_RELEASE",
                   (rst_pix_while_unlocked === 1'b1) && (dut.mmcm_locked === 1'b1) && (dut.reset_pix === 1'b0));

        for (k = 0; k < 5; k = k + 1) begin
            @(negedge clk_100m); btn_trig_up = 1'b1;
            repeat (8) @(posedge clk_100m);
            @(negedge clk_100m); btn_trig_up = 1'b0;
            repeat (8) @(posedge clk_100m);
        end
        repeat (10) @(posedge clk_100m);
        lvl_after_glitch = dut.trigger_level;

        press_up(80);
        lvl_after_hold = dut.trigger_level;
        $display("[INFO] C05 Debounce: after_glitch=%0d(2048), after_hold80=%0d(2112)",
                 lvl_after_glitch, lvl_after_hold);
        check_case("C05_DEBOUNCE_GLITCH_REJECT_SINGLE_STEP",
                   (lvl_after_glitch == 12'd2048) && (lvl_after_hold == 12'd2112));

        for (k = 0; k < 35; k = k + 1) press_up(28);
        lvl_max = dut.trigger_level;
        for (k = 0; k < 70; k = k + 1) press_down(28);
        lvl_min = dut.trigger_level;
        $display("[INFO] C06 Trigger bounds: max=%0d, min=%0d", lvl_max, lvl_min);
        check_case("C06_TRIGGER_LEVEL_BOUNDS_SAFE",
                   (lvl_max <= 12'd3904) && (lvl_max >= 12'd3840) && (lvl_min >= 12'd192) && (lvl_min <= 12'd256));

        measure_ratio(2'b00, 100, t1);
        measure_ratio(2'b01, 100, t5);
        measure_ratio(2'b10, 100, t20);
        measure_ratio(2'b11, 200, t100);
        $display("[INFO] C01..C04 Timebase ticks: /1=%0d(100), /5=%0d(20), /20=%0d(5), /100=%0d(2)",
                 t1, t5, t20, t100);
        check_case("C01_TIMEBASE_DIV1_100_OF_100",  (t1   == 100));
        check_case("C02_TIMEBASE_DIV5_20_OF_100",   (t5   == 20));
        check_case("C03_TIMEBASE_DIV20_5_OF_100",   (t20  == 5));
        check_case("C04_TIMEBASE_DIV100_2_OF_200",  (t100 == 2));

        $display("=== TONG KET tb_timebase_debounce: pass=%0d, fail=%0d ===", pass_cnt, fail_cnt);
        if (fail_cnt == 0 && pass_cnt == 7)
            $display("TB_TIMEBASE_DEBOUNCE_PASS");
        else
            $display("TB_TIMEBASE_DEBOUNCE_FAIL");
        $finish;
    end

endmodule

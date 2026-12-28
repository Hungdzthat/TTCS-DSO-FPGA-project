`timescale 1ns / 1ps

module tb_trigger_fsm;

    reg         clk = 1'b0;
    reg         reset = 1'b1;
    reg  [11:0] sample_in = 12'd2048;
    reg         sample_valid = 1'b0;
    reg  [11:0] trigger_level = 12'd2048;
    reg         trigger_edge = 1'b0;
    reg  [1:0]  trigger_mode = 2'b00;

    wire        trigger_event;
    wire        acq_enable;
    wire        acq_freeze;
    wire        frame_ready;

    trigger_fsm dut (
        .clk           (clk),
        .reset         (reset),
        .sample_in     (sample_in),
        .sample_valid  (sample_valid),
        .trigger_level (trigger_level),
        .trigger_edge  (trigger_edge),
        .trigger_mode  (trigger_mode),
        .trigger_event (trigger_event),
        .acq_enable    (acq_enable),
        .acq_freeze    (acq_freeze),
        .frame_ready   (frame_ready)
    );

    always #5 clk = ~clk;

    integer pass_cnt = 0;
    integer fail_cnt = 0;
    integer total_trig_pulses  = 0;
    integer total_frame_pulses = 0;
    integer total_resets       = 0;

    always @(posedge clk) begin
        if (trigger_event) total_trig_pulses  = total_trig_pulses + 1;
        if (frame_ready)   total_frame_pulses = total_frame_pulses + 1;
    end

    task check_case(input [8*48-1:0] name, input cond);
        begin
            if (cond) begin
                pass_cnt = pass_cnt + 1;
                $display("[PASS] %0s", name);
            end else begin
                fail_cnt = fail_cnt + 1;
                $display("[FAIL] %0s (state=%0d armed=%0b acq_en=%0b frz=%0b)",
                         name, dut.state, dut.armed, acq_enable, acq_freeze);
            end
        end
    endtask

    task do_reset(input integer cycles);
        integer k;
        begin
            total_resets = total_resets + 1;
            @(negedge clk);
            reset        = 1'b1;
            sample_valid = 1'b0;
            for (k = 0; k < cycles; k = k + 1) @(posedge clk);
            @(negedge clk);
            reset = 1'b0;
            @(posedge clk);
            #1;
        end
    endtask

    task push_sample(input [11:0] val, output reg saw_trig, output reg saw_frame);
        begin
            @(negedge clk);
            sample_in    = val;
            sample_valid = 1'b1;
            @(posedge clk);
            #1;
            saw_trig  = trigger_event;
            saw_frame = frame_ready;
            @(negedge clk);
            sample_valid = 1'b0;
            @(posedge clk);
        end
    endtask

    integer i;
    reg st, sf;
    reg false_trig;
    integer post_seen;
    integer wait_cycs;
    reg hit_timeout;
    reg left_freeze;

    initial begin
        $display("=== BAT DAU UNIT TESTBENCH: tb_trigger_fsm (14 CA) ===");

        trigger_level = 12'd2048;
        trigger_edge  = 1'b0;
        trigger_mode  = 2'b00;
        do_reset(3);
        false_trig = 1'b0;
        for (i = 0; i < 512; i = i + 1) begin
            push_sample((i % 2 == 0) ? 12'd1000 : 12'd3000, st, sf);
            if (st || sf) false_trig = 1'b1;
        end
        check_case("T01_PRE_ACQ_512_NO_EARLY_TRIG", (!false_trig) && (dut.state == 3'b010));

        false_trig = 1'b0;
        for (i = 0; i < 40; i = i + 1) begin
            push_sample((i % 2 == 0) ? 12'd2038 : 12'd2058, st, sf);
            if (st) false_trig = 1'b1;
        end
        check_case("T02_HYSTERESIS_NOISE_REJECT", (!false_trig) && (dut.armed == 1'b0) && (dut.state == 3'b010));

        push_sample(12'd2032, st, sf);
        if (dut.armed !== 1'b1 || st) begin
            check_case("T03_RISING_EDGE_CAPTURE", 1'b0);
        end else begin
            push_sample(12'd2048, st, sf);
            post_seen = 0;
            for (i = 0; i < 512; i = i + 1) begin
                push_sample(12'd2200, st, sf);
                if (sf) post_seen = i + 1;
            end
            check_case("T03_RISING_EDGE_CAPTURE", (post_seen == 512) && (dut.state == 3'b100) && acq_freeze);
        end

        trigger_edge = 1'b1;
        do_reset(3);
        for (i = 0; i < 512; i = i + 1) push_sample(12'd2048, st, sf);
        push_sample(12'd2064, st, sf);
        if (dut.armed !== 1'b1) begin
            check_case("T04_FALLING_EDGE_CAPTURE", 1'b0);
        end else begin
            push_sample(12'd2048, st, sf);
            post_seen = 0;
            for (i = 0; i < 512; i = i + 1) begin
                push_sample(12'd1800, st, sf);
                if (sf) post_seen = i + 1;
            end
            check_case("T04_FALLING_EDGE_CAPTURE", (post_seen == 512) && (dut.state == 3'b100));
        end

        trigger_level = 12'd8;
        trigger_edge  = 1'b0;
        do_reset(3);
        for (i = 0; i < 512; i = i + 1) push_sample(12'd100, st, sf);
        push_sample(12'd0, st, sf);
        if (dut.arm_low_thresh !== 12'd0 || dut.armed !== 1'b1) begin
            check_case("T05_LOW_BOUND_CLAMP_NO_UNDERFLOW", 1'b0);
        end else begin
            push_sample(12'd8, st, sf);
            check_case("T05_LOW_BOUND_CLAMP_NO_UNDERFLOW", st && (dut.state == 3'b011));
        end

        trigger_level = 12'd4090;
        trigger_edge  = 1'b1;
        do_reset(3);
        for (i = 0; i < 512; i = i + 1) push_sample(12'd3000, st, sf);
        push_sample(12'd4095, st, sf);
        if (dut.arm_high_thresh !== 12'd4095 || dut.armed !== 1'b1) begin
            check_case("T06_HIGH_BOUND_CLAMP_NO_OVERFLOW", 1'b0);
        end else begin
            push_sample(12'd4090, st, sf);
            check_case("T06_HIGH_BOUND_CLAMP_NO_OVERFLOW", st && (dut.state == 3'b011));
        end

        trigger_level = 12'd2048;
        trigger_edge  = 1'b0;
        trigger_mode  = 2'b10;
        do_reset(3);
        for (i = 0; i < 512; i = i + 1) push_sample(12'd1000, st, sf);
        push_sample(12'd1000, st, sf);
        push_sample(12'd3000, st, sf);
        for (i = 0; i < 512; i = i + 1) push_sample(12'd3000, st, sf);

        repeat (1700000) @(posedge clk);
        check_case("T07_SINGLE_SHOT_STAYS_FROZEN", (dut.state == 3'b100) && acq_freeze && (!acq_enable));

        trigger_mode = 2'b00;
        do_reset(3);
        for (i = 0; i < 50; i = i + 1) push_sample(12'd2048, st, sf);
        @(negedge clk); trigger_mode = 2'b11;
        repeat (3) @(posedge clk);
        check_case("T08_STOP_MODE_TO_IDLE", (dut.state == 3'b000) && (!acq_enable));

        trigger_mode  = 2'b00;
        trigger_level = 12'd2048;
        trigger_edge  = 1'b0;

        do_reset(3);
        for (i = 0; i < 100; i = i + 1) push_sample(12'd1500, st, sf);
        do_reset(3);
        for (i = 0; i < 512; i = i + 1) push_sample(12'd1500, st, sf);
        push_sample(12'd1500, st, sf); push_sample(12'd2500, st, sf);
        post_seen = 0;
        for (i = 0; i < 512; i = i + 1) begin push_sample(12'd2500, st, sf); if (sf) post_seen = i + 1; end
        check_case("T09_RESET_RECOVERY_FROM_PRE_ACQ", (post_seen == 512));

        do_reset(3);
        for (i = 0; i < 512; i = i + 1) push_sample(12'd1500, st, sf);
        push_sample(12'd1500, st, sf);
        do_reset(3);
        for (i = 0; i < 512; i = i + 1) push_sample(12'd1500, st, sf);
        push_sample(12'd1500, st, sf); push_sample(12'd2500, st, sf);
        post_seen = 0;
        for (i = 0; i < 512; i = i + 1) begin push_sample(12'd2500, st, sf); if (sf) post_seen = i + 1; end
        check_case("T10_RESET_RECOVERY_FROM_WAIT_TRIG", (post_seen == 512));

        do_reset(3);
        for (i = 0; i < 512; i = i + 1) push_sample(12'd1500, st, sf);
        push_sample(12'd1500, st, sf); push_sample(12'd2500, st, sf);
        for (i = 0; i < 200; i = i + 1) push_sample(12'd2500, st, sf);
        do_reset(3);
        for (i = 0; i < 512; i = i + 1) push_sample(12'd1500, st, sf);
        push_sample(12'd1500, st, sf); push_sample(12'd2500, st, sf);
        post_seen = 0;
        for (i = 0; i < 512; i = i + 1) begin push_sample(12'd2500, st, sf); if (sf) post_seen = i + 1; end
        check_case("T11_RESET_RECOVERY_FROM_POST_ACQ", (post_seen == 512));

        do_reset(3);
        for (i = 0; i < 512; i = i + 1) push_sample(12'd1500, st, sf);
        push_sample(12'd1500, st, sf); push_sample(12'd2500, st, sf);
        for (i = 0; i < 512; i = i + 1) push_sample(12'd2500, st, sf);
        do_reset(3);
        check_case("T12_RESET_RECOVERY_FROM_FREEZE", (dut.state == 3'b001) && (!acq_freeze) && acq_enable);

        trigger_mode = 2'b00;
        do_reset(3);
        for (i = 0; i < 512; i = i + 1) push_sample(12'd0, st, sf);
        hit_timeout = 1'b0;
        wait_cycs   = 0;
        while (!hit_timeout && wait_cycs < 5000010) begin
            @(posedge clk);
            #1;
            wait_cycs = wait_cycs + 1;
            if (trigger_event) hit_timeout = 1'b1;
        end
        $display("[INFO] T13 Auto Timeout fired at cycle=%0d (expected ~5000001)", wait_cycs);
        check_case("T13_AUTO_TIMEOUT_50MS_DC_SIGNAL", hit_timeout && (wait_cycs >= 5000000) && (wait_cycs <= 5000005));

        for (i = 0; i < 512; i = i + 1) push_sample(12'd0, st, sf);
        left_freeze = 1'b0;
        wait_cycs   = 0;
        while (!left_freeze && wait_cycs < 1666680) begin
            @(posedge clk);
            #1;
            wait_cycs = wait_cycs + 1;
            if (dut.state == 3'b001) left_freeze = 1'b1;
        end
        $display("[INFO] T14 Auto Holdoff exited S_FREEZE at cycle=%0d (expected ~1666667)", wait_cycs);
        check_case("T14_AUTO_HOLDOFF_16_67MS_REFRESH", left_freeze && (wait_cycs >= 1666666) && (wait_cycs <= 1666670));

        $display("=== TONG KET tb_trigger_fsm: pass=%0d, fail=%0d, trig_pulses=%0d, frame_pulses=%0d, resets=%0d ===",
                 pass_cnt, fail_cnt, total_trig_pulses, total_frame_pulses, total_resets);
        if (fail_cnt == 0 && pass_cnt == 14)
            $display("TB_TRIGGER_FSM_PASS");
        else
            $display("TB_TRIGGER_FSM_FAIL");
        $finish;
    end

endmodule

`timescale 1ns / 1ps

module tb_bram_circular_buffer;

    reg         clk_wr = 1'b0;
    reg         reset_wr = 1'b1;
    reg         we_a = 1'b0;
    reg         trigger_event = 1'b0;
    reg         frame_ready = 1'b0;
    reg  [11:0] data_in = 12'd2048;

    reg         clk_rd = 1'b0;
    reg         reset_rd = 1'b1;
    reg         v_blank = 1'b0;
    reg  [9:0]  vga_x_offset = 10'd0;
    wire [11:0] sample_out;

    bram_circular_buffer dut (
        .clk_wr        (clk_wr),
        .reset_wr      (reset_wr),
        .we_a          (we_a),
        .trigger_event (trigger_event),
        .frame_ready   (frame_ready),
        .data_in       (data_in),
        .clk_rd        (clk_rd),
        .reset_rd      (reset_rd),
        .v_blank       (v_blank),
        .vga_x_offset  (vga_x_offset),
        .sample_out    (sample_out)
    );

    always #5.000  clk_wr = ~clk_wr;
    always #19.865 clk_rd = ~clk_rd;

    integer pass_cnt = 0;
    integer fail_cnt = 0;

    task check_case(input [8*48-1:0] name, input cond);
        begin
            if (cond) begin
                pass_cnt = pass_cnt + 1;
                $display("[PASS] %0s", name);
            end else begin
                fail_cnt = fail_cnt + 1;
                $display("[FAIL] %0s (wr_bank=%0b rd_bank=%0b rd_trig=%0d pend=%0b out=%0d)",
                         name, dut.wr_bank, dut.rd_bank, dut.rd_trig_ptr, dut.pending_swap, sample_out);
            end
        end
    endtask

    task read_at(input [9:0] xoff, output [11:0] val);
        begin
            @(negedge clk_rd);
            vga_x_offset = xoff;
            @(posedge clk_rd);
            #1;
            val = sample_out;
        end
    endtask

    integer i;
    reg [11:0] v0, v100, v150, v250, v400, v499;
    reg ok_b01, ok_b07;

    initial begin
        $display("=== BAT DAU UNIT TESTBENCH: tb_bram_circular_buffer (8 CA) ===");

        repeat (5) @(posedge clk_wr);
        repeat (3) @(posedge clk_rd);
        @(negedge clk_wr); reset_wr = 1'b0;
        @(negedge clk_rd); reset_rd = 1'b0;
        repeat (2) @(posedge clk_rd);

        ok_b01 = 1'b1;
        for (i = 0; i < 500; i = i + 50) begin
            read_at(i[9:0], v0);
            if (v0 !== 12'd2048) ok_b01 = 1'b0;
        end
        check_case("B01_INIT_MEMORY_2048_NO_XZ", ok_b01 && (dut.wr_bank == 1'b0) && (dut.rd_bank == 1'b1));

        for (i = 0; i < 1024; i = i + 1) begin
            @(negedge clk_wr);
            we_a          = 1'b1;
            data_in       = i[11:0] + 12'd100;
            trigger_event = (i == 400);
            @(posedge clk_wr);
        end
        @(negedge clk_wr);
        we_a          = 1'b0;
        trigger_event = 1'b0;
        @(posedge clk_wr);
        check_case("B02_WRITE_BANK0_LATCH_TRIG_400", (dut.wr_trig_ptr == 10'd400) && (dut.wr_bank == 1'b0));

        v_blank = 1'b0;
        @(negedge clk_wr); frame_ready = 1'b1;
        @(posedge clk_wr);
        @(negedge clk_wr); frame_ready = 1'b0;
        repeat (8) @(posedge clk_rd);
        check_case("B03_ZERO_TEARING_HOLD_DURING_ACTIVE",
                   (dut.wr_bank == 1'b1) && (dut.pending_swap == 1'b1) && (dut.rd_bank == 1'b1));

        @(negedge clk_rd); v_blank = 1'b1;
        repeat (2) @(posedge clk_rd);
        @(negedge clk_rd); v_blank = 1'b0;
        check_case("B04_CDC_SWAP_ON_VBLANK",
                   (dut.rd_bank == 1'b0) && (dut.rd_trig_ptr == 10'd400) && (dut.pending_swap == 1'b0));

        read_at(10'd0,   v0);
        read_at(10'd100, v100);
        read_at(10'd250, v250);
        read_at(10'd400, v400);
        read_at(10'd499, v499);
        $display("[INFO] B05 Bank0 readout: x0=%0d(250) x100=%0d(350) x250=%0d(500) x400=%0d(650) x499=%0d(749)",
                 v0, v100, v250, v400, v499);
        check_case("B05_CENTER_TRIGGER_ADDR_MAP",
                   (v0 == 12'd250) && (v100 == 12'd350) && (v250 == 12'd500) &&
                   (v400 == 12'd650) && (v499 == 12'd749));

        for (i = 0; i < 1024; i = i + 1) begin
            @(negedge clk_wr);
            we_a          = 1'b1;
            data_in       = i[11:0] + 12'd2000;
            trigger_event = (i == 100);
            @(posedge clk_wr);
        end
        @(negedge clk_wr);
        we_a = 1'b0; trigger_event = 1'b0; frame_ready = 1'b1;
        @(posedge clk_wr);
        @(negedge clk_wr); frame_ready = 1'b0;
        repeat (6) @(posedge clk_rd);
        @(negedge clk_rd); v_blank = 1'b1;
        repeat (2) @(posedge clk_rd);
        @(negedge clk_rd); v_blank = 1'b0;

        read_at(10'd0,   v0);
        read_at(10'd150, v150);
        read_at(10'd250, v250);
        $display("[INFO] B06 Wrap-around Bank1: x0=%0d(2874) x150=%0d(2000) x250=%0d(2100)", v0, v150, v250);
        check_case("B06_MODULO_1024_WRAP_AROUND",
                   (dut.rd_bank == 1'b1) && (v0 == 12'd2874) && (v150 == 12'd2000) && (v250 == 12'd2100));

        for (i = 0; i < 1024; i = i + 1) begin
            @(negedge clk_wr);
            we_a    = 1'b1;
            data_in = 12'hAAA;
            @(posedge clk_wr);
        end
        @(negedge clk_wr); we_a = 1'b0;
        read_at(10'd0,   v0);
        read_at(10'd150, v150);
        read_at(10'd250, v250);
        ok_b07 = (v0 == 12'd2874) && (v150 == 12'd2000) && (v250 == 12'd2100);
        check_case("B07_PING_PONG_ZERO_COLLISION", ok_b07);

        @(negedge clk_wr); reset_wr = 1'b1;
        @(negedge clk_rd); reset_rd = 1'b1;
        repeat (4) @(posedge clk_wr);
        repeat (3) @(posedge clk_rd);
        @(negedge clk_wr); reset_wr = 1'b0;
        @(negedge clk_rd); reset_rd = 1'b0;
        repeat (2) @(posedge clk_rd);
        check_case("B08_DUAL_DOMAIN_RESET_RECOVERY",
                   (dut.wr_bank == 1'b0) && (dut.rd_bank == 1'b1) &&
                   (dut.wr_ptr == 10'd0) && (dut.rd_trig_ptr == 10'd512) && (dut.pending_swap == 1'b0));

        $display("=== TONG KET tb_bram_circular_buffer: pass=%0d, fail=%0d ===", pass_cnt, fail_cnt);
        if (fail_cnt == 0 && pass_cnt == 8)
            $display("TB_BRAM_CIRCULAR_BUFFER_PASS");
        else
            $display("TB_BRAM_CIRCULAR_BUFFER_FAIL");
        $finish;
    end

endmodule

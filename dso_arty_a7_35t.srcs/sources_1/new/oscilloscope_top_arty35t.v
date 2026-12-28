`timescale 1ns / 1ps

module oscilloscope_top_arty35t #(
    parameter integer DEBOUNCE_LIMIT = 2_000_000
) (
    input  wire        clk_100m,
    input  wire        reset_n,

    input  wire        vauxp4,
    input  wire        vauxn4,

    input  wire [1:0]  sw_timebase,
    input  wire        sw_trigger_mode,
    input  wire        sw_trigger_edge,
    input  wire        btn_trig_up,
    input  wire        btn_trig_down,

    output wire        vga_hs,
    output wire        vga_vs,
    output wire [3:0]  vga_r,
    output wire [3:0]  vga_g,
    output wire [3:0]  vga_b
);

    wire clkfb_buf;
    wire clkfb_unbuf;
    wire clk_pix_unbuf;
    wire pixel_clk;
    wire mmcm_locked;

    MMCME2_BASE #(
        .BANDWIDTH("OPTIMIZED"),
        .CLKFBOUT_MULT_F(37.125),
        .CLKFBOUT_PHASE(0.0),
        .CLKIN1_PERIOD(10.0),
        .CLKOUT0_DIVIDE_F(29.500),
        .CLKOUT0_DUTY_CYCLE(0.5),
        .CLKOUT0_PHASE(0.0),
        .DIVCLK_DIVIDE(5),
        .REF_JITTER1(0.010),
        .STARTUP_WAIT("FALSE")
    ) u_mmcm_pixclk (
        .CLKOUT0(clk_pix_unbuf),
        .CLKOUT0B(), .CLKOUT1(), .CLKOUT1B(), .CLKOUT2(), .CLKOUT2B(),
        .CLKOUT3(), .CLKOUT3B(), .CLKOUT4(), .CLKOUT5(), .CLKOUT6(),
        .CLKFBOUT(clkfb_unbuf),
        .CLKFBOUTB(),
        .CLKFBIN(clkfb_buf),
        .LOCKED(mmcm_locked),
        .CLKIN1(clk_100m),
        .PWRDWN(1'b0),
        .RST(~reset_n)
    );

    BUFG u_bufg_clkfb (
        .I(clkfb_unbuf),
        .O(clkfb_buf)
    );

    BUFG u_bufg_pixclk (
        .I(clk_pix_unbuf),
        .O(pixel_clk)
    );

    (* ASYNC_REG = "TRUE" *) reg rst_sync_100m_1 = 1'b1;
    (* ASYNC_REG = "TRUE" *) reg rst_sync_100m_2 = 1'b1;
    always @(posedge clk_100m) begin
        rst_sync_100m_1 <= ~reset_n;
        rst_sync_100m_2 <= rst_sync_100m_1;
    end
    wire reset_100m = rst_sync_100m_2;

    (* ASYNC_REG = "TRUE" *) reg rst_sync_pix_1 = 1'b1;
    (* ASYNC_REG = "TRUE" *) reg rst_sync_pix_2 = 1'b1;
    always @(posedge pixel_clk) begin
        rst_sync_pix_1 <= (~reset_n) | (~mmcm_locked);
        rst_sync_pix_2 <= rst_sync_pix_1;
    end
    wire reset_pix = rst_sync_pix_2;

    (* ASYNC_REG = "TRUE" *) reg [1:0] sw_tb_s1   = 2'd0, sw_tb_s2   = 2'd0;
    (* ASYNC_REG = "TRUE" *) reg       sw_mode_s1 = 1'b0, sw_mode_s2 = 1'b0;
    (* ASYNC_REG = "TRUE" *) reg       sw_edge_s1 = 1'b0, sw_edge_s2 = 1'b0;
    (* ASYNC_REG = "TRUE" *) reg       btn_up_s1  = 1'b0, btn_up_s2  = 1'b0;
    (* ASYNC_REG = "TRUE" *) reg       btn_dn_s1  = 1'b0, btn_dn_s2  = 1'b0;

    always @(posedge clk_100m) begin
        sw_tb_s1   <= sw_timebase;     sw_tb_s2   <= sw_tb_s1;
        sw_mode_s1 <= sw_trigger_mode; sw_mode_s2 <= sw_mode_s1;
        sw_edge_s1 <= sw_trigger_edge; sw_edge_s2 <= sw_edge_s1;
        btn_up_s1  <= btn_trig_up;     btn_up_s2  <= btn_up_s1;
        btn_dn_s1  <= btn_trig_down;   btn_dn_s2  <= btn_dn_s1;
    end

    reg [21:0] cnt_up = 22'd0, cnt_dn = 22'd0;
    reg        up_clean = 1'b0, dn_clean = 1'b0;
    reg        up_prev  = 1'b0, dn_prev  = 1'b0;

    always @(posedge clk_100m) begin
        if (reset_100m) begin
            cnt_up   <= 22'd0; cnt_dn   <= 22'd0;
            up_clean <= 1'b0;  dn_clean <= 1'b0;
            up_prev  <= 1'b0;  dn_prev  <= 1'b0;
        end else begin

            if (btn_up_s2 == up_clean) begin
                cnt_up <= 22'd0;
            end else if (cnt_up >= DEBOUNCE_LIMIT - 1) begin
                up_clean <= btn_up_s2;
                cnt_up   <= 22'd0;
            end else begin
                cnt_up <= cnt_up + 22'd1;
            end

            if (btn_dn_s2 == dn_clean) begin
                cnt_dn <= 22'd0;
            end else if (cnt_dn >= DEBOUNCE_LIMIT - 1) begin
                dn_clean <= btn_dn_s2;
                cnt_dn   <= 22'd0;
            end else begin
                cnt_dn <= cnt_dn + 22'd1;
            end

            up_prev <= up_clean;
            dn_prev <= dn_clean;
        end
    end

    wire btn_up_pulse = up_clean & (~up_prev);
    wire btn_dn_pulse = dn_clean & (~dn_prev);

    reg [11:0] trigger_level = 12'd2048;
    always @(posedge clk_100m) begin
        if (reset_100m) begin
            trigger_level <= 12'd2048;
        end else begin
            if (btn_up_pulse && trigger_level <= 12'd3840)
                trigger_level <= trigger_level + 12'd64;
            else if (btn_dn_pulse && trigger_level >= 12'd256)
                trigger_level <= trigger_level - 12'd64;
        end
    end

    (* ASYNC_REG = "TRUE" *) reg [11:0] trig_lvl_pix_1 = 12'd2048;
    (* ASYNC_REG = "TRUE" *) reg [11:0] trig_lvl_pix_2 = 12'd2048;
    always @(posedge pixel_clk) begin
        trig_lvl_pix_1 <= trigger_level;
        trig_lvl_pix_2 <= trig_lvl_pix_1;
    end

    wire [11:0] adc_raw;
    wire        xadc_valid;

    xadc_interface_arty35t #(
        .SIM_MONITOR_FILE("design.txt")
    ) u_xadc (
        .clk_100m     (clk_100m),
        .reset        (reset_100m),
        .vauxp4       (vauxp4),
        .vauxn4       (vauxn4),
        .adc_raw_data (adc_raw),
        .sample_valid (xadc_valid)
    );

    reg [15:0] tb_div_cnt  = 16'd0;
    reg        sample_tick = 1'b0;

    always @(posedge clk_100m) begin
        if (reset_100m) begin
            tb_div_cnt  <= 16'd0;
            sample_tick <= 1'b0;
        end else begin
            sample_tick <= 1'b0;
            if (xadc_valid) begin
                case (sw_tb_s2)
                    2'd0: begin tb_div_cnt <= 16'd0; sample_tick <= 1'b1; end
                    2'd1: if (tb_div_cnt >= 16'd4)   begin tb_div_cnt <= 16'd0; sample_tick <= 1'b1; end else tb_div_cnt <= tb_div_cnt + 16'd1;
                    2'd2: if (tb_div_cnt >= 16'd19)  begin tb_div_cnt <= 16'd0; sample_tick <= 1'b1; end else tb_div_cnt <= tb_div_cnt + 16'd1;
                    2'd3: if (tb_div_cnt >= 16'd99)  begin tb_div_cnt <= 16'd0; sample_tick <= 1'b1; end else tb_div_cnt <= tb_div_cnt + 16'd1;
                endcase
            end
        end
    end

    wire [1:0] trigger_mode_mapped = sw_mode_s2 ? 2'b10 : 2'b00;
    wire trigger_event;
    wire acq_enable;
    wire acq_freeze;
    wire frame_ready;

    trigger_fsm u_trigger (
        .clk           (clk_100m),
        .reset         (reset_100m),
        .sample_in     (adc_raw),
        .sample_valid  (sample_tick),
        .trigger_level (trigger_level),
        .trigger_edge  (sw_edge_s2),
        .trigger_mode  (trigger_mode_mapped),
        .trigger_event (trigger_event),
        .acq_enable    (acq_enable),
        .acq_freeze    (acq_freeze),
        .frame_ready   (frame_ready)
    );

    wire [9:0]  vga_x_offset;
    wire [11:0] sample_to_vga;
    wire        v_blank;

    bram_circular_buffer u_bram (
        .clk_wr        (clk_100m),
        .reset_wr      (reset_100m),
        .we_a          (acq_enable && sample_tick),
        .trigger_event (trigger_event),
        .frame_ready   (frame_ready),
        .data_in       (adc_raw),
        .clk_rd        (pixel_clk),
        .reset_rd      (reset_pix),
        .v_blank       (v_blank),
        .vga_x_offset  (vga_x_offset),
        .sample_out    (sample_to_vga)
    );

    vga_controller u_vga (
        .pixel_clk     (pixel_clk),
        .reset         (reset_pix),
        .sample_data   (sample_to_vga),
        .trigger_level (trig_lvl_pix_2),
        .vga_x_offset  (vga_x_offset),
        .v_blank       (v_blank),
        .hsync         (vga_hs),
        .vsync         (vga_vs),
        .vga_r         (vga_r),
        .vga_g         (vga_g),
        .vga_b         (vga_b)
    );

endmodule

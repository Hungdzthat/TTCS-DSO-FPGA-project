`timescale 1ns / 1ps

module vga_controller (
    input  wire        pixel_clk,
    input  wire        reset,
    input  wire [11:0] sample_data,
    input  wire [11:0] trigger_level,
    output wire [9:0]  vga_x_offset,
    output wire        v_blank,
    output reg         hsync,
    output reg         vsync,
    output reg  [3:0]  vga_r,
    output reg  [3:0]  vga_g,
    output reg  [3:0]  vga_b
);

    localparam [9:0] H_ACTIVE = 10'd640;
    localparam [9:0] H_FRONT  = 10'd16;
    localparam [9:0] H_SYNC   = 10'd96;
    localparam [9:0] H_TOTAL  = 10'd800;

    localparam [9:0] V_ACTIVE = 10'd480;
    localparam [9:0] V_FRONT  = 10'd10;
    localparam [9:0] V_SYNC   = 10'd2;
    localparam [9:0] V_TOTAL  = 10'd525;

    localparam [9:0] GRID_X_START = 10'd70;
    localparam [9:0] GRID_X_END   = 10'd570;
    localparam [9:0] GRID_Y_START = 10'd40;
    localparam [9:0] GRID_Y_END   = 10'd440;

    reg [9:0] h_count     = 10'd0;
    reg [9:0] v_count     = 10'd0;
    reg [9:0] prev_y_plot = 10'd240;

    always @(posedge pixel_clk) begin
        if (reset) begin
            h_count <= 10'd0;
            v_count <= 10'd0;
        end else begin
            if (h_count == H_TOTAL - 10'd1) begin
                h_count <= 10'd0;
                if (v_count == V_TOTAL - 10'd1)
                    v_count <= 10'd0;
                else
                    v_count <= v_count + 10'd1;
            end else begin
                h_count <= h_count + 10'd1;
            end
        end
    end

    assign v_blank = (v_count >= V_ACTIVE);

    always @(posedge pixel_clk) begin
        hsync <= ~((h_count >= (H_ACTIVE + H_FRONT)) && (h_count < (H_ACTIVE + H_FRONT + H_SYNC)));
        vsync <= ~((v_count >= (V_ACTIVE + V_FRONT)) && (v_count < (V_ACTIVE + V_FRONT + V_SYNC)));
    end

    assign vga_x_offset = (h_count >= (GRID_X_START - 10'd1) && h_count < (GRID_X_END - 10'd1)) ?
                          (h_count - (GRID_X_START - 10'd1)) : 10'd0;

    wire signed [12:0] sample_signed = $signed({1'b0, sample_data}) - 13'sd2048;
    wire signed [9:0]  y_offset      = sample_signed >>> 4;
    wire signed [10:0] curr_y_signed = 11'sd240 - y_offset;
    wire [9:0]         curr_y_plot   = (curr_y_signed < 11'sd40)  ? 10'd40  :
                                       (curr_y_signed > 11'sd440) ? 10'd440 : curr_y_signed[9:0];

    wire signed [12:0] trig_signed   = $signed({1'b0, trigger_level}) - 13'sd2048;
    wire signed [9:0]  trig_offset   = trig_signed >>> 4;
    wire signed [10:0] trig_y_signed = 11'sd240 - trig_offset;
    wire [9:0]         trig_y_plot   = (trig_y_signed < 11'sd40)  ? 10'd40  :
                                       (trig_y_signed > 11'sd440) ? 10'd440 : trig_y_signed[9:0];

    always @(posedge pixel_clk) begin
        if (reset) begin
            prev_y_plot <= 10'd240;
        end else if (h_count >= GRID_X_START && h_count < GRID_X_END) begin
            prev_y_plot <= curr_y_plot;
        end else begin
            prev_y_plot <= 10'd240;
        end
    end

    wire [9:0] prev_y_valid = (h_count == GRID_X_START) ? curr_y_plot : prev_y_plot;
    wire [9:0] y_min        = (curr_y_plot < prev_y_valid) ? curr_y_plot : prev_y_valid;
    wire [9:0] y_max        = (curr_y_plot > prev_y_valid) ? curr_y_plot : prev_y_valid;

    wire in_active_area = (h_count < H_ACTIVE) && (v_count < V_ACTIVE);
    wire in_grid_box    = (h_count >= GRID_X_START && h_count <= GRID_X_END) &&
                          (v_count >= GRID_Y_START && v_count <= GRID_Y_END);
    wire in_wave_area   = (h_count >= GRID_X_START && h_count < GRID_X_END) &&
                          (v_count >= GRID_Y_START && v_count <= GRID_Y_END);

    wire is_grid_line = in_grid_box && (
        ((h_count - GRID_X_START) % 50 == 0) ||
        ((v_count - GRID_Y_START) % 50 == 0)
    );
    wire is_center_axis = in_grid_box && ((h_count == 10'd320) || (v_count == 10'd240));

    wire is_trig_line   = in_wave_area && (v_count == trig_y_plot) && (h_count[2] == 1'b0);

    wire is_wave_pixel  = in_wave_area && (v_count >= y_min && v_count <= y_max);

    always @(posedge pixel_clk) begin
        if (!in_active_area) begin
            vga_r <= 4'h0;
            vga_g <= 4'h0;
            vga_b <= 4'h0;
        end else if (is_wave_pixel) begin

            vga_r <= 4'hF;
            vga_g <= 4'hE;
            vga_b <= 4'h1;
        end else if (is_trig_line) begin

            vga_r <= 4'hE;
            vga_g <= 4'h3;
            vga_b <= 4'h2;
        end else if (is_center_axis) begin

            vga_r <= 4'h2;
            vga_g <= 4'h6;
            vga_b <= 4'h7;
        end else if (is_grid_line) begin

            vga_r <= 4'h2;
            vga_g <= 4'h3;
            vga_b <= 4'h4;
        end else if (in_grid_box) begin

            vga_r <= 4'h0;
            vga_g <= 4'h0;
            vga_b <= 4'h1;
        end else begin

            vga_r <= 4'h1;
            vga_g <= 4'h1;
            vga_b <= 4'h2;
        end
    end

endmodule

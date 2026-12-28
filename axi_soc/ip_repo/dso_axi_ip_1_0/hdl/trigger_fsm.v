`timescale 1ns / 1ps

module trigger_fsm (
    input  wire        clk,
    input  wire        reset,
    input  wire [11:0] sample_in,
    input  wire        sample_valid,
    input  wire [11:0] trigger_level,
    input  wire        trigger_edge,
    input  wire [1:0]  trigger_mode,
    output reg         trigger_event,
    output reg         acq_enable,
    output reg         acq_freeze,
    output reg         frame_ready
);

    localparam [11:0] HYST = 12'd16;

    localparam [2:0] S_IDLE      = 3'b000;
    localparam [2:0] S_PRE_ACQ   = 3'b001;
    localparam [2:0] S_WAIT_TRIG = 3'b010;
    localparam [2:0] S_POST_ACQ  = 3'b011;
    localparam [2:0] S_FREEZE    = 3'b100;

    wire [11:0] arm_low_thresh  = (trigger_level > HYST) ? (trigger_level - HYST) : 12'd0;
    wire [11:0] arm_high_thresh = (trigger_level < (12'd4095 - HYST)) ? (trigger_level + HYST) : 12'd4095;

    reg [2:0]  state;
    reg [9:0]  pre_count;
    reg [9:0]  post_count;
    reg [22:0] timeout_counter;
    reg        armed;

    always @(posedge clk) begin
        if (reset) begin
            state           <= S_IDLE;
            pre_count       <= 10'd0;
            post_count      <= 10'd0;
            timeout_counter <= 23'd0;
            armed           <= 1'b0;
            trigger_event   <= 1'b0;
            acq_enable      <= 1'b0;
            acq_freeze      <= 1'b0;
            frame_ready     <= 1'b0;
        end else begin
            trigger_event <= 1'b0;
            frame_ready   <= 1'b0;

            case (state)
                S_IDLE: begin
                    acq_freeze      <= 1'b0;
                    timeout_counter <= 23'd0;
                    if (trigger_mode != 2'b11) begin
                        state      <= S_PRE_ACQ;
                        pre_count  <= 10'd0;
                        acq_enable <= 1'b1;
                    end else begin
                        acq_enable <= 1'b0;
                    end
                end

                S_PRE_ACQ: begin
                    if (trigger_mode == 2'b11) begin
                        state      <= S_IDLE;
                        acq_enable <= 1'b0;
                    end else begin
                        acq_enable <= 1'b1;
                        if (sample_valid) begin
                            if (pre_count >= 10'd511) begin
                                state           <= S_WAIT_TRIG;
                                armed           <= 1'b0;
                                timeout_counter <= 23'd0;
                            end else begin
                                pre_count <= pre_count + 1'b1;
                            end
                        end
                    end
                end

                S_WAIT_TRIG: begin
                    if (trigger_mode == 2'b11) begin
                        state      <= S_IDLE;
                        acq_enable <= 1'b0;
                    end else begin
                        acq_enable      <= 1'b1;
                        timeout_counter <= timeout_counter + 1'b1;

                        if (sample_valid) begin

                            if (!trigger_edge) begin
                                if (sample_in <= arm_low_thresh)
                                    armed <= 1'b1;
                            end else begin
                                if (sample_in >= arm_high_thresh)
                                    armed <= 1'b1;
                            end

                            if (armed && ((!trigger_edge && (sample_in >= trigger_level)) ||
                                          ( trigger_edge && (sample_in <= trigger_level)))) begin
                                trigger_event   <= 1'b1;
                                post_count      <= 10'd0;
                                timeout_counter <= 23'd0;
                                state           <= S_POST_ACQ;
                            end
                        end

                        if (trigger_mode == 2'b00 && timeout_counter >= 23'd5_000_000) begin
                            trigger_event   <= 1'b1;
                            post_count      <= 10'd0;
                            timeout_counter <= 23'd0;
                            state           <= S_POST_ACQ;
                        end
                    end
                end

                S_POST_ACQ: begin
                    acq_enable <= 1'b1;
                    if (sample_valid) begin
                        if (post_count >= 10'd511) begin
                            state           <= S_FREEZE;
                            acq_freeze      <= 1'b1;
                            acq_enable      <= 1'b0;
                            frame_ready     <= 1'b1;
                            timeout_counter <= 23'd0;
                        end else begin
                            post_count <= post_count + 1'b1;
                        end
                    end
                end

                S_FREEZE: begin
                    acq_enable <= 1'b0;
                    acq_freeze <= 1'b1;
                    if (trigger_mode == 2'b10 || trigger_mode == 2'b11) begin

                        state <= S_FREEZE;
                    end else begin
                        if (timeout_counter >= 23'd1_666_666) begin
                            state           <= S_PRE_ACQ;
                            pre_count       <= 10'd0;
                            acq_freeze      <= 1'b0;
                            timeout_counter <= 23'd0;
                        end else begin
                            timeout_counter <= timeout_counter + 1'b1;
                        end
                    end
                end

                default: state <= S_IDLE;
            endcase
        end
    end

endmodule

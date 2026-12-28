`timescale 1ns / 1ps

module xadc_interface_arty35t #(
    parameter SIM_MONITOR_FILE = "design.txt"
) (
    input  wire        clk_100m,
    input  wire        reset,
    input  wire        vauxp4,
    input  wire        vauxn4,
    output reg  [11:0] adc_raw_data,
    output reg         sample_valid
);

    wire [15:0] do_out;
    wire        drdy_out;
    wire        eoc_out;
    wire        eos_out;
    reg         drp_busy;
    wire        den_pulse;

    assign den_pulse = eoc_out & (~drp_busy);

    always @(posedge clk_100m) begin
        if (reset) begin
            drp_busy     <= 1'b0;
            adc_raw_data <= 12'd2048;
            sample_valid <= 1'b0;
        end else begin
            sample_valid <= 1'b0;

            if (den_pulse) begin
                drp_busy <= 1'b1;
            end else if (drdy_out) begin
                drp_busy     <= 1'b0;
                adc_raw_data <= do_out[15:4];
                sample_valid <= 1'b1;
            end
        end
    end

    XADC #(
        .INIT_40(16'h0014),
        .INIT_41(16'h31AF),
        .INIT_42(16'h0400),
        .INIT_48(16'h0000),
        .INIT_49(16'h0000),
        .INIT_4A(16'h0000),
        .INIT_4B(16'h0000),
        .INIT_4C(16'h0000),
        .INIT_4D(16'h0000),
        .INIT_4E(16'h0000),
        .INIT_4F(16'h0000),
        .INIT_50(16'hB5ED),
        .INIT_51(16'h57E4),
        .INIT_52(16'hA147),
        .INIT_53(16'hCA33),
        .INIT_54(16'hA93A),
        .INIT_55(16'h52C6),
        .INIT_56(16'h9555),
        .INIT_57(16'hAE4E),
        .INIT_58(16'h5999),
        .INIT_5C(16'h5111),
        .SIM_DEVICE("7SERIES"),
        .SIM_MONITOR_FILE(SIM_MONITOR_FILE)
    ) u_xadc_inst (
        .CONVST      (1'b0),
        .CONVSTCLK   (1'b0),
        .DADDR       (7'h14),
        .DCLK        (clk_100m),
        .DEN         (den_pulse),
        .DI          (16'h0000),
        .DWE         (1'b0),
        .RESET       (reset),
        .VAUXN       ({11'b0, vauxn4, 4'b0}),
        .VAUXP       ({11'b0, vauxp4, 4'b0}),
        .ALM         (),
        .BUSY        (),
        .CHANNEL     (),
        .DO          (do_out),
        .DRDY        (drdy_out),
        .EOC         (eoc_out),
        .EOS         (eos_out),
        .JTAGBUSY    (),
        .JTAGLOCKED  (),
        .JTAGMODIFIED(),
        .MUXADDR     (),
        .OT          (),
        .VN          (1'b0),
        .VP          (1'b0)
    );

endmodule

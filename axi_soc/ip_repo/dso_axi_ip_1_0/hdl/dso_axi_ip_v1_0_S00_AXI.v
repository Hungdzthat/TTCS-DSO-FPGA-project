`timescale 1ns / 1ps

module dso_axi_ip_v1_0_S00_AXI #(
    parameter integer C_S_AXI_DATA_WIDTH = 32,
    parameter integer C_S_AXI_ADDR_WIDTH = 5,
    parameter         SIM_MONITOR_FILE   = "design.txt"
) (

    input  wire        vauxp4,
    input  wire        vauxn4,

    input  wire                                S_AXI_ACLK,
    input  wire                                S_AXI_ARESETN,
    input  wire [C_S_AXI_ADDR_WIDTH-1:0]       S_AXI_AWADDR,
    input  wire [2:0]                          S_AXI_AWPROT,
    input  wire                                S_AXI_AWVALID,
    output wire                                S_AXI_AWREADY,
    input  wire [C_S_AXI_DATA_WIDTH-1:0]       S_AXI_WDATA,
    input  wire [(C_S_AXI_DATA_WIDTH/8)-1:0]   S_AXI_WSTRB,
    input  wire                                S_AXI_WVALID,
    output wire                                S_AXI_WREADY,
    output wire [1:0]                          S_AXI_BRESP,
    output wire                                S_AXI_BVALID,
    input  wire                                S_AXI_BREADY,
    input  wire [C_S_AXI_ADDR_WIDTH-1:0]       S_AXI_ARADDR,
    input  wire [2:0]                          S_AXI_ARPROT,
    input  wire                                S_AXI_ARVALID,
    output wire                                S_AXI_ARREADY,
    output wire [C_S_AXI_DATA_WIDTH-1:0]       S_AXI_RDATA,
    output wire [1:0]                          S_AXI_RRESP,
    output wire                                S_AXI_RVALID,
    input  wire                                S_AXI_RREADY
);

    localparam integer ADDR_LSB          = (C_S_AXI_DATA_WIDTH / 32) + 1;
    localparam integer OPT_MEM_ADDR_BITS = 2;
    localparam [31:0]  IP_MAGIC_ID       = 32'h44534F31;

    reg [C_S_AXI_ADDR_WIDTH-1:0] axi_awaddr;
    reg                          axi_awready;
    reg                          axi_wready;
    reg [1:0]                    axi_bresp;
    reg                          axi_bvalid;
    reg [C_S_AXI_ADDR_WIDTH-1:0] axi_araddr;
    reg                          axi_arready;
    reg [C_S_AXI_DATA_WIDTH-1:0] axi_rdata;
    reg [1:0]                    axi_rresp;
    reg                          axi_rvalid;
    reg                          aw_en;

    reg [31:0] slv_reg_ctrl;
    reg [31:0] slv_reg_trig_lvl;
    reg [31:0] slv_reg_rd_idx;
    reg [31:0] slv_reg_scratch;

    reg        rearm_pulse;
    wire       slv_reg_wren;
    wire       slv_reg_rden;
    reg [31:0] reg_data_out;
    integer    byte_index;

    assign S_AXI_AWREADY = axi_awready;
    assign S_AXI_WREADY  = axi_wready;
    assign S_AXI_BRESP   = axi_bresp;
    assign S_AXI_BVALID  = axi_bvalid;
    assign S_AXI_ARREADY = axi_arready;
    assign S_AXI_RDATA   = axi_rdata;
    assign S_AXI_RRESP   = axi_rresp;
    assign S_AXI_RVALID  = axi_rvalid;

    always @(posedge S_AXI_ACLK) begin
        if (S_AXI_ARESETN == 1'b0) begin
            axi_awready <= 1'b0;
            aw_en       <= 1'b1;
            axi_awaddr  <= {C_S_AXI_ADDR_WIDTH{1'b0}};
        end else begin
            if (~axi_awready && S_AXI_AWVALID && S_AXI_WVALID && aw_en) begin
                axi_awready <= 1'b1;
                aw_en       <= 1'b0;
                axi_awaddr  <= S_AXI_AWADDR;
            end else if (S_AXI_BREADY && axi_bvalid) begin
                aw_en       <= 1'b1;
                axi_awready <= 1'b0;
            end else begin
                axi_awready <= 1'b0;
            end
        end
    end

    always @(posedge S_AXI_ACLK) begin
        if (S_AXI_ARESETN == 1'b0) begin
            axi_wready <= 1'b0;
        end else begin
            if (~axi_wready && S_AXI_WVALID && S_AXI_AWVALID && aw_en)
                axi_wready <= 1'b1;
            else
                axi_wready <= 1'b0;
        end
    end

    assign slv_reg_wren = axi_wready && S_AXI_WVALID && axi_awready && S_AXI_AWVALID;
    assign slv_reg_rden = axi_arready && S_AXI_ARVALID && ~axi_rvalid;

    always @(posedge S_AXI_ACLK) begin
        if (S_AXI_ARESETN == 1'b0) begin
            slv_reg_ctrl     <= 32'h0000_0000;
            slv_reg_trig_lvl <= 32'h0000_0800;
            slv_reg_rd_idx   <= 32'h0000_0000;
            slv_reg_scratch  <= 32'h0000_0000;
            rearm_pulse      <= 1'b0;
        end else begin
            rearm_pulse <= 1'b0;

            if (slv_reg_wren) begin
                case (axi_awaddr[ADDR_LSB+OPT_MEM_ADDR_BITS : ADDR_LSB])
                    3'h0: begin
                        for (byte_index = 0; byte_index <= 3; byte_index = byte_index + 1) begin
                            if (S_AXI_WSTRB[byte_index] == 1'b1)
                                slv_reg_ctrl[(byte_index*8) +: 8] <= S_AXI_WDATA[(byte_index*8) +: 8];
                        end
                        if (S_AXI_WSTRB[0] && S_AXI_WDATA[6]) begin
                            rearm_pulse <= 1'b1;
                        end
                        slv_reg_ctrl[6] <= 1'b0;
                    end
                    3'h1: begin
                        for (byte_index = 0; byte_index <= 1; byte_index = byte_index + 1) begin
                            if (S_AXI_WSTRB[byte_index] == 1'b1)
                                slv_reg_trig_lvl[(byte_index*8) +: 8] <= S_AXI_WDATA[(byte_index*8) +: 8];
                        end
                        slv_reg_trig_lvl[31:12] <= 20'd0;
                    end
                    3'h2: begin
                        for (byte_index = 0; byte_index <= 1; byte_index = byte_index + 1) begin
                            if (S_AXI_WSTRB[byte_index] == 1'b1)
                                slv_reg_rd_idx[(byte_index*8) +: 8] <= S_AXI_WDATA[(byte_index*8) +: 8];
                        end
                        slv_reg_rd_idx[31:11] <= 21'd0;
                    end
                    3'h6: begin
                        for (byte_index = 0; byte_index <= 3; byte_index = byte_index + 1) begin
                            if (S_AXI_WSTRB[byte_index] == 1'b1)
                                slv_reg_scratch[(byte_index*8) +: 8] <= S_AXI_WDATA[(byte_index*8) +: 8];
                        end
                    end
                    default: begin

                    end
                endcase
            end else if (slv_reg_rden && (axi_araddr[ADDR_LSB+OPT_MEM_ADDR_BITS : ADDR_LSB] == 3'h4) && slv_reg_rd_idx[10]) begin

                slv_reg_rd_idx[9:0] <= slv_reg_rd_idx[9:0] + 10'd1;
            end
        end
    end

    always @(posedge S_AXI_ACLK) begin
        if (S_AXI_ARESETN == 1'b0) begin
            axi_bvalid <= 1'b0;
            axi_bresp  <= 2'b00;
        end else begin
            if (axi_awready && S_AXI_AWVALID && ~axi_bvalid && axi_wready && S_AXI_WVALID) begin
                axi_bvalid <= 1'b1;
                axi_bresp  <= 2'b00;
            end else if (S_AXI_BREADY && axi_bvalid) begin
                axi_bvalid <= 1'b0;
            end
        end
    end

    always @(posedge S_AXI_ACLK) begin
        if (S_AXI_ARESETN == 1'b0) begin
            axi_arready <= 1'b0;
            axi_araddr  <= {C_S_AXI_ADDR_WIDTH{1'b0}};
        end else begin
            if (~axi_arready && S_AXI_ARVALID) begin
                axi_arready <= 1'b1;
                axi_araddr  <= S_AXI_ARADDR;
            end else begin
                axi_arready <= 1'b0;
            end
        end
    end

    always @(posedge S_AXI_ACLK) begin
        if (S_AXI_ARESETN == 1'b0) begin
            axi_rvalid <= 1'b0;
            axi_rresp  <= 2'b00;
            axi_rdata  <= {C_S_AXI_DATA_WIDTH{1'b0}};
        end else begin
            if (slv_reg_rden) begin
                axi_rvalid <= 1'b1;
                axi_rresp  <= 2'b00;
                axi_rdata  <= reg_data_out;
            end else if (axi_rvalid && S_AXI_RREADY) begin
                axi_rvalid <= 1'b0;
            end
        end
    end

    wire        core_reset   = (~S_AXI_ARESETN) | slv_reg_ctrl[5];
    wire        fsm_reset    = core_reset | rearm_pulse;
    wire [1:0]  cfg_timebase = slv_reg_ctrl[1:0];
    wire [1:0]  cfg_mode     = slv_reg_ctrl[3:2];
    wire        cfg_edge     = slv_reg_ctrl[4];
    wire        cfg_lock     = slv_reg_ctrl[7];
    wire [11:0] cfg_trig_lvl = slv_reg_trig_lvl[11:0];

    wire [11:0] adc_raw;
    wire        xadc_valid;

    xadc_interface_arty35t #(
        .SIM_MONITOR_FILE(SIM_MONITOR_FILE)
    ) u_xadc (
        .clk_100m     (S_AXI_ACLK),
        .reset        (core_reset),
        .vauxp4       (vauxp4),
        .vauxn4       (vauxn4),
        .adc_raw_data (adc_raw),
        .sample_valid (xadc_valid)
    );

    reg [15:0] tb_div_cnt  = 16'd0;
    reg        sample_tick = 1'b0;

    always @(posedge S_AXI_ACLK) begin
        if (fsm_reset) begin
            tb_div_cnt  <= 16'd0;
            sample_tick <= 1'b0;
        end else begin
            sample_tick <= 1'b0;
            if (xadc_valid) begin
                case (cfg_timebase)
                    2'd0: begin tb_div_cnt <= 16'd0; sample_tick <= 1'b1; end
                    2'd1: if (tb_div_cnt >= 16'd4)  begin tb_div_cnt <= 16'd0; sample_tick <= 1'b1; end else tb_div_cnt <= tb_div_cnt + 16'd1;
                    2'd2: if (tb_div_cnt >= 16'd19) begin tb_div_cnt <= 16'd0; sample_tick <= 1'b1; end else tb_div_cnt <= tb_div_cnt + 16'd1;
                    2'd3: if (tb_div_cnt >= 16'd99) begin tb_div_cnt <= 16'd0; sample_tick <= 1'b1; end else tb_div_cnt <= tb_div_cnt + 16'd1;
                endcase
            end
        end
    end

    wire trigger_event;
    wire acq_enable;
    wire acq_freeze;
    wire frame_ready;

    trigger_fsm u_trigger (
        .clk           (S_AXI_ACLK),
        .reset         (fsm_reset),
        .sample_in     (adc_raw),
        .sample_valid  (sample_tick),
        .trigger_level (cfg_trig_lvl),
        .trigger_edge  (cfg_edge),
        .trigger_mode  (cfg_mode),
        .trigger_event (trigger_event),
        .acq_enable    (acq_enable),
        .acq_freeze    (acq_freeze),
        .frame_ready   (frame_ready)
    );

    reg trig_seen_sticky = 1'b0;
    always @(posedge S_AXI_ACLK) begin
        if (fsm_reset)
            trig_seen_sticky <= 1'b0;
        else if (trigger_event)
            trig_seen_sticky <= 1'b1;
    end

    wire [11:0] bram_sample_out;
    wire [11:0] disp_vmin;
    wire [11:0] disp_vmax;
    wire [11:0] frame_seq;
    wire [7:0]  trig_event_cnt;

    dso_capture_bram u_bram (
        .clk            (S_AXI_ACLK),
        .reset          (core_reset),
        .we_a           (acq_enable && sample_tick),
        .trigger_event  (trigger_event),
        .frame_ready    (frame_ready),
        .data_in        (adc_raw),
        .host_lock      (cfg_lock),
        .rd_index       (slv_reg_rd_idx[9:0]),
        .sample_out     (bram_sample_out),
        .disp_vmin      (disp_vmin),
        .disp_vmax      (disp_vmax),
        .frame_seq      (frame_seq),
        .trig_event_cnt (trig_event_cnt)
    );

    wire [2:0] fsm_state_mon = u_trigger.state;

    always @(*) begin
        case (axi_araddr[ADDR_LSB+OPT_MEM_ADDR_BITS : ADDR_LSB])
            3'h0: reg_data_out = slv_reg_ctrl;
            3'h1: reg_data_out = slv_reg_trig_lvl;
            3'h2: reg_data_out = slv_reg_rd_idx;
            3'h3: reg_data_out = {frame_seq, adc_raw, 2'b00, trig_seen_sticky, fsm_state_mon, acq_enable, acq_freeze};
            3'h4: reg_data_out = {20'd0, bram_sample_out};
            3'h5: reg_data_out = {trig_event_cnt, disp_vmax, disp_vmin};
            3'h6: reg_data_out = slv_reg_scratch;
            3'h7: reg_data_out = IP_MAGIC_ID;
            default: reg_data_out = 32'd0;
        endcase
    end

endmodule

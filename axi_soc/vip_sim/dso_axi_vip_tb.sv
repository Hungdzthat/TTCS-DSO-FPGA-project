`timescale 1ns / 1ps
import axi_vip_pkg::*;
import design_1_axi_vip_0_0_pkg::*;

module dso_axi_vip_tb();

    bit aclk    = 0;
    bit aresetn = 0;
    bit vauxp4  = 0;
    bit vauxn4  = 0;

    localparam xil_axi_ulong BASE_ADDR    = 32'h44A00000;
    localparam xil_axi_ulong REG_CTRL     = BASE_ADDR + 32'h00;
    localparam xil_axi_ulong REG_TRIG_LVL = BASE_ADDR + 32'h04;
    localparam xil_axi_ulong REG_RD_IDX   = BASE_ADDR + 32'h08;
    localparam xil_axi_ulong REG_STATUS   = BASE_ADDR + 32'h0C;
    localparam xil_axi_ulong REG_RD_DATA  = BASE_ADDR + 32'h10;
    localparam xil_axi_ulong REG_STATS    = BASE_ADDR + 32'h14;
    localparam xil_axi_ulong REG_SCRATCH  = BASE_ADDR + 32'h18;
    localparam xil_axi_ulong REG_ID       = BASE_ADDR + 32'h1C;

    xil_axi_prot_t prot = 0;
    xil_axi_resp_t resp;

    always #5ns aclk = ~aclk;

    design_1_wrapper DUT (
        .aclk_0    (aclk),
        .aresetn_0 (aresetn),
        .vauxn4_0  (vauxn4),
        .vauxp4_0  (vauxp4)
    );

    design_1_axi_vip_0_0_mst_t master_agent;

    int pass_cnt = 0;
    int fail_cnt = 0;

    task automatic write_reg(input xil_axi_ulong addr, input bit [31:0] val);
        master_agent.AXI4LITE_WRITE_BURST(addr, prot, val, resp);
        if (resp != XIL_AXI_RESP_OKAY) begin
            $display("[FAIL] AXI Write BRESP=%0d @ 0x%08X", resp, addr);
            fail_cnt++;
        end
    endtask

    task automatic read_reg(input xil_axi_ulong addr, output bit [31:0] val);
        master_agent.AXI4LITE_READ_BURST(addr, prot, val, resp);
        if (resp != XIL_AXI_RESP_OKAY) begin
            $display("[FAIL] AXI Read RRESP=%0d @ 0x%08X", resp, addr);
            fail_cnt++;
        end
    endtask

    initial begin
        bit [31:0] rd_val, status, stats;
        bit [11:0] frame_seq0, frame_seq1;
        bit [11:0] vmin, vmax;
        bit [11:0] pre_s, trig_s, post_s;
        int guard;

        master_agent = new("master vip agent", DUT.design_1_i.axi_vip_0.inst.IF);
        master_agent.set_agent_tag("DSO Master VIP");
        master_agent.set_verbosity(0);
        master_agent.start_master();

        #200ns;
        aresetn = 1'b1;
        #200ns;

        read_reg(REG_ID, rd_val);
        if (rd_val === 32'h44534F31) begin
            $display("[PASS] REG_ID = 0x%08X ('DSO1')", rd_val);
            pass_cnt++;
        end else begin
            $display("[FAIL] REG_ID = 0x%08X (exp 0x44534F31)", rd_val);
            fail_cnt++;
        end

        write_reg(REG_SCRATCH, 32'h5A5AA5A5);
        read_reg(REG_SCRATCH, rd_val);
        if (rd_val === 32'h5A5AA5A5) begin
            $display("[PASS] REG_SCRATCH = 0x%08X", rd_val);
            pass_cnt++;
        end else begin
            $display("[FAIL] REG_SCRATCH = 0x%08X", rd_val);
            fail_cnt++;
        end

        write_reg(REG_TRIG_LVL, 32'h00000800);
        read_reg(REG_TRIG_LVL, rd_val);
        if (rd_val === 32'h00000800) begin
            $display("[PASS] REG_TRIG_LVL = %0d", rd_val);
            pass_cnt++;
        end else begin
            $display("[FAIL] REG_TRIG_LVL = %0d", rd_val);
            fail_cnt++;
        end

        write_reg(REG_CTRL, 32'h00000000);
        guard = 0;
        do begin
            #20000ns;
            read_reg(REG_STATUS, status);
            frame_seq0 = status[31:20];
            guard++;
        end while ((frame_seq0 < 12'd1) && (guard < 200));

        if (frame_seq0 >= 12'd1) begin
            $display("[PASS] Frame 1 captured! frame_seq=%0d, live_adc=%0d, stats_wait @ %0t",
                     frame_seq0, status[19:8], $time);
            pass_cnt++;
        end else begin
            $display("[FAIL] Timeout waiting for Frame 1 (status=0x%08X)", status);
            fail_cnt++;
        end

        write_reg(REG_CTRL, 32'h00000080);
        read_reg(REG_STATS, stats);
        vmin = stats[11:0];
        vmax = stats[23:12];
        $display("[INFO] Frame 1 STATS: Vmin=%0d, Vmax=%0d, trig_cnt=%0d", vmin, vmax, stats[31:24]);
        if ((vmin < 12'd1000) && (vmax > 12'd3000)) begin
            $display("[PASS] XADC Sine amplitude valid (Vmin=%0d, Vmax=%0d)", vmin, vmax);
            pass_cnt++;
        end else begin
            $display("[FAIL] Unexpected Vmin/Vmax: %0d / %0d", vmin, vmax);
            fail_cnt++;
        end

        write_reg(REG_RD_IDX, 32'h00000400 | 32'd510);
        read_reg(REG_RD_DATA, rd_val); pre_s  = rd_val[11:0];
        read_reg(REG_RD_DATA, rd_val);
        read_reg(REG_RD_DATA, rd_val); trig_s = rd_val[11:0];
        read_reg(REG_RD_DATA, rd_val);
        read_reg(REG_RD_DATA, rd_val); post_s = rd_val[11:0];
        $display("[INFO] Rising-edge samples around trigger: [510]=%0d -> [512]=%0d -> [514]=%0d",
                 pre_s, trig_s, post_s);
        if (post_s > pre_s) begin
            $display("[PASS] Auto-Inc BRAM readout & Rising Edge trigger verified!");
            pass_cnt++;
        end else begin
            $display("[FAIL] Expected rising slope around 510..514");
            fail_cnt++;
        end

        write_reg(REG_CTRL, 32'h00000058);
        guard = 0;
        do begin
            #20000ns;
            read_reg(REG_STATUS, status);
            frame_seq1 = status[31:20];
            guard++;
        end while ((frame_seq1 <= frame_seq0) && (guard < 200));

        if (frame_seq1 > frame_seq0) begin
            write_reg(REG_RD_IDX, 32'h00000400 | 32'd510);
            read_reg(REG_RD_DATA, rd_val); pre_s  = rd_val[11:0];
            read_reg(REG_RD_DATA, rd_val);
            read_reg(REG_RD_DATA, rd_val); trig_s = rd_val[11:0];
            read_reg(REG_RD_DATA, rd_val);
            read_reg(REG_RD_DATA, rd_val); post_s = rd_val[11:0];
            $display("[INFO] Falling-edge Single Shot samples: [510]=%0d -> [512]=%0d -> [514]=%0d (freeze=%0b)",
                     pre_s, trig_s, post_s, status[0]);
            if (post_s < pre_s && status[0] == 1'b1) begin
                $display("[PASS] Single-Shot Falling Edge & S_FREEZE verified!");
                pass_cnt++;
            end else begin
                $display("[FAIL] Falling slope or freeze check failed");
                fail_cnt++;
            end
        end else begin
            $display("[FAIL] Timeout waiting for Single-Shot Falling frame");
            fail_cnt++;
        end

        $display("=== DSO AXI VIP SUMMARY: pass=%0d, fail=%0d ===", pass_cnt, fail_cnt);
        if (fail_cnt == 0 && pass_cnt >= 6)
            $display("DSO_AXI_VIP_PASS");
        else
            $display("DSO_AXI_VIP_FAIL");
        $finish;
    end

endmodule

#include <stdio.h>
#include "xparameters.h"
#include "xgpio.h"
#include "xuartlite_l.h"
#include "xil_printf.h"
#include "sleep.h"
#include "dso_axi_ip.h"

#define DSO_BASEADDR   XPAR_DSO_AXI_IP_0_S00_AXI_BASEADDR
#define UART_BASEADDR  XPAR_UARTLITE_0_BASEADDR
#define GPIO0_DEVID    XPAR_GPIO_0_DEVICE_ID
#define GPIO1_DEVID    XPAR_GPIO_1_DEVICE_ID

#define NUM_SAMPLES    1024U
#define PLOT_COLS      64U
#define PLOT_ROWS      13U

static XGpio GpioLedBtn;
static XGpio GpioRgbSw;
static u16 g_samples[NUM_SAMPLES];

static const u32 g_sample_rates_hz[4] = {961538U, 192308U, 48077U, 9615U};
static const char *g_tb_labels[4]     = {"52 us/div (/1)", "260 us/div (/5)", "1.04 ms/div (/20)", "5.20 ms/div (/100)"};

static u32 build_ctrl_word(u32 timebase, u32 mode, u32 edge, u32 rearm, u32 host_lock)
{
    return (timebase & 0x3U) |
           ((mode & 0x3U) << 2) |
           ((edge & 0x1U) << 4) |
           ((rearm & 0x1U) << 6) |
           ((host_lock & 0x1U) << 7);
}

static void capture_and_analyze(u32 timebase, u32 mode, u32 edge, u16 trig_lvl, int dump_csv)
{
    u32 i;
    u32 sum = 0U;
    u16 vmin = 4095U;
    u16 vmax = 0U;
    u32 cross_count = 0U;
    u32 first_cross = 0U;
    u32 last_cross  = 0U;
    u32 mid_code;
    u32 freq_hz = 0U;
    u32 status_word;
    u32 frame_seq;
    char grid[PLOT_ROWS][PLOT_COLS + 1];
    u32 r;
    u32 c;

    DSO_AXI_IP_mWriteReg(DSO_BASEADDR, DSO_AXI_IP_REG_TRIG_LVL_OFFSET, (u32)trig_lvl);
    DSO_AXI_IP_mWriteReg(DSO_BASEADDR, DSO_AXI_IP_REG_CTRL_OFFSET,
                         build_ctrl_word(timebase, mode, edge, 0U, 1U));

    status_word = DSO_AXI_IP_mReadReg(DSO_BASEADDR, DSO_AXI_IP_REG_STATUS_OFFSET);
    frame_seq   = (status_word >> 20) & 0xFFFU;

    DSO_AXI_IP_mWriteReg(DSO_BASEADDR, DSO_AXI_IP_REG_RD_IDX_OFFSET, 0x00000400U);
    for (i = 0U; i < NUM_SAMPLES; i++) {
        u16 s = (u16)(DSO_AXI_IP_mReadReg(DSO_BASEADDR, DSO_AXI_IP_REG_RD_DATA_OFFSET) & 0x0FFFU);
        g_samples[i] = s;
        sum += (u32)s;
        if (s < vmin) vmin = s;
        if (s > vmax) vmax = s;
    }

    DSO_AXI_IP_mWriteReg(DSO_BASEADDR, DSO_AXI_IP_REG_CTRL_OFFSET,
                         build_ctrl_word(timebase, mode, edge, 0U, 0U));

    mid_code = ((u32)vmin + (u32)vmax) >> 1;
    if ((vmax - vmin) >= 100U) {
        for (i = 1U; i < NUM_SAMPLES; i++) {
            if ((g_samples[i - 1U] < mid_code) && (g_samples[i] >= mid_code)) {
                if (cross_count == 0U) {
                    first_cross = i;
                }
                last_cross = i;
                cross_count++;
            }
        }
        if (cross_count >= 2U && last_cross > first_cross) {
            freq_hz = (g_sample_rates_hz[timebase & 0x3U] * (cross_count - 1U)) / (last_cross - first_cross);
        }
    }

    xil_printf("\r\n--- KHUNG #%lu | %s | Mode=%s | Edge=%s | Trig=%u (%lu mV) ---\r\n",
               frame_seq,
               g_tb_labels[timebase & 0x3U],
               (mode == 2U) ? "Single" : "Auto",
               edge ? "Fall" : "Rise",
               trig_lvl,
               DSO_AXI_IP_RawToMillivolts(trig_lvl));
    xil_printf("Vmin=%4u (%4lu mV) | Vmax=%4u (%4lu mV) | Vpp=%4lu mV | Vavg=%4lu mV | f_est=%lu Hz\r\n",
               vmin, DSO_AXI_IP_RawToMillivolts(vmin),
               vmax, DSO_AXI_IP_RawToMillivolts(vmax),
               DSO_AXI_IP_RawToMillivolts((u16)(vmax - vmin)),
               DSO_AXI_IP_RawToMillivolts((u16)(sum / NUM_SAMPLES)),
               freq_hz);

    for (r = 0U; r < PLOT_ROWS; r++) {
        for (c = 0U; c < PLOT_COLS; c++) {
            if (r == (PLOT_ROWS / 2U) && c == (PLOT_COLS / 2U))
                grid[r][c] = '+';
            else if (c == (PLOT_COLS / 2U))
                grid[r][c] = '|';
            else if (r == (PLOT_ROWS / 2U))
                grid[r][c] = '-';
            else
                grid[r][c] = ' ';
        }
        grid[r][PLOT_COLS] = '\0';
    }

    for (c = 0U; c < PLOT_COLS; c++) {
        u32 idx = 256U + (c * 8U);
        u32 val = (u32)g_samples[idx];
        u32 row = ((4095U - val) * (PLOT_ROWS - 1U)) / 4095U;
        if (row >= PLOT_ROWS) row = PLOT_ROWS - 1U;
        grid[row][c] = '*';
    }

    for (r = 0U; r < PLOT_ROWS; r++) {
        xil_printf("|%s|\r\n", grid[r]);
    }

    if (dump_csv) {
        xil_printf("[CSV 32 mau quanh Trigger 496..527]: ");
        for (i = 496U; i < 528U; i++) {
            xil_printf("%u%s", g_samples[i], (i == 527U) ? "\r\n" : ",");
        }
    }
}

static void print_menu(void)
{
    xil_printf("\r\n=== MENU DIEU KHIEN DSO AXI4-LITE (UART 115200 + SW/BTN) ===\r\n");
    xil_printf("  [c] Chup & ve song ASCII + do Vmin/Vmax/Vpp/f\r\n");
    xil_printf("  [d] Chup + in them 32 mau tho CSV quanh diem Trigger\r\n");
    xil_printf("  [0..3] Chon Timebase UART (/1, /5, /20, /100) hoac gat SW[1:0]\r\n");
    xil_printf("  [e] Dao suon Trigger Rising/Falling (hoac gat SW3)\r\n");
    xil_printf("  [+] / [-] Tang/Giam Trigger Level +/-64 LSB (hoac bam BTN0/BTN1)\r\n");
    xil_printf("  [r] Re-arm Single-Shot (hoac gat SW2=1 & bam BTN2)\r\n");
    xil_printf("  [t] Chay lai SelfTest phan cung\r\n");
    xil_printf("  [h] Hien lai menu nay\r\n");
}

int main(void)
{
    u32 sw_curr;
    u32 btn_curr;
    u32 btn_prev = 0U;
    u32 uart_tb = 0U;
    u32 uart_edge = 0U;
    u16 trig_lvl = 2048U;
    u32 timebase;
    u32 mode;
    u32 edge;
    u32 rearm;

    XGpio_Initialize(&GpioLedBtn, GPIO0_DEVID);
    XGpio_SetDataDirection(&GpioLedBtn, 1, 0x0U);
    XGpio_SetDataDirection(&GpioLedBtn, 2, 0xFU);

    XGpio_Initialize(&GpioRgbSw, GPIO1_DEVID);
    XGpio_SetDataDirection(&GpioRgbSw, 1, 0x000U);
    XGpio_SetDataDirection(&GpioRgbSw, 2, 0xFU);

    xil_printf("\r\n=========================================================\r\n");
    xil_printf(" DSO MICROBLAZE SOC - ARTY A7-35T (dso_axi_ip v1.0)\r\n");
    xil_printf(" Cam A0 = tin hieu (0-3.32V), GND J7 = dat chung may phat\r\n");
    xil_printf("=========================================================\r\n");

    if (DSO_AXI_IP_Reg_SelfTest(DSO_BASEADDR) == XST_SUCCESS) {
        xil_printf("[OK] dso_axi_ip_0 ID=0x%08X san sang tai 0x%08X\r\n",
                   DSO_AXI_IP_mReadReg(DSO_BASEADDR, DSO_AXI_IP_REG_ID_OFFSET), DSO_BASEADDR);
    }
    print_menu();

    while (1) {
        sw_curr  = XGpio_DiscreteRead(&GpioRgbSw, 2) & 0xFU;
        btn_curr = XGpio_DiscreteRead(&GpioLedBtn, 2) & 0xFU;
        rearm    = 0U;

        timebase = (sw_curr & 0x3U) ? (sw_curr & 0x3U) : uart_tb;
        mode     = (sw_curr & 0x4U) ? 2U : 0U;
        edge     = (sw_curr & 0x8U) ? 1U : uart_edge;

        if ((btn_curr & (~btn_prev)) != 0U) {
            u32 pressed = btn_curr & (~btn_prev);
            if ((pressed & 0x1U) && trig_lvl <= 3840U) trig_lvl += 64U;
            if ((pressed & 0x2U) && trig_lvl >= 256U)  trig_lvl -= 64U;
            if (pressed & 0x4U) rearm = 1U;
            if (pressed & 0x8U) capture_and_analyze(timebase, mode, edge, trig_lvl, 0);
            usleep(20000);
        }
        btn_prev = btn_curr;

        if (!XUartLite_IsReceiveEmpty(UART_BASEADDR)) {
            u8 ch = (u8)XUartLite_RecvByte(UART_BASEADDR);
            if (ch == 'c' || ch == 'C') {
                capture_and_analyze(timebase, mode, edge, trig_lvl, 0);
            } else if (ch == 'd' || ch == 'D') {
                capture_and_analyze(timebase, mode, edge, trig_lvl, 1);
            } else if (ch >= '0' && ch <= '3') {
                uart_tb = (u32)(ch - '0');
                xil_printf("[CFG] Timebase = %s\r\n", g_tb_labels[uart_tb]);
            } else if (ch == 'e' || ch == 'E') {
                uart_edge = uart_edge ^ 1U;
                xil_printf("[CFG] Edge = %s\r\n", uart_edge ? "Falling" : "Rising");
            } else if (ch == '+' && trig_lvl <= 3840U) {
                trig_lvl += 64U;
                xil_printf("[CFG] Trigger = %u (%lu mV)\r\n", trig_lvl, DSO_AXI_IP_RawToMillivolts(trig_lvl));
            } else if (ch == '-' && trig_lvl >= 256U) {
                trig_lvl -= 64U;
                xil_printf("[CFG] Trigger = %u (%lu mV)\r\n", trig_lvl, DSO_AXI_IP_RawToMillivolts(trig_lvl));
            } else if (ch == 'r' || ch == 'R') {
                rearm = 1U;
                DSO_AXI_IP_mWriteReg(DSO_BASEADDR, DSO_AXI_IP_REG_CTRL_OFFSET,
                                     build_ctrl_word(timebase, mode, edge, rearm, 0U));
                usleep(20000);
                capture_and_analyze(timebase, mode, edge, trig_lvl, 0);
            } else if (ch == 't' || ch == 'T') {
                xil_printf("[TEST] SelfTest => %s\r\n",
                           (DSO_AXI_IP_Reg_SelfTest(DSO_BASEADDR) == XST_SUCCESS) ? "PASS" : "FAIL");
            } else if (ch == 'h' || ch == 'H') {
                print_menu();
            }
        } else {
            DSO_AXI_IP_mWriteReg(DSO_BASEADDR, DSO_AXI_IP_REG_TRIG_LVL_OFFSET, (u32)trig_lvl);
            DSO_AXI_IP_mWriteReg(DSO_BASEADDR, DSO_AXI_IP_REG_CTRL_OFFSET,
                                 build_ctrl_word(timebase, mode, edge, rearm, 0U));
        }

        {
            u32 st = DSO_AXI_IP_mReadReg(DSO_BASEADDR, DSO_AXI_IP_REG_STATUS_OFFSET);
            u32 leds = (timebase & 0x3U) | ((edge & 0x1U) << 2) | ((st & 0x1U) << 3);
            XGpio_DiscreteWrite(&GpioLedBtn, 1, leds);
            XGpio_DiscreteWrite(&GpioRgbSw, 1, (st & 0x20U) ? 0x049U : 0x004U);
        }
        usleep(10000);
    }

    return 0;
}

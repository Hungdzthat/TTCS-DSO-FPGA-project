#include <stdio.h>
#include "xparameters.h"
#include "xgpio.h"
#include "xil_printf.h"
#include "sleep.h"
#include "dso_axi_ip.h"

#define DSO_BASEADDR   XPAR_DSO_AXI_IP_0_S00_AXI_BASEADDR
#define GPIO0_DEVID    XPAR_GPIO_0_DEVICE_ID

static XGpio GpioLedBtn;

int main(void)
{
    XStatus status;
    u32 reg_status;
    u32 reg_stats;
    u32 seq0;
    u32 seq1;
    u32 vmin;
    u32 vmax;
    u32 live_adc;
    u16 idx;
    u16 sample;

    XGpio_Initialize(&GpioLedBtn, GPIO0_DEVID);
    XGpio_SetDataDirection(&GpioLedBtn, 1, 0x0U);
    XGpio_SetDataDirection(&GpioLedBtn, 2, 0xFU);

    xil_printf("\r\n====================================================\r\n");
    xil_printf(" BAI 0: TU KIEM TRA DSO_AXI_IP v1.0 (ARTY A7-35T)\r\n");
    xil_printf(" BaseAddr = 0x%08X | VAUX4 Shield A0 (C6/C5)\r\n", DSO_BASEADDR);
    xil_printf("====================================================\r\n");

    status = DSO_AXI_IP_Reg_SelfTest(DSO_BASEADDR);
    if (status != XST_SUCCESS) {
        xil_printf("[ERROR] SelfTest thanh ghi AXI4-Lite that bai!\r\n");
        XGpio_DiscreteWrite(&GpioLedBtn, 1, 0x9U);
        return XST_FAILURE;
    }
    xil_printf("[PASS] SelfTest REG_ID (0x%08X), REG_SCRATCH, REG_TRIG_LVL OK!\r\n",
               DSO_AXI_IP_mReadReg(DSO_BASEADDR, DSO_AXI_IP_REG_ID_OFFSET));

    DSO_AXI_IP_mWriteReg(DSO_BASEADDR, DSO_AXI_IP_REG_TRIG_LVL_OFFSET, 2048U);
    DSO_AXI_IP_mWriteReg(DSO_BASEADDR, DSO_AXI_IP_REG_CTRL_OFFSET, 0x00000000U);

    reg_status = DSO_AXI_IP_mReadReg(DSO_BASEADDR, DSO_AXI_IP_REG_STATUS_OFFSET);
    seq0 = (reg_status >> 20) & 0xFFFU;
    xil_printf("[INFO] Dang cho khung hinh moi (frame_seq ban dau = %lu)...\r\n", seq0);

    for (idx = 0; idx < 1000U; idx++) {
        reg_status = DSO_AXI_IP_mReadReg(DSO_BASEADDR, DSO_AXI_IP_REG_STATUS_OFFSET);
        seq1 = (reg_status >> 20) & 0xFFFU;
        if (seq1 != seq0) {
            break;
        }
        usleep(1000);
    }

    DSO_AXI_IP_mWriteReg(DSO_BASEADDR, DSO_AXI_IP_REG_CTRL_OFFSET, 0x00000080U);
    reg_status = DSO_AXI_IP_mReadReg(DSO_BASEADDR, DSO_AXI_IP_REG_STATUS_OFFSET);
    reg_stats  = DSO_AXI_IP_mReadReg(DSO_BASEADDR, DSO_AXI_IP_REG_STATS_OFFSET);

    live_adc = (reg_status >> 8) & 0xFFFU;
    vmin     = reg_stats & 0xFFFU;
    vmax     = (reg_stats >> 12) & 0xFFFU;

    xil_printf("[INFO] frame_seq=%lu | live_adc=%lu (%lu mV)\r\n",
               (reg_status >> 20) & 0xFFFU, live_adc, DSO_AXI_IP_RawToMillivolts((u16)live_adc));
    xil_printf("[INFO] STATS: Vmin=%lu (%lu mV) | Vmax=%lu (%lu mV) | Vpp=%lu mV\r\n",
               vmin, DSO_AXI_IP_RawToMillivolts((u16)vmin),
               vmax, DSO_AXI_IP_RawToMillivolts((u16)vmax),
               (vmax >= vmin) ? DSO_AXI_IP_RawToMillivolts((u16)(vmax - vmin)) : 0U);

    xil_printf("[INFO] 10 mau quanh diem Trigger (Index 508..517):\r\n");
    for (idx = 508U; idx <= 517U; idx++) {
        sample = DSO_AXI_IP_ReadSample(DSO_BASEADDR, idx);
        xil_printf("  idx[%3u] = %4u (%4lu mV)\r\n",
                   idx, sample, DSO_AXI_IP_RawToMillivolts(sample));
    }

    DSO_AXI_IP_mWriteReg(DSO_BASEADDR, DSO_AXI_IP_REG_CTRL_OFFSET, 0x00000000U);
    XGpio_DiscreteWrite(&GpioLedBtn, 1, 0xFU);
    xil_printf("[PASS] BAI 0 HOAN TAT! 4 LED LD4..LD7 da bat sang.\r\n");

    while (1) {
        usleep(500000);
    }
    return 0;
}

#include "dso_axi_ip.h"
#include "xparameters.h"
#include "xil_printf.h"

XStatus DSO_AXI_IP_Reg_SelfTest(u32 BaseAddress)
{
    u32 id;
    u32 rd;

    id = DSO_AXI_IP_mReadReg(BaseAddress, DSO_AXI_IP_REG_ID_OFFSET);
    if (id != DSO_AXI_IP_MAGIC_ID) {
        xil_printf("[FAIL] REG_ID = 0x%08X (expected 0x%08X)\r\n", id, DSO_AXI_IP_MAGIC_ID);
        return XST_FAILURE;
    }

    DSO_AXI_IP_mWriteReg(BaseAddress, DSO_AXI_IP_REG_SCRATCH_OFFSET, 0x5A5AA5A5U);
    rd = DSO_AXI_IP_mReadReg(BaseAddress, DSO_AXI_IP_REG_SCRATCH_OFFSET);
    if (rd != 0x5A5AA5A5U) {
        xil_printf("[FAIL] REG_SCRATCH readback = 0x%08X\r\n", rd);
        return XST_FAILURE;
    }

    DSO_AXI_IP_mWriteReg(BaseAddress, DSO_AXI_IP_REG_TRIG_LVL_OFFSET, 0x00000AAAU);
    rd = DSO_AXI_IP_mReadReg(BaseAddress, DSO_AXI_IP_REG_TRIG_LVL_OFFSET);
    if (rd != 0x00000AAAU) {
        xil_printf("[FAIL] REG_TRIG_LVL readback = 0x%08X\r\n", rd);
        return XST_FAILURE;
    }

    DSO_AXI_IP_mWriteReg(BaseAddress, DSO_AXI_IP_REG_TRIG_LVL_OFFSET, 0x00000800U);
    DSO_AXI_IP_mWriteReg(BaseAddress, DSO_AXI_IP_REG_SCRATCH_OFFSET, 0x00000000U);
    return XST_SUCCESS;
}

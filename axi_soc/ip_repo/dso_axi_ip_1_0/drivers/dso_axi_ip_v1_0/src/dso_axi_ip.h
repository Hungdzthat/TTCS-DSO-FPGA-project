#ifndef DSO_AXI_IP_H
#define DSO_AXI_IP_H

#include "xil_types.h"
#include "xstatus.h"
#include "xil_io.h"

#define DSO_AXI_IP_REG_CTRL_OFFSET      0x00U
#define DSO_AXI_IP_REG_TRIG_LVL_OFFSET  0x04U
#define DSO_AXI_IP_REG_RD_IDX_OFFSET    0x08U
#define DSO_AXI_IP_REG_STATUS_OFFSET    0x0CU
#define DSO_AXI_IP_REG_RD_DATA_OFFSET   0x10U
#define DSO_AXI_IP_REG_STATS_OFFSET     0x14U
#define DSO_AXI_IP_REG_SCRATCH_OFFSET   0x18U
#define DSO_AXI_IP_REG_ID_OFFSET        0x1CU

#define DSO_AXI_IP_MAGIC_ID             0x44534F31U

#define DSO_AXI_IP_mWriteReg(BaseAddress, RegOffset, Data) \
    Xil_Out32((BaseAddress) + (RegOffset), (u32)(Data))

#define DSO_AXI_IP_mReadReg(BaseAddress, RegOffset) \
    Xil_In32((BaseAddress) + (RegOffset))

XStatus DSO_AXI_IP_Reg_SelfTest(u32 BaseAddress);
u16     DSO_AXI_IP_ReadSample(u32 BaseAddress, u16 Index);
u32     DSO_AXI_IP_RawToMillivolts(u16 Raw12Bit);

#endif

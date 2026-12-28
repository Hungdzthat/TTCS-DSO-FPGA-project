#include "dso_axi_ip.h"

u16 DSO_AXI_IP_ReadSample(u32 BaseAddress, u16 Index)
{
    DSO_AXI_IP_mWriteReg(BaseAddress, DSO_AXI_IP_REG_RD_IDX_OFFSET, (u32)(Index & 0x03FFU));
    return (u16)(DSO_AXI_IP_mReadReg(BaseAddress, DSO_AXI_IP_REG_RD_DATA_OFFSET) & 0x0FFFU);
}

u32 DSO_AXI_IP_RawToMillivolts(u16 Raw12Bit)
{
    return ((u32)(Raw12Bit & 0x0FFFU) * 3320U) / 4095U;
}

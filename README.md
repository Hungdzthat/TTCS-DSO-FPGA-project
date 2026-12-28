# Thiết kế và kiểm chứng máy hiện sóng số (DSO) trên FPGA Arty A7-35T

## Giới thiệu
Thiết kế máy hiện sóng số (Digital Storage Oscilloscope — DSO) 1 kênh đơn cực (`0 – 3,32 V` tại ngõ vào Shield `A0 / VAUX4`) trên bo mạch Digilent Arty A7-35T (`XC7A35TICSG324-1L`) và hiển thị trực tiếp qua Digilent Pmod VGA (`640×480 @ 60 Hz`) bằng ngôn ngữ Verilog HDL ở mức RTL.

- **Sinh viên thực hiện:** Nguyễn Mạnh Hưng (`DT070122` — Lớp `ĐTVT01-K17`)
- **Giảng viên hướng dẫn:** TS. Đinh Văn Linh
- **Công cụ:** AMD Vivado 2022.2 & Vitis 2022.2

## Chức năng chính
- Thu nhận tín hiệu tương tự 12-bit qua XADC kênh `VAUX4` (`DCLK = 100 MHz`, `ADCCLK = 25 MHz`, tốc độ lấy mẫu `~961,54 kSPS`).
- Máy trạng thái Trigger 5 pha (`512` mẫu tiền kích + `512` mẫu hậu kích), độ trễ lọc nhiễu `±16 LSB`, hỗ trợ `Auto` (timeout `50 ms`), `Normal`, `Single Shot`, `Stop` và chọn sườn Lên/Xuống.
- Bộ đệm đôi Ping-Pong `2 × 1024 × 12-bit` trên 1 khối `RAMB36E1`, đồng bộ CDC 2-FF và chỉ chuyển trang đọc trong khoảng `v_blank` để chống xé hình (`28/28` đường CDC an toàn).
- Bộ quét VGA `640×480 @ 60 Hz` (`25,1695 MHz` từ MMCM), đọc sớm Look-ahead tại cột `h_count = 69`, nội suy nối đoạn cột dọc, 4 thang Timebase (`/1`, `/5`, `/20`, `/100`).
- Nhánh mở rộng đóng gói lõi DSO thành IP chuẩn AMBA AXI4-Lite (`dso_axi_ip_1_0`) giao tiếp bộ xử lý mềm MicroBlaze (`axi_soc/`).

## Cấu trúc thư mục
- `Bao_Cao_DSO_FPGA_Arty_A7_35T.pdf`: Báo cáo hoàn chỉnh của đề tài.
- `dso_arty_a7_35t.xpr`: Tệp dự án Vivado 2022.2.
- `dso_arty_a7_35t.srcs/`:
  - `sources_1/new/`: 5 mô-đun RTL Verilog của lõi DSO.
  - `constrs_1/new/`: Tệp gán chân và ràng buộc định thời `Arty_A7_35T_PmodVGA.xdc` (Pmod VGA cắm cặp cổng tốc độ cao `JB + JC`).
  - `sim_1/new/`: Testbench tích hợp toàn trình (`tb_oscilloscope_top_arty35t.v`, `design.txt`) và 4 Unit Testbench tự kiểm tra (`tb_trigger_fsm.v`, `tb_bram_circular_buffer.v`, `tb_vga_controller.v`, `tb_timebase_debounce.v`).
- `axi_soc/`: Mã nguồn mở rộng IP AXI4-Lite (`ip_repo/dso_axi_ip_1_0`), testbench AXI VIP (`vip_sim/dso_axi_vip_tb.sv`), mã nguồn C trên Vitis (`code/`) và ràng buộc chân (`constrs/`).

## Kết quả triển khai trên Arty A7-35T
- **Tài nguyên lõi DSO–VGA:** `595 LUT` (`2,86%`), `263 FF` (`0,63%`), `1 RAMB36E1` (`2,00%`), `0 DSP`.
- **Định thời & Công suất:** `WNS = +3,562 ns`, `WHS = +0,051 ns`, `0` lỗi DRC, công suất `0,174 W` (`Tj = 25,8 °C`).
- **Kiểm chứng XSim 2022.2:** Đạt `46/46` ca kiểm thử (`38/38` Unit TB + tích hợp toàn trình + `7/7` AXI4-Lite VIP).

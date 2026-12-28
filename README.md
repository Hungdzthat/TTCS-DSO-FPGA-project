# Thiết kế và kiểm chứng máy hiện sóng số (DSO) trên FPGA Arty A7-35T

Thực tập cơ sở 2 — **Nguyễn Mạnh Hưng** (`DT070122`, Lớp `L01`), Khoa Điện tử – Vi mạch, Học viện Kỹ thuật Mật mã. **GVHD:** ThS. Nguyễn Thanh Ngọc.

Thiết kế máy hiện sóng số (Digital Storage Oscilloscope — DSO) 1 kênh đơn cực (`0 – 3,32 V` tại ngõ vào Shield `A0 / VAUX4`) ở mức RTL bằng Verilog HDL trên bo mạch **Digilent Arty A7-35T** (`XC7A35TICSG324-1L`, `100 MHz`), hiển thị trực tiếp qua **Digilent Pmod VGA** (`640×480 @ 60 Hz`), kèm nhánh mở rộng đóng gói IP chuẩn **AMBA AXI4-Lite** tích hợp hệ thống **MicroBlaze SoC** trên AMD Vivado / Vitis 2022.2.

---

## Chức năng chính

- **Thu nhận tín hiệu tương tự 12-bit (`XADC`):** Kênh đơn cực `VAUX4` (`Shield A0`), cầu chia áp PCB `3,32:1` (`R107 = 2,32 kΩ`, `R127 = 1,00 kΩ`), mạch lọc thông thấp RC đầu vào `f_-3dB ≈ 227,8 kHz` (`C3 = 1 nF`), `DCLK = 100 MHz`, `ADCCLK = 25 MHz` (`INIT_42 = 16'h0400`), tốc độ lấy mẫu `~961,54 kSPS`.
- **Máy trạng thái Trigger 5 pha (`trigger_fsm`):** Ghi đủ `512` mẫu tiền kích + `512` mẫu hậu kích (`1024` mẫu/khung), lọc nhiễu `Hysteresis ±16 LSB` (có kẹp chống tràn 12-bit), hỗ trợ `Auto` (timeout `50 ms`), `Normal`, `Single Shot`, `Stop` và đảo sườn Lên/Xuống, khóa pha cố định tại tâm màn hình `X = 320`.
- **Bộ đệm đôi Ping-Pong & Đồng bộ CDC (`bram_circular_buffer`):** Hai trang độc lập `2 × 1024 × 12-bit` trên duy nhất `1` khối `RAMB36E1`, đồng bộ cờ chuyển khung 2-FF (`ASYNC_REG`) và chỉ tráo trang đọc trong khoảng tắt tia dọc `v_blank` giúp triệt tiêu hoàn toàn hiện tượng xé hình (`28/28` đường CDC đạt `Safe`).
- **Bộ quét VGA `640×480 @ 60 Hz` (`vga_controller`):** Xung điểm ảnh `25,1695 MHz` từ `MMCME2_BASE` (lệch `-0,022%` chuẩn VESA DMT), lưới `10 × 8` ô (`500 × 400 px`, `648,4 mV/ô`), đọc sớm Look-ahead tại `h_count = 69`, số học có dấu `$signed() >>> 4`, nội suy nối đoạn cột dọc chống đứt nét cạnh đứng và `4` thang Timebase (`/1`, `/5`, `/20`, `/100`).
- **Nhánh mở rộng IP AXI4-Lite & MicroBlaze SoC (`axi_soc/`):** Đóng gói lõi thu nhận thành khối IP `dso_axi_ip_1_0` (`8` thanh ghi 32-bit tại `0x44A00000`, `REG_ID = 0x44534F31`), kết nối MicroBlaze + `64 KB` BRAM + AXI UARTLite (`115.200 baud`) và phần mềm C trên Vitis.

---

## Phần cứng và công cụ

- **Bo mạch FPGA:** Digilent Arty A7-35T (`XC7A35TICSG324-1L`).
- **Mô-đun hiển thị:** Digilent Pmod VGA (DAC R-2R 12-bit, cắm cặp cổng tốc độ cao `JB + JC`).
- **Thiết bị đo kiểm:** Màn hình VGA `640×480 @ 60 Hz`, máy phát hàm Hameg HM 8030-5.
- **Ngôn ngữ:** Verilog HDL (lõi RTL & testbench), SystemVerilog (AXI4-Lite VIP), C (Vitis bare-metal).
- **Công cụ:** AMD Vivado 2022.2 & Vitis 2022.2.

---

## Cấu trúc thư mục

| Thư mục / Tệp | Nội dung |
| :--- | :--- |
| `Bao_Cao_DSO_FPGA_Arty_A7_35T.pdf` | Báo cáo hoàn chỉnh Thực tập cơ sở 2 (`75` trang). |
| `dso_arty_a7_35t.xpr` | Tệp dự án Vivado 2022.2 chuẩn `$PSRCDIR` (nhấp đúp mở trực tiếp). |
| `dso_arty_a7_35t.srcs/sources_1/new/` | `5` mô-đun RTL lõi DSO: `oscilloscope_top_arty35t.v`, `xadc_interface_arty35t.v`, `trigger_fsm.v`, `bram_circular_buffer.v`, `vga_controller.v`. |
| `dso_arty_a7_35t.srcs/constrs_1/new/` | `Arty_A7_35T_PmodVGA.xdc` — gán chân vật lý (`E3`, `C2`, `C6/C5`, `SW[3:0]`, `BTN0/1`, `JB + JC`) và ràng buộc định thời CDC (`UG903`/`UG906`). |
| `dso_arty_a7_35t.srcs/sim_1/new/` | Testbench tích hợp toàn trình (`tb_oscilloscope_top_arty35t.v`, `design.txt`) và `4` Unit Testbench tự kiểm tra (`tb_trigger_fsm.v`, `tb_bram_circular_buffer.v`, `tb_vga_controller.v`, `tb_timebase_debounce.v`). |
| `axi_soc/ip_repo/dso_axi_ip_1_0/` | Khối IP AXI4-Lite đóng gói hoàn chỉnh (`component.xml`, `5` tệp HDL và driver C `dso_axi_ip.h/.c`). |
| `axi_soc/vip_sim/` | `dso_axi_vip_tb.sv` — testbench kiểm chứng giao thức bus dùng AMD AXI4-Lite VIP (`7/7 PASS`). |
| `axi_soc/code/` | `bai0_selftest.c` (tự kiểm tra phần cứng) và `bai1_dso_uart_scope.c` (chụp khung `1024` mẫu, đo `Vmin/Vmax/Vpp/f` và vẽ sóng/xuất CSV qua UART). |
| `axi_soc/constrs/` | `dso_soc_pins.xdc` — ràng buộc chân cho nhánh MicroBlaze SoC. |

---

## Ánh xạ điều khiển phần cứng (Arty A7-35T)

| Giao tiếp / Nút | Chân vật lý | Chức năng |
| :--- | :--- | :--- |
| `A0` (`vauxp4` / `vauxn4`) | `C6` / `C5` | Ngõ vào analog đơn cực `0 – 3,32 V` (nối chung `GND` hàng `J7`) |
| `Pmod VGA` | `JB` (`R`, `B`) + `JC` (`G`, `HS`, `VS`) | Xuất hình `640×480 @ 60 Hz` màu 12-bit RGB444 |
| `SW[1:0]` | `A8`, `C11` | Chọn 4 thang Timebase: `00` (`52 µs/ô`), `01` (`260 µs/ô`), `10` (`1,04 ms/ô`), `11` (`5,20 ms/ô`) |
| `SW2` | `C10` | Chọn chế độ Trigger: `0` = Auto (timeout `50 ms`), `1` = Single Shot |
| `SW3` | `A10` | Chọn sườn kích hoạt: `0` = Sườn lên (Rising), `1` = Sườn xuống (Falling) |
| `BTN0` / `BTN1` | `D9` / `C9` | Tăng / giảm ngưỡng Trigger `±64 LSB` (`≈ 51,9 mV/bước`, dải `[192, 3904]`) |
| `ck_rst` | `C2` | Nút Reset hệ thống tích cực thấp |

---

## Hướng dẫn mở dự án và chạy kiểm chứng

1. Mở tệp `dso_arty_a7_35t.xpr` bằng **AMD Vivado 2022.2**.
2. **Mô phỏng toàn trình (XSim):** Chọn `SIMULATION → Run Simulation → Run Behavioral Simulation` → bấm **Run All (`F3`)** để chạy đủ `34 ms` (`≥ 2` khung hình VGA); cửa sổ `Tcl Console` in `adc_samples=32697`, `wave_pixels=2665` và dòng tự kiểm định `ARTY35T_TESTBENCH_PASS`.
3. **Chạy 4 Unit Testbench độc lập:** Trong `Simulation Sources`, đặt từng tệp `tb_trigger_fsm.v` (`14/14`), `tb_bram_circular_buffer.v` (`8/8`), `tb_vga_controller.v` (`9/9`) hoặc `tb_timebase_debounce.v` (`7/7`) làm Top rồi bấm `Run Behavioral Simulation`.
4. **Tổng hợp và nạp bo mạch thật:** Chọn `Generate Bitstream` → `Open Hardware Manager` → `Auto Connect` → `Program Device` lên chip `xc7a35t_0`.

---

## Kết quả triển khai và thực nghiệm trên Arty A7-35T

### 1. Tài nguyên, định thời và công suất (Vivado 2022.2 Routed)

| Chỉ tiêu | Lõi DSO–VGA | Mở rộng MicroBlaze SoC | Khả dụng (`XC7A35T`) |
| :--- | :---: | :---: | :---: |
| Slice LUT | `595` (`2,86%`) | `1.803` (`8,67%`) | `20.800` |
| Slice FF | `263` (`0,63%`) | `1.860` (`4,47%`) | `41.600` |
| RAMB36E1 | `1` (`2,00%`) | `17` (`34,00%`) | `50` |
| DSP48E1 | `0` (`0,00%`) | `0` (`0,00%`) | `90` |
| Định thời (`WNS` / `WHS`) | `+3,562 ns` / `+0,051 ns` | `+1,962 ns` / `+0,020 ns` | `> 0 ns` |
| Kiểm tra CDC & DRC | `28/28 Safe`, `0` lỗi DRC | `0` lỗi DRC | `0` lỗi |
| Công suất ước lượng (`Tj`) | `0,174 W` (`25,8 °C`) | `0,193 W` (`25,9 °C`) | — |

### 2. Kiểm chứng mô phỏng & 7 phép đo thực nghiệm trên bo mạch thật
- **Mô phỏng XSim 2022.2:** Đạt tuyệt đối **`6` testbench / `46/46 PASS`** (`38/38` Unit TB + tích hợp toàn trình `32.697` mẫu / `2.665` pixel sóng + `7/7` AXI4-Lite VIP).
- **Thực nghiệm trên kit thật (Arty A7-35T + Pmod VGA + Hameg HM 8030-5):** Nghiệm thu đầy đủ `7` bài đo — áp nền `0 V` tại `Y = 368`, xung vuông `10,00 kHz` (`5,2` chu kỳ, nối cạnh đứng liền nét, sai số `~0%`), sóng sin `10,38 kHz` khóa sườn lên và `9,97 kHz` đảo pha `180°` sườn xuống tại `X = 320`, thang chia Timebase `/5` (`2,008 kHz`, sai số `< 0,5%`), và đáp ứng cao tần tại `100 kHz` (`-0,9 dB` vs `-0,8 dB` lý thuyết) và `201 kHz` (`-2,9 dB` vs `-2,5 dB` lý thuyết) khớp sát điểm cắt lọc RC phần cứng `227,8 kHz`.

---

## Bản đồ thanh ghi IP AXI4-Lite (`dso_axi_ip_1_0`, cơ sở `0x44A00000`)

| Offset | Tên thanh ghi | Quyền | Chức năng |
| :---: | :--- | :---: | :--- |
| `0x00` | `REG_CTRL` | R/W | `[1:0]` Timebase, `[3:2]` Mode, `[4]` Edge, `[5]` Soft Reset, `[6]` Re-arm (tự xóa), `[7]` `host_lock` khóa trang BRAM khi CPU đọc |
| `0x04` | `REG_TRIG_LVL` | R/W | Ngưỡng kích hoạt Trigger 12-bit `[0..4095]` (mặc định `0x0800 = 2048`) |
| `0x08` | `REG_RD_IDX` | R/W | `[9:0]` chỉ số đọc BRAM `[0..1023]`, `[10]` bật tự tăng `Auto-Inc` |
| `0x0C` | `REG_STATUS` | R | `[31:20]` `frame_seq`, `[19:8]` `live_adc`, cờ trạng thái & pha FSM |
| `0x10` | `REG_RD_DATA` | R | Đọc mẫu 12-bit từ trang khung đã khóa (tự tăng chỉ số khi `Auto-Inc = 1`) |
| `0x14` | `REG_STATS` | R | Thống kê phần cứng: `[11:0]` `Vmin`, `[23:12]` `Vmax`, `[31:24]` bộ đếm kích |
| `0x18` | `REG_SCRATCH` | R/W | Thanh ghi kiểm thử đọc/ghi bus AXI4-Lite tự do |
| `0x1C` | `REG_ID` | R | Mã định danh cố định `0x44534F31` (ASCII `"DSO1"`) |

---

## Ghi chú

- Ngõ vào `A0` chỉ hỗ trợ điện áp đơn cực `0 – 3,32 V`; khi đo tín hiệu xoay chiều từ máy phát hàm cần bật dịch mức dương (`OFFSET ON ≈ +1,65 V`) và nối chung `GND` trước khi cấp tín hiệu.
- Số liệu công suất (`0,174 W` / `0,193 W`) lấy từ báo cáo ước lượng sau định tuyến của Vivado Power (mức tin cậy *Low* do chưa nạp tệp SAIF, không phải đo dòng trực tiếp trên bo).
- Nhánh mở rộng MicroBlaze SoC (`axi_soc/`) đã hoàn tất kiểm chứng `7/7` AXI VIP, định tuyến `0` lỗi DRC và biên dịch sẵn 2 phần mềm Vitis (`.elf`), chưa thực nghiệm truyền UART trực tiếp trên bo mạch thật.

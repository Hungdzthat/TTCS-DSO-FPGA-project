# Máy hiện sóng số (DSO) trên FPGA Arty A7-35T

Đồ án Thực tập cơ sở 2 (Học viện Kỹ thuật Mật mã, SV: Nguyễn Mạnh Hưng – `DT070122`, Lớp `L01`, GVHD: ThS. Nguyễn Thanh Ngọc) triển khai máy hiện sóng số (DSO) 1 kênh đơn cực (`0 – 3,32 V` tại chân `A0`) bằng Verilog HDL trên FPGA Artix-7 (`XC7A35T`) và hiển thị trực tiếp qua Digilent Pmod VGA (`640×480 @ 60 Hz`).

## Cấu trúc thư mục

| Thư mục / Tệp | Nội dung |
| :--- | :--- |
| `dso_arty_a7_35t.xpr` | Tệp dự án Vivado 2022.2 |
| `dso_arty_a7_35t.srcs/sources_1/new/` | 5 mô-đun RTL lõi DSO (Top/MMCM/Timebase, XADC DRP, Trigger 5 pha, Ping-Pong BRAM, VGA) |
| `dso_arty_a7_35t.srcs/constrs_1/new/` | Tệp ràng buộc chân vật lý `Arty_A7_35T_PmodVGA.xdc` và ràng buộc CDC |
| `dso_arty_a7_35t.srcs/sim_1/new/` | Testbench toàn trình (`tb_oscilloscope_top_arty35t.v`, `design.txt`) và 4 Unit Testbench |
| `Bao_Cao_DSO_FPGA_Arty_A7_35T.pdf` | Báo cáo Thực tập cơ sở 2 hoàn chỉnh (73 trang) |

## Mô phỏng và nạp bo

1. Mở tệp `dso_arty_a7_35t.xpr` bằng Vivado 2022.2.
2. Chạy `Run Behavioral Simulation` rồi bấm `Run All (F3)` để mô phỏng toàn trình `34 ms` với dữ liệu sin trong `design.txt` (hoặc đặt từng tệp `tb_*.v` làm Top để chạy riêng 4 Unit Testbench).
3. Cắm Pmod VGA vào hai cổng `JB` và `JC`, nối tín hiệu đo đơn cực `0 – 3,32 V` vào chân `A0` và dây `GND` vào hàng `J7` (bật `OFFSET ON` khi đo sóng xoay chiều).
4. Chạy `Generate Bitstream`, vào `Hardware Manager` nạp lên bo Arty A7-35T và điều khiển bằng `SW[1:0]` (Timebase `/1`, `/5`, `/20`, `/100`), `SW2` (Auto/Single Shot), `SW3` (sườn lên/xuống), `BTN0/BTN1` (ngưỡng Trigger).

## Kết quả

Sau đặt mạch và đi dây ở `100 MHz` trên `XC7A35T`, thiết kế dùng `595 LUT` (`2,86%`), `263 FF` (`0,63%`), `1 RAMB36E1` (`2,00%`) và `0 DSP`, đạt `WNS = +3,562 ns`, `WHS = +0,051 ns`, `28/28` đường CDC an toàn, `0` lỗi DRC và công suất ước tính `0,174 W`. Mô phỏng trên XSim đạt `39/39` ca kiểm thử (`38/38` ca đơn vị và tích hợp toàn trình). Trên bo mạch thật kết hợp máy phát hàm Hameg HM 8030-5, hệ thống nghiệm thu đủ `7` phép đo từ `0 V`, xung vuông `10 kHz`, đảo sườn lên/xuống, chia Timebase `/5` đến cao tần `100–201 kHz` khớp đặc tuyến lọc RC đầu vào (`227,8 kHz`).

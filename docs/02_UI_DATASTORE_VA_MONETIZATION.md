# GIAI ĐOẠN 3: GIAO DIỆN MOBILE, DATASTORE & CẤU HÌNH KIẾM ROBUX (GAME 01)

## 1. Bảng Giá Gamepass & Developer Products Đề Xuất (Bật Regional Pricing!)

Khi tạo vật phẩm trên `create.roblox.com` -> `Monetization`, luôn tích bật **`Regional Pricing`** để tăng 35%–60% doanh thu từ người chơi Đông Nam Á & Mỹ Latinh:

| Tên Gói Trên Roblox | Phân Loại | Giá Gốc Đề Xuất | Khóa Trong `MonetizationConfig.luau` | Quyền Lợi Trong Game |
| :--- | :---: | :---: | :--- | :--- |
| **VIP Thợ Máy Bậc Thầy** | Gamepass | `149 Robux` | `VIP_MechanicClass` | Mở sẵn Class Thợ Máy + hàn cửa hiệu quả hơn `50%` |
| **Đèn Pha UV & Cốp Rộng** | Gamepass | `99 Robux` | `UVHeadlightPass` | Giảm `25%` hao ắc-quy khi bật đèn & túi chứa tối đa `5 món` |
| **Nhân Đôi Vé Vàng (x2)** | Gamepass | `199 Robux` | `DoubleTicketsPass` | Nhận `x2` Vé Vàng ở mọi cột mốc `10 KM` và túi vé nhặt được |
| **Hồi Sinh Cả Đội Trên Xe** | Dev Product | `39 Robux` | `ReviveSelfOrTeam` | Cứu toàn đội dậy `100% HP` ngay trong khoang xe (chặn thua Team Wipe!) |
| **Tiếp Tế Đầy Xăng & Ắc-Quy** | Dev Product | `29 Robux` | `EmergencySupplyDrop` | Nạp đầy `100% Xăng` + `100% Ắc-Quy` ngay lập tức giữa đường |
| **Gói 250 Vé Vàng** | Dev Product | `99 Robux` | `TicketPack250` | Cộng ngay `250 Vé Vàng` lưu trực tiếp vào `DataStore` |

## 2. Checklist Trước Ngày Chuyển Sang Chạy Thật (`LIVE`)
1. Dán toàn bộ ID thật vào `src/shared/MonetizationConfig.luau`.
2. Đổi `MonetizationConfig.DEV_FREE_TEST_IN_STUDIO = false`.
3. Trong `src/server/DataManager.luau`, đổi `DATASTORE_NAME = "NightBus_PlayerData_LIVE_v1"` để xóa sạch dữ liệu test trước giờ mở cửa.

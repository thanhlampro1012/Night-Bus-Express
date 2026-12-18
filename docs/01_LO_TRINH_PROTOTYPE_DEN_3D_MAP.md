# GIAI ĐOẠN 1 & 2: TỪ PROTOTYPE GREYBOX ĐẾN MAP 3D & ÂM THANH (GAME 01 - CHUYẾN XE ĐÊM)

## 1. Kiểm Chứng Core Loop Trong 5 Phút (Tuần 1)
1. Mở `Night_Bus_Express_MVP.rbxlx` trong Roblox Studio -> bật cửa sổ `View` -> `Output`.
2. Vào `File` -> `Save to Roblox As...` (chế độ **Private**) -> `Game Settings` -> `Security` -> bật **`Enable Studio Access to API Services` = ON**.
3. Nhấn `Play (F5)` và kiểm tra trọn vẹn 6 bước:
   - [ ] Ngồi vào `DriverSeat`, nhấn `W/A/S/D` xe chạy êm, tiếng động cơ tăng pitch theo tốc độ và đồng hồ `KM` nhảy chuẩn.
   - [ ] Nhấn `F` tắt/bật Đèn pha: 2 luồng `SpotLight` bật/tắt kèm tiếng công tắc, tốc độ hao `ĐIỆN` thay đổi rõ rệt.
   - [ ] Mở `CLASS & SHOP` tại bến đầu (`< 1.5 KM`), thử chuyển qua lại 4 Class; thử nạp Can Xăng vào xe rồi đổi Class lại để xác nhận cơ chế chống farm đồ hoạt động chuẩn.
   - [ ] Chạy tới `10 KM`: Trạm Xăng Bỏ Hoang xuất hiện bên phải cùng 2 trụ bơm xăng và 5 vật phẩm sinh tồn.
   - [ ] Tắt đèn pha khi gặp `ShadowWalker` để quái cào giáp cửa sổ -> cầm `Tấm Sắt` giữ `E` tại cửa sổ hàn lại giáp.
   - [ ] Test mốc `76.5 KM – 80.0 KM` (có thể tạm chỉnh `TARGET_DISTANCE_KM = 20` và mốc Boss xuống `16.5` trong `GameConfig.luau` để test nhanh): kiểm tra `TollBoss` và Cổng Vòm Đích + tự động reset chuyến mới sau `12 giây`.

## 2. Thay Thế Mô Hình 3D Mà Không Làm Hỏng Code (Tuần 2 – 3)
1. Ở chế độ Edit (chưa bấm Play), mở `View` -> `Command Bar`, dán nội dung file `STUDIO_COMMAND_BAR_BUILD_MAP.luau` và nhấn `Enter`.
2. Chỉnh sửa `Workspace.NightBus`:
   - Có thể thêm ghế da, rèm cửa rách, biển số xe Việt Nam, giá chở hàng trên nóc, đèn LED bảng tên tuyến đường.
   - Mọi Part trang trí thêm phải đặt `Anchored = false`, `CanCollide = false` và nối `WeldConstraint` vào `Chassis`.
   - **Tuyệt đối giữ nguyên tên:** `Chassis`, `DriverSeat`, `HeadlightLeft`, `HeadlightRight`, `RefuelPoint`, `WindowFolder` (`Window_1`..`Window_4`).
3. Ánh sáng chuẩn không tối mù trên Mobile:
   - Giữ `Lighting.Ambient = Color3.fromRGB(26, 31, 42)` và `Atmosphere.Density = 0.44` để điện thoại ngoài trời sáng vẫn nhìn rõ đường viền quốc lộ.

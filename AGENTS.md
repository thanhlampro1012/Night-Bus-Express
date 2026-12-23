# AGENTS.md — QUY TẮC KIẾN TRÚC & AI AGENT CHO ANTIGRAVITY IDE (GAME 01: NIGHT BUS EXPRESS)

Tệp này cung cấp ngữ cảnh chuẩn xác cho các AI Agent bên trong **Antigravity IDE (Anti IDE)** khi chỉnh sửa, mở rộng hoặc debug dự án **Chuyến Xe Đêm Xuyên Sương (`Night Bus Express`)**.

## 1. Kiến Trúc Rojo & Luau Strict Mode
- Tất cả tệp mã nguồn sử dụng phần mở rộng `.luau` và bật `--!strict` ở dòng đầu tiên (cấu hình trong `.luaurc`).
- Cây ánh xạ `default.project.json`:
  - `src/shared/` -> `ReplicatedStorage.Shared` (`GameConfig`, `PassengerConfig`, `Theme`, `MonetizationConfig`, `RemotesInit`)
  - `src/server/` -> `ServerScriptService.Server` (`Main.server`, `WorldBuilder`, `BusController`, `ChunkAndLootManager`, `MonsterDirector`, `DownedReviveManager`, `DataManager`, `MonetizationService`, `PassengerManager`, `RoadsideBuilder` và các module phụ)
  - `src/client/` -> `StarterPlayer.StarterPlayerScripts.Client` (`HUDController.client`, `AtmosphereAndAudio.client`)

## 2. Hợp Đồng Tên Bộ Phận 3D Bắt Buộc Giữ Nguyên (`3D Anchor Contract`)
Khi thay thế mô hình Greybox của `Workspace.NightBus` hoặc `Workspace.StartDepot` bằng Mesh 3D đẹp hơn, **KHÔNG ĐƯỢC ĐỔI TÊN** các Instance sau vì `BusController` và `WorldBuilder` truy xuất trực tiếp:
- `Workspace.NightBus` (`Model` có `PrimaryPart = Chassis`):
  - `Chassis` (`BasePart`, chứa `RootAttachment`, `BusAlignPosition`, `BusAlignOrientation`, `EngineSound`, `HornSound`, `SwitchSound`, `RepairSound`)
  - `DriverSeat` (`VehicleSeat` đọc `ThrottleFloat` và `SteerFloat` cho cả PC & Mobile)
  - `HeadlightLeft`, `HeadlightRight` (`BasePart` chứa `SpotLight` tên `BeamLight`, chiếu theo hướng `-Z`)
  - `RefuelPoint` (`BasePart` chứa `ProximityPrompt` tên `SupplyBusPrompt`)
  - `WindowFolder` (`Folder` chứa `Window_1`..`Window_4`, mỗi Part có Attribute `ArmorHealth: number` và `ProximityPrompt` tên `RepairWindowPrompt`)
- Lưu ý vật lý xe: Mọi chi tiết trang trí gắn thêm vào `NightBus` phải đặt `Anchored = false`, `CanCollide = false` (trừ sàn/tường chính) và hàn bằng `WeldConstraint` vào `Chassis`.

## 3. Quy Tắc Bảo Mật Server-Authoritative (Chống Exploit)
1. **Không cộng tiền/vật phẩm từ Client:** Client chỉ gửi yêu cầu hành động (`ToggleBusControl`, `SelectClassRequest`, `UseCarriedItemRequest`, `ShopPurchaseRequest`). Server tự xác thực khoảng cách (`<= 28 studs` quanh xe), trạng thái sống (`IsDowned ~= true`), cooldown và tồn kho.
2. **Chống farm đồ đầu trận:** Chỉ cấp lại `StarterItems` khi xe đang trong vùng an toàn đầu bến (`DistanceKm <= GameConfig.SAFE_CLASS_SWITCH_KM`) **và** `profile.ConsumedStarterThisRun == false`.
3. **Thanh toán Robux Idempotent:** Mọi gói trong `MarketplaceService.ProcessReceipt` bắt buộc kiểm tra `DataManager.HasProcessedReceipt`, đánh dấu `MarkReceiptProcessed` và gọi `DataManager.SavePlayer` trước khi trả về `Enum.ProductPurchaseDecision.PurchaseGranted`.

## 4. Lệnh Làm Việc Nhanh Trong Terminal Anti IDE
- Đồng bộ trực tiếp sang Roblox Studio: `rojo serve default.project.json`
- Đóng gói ra file Place độc lập: `rojo build default.project.json -o Night_Bus_Express_MVP.rbxlx`
- Kiểm tra lỗi code tĩnh: `selene src/`

## 5. Giọng văn và giao diện (từ bản 2.0)
- Chữ trong game viết như người nói: câu ngắn, không viết hoa cả dòng, không ngoặc vuông, không emoji, không dấu "|" ngăn cách.
- Màu và font lấy từ `src/shared/Theme.luau`. Không dùng font Gotham, không thêm bảng màu mới vào từng tệp.
- HUD trong chuyến chỉ giữ thứ cần nhìn khi lái. Mọi thứ khác đặt vào sổ xe.
- Lời khách nằm trong `PassengerConfig.luau`. Kẻ giả dạng phải có manh mối trong câu `Hail`, và giao diện không được tô màu làm lộ.

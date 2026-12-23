# BÁO CÁO KIỂM ĐỊNH CHẤT LƯỢNG & NHẬT KÝ NÂNG CẤP v2.2 (GAME 01)

## 1. Các Lỗi Nghiêm Trọng Đã Phát Hiện & Triệt Tiêu Hoàn Toàn

1. **[CRITICAL] Lỗi Rơi Xuống Vực Vô Tận Khi Chết Hoặc Vào Phòng Muộn:**
   - *Nguyên nhân bản cũ:* `DepotSpawn` đặt cố định tại `Z = 8`, trong khi `ChunkAndLootManager` xóa toàn bộ mặt đường phía sau xe (`currentChunkIdx - 2`). Người chơi bị quái hạ gục ở `30 KM` (`Z = -3000`) sẽ hồi sinh về `Z = 8` hoặc lọt xuống khoảng không và kẹt vĩnh viễn cách đội hàng ngàn studs.
   - *Đã khắc phục:* Bổ sung module mới `src/server/DownedReviveManager.luau` chặn trạng thái `Dead`, chuyển người chơi sang trạng thái **Gục Ngã (`IsDowned`)** có `ProximityPrompt` để đồng đội cứu tại chỗ (Class `Medic` cứu hồi `85 HP`), đồng thời tự động dịch chuyển người chơi mới kết nối thẳng vào khoang `NightBus`.

2. **[CRITICAL] Lỗi Treo Phòng Sau Khi Thắng Hoặc Thua (`GameEnded = true` Softlock):**
   - *Nguyên nhân bản cũ:* Khi cán mốc `80 KM` hoặc vỡ khung xe (`ChassisHealth <= 0`), Server đặt `GameEnded = true` rồi dừng vĩnh viễn, buộc toàn bộ người chơi phải thoát phòng tìm server mới.
   - *Đã khắc phục:* Bổ sung chu trình `scheduleNewExpedition()` tự động nghỉ `12 giây`, reset toàn bộ Xe Khách, Quốc lộ, Quái vật và đưa cả đội về Bến Xuất Phát (`0.0 KM`) cho chuyến tiếp theo.

3. **[EXPLOIT] Lỗ Hổng Đổi Class Liên Tục Giữa Đường Để Farm Xăng / Sắt Vô Hạn:**
   - *Nguyên nhân bản cũ:* Sự kiện `SelectClassRequest` luôn gọi `ApplyStarterClassToPlayer` ghi đè túi đồ bằng `StarterItems` bất kể thời điểm nào. Người chơi có thể đứng cạnh bình xăng bấm chọn `Driver` -> đổ `+35% Xăng` -> bấm chọn lại `Driver` -> có xăng, ắc-quy, tấm sắt và máu vô hạn 100% miễn phí.
   - *Đã khắc phục:* Gắn cờ `ConsumedStarterThisRun` và giới hạn vùng `SAFE_CLASS_SWITCH_KM = 1.5 KM`. Sau khi đã tiêu hao vật phẩm lên xe hoặc chạy quá `1.5 KM`, đổi Class chỉ đổi chỉ số nội tại mà không cấp lại vật phẩm miễn phí cho tới chuyến mới.

4. **[MONETIZATION] Rủi Ro Mất Đơn Hoặc Lặp Đơn `ProcessReceipt` & Thiếu Gói Trong Shop UI:**
   - *Đã khắc phục:* Lưu danh sách 50 `PurchaseId` gần nhất vào `DataStore`, gọi `SavePlayer` ngay khi giao vật phẩm Robux, trả về `NotProcessedYet` nếu chưa khớp cấu hình ID, và cập nhật `HUDController` thành `ScrollingFrame` có nút đóng `[X]`, `UIScale` co giãn mượt trên điện thoại nhỏ, hiển thị đủ cả 3 Gamepass và 3 Developer Products.

5. **[GAMEPLAY & AUDIO] Bổ Sung Đầy Đủ Boss Cuối `TollBoss` 80 KM, 8 Biến Thể Trạm Dừng & Âm Thanh 3D:**
   - *Đã khắc phục:* Lập trình hoàn chỉnh `TollBoss` (`420 HP`) xuất hiện ở `76.5 KM` trước Cổng Trạm Thu Phí `80 KM`, thanh máu `BillboardGui` trên mọi quái vật, kiến trúc đặc trưng cho các trạm dừng (trụ xăng, bàn quán phở, bãi container, chòi kiểm lâm, trạm biến áp, cổng vòm đích) và hệ thống `Sound` 3D (động cơ thay đổi pitch theo tốc độ, còi xe, công tắc đèn pha, tiếng búa hàn cửa, tiếng đánh cận chiến).

## 2. Gia Cố Bổ Sung Bản v2.1 – v2.2 (Production & Full MVP Polish)
6. **[PHYSICS & ANTI-EXPLOIT] Khóa `SetNetworkOwner(nil)` & `Massless = true` cho `NightBus`:** Chống giật lag đồng bộ vật lý khi tài xế mạng yếu và chặn hoàn toàn exploit dịch chuyển xe tới `80 KM`.
7. **[GAMEPLAY MVP] Bổ sung Chướng Ngại Vật Quốc Lộ (`RoadObstacles`) & Bậc Thang Cửa Xe (`DoorStep`):** Hoàn thiện đúng mô tả GDD cho cơ chế bật đèn pha soi vật cản & đánh lái `A/D`, đồng thời giúp người chơi đi bộ thẳng lên cửa xe không cần bấm Nhảy.
8. **[DATASTORE & ROBUX GUARD] Bảo vệ `LoadedFromStore`, khóa nhảy R15/R6 (`JumpHeight` + `Jumping`) & Chặn mua nhầm gói tiêu hao khi xe/đội đang đầy `100%`.**

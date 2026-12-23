# Nhật ký thay đổi

## Bản 2.0, Khách đi đêm (23/12/2026)

**Thêm mới**
- 16 người khách với lời thoại riêng, trạm lên, trạm xuống, tiền vé và quà. Có kẻ giả dạng người.
- Sổ hành khách lưu lại những ai đã đi cùng, thêm thành tích "Khách quen".
- Nhà cửa có biển hiệu, cột điện, ruộng, cây dừa, cây thông, núi và tám trạm dừng dựng riêng.
- Tấm vé cuối chuyến ghi số km, thời gian và tên những người đã đưa về tới nơi.
- Hết xăng giữa đường: có xe tải ghé cho xăng một lần, không ai đổ thêm thì hết chuyến.

**Làm lại**
- Giao diện: dải lộ trình, bốn vạch đồng hồ, ba ô đồ, phụ đề lời khách, sổ xe sáu mục. Chữ trên điện thoại giữ cỡ thật, nút bấm từ 44 px trở lên.
- Ánh sáng ban đêm sáng hơn, nhìn rõ đường và xe. Xe có kính hậu sáng đèn, tên nhà xe ở hông và đuôi.
- Toàn bộ câu chữ trong game.
- Ảnh bìa, icon dựng từ chính cảnh trong game.

**Cân bằng**
- Trước đây giữ phím W là qua đủ 80 km trong hơn 2 phút, không cần dừng. Giờ xe chậm hơn và xăng tốn thật, giữ W thì xe hỏng quanh km 32.
- Đỗ dưới đèn trạm thì quái ra thưa hơn 2,4 lần. Đánh trúng quái thì nó khựng lại một nhịp.

**Sửa lỗi**
- Mũi tên chỉ trạm đầu tiên trước đây hiện sau khi xe đã chạy qua trạm.
- Món Robux chưa có ID thì ẩn đi thay vì bấm vào không có gì.

**Đã kiểm tra**
- Chạy 6 chuyến bằng tài xế tự động trong môi trường mô phỏng Roblox Studio: 5 chuyến về tới nơi, mỗi chuyến 7 phút 39 tới 8 phút 56, một chuyến gãy khung ở km 78. Không có lỗi hay cảnh báo.
- Soi giao diện ở 1280x720, 1600x900 và điện thoại 844x390.
- `selene`: 0 lỗi. `verify_project.py`: đạt, 22 module, 21 RemoteEvent.
- Chưa có người thật chơi thử trong Roblox Studio ở bản này, cũng chưa thử nhiều máy vào cùng phòng.

---

# Các bản trước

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

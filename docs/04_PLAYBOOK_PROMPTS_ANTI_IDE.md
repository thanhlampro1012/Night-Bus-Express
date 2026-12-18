# PLAYBOOK PROMPTS MẪU DÀNH RIÊNG CHO ANTIGRAVITY IDE (GAME 01)

Khi mở thư mục này trong **Antigravity IDE**, AI sẽ tự động đọc `AGENTS.md`. Bạn có thể copy-paste trực tiếp các prompt dưới đây để nhờ AI trong Anti IDE mở rộng game nhanh và sạch lỗi:

### Prompt 1 — Thêm Hệ Thống Thời Tiết Mưa Bão & Sấm Chớp Ngẫu Nhiên
> "Đọc `AGENTS.md`, `src/shared/GameConfig.luau` và `src/client/AtmosphereAndAudio.client.luau`. Hãy thêm sự kiện Mưa Đêm & Chớp Sáng mỗi 20–35 KM: tạo hạt mưa nhẹ bám quanh Camera trên Client để không gây lag điện thoại, và mỗi khi có chớp sáng trên bầu trời thì tầm nhìn sương mù thoáng ra 1.5 giây kèm tiếng sấm xa."

### Prompt 2 — Thêm Skin Xe Khách Mở Bằng Vé Vàng
> "Đọc `AGENTS.md`, `src/server/DataManager.luau`, `src/server/WorldBuilder.luau` và `src/client/HUDController.client.luau`. Hãy thêm tính năng mua và đổi 3 Skin màu sơn cho `Workspace.NightBus` bằng Vé Vàng (Xe Đò Vàng Cổ Điển - Mặc định, Xe Quân Sự Xanh Rêu - 150 Vé, Xe Bọc Thép Đen Neon - 350 Vé), lưu vào `PlayerProfile` và áp dụng màu của người đang ngồi vào `DriverSeat`."

### Prompt 3 — Thêm Chướng Ngại Vật Xe Hỏng Chắn Làn Đường
> "Đọc `src/server/ChunkAndLootManager.luau` và `src/server/BusController.luau`. Hãy sinh ngẫu nhiên 1–2 xác ô tô rỉ sét nằm chắn nửa làn trái hoặc nửa làn phải trên mỗi `RoadChunk` từ mốc `5 KM` trở đi. Nếu `NightBus` va chạm trực diện ở tốc độ `> 25` thì giảm `15 ChassisHealth` và giảm tốc xe, buộc tài xế phải đánh lái `A/D` lách qua."

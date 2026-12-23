# 🚌 GAME 01: CHUYẾN XE ĐÊM XUYÊN SƯƠNG (*NIGHT BUS EXPRESS* — v1.2 FULL EDITION)

<p align="center">
  <img src="assets/thumbnail_main_16x9.png" alt="Night Bus Express — 80 KM Co-op Survival Cover" width="100%" />
</p>

> **Vượt 80 KM quốc lộ sương mù lúc nửa đêm cùng tổ đội 1–4 người — giữ xăng, giữ điện, rọi đèn pha xua Bóng Đen, tắt đèn cắt đuôi Dị Vật Mù Sáng, bấm còi đẩy lùi Băng Quái Đèo Tuyết và sống sót chạm tới Bình Minh!**

Bộ mã nguồn hoàn chỉnh (100% Luau `--!strict`, **18 module**, **20 RemoteEvents**, **0 lỗi Selene**) của **Game 1: Chuyến Xe Đêm Xuyên Sương** — thể loại *Co-op Expedition Survival* 1–4 người chơi (miễn phí 100% Free-to-Play, hỗ trợ 3 mức đồ họa tối ưu cho cả PC & Mobile RAM 2–3 GB).

---

## 🎨 Bộ Ảnh Bìa & Biểu Tượng Roblox (`assets/`)

Bộ artwork chuẩn kích thước **Roblox Creator Hub**, sẵn sàng tải thẳng lên trang Experience để thu hút người chơi ngay từ cái nhìn đầu tiên:

| Tệp ảnh | Kích thước | Công dụng trên Roblox | Xem trước |
| :--- | :---: | :--- | :---: |
| [`assets/game_icon_1x1.png`](assets/game_icon_1x1.png) | `1024 × 1024` (1:1) | **Game Icon** nổi bật trên PC & Mobile | <img src="assets/game_icon_1x1.png" alt="Night Bus Express Game Icon" width="140" /> |
| [`assets/thumbnail_main_16x9.png`](assets/thumbnail_main_16x9.png) | `1920 × 1080` (16:9) | **Thumbnail #1** (Ảnh bìa chính & Banner) | <img src="assets/thumbnail_main_16x9.png" alt="Night Bus Express Main Thumbnail" width="240" /> |
| [`assets/thumbnail_snowpass_16x9.png`](assets/thumbnail_snowpass_16x9.png) | `1920 × 1080` (16:9) | **Thumbnail #2** (Đèo Bão Tuyết & Cầu Bão Sét) | <img src="assets/thumbnail_snowpass_16x9.png" alt="Night Bus Express Snow Pass Thumbnail" width="240" /> |

---

## 1. Cách Chơi Thử & Phát Triển Ngay

1. **Chơi thử tức thì (không cần cài công cụ):**
   - Mở trực tiếp file [`Night_Bus_Express_MVP.rbxlx`](Night_Bus_Express_MVP.rbxlx) bằng **Roblox Studio** → bấm **`Play (F5)`** (hoặc bật *Device Emulator* kiểm thử trên Mobile).
2. **Phát triển đồng bộ trực tiếp trong Antigravity IDE / VS Code (Rojo):**
   ```powershell
   $env:PATH = "$env:USERPROFILE\.rokit\bin;$env:PATH"
   rojo serve default.project.json
   ```
3. **Đóng gói lại & Kiểm định chất lượng toàn dự án:**
   ```powershell
   $env:PATH = "$env:USERPROFILE\.rokit\bin;$env:PATH"
   rojo sourcemap default.project.json --output sourcemap.json
   rojo build default.project.json -o Night_Bus_Express_MVP.rbxlx
   python tools/build_package_rbxmx.py
   selene src/
   python tools/verify_project.py
   ```

---

## 2. Tính Năng Nổi Bật Đã Hoàn Thiện (v1.2)
- **Vòng lặp sinh tồn 80 KM + Chế Độ Vô Tận (`Endless 80+ KM`) + Độ Khó Ác Mộng (`+50% Vé Vàng`) + Hợp Đồng Hàng Hóa (`+100 Vé`)**: Co giãn độ khó tự động theo quy mô đội (1–4 người), bảo vệ quyền đổi chế độ tại Bến cho Tài Xế đang cầm lái & tự động nhường ghế nếu Tài Xế AFK quá `45s`.
- **Đồ họa 3D Hero & Cảm giác lái chân thực (3 Mức Đồ Họa)**: Tùy chọn **`Thấp (Mobile FPS)` / `Trung Bình` / `Cao (Điện Ảnh)`** lưu bền vững; bánh xe quay theo tốc độ, vô-lăng & cần gạt mưa chuyển động thực, thân xe nghiêng (`Body Roll`) & nhún (`Pitch`) theo ga/phanh/đánh lái, chùm đèn pha volumetric, đồng hồ táp-lô 3D sống và cảnh Bình Minh dần ló dạng ở chặng `75–80 KM`.
- **Hệ sinh thái tuyến đường đa dạng**: 8 Trạm dừng kiến trúc riêng mỗi `10 KM`, Tuyến **Đèo Bão Tuyết (`30 KM+`)**, Cụm 2 **Đường Hầm Tối Đen (`45.5–53 KM`)**, Cụm 2 **Cầu Bão Sét Đứt Gãy (`60.5–68 KM`)**, Sự kiện ngẫu nhiên ven đường các mốc lẻ (`15–75 KM`), và **Thương Nhân Ven Đường** tại Trạm `40 KM` & `70 KM`.
- **5 Loài Quái Sương Mù + Boss 2 Giai Đoạn**: *Bóng Đen* (sợ Đèn Pha/Đèn Pin UV/Pháo Sáng), *Kẻ Bám Kính* (phục kích trong Hầm Tối nếu tắt đèn), *Dị Vật Mù Sáng* (tắt Đèn Pha để cắt đuôi), *Băng Quái Đèo Tuyết* (khắc chế bằng Còi Xe `[H]`), và *Thực Thể Trạm Thu Phí* (Phase 2 Cuồng Nộ `< 50% HP`).
- **Trang bị, Co-op & Meta-Progression**: 4 Class (*Tài Xế*, *Trinh Sát*, *Y Tá*, *Thợ Máy*), 4 Sơn xe (gồm cả Skin Danh Dự *Chiến Xa Huyết Nguyệt* mở khóa bằng chiến thắng Ác Mộng), Garage Nâng Cấp Lv.0–5 (cập nhật cản thép 3D), 3 Trang bị cầm tay (*Xà Beng*, *Đèn Pin UV*, *Pháo Sáng*), Kho Đồ Chung 8 ô, Bảng Sinh Lực Tổ Đội + Highlight cứu hộ 3D, Quick Ping `[G]`, Về Xe Khẩn Cấp `[B]`, Sổ Tay Hướng Dẫn `[?]`, 6 Thành Tựu Nội Bộ, Chuỗi Điểm Danh 7 Ngày, 3 Nhiệm Vụ Ngày, 3 Giftcode (`NIGHTBUS80`, `FOGDRIVER`, `SNOWPASS11`), và 2 Bảng Xếp Hạng 3D (*Top KM* & *Speedrun 80 KM*).

---

## 3. Checklist Chuyển Trạng Thái Phát Hành Chính Thức (`LIVE`)
Hiện dự án đang ở chế độ Test Studio (`DEV_FREE_TEST_IN_STUDIO = true`, miễn phí hoàn toàn khi test). Khi sẵn sàng đăng công khai lên **Roblox Creator Hub**:
1. Điền **6 ID thật** (3 Gamepass + 3 Developer Product) vào [`src/shared/MonetizationConfig.luau`](src/shared/MonetizationConfig.luau) và đổi `DEV_FREE_TEST_IN_STUDIO = false`.
2. *(Tùy chọn)* Điền **5 Badge ID thật** (`First10KM`, `SnowPass30KM`, `Victory80KM`, `Endless100KM`, `NightmareVictory80KM`) vào `GameConfig.BADGES` trong [`src/shared/GameConfig.luau`](src/shared/GameConfig.luau).
3. Đổi `DATASTORE_NAME` trong [`src/server/DataManager.luau`](src/server/DataManager.luau) thành `"NightBus_PlayerData_LIVE_v1"` để mở kho dữ liệu sạch cho ngày ra mắt.
4. Chạy lại bộ lệnh đóng gói & kiểm định ở Mục 1 rồi làm theo hướng dẫn từng bước tại [`HUONG_DAN_PUBLISH_ROBLOX_CHI_TIET.md`](HUONG_DAN_PUBLISH_ROBLOX_CHI_TIET.md) để **Publish to Roblox** (bật `Enable Studio Access to API Services` trong *Game Settings → Security*).

---

## 4. Cấu Trúc Thư Mục Dự Án (18 Module Luau Strict)

```text
Game_01_Night_Bus_Express/
├── AGENTS.md                                    # Hợp đồng 3D Anchor & Quy tắc bảo mật cho AI Agent
├── README.md                                    # Giới thiệu game, bộ ảnh bìa & Hướng dẫn khởi chạy
├── HUONG_DAN_PUBLISH_ROBLOX_CHI_TIET.md         # Hướng dẫn 7 bước chi tiết Publish lên Roblox Public
├── GDD_CHI_TIET_CHUYEN_XE_DEM.md                # Tài liệu thiết kế game (GDD)
├── BAO_CAO_KIEM_DINH_VA_CHANGELOG.md            # Báo cáo kiểm định & lịch sử nâng cấp
├── assets/                                      # Bộ ảnh bìa 16:9 & Game Icon 1:1 chuẩn Roblox Creator Hub
│   ├── game_icon_1x1.png                        # Icon vuông 1024x1024
│   ├── thumbnail_main_16x9.png                  # Ảnh bìa chính 1920x1080
│   └── thumbnail_snowpass_16x9.png              # Thumbnail Đèo Bão Tuyết & Cầu Bão Sét 1920x1080
├── default.project.json / sourcemap.json        # Cấu hình & cây ánh xạ Rojo
├── rokit.toml / selene.toml / .luaurc           # Toolchain, Linter & Luau Strict Mode
├── Night_Bus_Express_MVP.rbxlx                  # File Place hoàn chỉnh mở thẳng bằng Roblox Studio (F5)
├── Night_Bus_Express_Package.rbxmx              # Gói Model nhúng nhanh vào Place có sẵn
├── tools/
│   ├── build_package_rbxmx.py                   # Đồng bộ 18 script từ src/ sang gói .rbxmx
│   └── verify_project.py                        # Tự kiểm định Strict, 20 RemoteEvents & đồng bộ XML
└── src/
    ├── shared/                                  # GameConfig, MonetizationConfig, RemotesInit
    ├── server/                                  # Main, WorldBuilder, BusController, ChunkAndLootManager,
    │                                            # MonsterDirector, DownedReviveManager, DataManager,
    │                                            # MonetizationService, DailyQuestManager, LeaderboardManager,
    │                                            # GearManager, LobbyQueueManager, AnalyticsManager
    └── client/                                  # HUDController, AtmosphereAndAudio
```

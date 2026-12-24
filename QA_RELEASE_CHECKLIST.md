# Release Checklist — Night Bus Express (Chuyến Xe Đêm Xuyên Sương)

Danh sách kiểm tra kỹ thuật, playtest Studio và chuẩn bị media DevOrbit trước khi publish public.
*(Hướng dẫn chi tiết xem thêm [HUONG_DAN_PUBLISH_ROBLOX_CHI_TIET.md](HUONG_DAN_PUBLISH_ROBLOX_CHI_TIET.md).)*

## 1. Kiểm tra tự động
- [x] `Python 3.13`, `Rojo 7.4.4`, `Selene 0.27.1`, `luau-lsp`.
- [x] Đồng bộ 3 lớp (`src/`, `Night_Bus_Express_MVP.rbxlx`, `Night_Bus_Express_Package.rbxmx`, `sourcemap.json`).
- [x] `python -X utf8 tools/verify_project.py` đạt **`[VERIFY PASSED]`**, `0 : any`, `0` API deprecated (`AwardBadgeAsync`, `IsFriendsWithAsync`), `Selene 0/0`, `Rojo OK`, **`luau-lsp` 0 lỗi**.
- [x] CI `.github/workflows/ci.yml` tự cài Rokit `v1.2.0` + `luau-lsp` và chạy kiểm định mỗi lần push.
- [x] `DataManager.luau` có `SessionLock` (TTL 300s), `IsLoading`, `IsReady`, `UpdateAsync` và lưu bền `ProcessedReceipts` (FIFO 50 ID).

## 2. Playtest Matrix (Roblox Studio / Private Server)
- [ ] **Khởi hành & 4 Class:** Đổi Class (`Driver`, `Scout`, `Medic`, `Mechanic`), chọn sơn xe, nâng cấp Garage tại Bến (`<= 1.5 KM`).
- [ ] **Quốc lộ 80 KM & Tuyến Đèo Bão Tuyết (`>= 30 KM`):** Đèn pha UV `[F]`, còi xe `[H]` khắc chế Băng Quái, Hầm Tối Đen, Cầu Sập Sấm Sét.
- [ ] **Co-op 2P–4P:** Cấp cứu đồng đội gục, Kho Đồ Chung, Quick Ping, `LobbyQueueManager` tách server, thưởng bạn bè (`IsFriendsWithAsync`).
- [ ] **Boss 80 KM & Endless Mode:** Hạ/vượt `TollBoss` tại cổng 80 KM, kiểm tra Speedrun BXH & Giftcode `SNOWPASS11`.

### Device Emulator (bắt buộc kiểm cả **VI** và **EN**)
| Cỡ màn hình | Chế độ | Kiểm tra chính | VI | EN |
| :--- | :--- | :--- | :---: | :---: |
| `320×568` | Dọc · Touch | Nút lái xe / đèn pha / còi xe / Shop không cắt chữ | [ ] | [ ] |
| `390×844` | Dọc · Touch | Không vướng thumbstick/jump, đồng hồ Xăng/Pin rõ | [ ] | [ ] |
| `844×390` | Ngang · Touch | Roblox topbar inset không che bảng Shop / Tổng kết chuyến | [ ] | [ ] |
| `768×1024` | iPad | Quan sát tốt góc nhìn buồng lái và đường phía trước | [ ] | [ ] |
| `1920×1080` | PC | Ánh sáng sương mù, sấm chớp, tuyết rơi, BXH tại Bến | [ ] | [ ] |

## 3. Asset ID, Badge ID & Place ID trước khi Publish LIVE
Điền đủ **6 Asset ID** vào [MonetizationConfig.luau](src/shared/MonetizationConfig.luau) và đổi **`DEV_FREE_TEST_IN_STUDIO = false`**:

| Loại | Key | Giá | ID |
| :--- | :--- | :---: | :---: |
| GamePass | `VIP_MechanicClass` | 149 R$ | `0` |
| GamePass | `UVHeadlightPass` | 99 R$ | `0` |
| GamePass | `DoubleTicketsPass` | 199 R$ | `0` |
| DevProduct | `ReviveSelfOrTeam` | 39 R$ | `0` |
| DevProduct | `EmergencySupplyDrop` | 29 R$ | `0` |
| DevProduct | `TicketPack250` | 99 R$ | `0` |

Điền thêm trong [GameConfig.luau](src/shared/GameConfig.luau):
- **5 Badge IDs** trong `GameConfig.BADGES`: `First10KM`, `SnowPass30KM`, `Endless100KM`, `Victory80KM`, `NightmareVictory80KM`.
- **`GAMEPLAY_PLACE_ID`** (nếu tách riêng Place Sảnh Chờ 20 người).

Chạy cổng kiểm tra cuối trước khi mở public:
```powershell
rojo build default.project.json -o Night_Bus_Express_MVP.rbxlx; rojo sourcemap default.project.json --output sourcemap.json; python -X utf8 tools/build_package_rbxmx.py; python -X utf8 tools/verify_project.py --release
```

## 4. Ảnh thật & Clip cho Roblox / DevOrbit
- [ ] Đối chiếu Icon `512×512` và 3 ảnh in-game thật (`16:9`) trong `assets/`.
- [ ] Quay 1 clip `10–15s` cảnh lái xe xuyên bão tuyết + bật đèn pha/còi xe xua quái.
- [ ] Thay ảnh `D:\GITHUB\DevOrbit\media\covers\night-bus-express.jpg`, sau đó chạy trong `D:\GITHUB\DevOrbit`:
```powershell
python scripts/media_variants.py; python scripts/media_variants.py --check
```
- [ ] Bật API Services trên bản thử riêng, test `SessionLock` & `ProcessReceipt`, mở Public sau khi PASS hết.

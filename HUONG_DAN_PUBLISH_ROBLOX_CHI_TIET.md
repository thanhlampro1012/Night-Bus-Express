# HƯỚNG DẪN CHI TIẾT TỪNG BƯỚC PUBLISH GAME "NIGHT BUS EXPRESS" LÊN ROBLOX CHÍNH THỨC

Tài liệu này hướng dẫn từng thao tác cụ thể từ lúc mở file test trong **Roblox Studio** cho đến khi chuyển trạng thái **`LIVE`** và mở công khai (**Public**) để mọi người chơi toàn cầu (PC & Mobile) có thể vào chơi **Chuyến Xe Đêm Xuyên Sương (`Night Bus Express`)**.

> **Chi phí xuất bản:** **0 đồng (Hoàn toàn miễn phí)**. Bạn chỉ cần tài khoản Roblox thông thường + **Roblox Studio**.

---

## TỔNG QUAN LỘ TRÌNH 7 BƯỚC

| Bước | Nội dung chính | Thời gian dự kiến |
| :--- | :--- | :--- |
| **Bước 1** | Playtest kiểm tra thực tế trong Roblox Studio (PC + Mobile) & chụp ảnh Icon/Thumbnail | 10 phút |
| **Bước 2** | Publish bản nháp **Private** lần đầu & bật quyền `API Services` + giới hạn `4` người/phòng | 5 phút |
| **Bước 3** | Tạo **3 Gamepass**, **3 Developer Product** & *(tùy chọn)* **5 Badge** trên Creator Hub | 10 phút |
| **Bước 4** | Điền ID thật, bật cấu hình `LIVE_v1`, build lại `.rbxlx` & ghi đè lên Roblox | 5 phút |
| **Bước 5** | Điền bảng **Maturity & Compliance** (bắt buộc để mở Public) & trang trí trang game | 10 phút |
| **Bước 6** | Bật **Public** & kiểm tra thực tế bằng App Roblox (PC / Điện thoại) | 5 phút |
| **Bước 7** | Theo dõi chỉ số vận hành (`Analytics`) & xử lý lỗi thường gặp | Sau ra mắt |

---

## BƯỚC 1: PLAYTEST THỰC TẾ & CHỤP ẢNH TRONG ROBLOX STUDIO

Trước khi đăng lên mạng, hãy tự trải nghiệm 1 chuyến để chắc chắn mọi thứ mượt theo đúng ý bạn:

1. Mở trực tiếp tệp **`Night_Bus_Express_MVP.rbxlx`** bằng **Roblox Studio**.
2. Bật cửa sổ **Output** để theo dõi log lỗi (nếu có): trên thanh menu chọn **`View` → `Output`**.
3. Nhấn **`Play` (phím `F5`)** và kiểm tra nhanh theo checklist sau:
   - [ ] **Cửa sổ Output:** Không có dòng lỗi màu đỏ; thấy dòng `[NightBusExpress - Server v1.1 - Tuyen Deo Bao Tuyet] Khoi tao thanh cong!`.
   - [ ] **Âm thanh (7 Audio IDs):** Ngồi vào Ghế Lái, chạy xe, bấm đèn `[F]`, bấm còi `[H]`, hàn cửa, vung Xà Beng để kiểm tra tất cả âm thanh đều kêu rõ (nếu có âm thanh nào báo lỗi quyền riêng tư trên Output, ghi lại tên để đổi ID ngay).
   - [ ] **Cảm giác lái & 3 Mức Đồ Họa:** Mở `CLASS & SHOP`, bấm đổi thử 3 mức **`THẤP` → `TRUNG BÌNH` → `CAO`**; kiểm tra bánh xe xoay, vô-lăng xoay, cần gạt mưa, thân xe nghiêng khi đánh lái và đồng hồ táp-lô 3D sống.
   - [ ] **3 Trang bị cầm tay:** Thử `Crowbar` (Xà Beng), `UVFlashlight` (Đèn Pin UV chiếu thẳng về phía trước) và `RoadFlare` (ném Pháo Sáng đỏ).
   - [ ] **Giftcode & Meta:** Nhập thử `NIGHTBUS80` (+75 Vé), `FOGDRIVER` (+50 Vé), `SNOWPASS11` (+60 Vé); thử nâng cấp Garage hoặc chọn Skin/Class.
   - [ ] **Giao diện Mobile:** Chọn tab **`Test` → `Device`** → chọn thử `iPhone 14` hoặc `Samsung Galaxy` để kiểm tra toàn bộ nút HUD, `SquadStatusPanel`, Sổ Tay `[?]` và `QuickPing [G]` gọn gàng, không che Joystick.
4. **Kiểm tra bộ ảnh Icon & Thumbnail đã dựng sẵn trong `assets/` (có thể chụp thêm screenshot in-game nếu muốn):**
   - **Game Icon (`1024×1024 px`):** [`assets/game_icon_1x1.png`](assets/game_icon_1x1.png) — mũi Xe Khách Đêm bọc thép rọi đèn pha + Quái Sương Mù phía sau, chữ `NIGHT BUS / 80 KM` siêu rõ trên điện thoại.
   - **Thumbnail #1 (`1920×1080 px`):** [`assets/thumbnail_main_16x9.png`](assets/thumbnail_main_16x9.png) — ảnh bìa chính có logo `NIGHT BUS EXPRESS — 80 KM SURVIVAL`, tổ đội dùng Đèn Pin UV & Pháo Sáng.
   - **Thumbnail #2 (`1920×1080 px`):** [`assets/thumbnail_snowpass_16x9.png`](assets/thumbnail_snowpass_16x9.png) — cảnh hành động Đèo Bão Tuyết & Cầu Bão Sét chạm trán Băng Quái và Thực Thể Trạm Thu Phí.
   - *(Tùy chọn)* Bạn có thể chụp thêm 1–2 ảnh thực tế trong Studio (`1920×1080 px`) để làm Thumbnail #3, #4 cho người chơi xem giao diện trong game.

---

## BƯỚC 2: PUBLISH BẢN NHÁP (PRIVATE) & CẤU HÌNH QUYỀN SERVER

Bạn cần Publish 1 bản nháp ở chế độ **Private** trước thì trang Creator Hub mới tạo ID cho Experience để bạn tạo Gamepass / Product / Badge.

1. Trong Roblox Studio (đang mở `Night_Bus_Express_MVP.rbxlx`), nhấn **`File` → `Publish to Roblox...`**.
2. Điền thông tin cơ bản:
   - **Name:** `Night Bus Express 🚌 Chuyến Xe Đêm 80 KM` *(hoặc tên thương hiệu bạn chọn)*.
   - **Description:** *(Có thể tạm để ngắn, sẽ hoàn thiện đẹp ở Bước 5)*.
   - **Creator:** Chọn `Me` (tài khoản cá nhân) hoặc `Group` (nếu làm theo nhóm).
   - **Devices:** Tích chọn `Computer`, `Phone`, `Tablet` *(có thể tích thêm Console nếu muốn)*.
3. Nhấn **`Create`** để tải lên Roblox (mặc định sẽ ở trạng thái **Private** — chỉ mình bạn thấy).
4. **Cấu hình bắt buộc ngay trong Studio (`Home` → `Game Settings`):**
   - Tab **`Security`**:
     - Bật **`Enable Studio Access to API Services` = ON** *(bắt buộc để DataStore lưu Vé Vàng, Bảng Xếp Hạng 3D và Badge hoạt động)*.
   - Tab **`Places`** → bấm vào Place chính (`Edit`):
     - **Maximum Player Count:** đặt **`4`** *(tối ưu đúng thiết kế tổ đội 1–4 người; chỉ đặt `20` nếu sau này bạn bật `GameConfig.ENABLE_LOBBY_QUEUE = true` cho Place Sảnh Chờ riêng)*.
   - Tab **`Permissions`**: tạm giữ **`Private`** cho tới Bước 6.
   - Nhấn **`Save`**.

---

## BƯỚC 3: TẠO 6 GÓI MONETIZATION & 5 BADGE TRÊN ROBLOX CREATOR HUB

Truy cập trình duyệt web vào **[create.roblox.com](https://create.roblox.com)** → Đăng nhập → Chọn **`Creations`** → bấm vào Experience **`Night Bus Express`** vừa tạo ở Bước 2.

### 3A. Tạo 3 Gamepasses (Mua 1 lần — Vĩnh viễn)
Vào menu bên trái: **`Monetization` → `Passes` → `Create a Pass`**. Lần lượt tạo 3 gói:

| Khóa trong code | Tên gợi ý hiển thị trên Roblox | Giá Robux đề xuất | Cách lấy ID sau khi tạo |
| :--- | :--- | :---: | :--- |
| `VIP_MechanicClass` | `VIP Thợ Máy Bậc Thầy` | `149` | Mở Pass vừa tạo → bật **`Sales` → `Item for Sale`** → điền giá → Save → bấm dấu `...` chọn **`Copy Asset ID`** (hoặc lấy dãy số trên thanh địa chỉ URL). |
| `UVHeadlightPass` | `Đèn Pha UV & Cốp Rộng (5 Ô)` | `99` | Tương tự như trên. |
| `DoubleTicketsPass` | `Nhân Đôi Vé Vàng (x2)` | `199` | Tương tự như trên. |

### 3B. Tạo 3 Developer Products (Mua tiêu hao nhiều lần)
Vào menu bên trái: **`Monetization` → `Developer Products` → `Create a Developer Product`**. Lần lượt tạo 3 gói:

| Khóa trong code | Tên gợi ý hiển thị trên Roblox | Giá Robux đề xuất | Cách lấy ID sau khi tạo |
| :--- | :--- | :---: | :--- |
| `ReviveSelfOrTeam` | `Hồi Sinh Cả Đội Ngay Trên Xe` | `39` | Bấm vào dấu `...` trên dòng Product vừa tạo → **`Copy Asset ID`** (hoặc bấm vào xem số **Product ID**). |
| `EmergencySupplyDrop` | `Tiếp Tế Đầy 100% Xăng & Ắc-Quy` | `29` | Tương tự như trên. |
| `TicketPack250` | `Gói +250 Vé Vàng` | `99` | Tương tự như trên. |

> **Lưu ý:** Toàn bộ logic trao quà an toàn (`ProcessReceipt` idempotent chống trừ tiền 2 lần & lưu DataStore tức thì) đã được code hoàn chỉnh trong `src/server/MonetizationService.luau`.

### 3C. *(Tùy chọn — Miễn phí)* Tạo 5 Huy Hiệu (Badges)
Roblox cho phép tạo miễn phí **5 Badge mỗi ngày** (không tốn Robux). Vào **`Engagement` → `Badges` → `Create a Badge`**, tạo 5 huy hiệu và ghi lại 5 **Badge ID**:

| Khóa trong `GameConfig.BADGES` | Tên huy hiệu | Điều kiện tự trao trong game |
| :--- | :--- | :--- |
| `First10KM` | `Trạm Xăng Đầu Tiên (10 KM)` | Vượt mốc `10 KM` lần đầu |
| `SnowPass30KM` | `Vượt Đèo Bão Tuyết (30 KM)` | Chạm mốc `30 KM` |
| `Victory80KM` | `Chinh Phục Tuyến Đêm (80 KM)` | Hoàn thành hành trình `80 KM` |
| `Endless100KM` | `Huyền Thoại Vô Tận (100 KM)` | Chạm mốc `100 KM` ở chế độ Vô Tận |
| `NightmareVictory80KM` | `Chinh Phục Ác Mộng (80 KM)` | Vượt `80 KM` ở Chế Độ Ác Mộng |

> *Nếu chưa muốn tạo Badge ngay, bạn cứ để nguyên `Id = 0`: game đã có sẵn hệ thống **6 Thành Tựu Nội Bộ** tự thưởng Vé Vàng hoạt động độc lập 100%!*

---

## BƯỚC 4: CHUYỂN MÃ NGUỒN SANG TRẠNG THÁI `LIVE_v1` & ĐÓNG GÓI LẠI

Bạn có thể **gửi bảng ID bên dưới cho AI Agent** trong Antigravity IDE điền và đóng gói tự động giúp bạn, **HOẶC** tự sửa trực tiếp 3 tệp sau:

### Mẫu điền nhanh gửi cho AI (hoặc tự ghi chú)
```text
VIP_MechanicClass    = [DÁN_ID_TẠI_ĐÂY]
UVHeadlightPass      = [DÁN_ID_TẠI_ĐÂY]
DoubleTicketsPass    = [DÁN_ID_TẠI_ĐÂY]
ReviveSelfOrTeam     = [DÁN_ID_TẠI_ĐÂY]
EmergencySupplyDrop  = [DÁN_ID_TẠI_ĐÂY]
TicketPack250        = [DÁN_ID_TẠI_ĐÂY]

-- Tùy chọn 5 Badge (bỏ trống nếu để 0):
First10KM            = 0
SnowPass30KM         = 0
Victory80KM          = 0
Endless100KM         = 0
NightmareVictory80KM = 0
```

### Nếu bạn tự chỉnh sửa mã nguồn thủ công
1. **`src/shared/MonetizationConfig.luau`**:
   - Thay toàn bộ `Id = 0` bằng 6 số ID thật vừa tạo ở Bước 3A & 3B.
   - Đổi dòng `MonetizationConfig.DEV_FREE_TEST_IN_STUDIO = true` thành **`false`**.
2. **`src/shared/GameConfig.luau`** *(nếu đã tạo Badge)*:
   - Tìm mục `GameConfig.BADGES` và dán 5 Badge ID thật.
3. **`src/server/DataManager.luau`**:
   - Đổi dòng `local DATASTORE_NAME = "NightBus_PlayerData_v2"` thành:
     ```lua
     local DATASTORE_NAME = "NightBus_PlayerData_LIVE_v1"
     ```
     *(Mở kho dữ liệu mới sạch sẽ hoàn toàn cho người chơi ngày ra mắt, không lẫn dữ liệu test Studio).*
4. **Mở PowerShell tại thư mục dự án và chạy bộ lệnh đóng gói & kiểm định 7 cổng:**
   ```powershell
   $env:PATH = "$env:USERPROFILE\.rokit\bin;$env:PATH"
   rojo sourcemap default.project.json --output sourcemap.json
   rojo build default.project.json -o Night_Bus_Express_MVP.rbxlx
   python tools/build_package_rbxmx.py
   selene src/
   python tools/verify_project.py
   ```
   Đảm bảo kết quả cuối cùng báo:
   - `selene src/` → `0 errors, 0 warnings, 0 parse errors`
   - `python tools/verify_project.py` → `[VERIFY PASSED] 18 Luau strict modules, 20 RemoteEvents, 2 Roblox XML packages OK!`
5. **Cập nhật bản build `LIVE` lên Roblox:**
   - Mở lại tệp **`Night_Bus_Express_MVP.rbxlx`** mới đóng gói bằng **Roblox Studio**.
   - Chọn **`File` → `Publish to Roblox`** (hoặc `Publish to Roblox As...` → chọn đè vào đúng Experience `Night Bus Express` đã tạo ở Bước 2).

---

## BƯỚC 5: PHÂN LOẠI ĐỘ TUỔI (BẮT BUỘC) & TRANG TRÍ TRANG GAME

Quay lại **[create.roblox.com](https://create.roblox.com)** → mở Experience **`Night Bus Express`**:

1. **Hoàn thành bảng câu hỏi `Maturity & Compliance` (BẮT BUỘC — thiếu bước này game không hiện Public!):**
   - Vào **`Audience` → `Questionnaire`** (hoặc **`Maturity & Compliance`**) → bấm **`Start`**.
   - Trả lời trung thực theo đúng nội dung game:
     - *Violence:* Có đánh quái sương mù giả tưởng không máu me thực tế (**Mild / Fantasy Violence**, không có máu thật).
     - *Fear:* Có yếu tố sương mù tối & rượt đuổi nhẹ (**Mild Fear**).
     - *Blood / Gambling / Paid Random Items / Alcohol / Profanity:* Chọn **No / None** *(toàn bộ Shop của game bán vật phẩm rõ ràng, không có vòng quay gacha may rủi bằng Robux)*.
   - Nhấn **`Submit`** → Hệ thống sẽ cấp nhãn độ tuổi (thường là *Minimal* hoặc *Mild — Ages 9+*).
2. **Tải hình ảnh đại diện thu hút lượt click:**
   - Vào **`Configure Experience` → `Places` → chọn Place chính → `Icon` & `Thumbnails`**:
     - Upload **Game Icon** (`1024×1024`): chọn trực tiếp file [`assets/game_icon_1x1.png`](assets/game_icon_1x1.png).
     - Upload **Thumbnails** (`1920×1080`): chọn [`assets/thumbnail_main_16x9.png`](assets/thumbnail_main_16x9.png) (đặt làm ảnh đầu tiên) và [`assets/thumbnail_snowpass_16x9.png`](assets/thumbnail_snowpass_16x9.png) (kèm thêm ảnh chụp trong Studio nếu có).
3. **Viết Mô tả (`Description`) chuẩn SEO & tặng sẵn Giftcode cho người mới:**
   > *Mẫu mô tả copy-paste dùng ngay:*
   > ```text
   > 🚌 CHUYẾN XE ĐÊM XUYÊN SƯƠNG (NIGHT BUS EXPRESS) — SINH TỒN CO-OP 1–4 NGƯỜI!
   >
   > Lên chiếc Xe Khách Đêm vượt 80 KM quốc lộ sương mù đầy rẫy quái dị để chạm tới Bình Minh!
   > 🔦 Bóng Đen sợ Đèn Pha [F], Đèn Pin UV & Pháo Sáng!
   > 👁️ Dị Vật Mù Sáng — TẮT Đèn Pha [F] ngay để cắt đuôi!
   > ❄️ Đèo Bão Tuyết (30 KM+): Bấm Còi Xe [H] phá giáp Băng Quái!
   > 🚇 Hầm Tối Đen (45–53 KM) & ⚡ Cầu Treo Bão Sét (60–68 KM) & 👑 Boss 2 Giai Đoạn (80 KM)!
   >
   > 🎁 GIFTCODE TÂN THỦ (Nhập trong bảng CLASS & SHOP):
   > • NIGHTBUS80 (+75 Vé Vàng)
   > • FOGDRIVER (+50 Vé Vàng)
   > • SNOWPASS11 (+60 Vé Vàng)
   >
   > 🎮 Hỗ trợ đầy đủ PC & Mobile (có 3 Mức Đồ Họa Thấp / Trung Bình / Cao).
   > ⭐ Đừng quên bấm Like & Favorite để mở thêm tuyến đường mới!
   > ```

---

## BƯỚC 6: MỞ CÔNG KHAI (`PUBLIC`) & KIỂM TRA THỰC CHIẾN

1. Trên Creator Hub, vào **`Audience` → `Access Settings`** (hoặc **`Overview` → nút `Private` góc trên phải**).
2. Chuyển quyền truy cập từ **`Private`** sang **`Public`** → nhấn **`Save Changes`**.
3. **Kiểm tra thực tế như một người chơi bình thường:**
   - Mở trang game trên trình duyệt hoặc App **Roblox** (trên cả PC lẫn điện thoại nếu có).
   - Bấm nút **Play (Xanh lá)** để vào server live thật.
   - Kiểm tra nhanh 5 gạch đầu dòng quan trọng nhất trên server thật:
     - [ ] Nhập mã `NIGHTBUS80` → nhận `+75 Vé Vàng`, **thoát game rồi vào lại** → số Vé Vàng vẫn giữ nguyên (xác nhận `DataStore LIVE_v1` chạy thành công!).
     - [ ] Chạy qua mốc `10 KM` → kiểm tra Bảng Xếp Hạng 3D tại `StartDepot` cập nhật sau 60 giây.
     - [ ] Thử bấm vào 1 nút `[PASS]` hoặc `[ROBUX]` trong Shop → hộp thoại thanh toán chính thức của Roblox hiện đúng tên gói & đúng giá Robux *(bấm Cancel nếu không cần tự mua)*.
     - [ ] *(Nếu có bạn bè hoặc tài khoản phụ)* Vào cùng 1 phòng để test: Thưởng Bạn Bè `+10% Vé`, Bảng Sinh Lực Tổ Đội, Kho Đồ Chung, Cứu đồng đội & AFK Driver Kick.
     - [ ] Mở **`F9`** (Developer Console) trên server thật xem mục **`Server`** và **`Client`** sạch không có lỗi đỏ.

---

## BƯỚC 7: THEO DÕI VẬN HÀNH & XỬ LÝ SỰ CỐ THƯỜNG GẶP

### 7A. Theo dõi chỉ số trên Creator Hub
Game đã tích hợp sẵn **`AnalyticsService`** (`src/server/AnalyticsManager.luau`), chỉ cần vào **`Analytics`** trên Creator Hub sau khi có người chơi để xem:
- **Onboarding Funnel (Phễu Tân Thủ 4 bước):** `JoinedDepot` → `DepartedHighway (1 KM)` → `ReachedFirst10KM` → `FinishedFirstExpedition`. Nếu thấy bước nào rớt người chơi nhiều nhất, bạn sẽ biết chính xác chỗ cần chỉnh cân bằng!
- **Economy:** Theo dõi lượng `GoldTickets` kiếm vào (`Source`) và tiêu ra (`Sink`) mỗi ngày.

### 7B. Bảng xử lý nhanh 5 sự cố hay gặp khi mới ra mắt

| Hiện tượng gặp phải | Nguyên nhân | Cách khắc phục ngay |
| :--- | :--- | :--- |
| **Không bật được nút `Public`** | Chưa hoàn thành bảng phân loại độ tuổi `Questionnaire`. | Quay lại Bước 5 mục 1 điền xong `Maturity & Compliance` và Submit. |
| **Thoát ra vào lại bị mất Vé Vàng** | Quên bật `API Services` hoặc test trong Studio khi chưa Publish. | Bật `Game Settings → Security → Enable Studio Access to API Services = ON` và test trên bản đã Publish. |
| **Một số âm thanh không phát tiếng** | Roblox siết quyền riêng tư Asset Audio bên thứ 3. | Mở `F9` xem Audio ID nào báo *Failed to load sound*, thay bằng Audio miễn phí từ **Creator Store → Audio** trong `GameConfig.SOUNDS`. |
| **Bấm mua Pass/Product báo *"chưa mở bán"*** | Chưa điền ID thật hoặc quên tắt `DEV_FREE_TEST_IN_STUDIO = false`. | Kiểm tra lại Bước 4, sửa `MonetizationConfig.luau`, build lại `.rbxlx` và Publish đè lên Roblox. |
| **Muốn mở rộng thành Sảnh Chờ 20 người ghép chuyến** | Mặc định chế độ vào chơi ngay 4 người (`ENABLE_LOBBY_QUEUE = false`). | Tạo Place phụ cho hành trình 4 người → lấy `PlaceId` điền vào `GameConfig.GAMEPLAY_PLACE_ID` → bật `GameConfig.ENABLE_LOBBY_QUEUE = true` trên Place Sảnh Chờ 20 người. |

---

*Chúc chuyến xe đầu tiên của **Night Bus Express** cán mốc hàng nghìn lượt chơi thành công!*

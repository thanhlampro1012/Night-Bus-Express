# Thiết kế game: Chuyến Xe Đêm

> Bản 2.0. Phần dưới đây mô tả hướng thiết kế hiện tại. Các bảng số liệu phía sau vẫn đúng về cơ chế, riêng tên hiển thị trong game đã đổi sang cách gọi đời thường, xem `src/shared/GameConfig.luau`.

## 0. Hướng thiết kế bản 2.0

**Cảm giác muốn có.** Một chuyến xe đò đêm có thật: đèn vàng trong khoang, người lạ ngồi cạnh kể chuyện, ngoài kính là thứ gì đó không nên nhìn lâu. Sợ vừa đủ, và ấm.

**Vòng chơi.** Hỏi chuyện khách, chạy, né vật cản, ghé trạm lấy xăng và hàn kính, thả khách, đón khách mới. Một chuyến 8 phút.

**Quyết định của người chơi**
- Cho ai lên xe. Manh mối nằm trong câu trả lời, giao diện không nhắc.
- Bật hay tắt đèn pha.
- Trạm nào ghé, trạm nào bỏ qua. Ba ghế khách, ba ô đồ, một bình xăng đi được khoảng 25 km.

**Khách.** Người thật trả vé và để lại quà. Người đã khuất đi nhờ một đoạn, không hại ai. Kẻ giả dạng ngồi yên chín giây rồi lộ mặt. Bác soát vé già đi cùng tới cuối thì người gác trạm nương tay.

**Giao diện.** Màu lấy từ chiếc xe và tờ vé. Chữ Oswald cho biển hiệu và số, Source Sans cho câu văn. Khi lái chỉ thấy lộ trình, bốn vạch đồng hồ, ba ô đồ và phụ đề.

---


## 1. Tổng Quan Dự Án
- **Thể loại:** Sinh tồn hành trình tổ đội (*Co-op Expedition Survival*, 1–4 người chơi/chuyến).
- **Bối cảnh:** Quốc lộ xuyên rừng nhiệt đới bị bao phủ bởi màn sương mù dị giới lúc nửa đêm. Tổ đội phải điều khiển, bảo dưỡng và phòng thủ chiếc xe khách cũ kỹ vượt đủ **`80.0 KM`** (`8,000 studs`) tới Cổng Trạm Thu Phí An Toàn.
- **Cơ chế đánh đổi cốt lõi (Risk – Reward):**
  - **Đèn Pha Lớn (`Headlights`):** Khi **BẬT**, luồng sáng thiêu đốt và đẩy lùi lũ *Bóng Đen* trước mũi xe, giúp tài xế quan sát đường và tìm trạm dừng, nhưng tiêu hao ắc-quy nhanh gấp `~4.8 lần` và đánh thức *Dị Vật Khổng Lồ Mù Sáng* (`FogBrute`) từ xa lao tới húc xe. Khi **TẮT**, xe lướt êm cắt đuôi `FogBrute` và máy phát sạc nhẹ lại ắc-quy khi lăn bánh, nhưng *Bóng Đen* sẽ áp sát cào vỡ giáp 4 cửa sổ.

## 2. Hệ Thống 4 Class Nhân Vật (Mở Khóa Vĩnh Viễn Bằng Vé Vàng Hoặc Gamepass)

| Mã Class | Tên Hiển Thị | Giá Mở Khóa | Vật Phẩm Đầu Chuyến | Nội Tại Đặc Biệt (Đã Lập Trình Đầy Đủ) |
| :--- | :--- | :---: | :--- | :--- |
| `Driver` | **Tài Xế Đêm** | Miễn phí | `1 Can Xăng` | Giảm `20%` tiêu hao xăng khi người này trực tiếp cầm lái |
| `Scout` | **Trinh Sát** | `100 Vé Vàng` | `1 Ắc-Quy Điện` | Tăng `+25%` tốc độ chạy bộ (`WalkSpeed = 20`) khi xuống trạm nhặt đồ |
| `Medic` | **Y Tá Ca Đêm** | `180 Vé Vàng` | `2 Hộp Cứu Thương` | Cứu đồng đội bị gục hồi `85 HP` (thưởng `+5 Vé`), tự hồi nhẹ `1 HP/s` |
| `Mechanic` | **Thợ Máy Bậc Thầy** | `250 Vé Vàng` / VIP | `2 Tấm Sắt Hàn Cửa` | Hàn giáp cửa sổ hiệu quả hơn `+50%`, giảm nhẹ `5%` hao xăng |

## 3. Lộ Trình 80 KM & 8 Chủ Đề Kiến Trúc Trạm Dừng

Cứ mỗi **`10.0 KM`** (`1,000 studs` = `4 chunks`), `ChunkAndLootManager` tự động dựng một Trạm dừng kiến trúc riêng bên phải quốc lộ:

| Cột mốc | Chủ đề Trạm Dừng 3D | Điểm nhấn kiến trúc & Vật phẩm | Đe dọa Quái Sương Mù | Thưởng Cột Mốc |
| :---: | :--- | :--- | :--- | :---: |
| `0 KM` | Bến Xe Xuất Phát (Safe Zone) | Nhà chờ có đèn sáng, đổi Class tự do (`<= 1.5 KM`) | An toàn tuyệt đối (`0 – 1.2 KM`) | — |
| `10 KM` | Trạm Xăng Bỏ Hoang | 2 trụ bơm xăng đôi, mái tôn đỏ (`Can Xăng`, `Ắc-Quy`) | *Bóng Đen Sương Mù* | `+20 Vé Vàng` |
| `20 KM` | Quán Phở Đêm Ven Quốc Lộ | Bàn gỗ ven đường, ưu tiên rơi `Hộp Cứu Thương` | *Bóng Đen* + *Kẻ Bám Kính* | `+25 Vé Vàng` |
| `30 KM` | Bãi Phế Liệu Rỉ Sét | Thùng container sắt rỉ, ưu tiên rơi `Tấm Sắt Hàn Cửa` | *Kẻ Bám Kính* nhảy hông xe | `+30 Vé Vàng` |
| `40 KM` | Trạm Kiểm Lâm Sương Mù | Chòi gác gỗ cao 17 studs, đủ loại vật phẩm | Xuất hiện *Dị Vật Mù Sáng* | `+35 Vé Vàng` |
| `50 KM` | Chợ Đêm Không Người | Tăng lên 6 điểm rơi đồ + cơ hội cao `Túi Vé Vàng` | Quái vây hãm đông | `+40 Vé Vàng` |
| `60 KM` | Trạm Biến Áp Cao Thế | 2 trụ cuộn biến áp xanh, dồi dào `Ắc-Quy` | Nhiều *Dị Vật Mù Sáng* | `+45 Vé Vàng` |
| `70 KM` | Khu Nhà Kho Quốc Lộ | Trạm tiếp tế lớn cuối cùng (6 vật phẩm) | Cao điểm sương mù dày | `+50 Vé Vàng` |
| `80 KM` | **Trạm Thu Phí Cuối (Đích)** | Cổng vòm Neon xanh chắn ngang Quốc lộ | **Boss: Thực Thể Trạm Thu Phí** | **`+150 Vé Vàng` & Thắng** |

## 4. Hệ Thống 4 Loại Quái Sương Mù & Cơ Chế Gục Ngã / Cứu Đồng Đội
1. **Bóng Đen (`ShadowWalker` - 45 HP):** Đông, bị đốt cháy `28 HP/s` và đẩy dạt ra lề đường khi lọt vào luồng Đèn Pha trước đầu xe.
2. **Kẻ Bám Kính (`GlassCrawler` - 65 HP):** Tốc độ cao (`25`), không sợ đèn pha, lao thẳng vào phá 4 tấm giáp cửa sổ.
3. **Dị Vật Khổng Lồ Mù Sáng (`FogBrute` - 180 HP):** Sát thương phá giáp cực lớn (`32`), **chỉ truy đuổi khi xe BẬT Đèn Pha**. Tắt đèn pha (`F`) sẽ khiến nó khựng lại mất dấu ngay lập tức.
4. **Thực Thể Trạm Thu Phí (`TollBoss` - 420 HP):** Xuất hiện ở `76.5 KM` chắn đường tới cổng đích `80 KM`, buộc cả đội phối hợp vừa hàn cửa, vừa đánh trả hoặc dồn tốc độ vượt cổng.
5. **Gục Ngã & Cấp Cứu (`DownedReviveManager`):** Khi hết máu, người chơi không bị chết văng về `0 KM` mà quỳ gục tại chỗ kèm biển `CẦN CỨU [E]!`. Đồng đội có thể chạy tới giữ `E` cứu dậy (hoặc dùng `Hộp Cứu Thương [Q]` / gói `Hồi Sinh Toàn Đội`). Nếu toàn đội cùng gục quá `10 giây`, chuyến xe thất bại và tự động tái khởi hành về Bến Xuất Phát sau `12 giây`.

## 5. Chướng Ngại Vật Quốc Lộ & Bảng Điều Khiển Đầy Đủ
- **Chướng Ngại Vật Quốc Lộ (`RoadObstacles`):** Từ sau `0.75 KM`, trên các đoạn đường giữa hai trạm dừng sẽ xuất hiện *Xác Xe Tải Hỏng* hoặc *Cây Cổ Thụ Đổ Ngang* chắn 1 trong 3 làn đường (có thanh phản quang Neon vàng phát sáng rõ dưới đèn pha). Nếu tài xế tắt đèn không kịp đánh lái `A/D` né tránh, cú đâm trực diện sẽ trừ `18 Khung Xe` và hãm tốc độ xe.
- **Phím Tắt & Nút Cảm Ứng Mobile:**
  - `W / A / S / D` (hoặc Joystick Mobile khi ngồi `DriverSeat`): Đạp ga, lùi và đánh lái chuyển làn né chướng ngại vật.
  - `F` (hoặc nút `ĐÈN PHA`): Bật/Tắt đèn pha trước mũi xe.
  - `H` (hoặc nút `CÒI & PHANH`): Bấm còi báo động gọi đồng đội lên xe & hãm phanh khẩn cấp.
  - `Q` (hoặc nút `HỒI MÁU`): Sử dụng `Hộp Cứu Thương` đang mang trong túi.
  - `E` (`ProximityPrompt`): Nhặt vật phẩm ở trạm, nạp Xăng/Ắc-quy bên hông xe, hàn Giáp 4 cửa sổ, đánh trả Quái sương mù và cấp cứu đồng đội bị gục.

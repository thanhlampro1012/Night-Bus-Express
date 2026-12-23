# Chuyến Xe Đêm (Night Bus Express)

![Hai người khách vẫy chiếc xe đò ở bến lúc nửa đêm](assets/thumbnail_main_16x9.png)

Bạn cầm lái chuyến xe đò cuối cùng trong đêm, đi 80 km qua làng, qua đèo tuyết, qua hầm, về tới trạm thu phí thì trời sáng. Dọc đường có người vẫy xe. Người bán xôi, cô sinh viên lỡ chuyến, bác soát vé già. Cũng có thứ chỉ giả dạng người.

Game Roblox cho 1 tới 4 người, một chuyến khoảng 8 phút, chơi được trên máy tính và điện thoại.

## Chơi thử

1. Cài [Roblox Studio](https://create.roblox.com/).
2. Tải và mở [Night_Bus_Express_MVP.rbxlx](Night_Bus_Express_MVP.rbxlx).
3. Bấm F5.

Game chưa đăng lên Roblox nên chưa có đường dẫn chơi trực tiếp.

## Trong chuyến xe có gì

**Hỏi chuyện rồi hãy cho lên xe.** Có 16 người khách, mỗi người đợi ở một trạm và về một nơi. Khách lên xe thì trả tiền, kể chuyện, có người để lại quà. Kẻ giả dạng cũng trả lời, nhưng nghe kỹ sẽ thấy lạ. Ai đã đi cùng bạn sẽ được ghi vào sổ hành khách.

**Xăng không đủ đi một mạch.** Chạy thẳng không dừng thì xe hỏng hoặc cạn xăng quanh km 30 tới 40. Phải ghé trạm lấy xăng, sạc điện, hàn lại kính.

**Đèn pha có hai mặt.** Bật thì bóng đen sợ, nhưng tốn điện và gọi con to mù tới. Từ km 30 có băng quái, bấm còi là lớp băng vỡ. Trong hầm phải bật đèn. Trước trạm thu phí có người gác đứng chặn.

**Đi cùng bạn bè.** Bốn nghề: tài xế, trinh sát, y tá, thợ máy. Có người gục thì chạy tới đỡ. Đồ thừa cất vào kho xe cho cả đội.

| | |
| :---: | :---: |
| ![Bến xe, cô Bảy hỏi đi nhờ](assets/man_hinh/ben_xe.jpg) | ![Xe chạy qua làng, nhà hai bên còn sáng đèn](assets/man_hinh/duong_que.jpg) |
| ![Băng quái đuổi theo xe trên đèo tuyết](assets/man_hinh/deo_tuyet.jpg) | ![Tấm vé cuối chuyến có dấu Đã tới](assets/man_hinh/ve_cuoi_chuyen.jpg) |
| ![Sổ hành khách](assets/man_hinh/so_hanh_khach.jpg) | ![Màn hình điện thoại](assets/man_hinh/dien_thoai.jpg) |

Ảnh được dựng từ mã nguồn của game trong một môi trường mô phỏng Roblox Studio, ánh sáng trong Roblox thật sẽ khác đôi chút.

## Phím bấm

| Phím | Việc |
| :--- | :--- |
| W A S D | Lái xe |
| E | Nhặt đồ, đổ xăng, hàn kính, nói chuyện, đỡ đồng đội |
| F | Đèn pha |
| H | Còi |
| Q | Băng bó |
| G | Gọi đội |
| B | Về lại xe khi bị bỏ xa |
| K | Mở sổ xe |

Trên điện thoại các nút này nằm sẵn ở cuối màn hình.

## Sửa mã nguồn

Mã viết bằng Luau, đồng bộ bằng Rojo.

```powershell
$env:PATH = "$env:USERPROFILE\.rokit\bin;$env:PATH"
rojo serve default.project.json
```

Đóng gói lại và kiểm tra:

```powershell
rojo sourcemap default.project.json --output sourcemap.json
rojo build default.project.json -o Night_Bus_Express_MVP.rbxlx
python tools/build_package_rbxmx.py
selene src/
python tools/verify_project.py
```

Các tệp hay sửa nhất:

- `src/shared/PassengerConfig.luau`: khách và lời thoại
- `src/shared/GameConfig.luau`: tốc độ, xăng, quái, giá nâng cấp
- `src/shared/Theme.luau`: màu và font
- `src/server/RoadsideBuilder.luau`: nhà cửa, cây cối, trạm dừng

Đọc [AGENTS.md](AGENTS.md) trước khi đổi tên các khối 3D của xe.

## Trước khi đăng lên Roblox

1. Tạo gamepass và sản phẩm trên Creator Hub, điền ID vào `src/shared/MonetizationConfig.luau` rồi đổi `DEV_FREE_TEST_IN_STUDIO = false`. Món nào chưa có ID thì game tự ẩn.
2. Điền ID huy hiệu vào `GameConfig.BADGES` nếu có dùng.
3. Đổi `DATASTORE_NAME` trong `src/server/DataManager.luau` để bắt đầu bằng kho dữ liệu mới.
4. Làm theo [hướng dẫn đăng từng bước](HUONG_DAN_PUBLISH_ROBLOX_CHI_TIET.md).

Lịch sử thay đổi nằm ở [BAO_CAO_KIEM_DINH_VA_CHANGELOG.md](BAO_CAO_KIEM_DINH_VA_CHANGELOG.md).

--!strict
-- Danh sách khách đi đêm: ai đợi ở trạm nào, về đâu, kể chuyện gì.
-- FromStation = 0 là bến xuất phát. ToStation tính theo số thứ tự trạm (1 trạm = 10 km).

local PassengerConfig = {}

export type PassengerLook = {
	Shirt: Color3,
	Pants: Color3,
	Hair: Color3,
	Skin: Color3,
	Hat: string?, -- "Non" (nón lá) | "Mu" (mũ lưỡi trai) | "Trum" (mũ áo mưa)
	HatColor: Color3?,
	Carry: Color3?, -- đồ đặt trên tay hoặc trong lòng
	Small: boolean?, -- trẻ con
}

export type PassengerSpec = {
	Id: string,
	Name: string,
	Kind: string, -- "Nguoi" | "Bong" (người đã khuất) | "Nhai" (thứ giả dạng người)
	FromStation: number,
	ToStation: number,
	Fare: number,
	Hail: string, -- câu nói khi được hỏi, lời gợi ý nằm ở đây
	Ride: { string },
	Bump: string, -- khi xe đâm vào vật cản
	Bye: string,
	Note: string, -- dòng ghi trong sổ hành khách
	Gift: string?, -- món để lại trong kho xe
	Effect: string?, -- "AmBung" | "Lanh" | "SoatVe"
	Look: PassengerLook,
}

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local SKIN = rgb(214, 168, 130)
local SKIN_DARK = rgb(176, 128, 94)
local SKIN_PALE = rgb(206, 204, 204)
local BLACK_HAIR = rgb(32, 26, 24)
local GREY_HAIR = rgb(176, 172, 166)

PassengerConfig.LIST = {
	{
		Id = "CoBay",
		Name = "Cô Bảy",
		Kind = "Nguoi",
		FromStation = 0,
		ToStation = 2,
		Fare = 12,
		Hail = "Cho cô về quán phở nha con. Xôi còn nóng nè, lát ăn.",
		Ride = {
			"Ba giờ sáng cô dậy nấu xôi. Hai chục năm rồi, quen giấc.",
			"Con gái cô bảo nghỉ đi. Nghỉ rồi ai bán cho mấy đứa đi học sớm.",
		},
		Bump = "Trời đất, nồi xôi của cô!",
		Bye = "Cảm ơn con. Gói xôi cô để trên ghế, nhớ ăn cho nóng.",
		Note = "Bán xôi gà ở cổng trường. Lần nào xuống xe cũng để lại một gói.",
		Gift = "Medkit",
		Look = { Shirt = rgb(122, 74, 128), Pants = rgb(44, 40, 52), Hair = BLACK_HAIR, Skin = SKIN, Hat = "Non", Carry = rgb(206, 182, 128) },
	},
	{
		Id = "Thao",
		Name = "Thảo",
		Kind = "Nguoi",
		FromStation = 0,
		ToStation = 3,
		Fare = 14,
		Hail = "Anh chị cho em về với. Em nhỡ mất chuyến chiều rồi.",
		Ride = {
			"Năm nhất đại học, lần đầu em tự đi xe đêm. Hơi run.",
			"Mẹ em chưa ngủ đâu. Mẹ nhắn tin hỏi tới đâu rồi suốt.",
		},
		Bump = "Á! Em không nhắn cho mẹ đoạn này đâu.",
		Bye = "Mẹ em đứng đợi kia rồi. Em cảm ơn nha!",
		Note = "Sinh viên năm nhất. Lần đầu về quê một mình bằng xe đêm.",
		Look = { Shirt = rgb(232, 226, 214), Pants = rgb(52, 74, 112), Hair = BLACK_HAIR, Skin = SKIN, Carry = rgb(196, 84, 74) },
	},
	{
		Id = "ChuUt",
		Name = "Chú Út",
		Kind = "Nguoi",
		FromStation = 0,
		ToStation = 6,
		Fare = 24,
		Hail = "Tôi lên trạm biến áp thay ca. Đèn cả vùng tắt từ hôm qua.",
		Ride = {
			"Thấy đèn đường chập chờn không? Có cái gì đó nằm trên dây.",
			"Tôi mà nối lại được thì đường về của cậu sáng hơn nhiều.",
		},
		Bump = "Ấy, thùng đồ nghề của tôi!",
		Bye = "Tới rồi. Bình ắc quy này còn tốt, cậu giữ mà dùng.",
		Note = "Thợ điện cao thế. Đi thay ca mà không ai ở trạm trả lời máy.",
		Gift = "BatteryCell",
		Look = { Shirt = rgb(214, 116, 44), Pants = rgb(54, 58, 66), Hair = GREY_HAIR, Skin = SKIN_DARK, Hat = "Mu", HatColor = rgb(238, 196, 60), Carry = rgb(74, 78, 86) },
	},
	{
		Id = "BaTu",
		Name = "Bà Tư",
		Kind = "Nguoi",
		FromStation = 1,
		ToStation = 5,
		Fare = 20,
		Hail = "Cho bà ra chợ đêm. Mấy trái bí này để tới sáng là héo.",
		Ride = {
			"Hồi trẻ bà gánh bộ đường này. Hai ngày mới tới chợ.",
			"Ông nhà bà mất trên đèo. Đi ngang chỗ đó con bấm giùm bà tiếng còi.",
		},
		Bump = "Chạy từ từ thôi con, bà già rồi.",
		Bye = "Trời, chợ vắng quá. Thôi bà ngồi đợi, trời sáng là có người.",
		Note = "Gánh bí ra chợ đêm. Ông nhà mất trên đèo tuyết, bà vẫn nhờ bấm còi chào.",
		Look = { Shirt = rgb(92, 72, 60), Pants = rgb(36, 32, 32), Hair = GREY_HAIR, Skin = SKIN_DARK, Hat = "Non", Carry = rgb(212, 128, 46) },
	},
	{
		Id = "AnhHai",
		Name = "Anh Hải",
		Kind = "Nguoi",
		FromStation = 1,
		ToStation = 3,
		Fare = 12,
		Hail = "Xe tải của tôi chết máy. Cho đi nhờ tới bãi phế liệu kiếm phụ tùng.",
		Ride = {
			"Đừng đỗ giữa đường lâu. Tôi mất cái gương vì tụi nó rồi đấy.",
			"Gặp con to thì tắt đèn. Nó chỉ thấy ánh sáng thôi.",
		},
		Bump = "Lái vậy là giống tôi hôm qua đó.",
		Bye = "Đủ đồ rồi. Dư tấm sắt này, cầm lấy mà hàn cửa.",
		Note = "Lái xe tải Bắc Nam. Chỉ cách tắt đèn khi gặp con to.",
		Gift = "ScrapMetal",
		Look = { Shirt = rgb(66, 92, 74), Pants = rgb(58, 54, 48), Hair = BLACK_HAIR, Skin = SKIN_DARK, Hat = "Mu", HatColor = rgb(148, 44, 38) },
	},
	{
		Id = "OngSau",
		Name = "Ông Sáu phở",
		Kind = "Nguoi",
		FromStation = 2,
		ToStation = 4,
		Fare = 14,
		Effect = "AmBung",
		Hail = "Tôi mang phở lên cho thằng con trực rừng. Còn dư, mấy đứa ăn không?",
		Ride = {
			"Ăn đi cho nóng. Mặt đứa nào cũng xanh lè.",
			"Quán tôi mở suốt đêm. Không phải vì khách, vì tôi sợ nhà im quá.",
		},
		Bump = "Đổ mất nửa tô rồi!",
		Bye = "Con tôi kia rồi. Lần sau ghé quán, tôi không lấy tiền.",
		Note = "Mở quán phở suốt đêm. Có ông trên xe thì ai cũng ấm bụng.",
		Look = { Shirt = rgb(236, 232, 222), Pants = rgb(62, 56, 50), Hair = GREY_HAIR, Skin = SKIN, Carry = rgb(170, 176, 182) },
	},
	{
		Id = "ChiNa",
		Name = "Mẹ bé Na",
		Kind = "Nguoi",
		FromStation = 2,
		ToStation = 5,
		Fare = 18,
		Hail = "Cho hai mẹ con em đi với. Bé sốt, trạm xá gần nhất ở chợ.",
		Ride = {
			"Bé ngủ rồi. Anh chị cứ chạy êm thôi là em mừng.",
			"Nãy giờ bé cứ chỉ ra cửa sổ, bảo có chú kia vẫy tay.",
		},
		Bump = "Nhẹ tay giúp em, bé giật mình.",
		Bye = "Bé hết sốt rồi. Em không biết cảm ơn sao cho đủ.",
		Note = "Bế con đi trạm xá lúc nửa đêm. Bé Na nhìn thấy thứ người lớn không thấy.",
		Look = { Shirt = rgb(106, 142, 152), Pants = rgb(66, 58, 62), Hair = BLACK_HAIR, Skin = SKIN, Carry = rgb(240, 206, 196) },
	},
	{
		Id = "AoMua",
		Name = "Người áo mưa",
		Kind = "Bong",
		FromStation = 3,
		ToStation = 5,
		Fare = 45,
		Effect = "Lanh",
		Hail = "Trời mưa quá. Cho tôi qua bên kia hầm, bao nhiêu cũng trả.",
		Ride = {
			"Năm đó hầm sập, xe chúng tôi vào mà không ra.",
			"Đèn yếu đi phải không? Xin lỗi, tại tôi đấy.",
		},
		Bump = "Không sao. Tôi không còn đau nữa.",
		Bye = "Qua được rồi. Mười chín năm, cuối cùng cũng qua được.",
		Note = "Áo ướt dù trời không mưa. Trả bằng xấp tiền cũ, tờ nào cũng ẩm.",
		Look = { Shirt = rgb(84, 104, 118), Pants = rgb(48, 58, 68), Hair = BLACK_HAIR, Skin = SKIN_PALE, Hat = "Trum", HatColor = rgb(84, 104, 118) },
	},
	{
		Id = "Kien",
		Name = "Kiên",
		Kind = "Nguoi",
		FromStation = 3,
		ToStation = 7,
		Fare = 22,
		Hail = "Cho em tới khu kho. Có chú kia hứa cho em làm bốc vác.",
		Ride = {
			"Em nhặt ve chai ở bãi này ba năm rồi. Đêm nào cũng nghe tiếng gõ thùng sắt.",
			"Có lương em sẽ thuê phòng có cửa sổ. Có cửa sổ thôi là được.",
		},
		Bump = "Hì, giống ngồi xe đụng.",
		Bye = "Em tới đây. Hôm nào em đi làm bằng xe này nha!",
		Note = "Mười sáu tuổi, đi xin việc đầu tiên. Ước mơ là một căn phòng có cửa sổ.",
		Look = { Shirt = rgb(186, 150, 58), Pants = rgb(74, 70, 64), Hair = BLACK_HAIR, Skin = SKIN_DARK, Carry = rgb(98, 86, 70) },
	},
	{
		Id = "AnhDung",
		Name = "Anh Dũng",
		Kind = "Nguoi",
		FromStation = 4,
		ToStation = 7,
		Fare = 20,
		Hail = "Kiểm lâm đây. Cho tôi xuống khu kho báo tin, bộ đàm hỏng rồi.",
		Ride = {
			"Mấy con phủ băng sợ tiếng lớn. Cứ bấm còi thật dài vào.",
			"Trên chòi tôi đếm được mười bảy cái bóng. Đêm qua mới có chín.",
		},
		Bump = "Vững tay lái, đường này trơn lắm.",
		Bye = "Tôi đi báo tin. Mấy người đừng dừng lại trên cầu.",
		Note = "Kiểm lâm. Đếm bóng người trong rừng mỗi đêm và ghi vào sổ trực.",
		Gift = "FuelCan",
		Look = { Shirt = rgb(74, 88, 54), Pants = rgb(56, 60, 42), Hair = BLACK_HAIR, Skin = SKIN_DARK, Hat = "Mu", HatColor = rgb(74, 88, 54) },
	},
	{
		Id = "CauBe",
		Name = "Cậu bé",
		Kind = "Nhai",
		FromStation = 4,
		ToStation = 6,
		Fare = 0,
		Hail = "Cho con lên xe. Con không nhớ con đợi xe nào. Con không nhớ mặt mẹ.",
		Ride = {
			"Sao xe này nhiều người thở vậy.",
		},
		Bump = "Hì hì. Nữa đi.",
		Bye = "",
		Note = "Đứng một mình giữa rừng, chân không chạm đất. Lần sau đừng mở cửa.",
		Look = { Shirt = rgb(196, 60, 54), Pants = rgb(40, 40, 46), Hair = BLACK_HAIR, Skin = SKIN_PALE, Small = true },
	},
	{
		Id = "AoTrang",
		Name = "Cô gái áo trắng",
		Kind = "Bong",
		FromStation = 5,
		ToStation = 6,
		Fare = 40,
		Hail = "Anh ấy nói sẽ đón em ở trạm biến áp. Xe này có tới đó không?",
		Ride = {
			"Em đợi từ lúc chợ còn đông. Đèn tắt dần, em vẫn đứng.",
		},
		Bump = "Anh lái giống anh ấy ghê.",
		Bye = "Anh ấy tới rồi. Cảm ơn đã không hỏi em chờ bao lâu.",
		Note = "Hẹn người yêu ở trạm biến áp. Xuống xe rồi ghế ướt sũng, còn một chiếc khăn.",
		Look = { Shirt = rgb(238, 238, 240), Pants = rgb(230, 230, 234), Hair = BLACK_HAIR, Skin = SKIN_PALE },
	},
	{
		Id = "ChiLan",
		Name = "Chị Lan",
		Kind = "Nguoi",
		FromStation = 5,
		ToStation = 8,
		Fare = 26,
		Hail = "Cho chị ra trạm thu phí bán hoa sớm. Hôm nay rằm mà.",
		Ride = {
			"Hoa cúc để cả tuần không tàn. Chị thích hoa lì như vậy.",
			"Mùi hoa át được mùi ẩm trong xe chưa?",
		},
		Bump = "Hoa của chị! Thôi, rụng vài cánh thôi.",
		Bye = "Sáng rồi kìa. Cầm bông cúc này treo lên kính xe nha.",
		Note = "Bán hoa cúc ngày rằm. Treo một bông trên kính xe cho mỗi chuyến về tới nơi.",
		Look = { Shirt = rgb(206, 108, 124), Pants = rgb(50, 46, 58), Hair = BLACK_HAIR, Skin = SKIN, Carry = rgb(246, 206, 70) },
	},
	{
		Id = "BacTam",
		Name = "Bác Tám soát vé",
		Kind = "Bong",
		FromStation = 6,
		ToStation = 8,
		Fare = 30,
		Effect = "SoatVe",
		Hail = "Tôi làm soát vé ở trạm cuối. Ông bạn trực chung chưa chịu về, tôi lên gọi ông ấy.",
		Ride = {
			"Trạm đóng cửa lâu rồi, mà ông ấy vẫn đứng gác. Không ai báo cho ông ấy hết ca.",
			"Để tôi nói chuyện với ông ấy. Mấy người cứ chạy thẳng.",
		},
		Bump = "Vé của cậu tôi bấm lỗ rồi, khỏi lo.",
		Bye = "Hết ca rồi, về thôi ông ơi.",
		Note = "Đi gọi ông bạn gác trạm thu phí về nghỉ. Có bác trên xe, người gác trạm dịu hẳn.",
		Look = { Shirt = rgb(64, 84, 122), Pants = rgb(44, 50, 66), Hair = GREY_HAIR, Skin = SKIN_PALE, Hat = "Mu", HatColor = rgb(52, 68, 102) },
	},
	{
		Id = "OngCu",
		Name = "Ông cụ",
		Kind = "Nguoi",
		FromStation = 7,
		ToStation = 8,
		Fare = 14,
		Hail = "Nhà tôi sau trạm thu phí thôi. Đi bộ được, mà đêm nay tối quá.",
		Ride = {
			"Qua khỏi cổng là thấy mặt trời. Lần nào tôi cũng thấy trước ai hết.",
		},
		Bump = "Ui cha, cái lưng tôi.",
		Bye = "Thấy chưa, tôi nói rồi. Sáng rồi đó.",
		Note = "Đi về ăn giỗ. Lúc nào cũng thấy mặt trời trước mọi người.",
		Look = { Shirt = rgb(134, 122, 104), Pants = rgb(62, 56, 52), Hair = rgb(226, 224, 218), Skin = SKIN, Carry = rgb(112, 78, 50) },
	},
	{
		Id = "DongNghiep",
		Name = "Người mặc đồng phục",
		Kind = "Nhai",
		FromStation = 7,
		ToStation = 8,
		Fare = 0,
		Hail = "Ủa {ten}, sao cậu ngồi đó? Tôi mới là tài xế chuyến này mà.",
		Ride = {
			"Cậu xuống xe từ hồi km số không rồi. Cậu quên à?",
		},
		Bump = "Để tôi lái cho.",
		Bye = "",
		Note = "Mặc đồng phục nhà xe, gọi đúng tên bạn. Nhà xe Sương Đêm chỉ có một tài xế mỗi chuyến.",
		Look = { Shirt = rgb(242, 182, 50), Pants = rgb(38, 32, 26), Hair = BLACK_HAIR, Skin = SKIN_PALE, Hat = "Mu", HatColor = rgb(194, 59, 42) },
	},
} :: { PassengerSpec }

local byId: { [string]: PassengerSpec } = {}
for _, spec in ipairs(PassengerConfig.LIST) do
	byId[spec.Id] = spec
end
PassengerConfig.BY_ID = byId

PassengerConfig.SEATS = 3 -- số ghế dành riêng cho khách, không lấy ghế của tổ lái
PassengerConfig.STOP_RADIUS = 62 -- xe dừng trong khoảng này quanh giữa trạm thì khách xuống được
PassengerConfig.LINE_GAP = 5.2 -- giây tối thiểu giữa hai câu nói
PassengerConfig.BUMP_PENALTY = 0.12
PassengerConfig.MIN_FARE_RATIO = 0.5
PassengerConfig.MIMIC_REVEAL_SECONDS = 9
PassengerConfig.COLD_BATTERY_MULTIPLIER = 1.6
PassengerConfig.TOLL_MERCY = 0.55 -- máu người gác trạm khi có bác Tám trên xe
PassengerConfig.WARM_HEAL = 6

return PassengerConfig

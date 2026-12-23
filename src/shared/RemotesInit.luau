--!strict
-- Quản lý khởi tạo và truy xuất an toàn toàn bộ RemoteEvent giữa Server và Client

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local RemotesInit = {}

local REMOTE_NAMES = {
	"BusStateUpdate", -- Server -> Client: Đồng bộ KM, Xăng, Ắc-quy, Giáp cửa, Khung xe, Đèn pha
	"ToggleBusControl", -- Client -> Server: Bật/tắt đèn pha (F), còi & phanh gấp (H)
	"SelectClassRequest", -- Client -> Server: Chọn hoặc mở khóa Class tại Bến Xuất Phát
	"PlayerInventoryUpdate", -- Server -> Client: Đồng bộ danh sách vật phẩm đang cầm & Class hiện tại
	"UseCarriedItemRequest", -- Client -> Server: Dùng Hộp Cứu Thương đang cầm [Q]
	"GameBannerAlert", -- Server -> Client: Banner thông báo sự kiện lớn trên màn hình
	"ShopPurchaseRequest", -- Client -> Server: Yêu cầu mua Gamepass / Developer Product
	"ExpeditionSummaryUpdate", -- Server -> Client: Bảng tổng kết chuyến xe & đếm ngược chuyển chuyến
	"SelectBusSkinRequest", -- Client -> Server: Mở khóa / trang bị sơn xe bằng Vé Vàng
	"RedeemGiftcodeRequest", -- Client -> Server: Nhập mã Giftcode cộng đồng
	"PlayerMetaUpdate", -- Server -> Client: Đồng bộ Vé Vàng, Skin sở hữu, Class, Nhiệm vụ & Bạn bè
	"GearActionRequest", -- Client -> Server: Vung Xà Beng Thép / Bật tắt Đèn Pin UV cầm tay
	"ToggleEndlessModeRequest", -- Client -> Server: Bật/tắt Chế Độ Vô Tận (Endless 80+ KM) tại bến
	"UpgradeBusStatRequest", -- Client -> Server: Nâng cấp chỉ số xe khách vĩnh viễn trong Garage
	"ClientFeedbackFX", -- Server -> Client: Rung camera va chạm, HitMarker đánh trúng quái & xung sóng còi xe
	"QuickPingRequest", -- Client -> Server: Gửi câu giao tiếp nhanh Co-op (Quick Chat / Ping trên đầu nhân vật)
	"ToggleCargoContractRequest", -- Client -> Server: Bật/tắt Hợp Đồng Hàng Hóa Đặc Biệt (+100 Vé tại 80 KM)
	"ToggleNightmareModeRequest", -- Client -> Server: Bật/tắt Chế Độ Độ Khó Ác Mộng (+50% Vé Vàng) tại Bến
	"UpdateClientSettingsRequest", -- Client -> Server: Lưu bền vững cài đặt Đồ Họa Nhẹ & Âm Thanh Môi Trường
	"PassengerTalk", -- Server -> Client: Câu nói của khách đi đêm, hiện thành phụ đề
	"RecallToBusRequest", -- Client -> Server: Đưa hành khách bị bỏ lại xa (> 90 studs) trở về khoang Xe Khách an toàn
}

function RemotesInit.GetFolder(): Folder
	local folder = ReplicatedStorage:FindFirstChild("Remotes") :: Folder?
	if not folder then
		if RunService:IsServer() then
			local newFolder = Instance.new("Folder")
			newFolder.Name = "Remotes"
			newFolder.Parent = ReplicatedStorage
			folder = newFolder
		else
			folder = ReplicatedStorage:WaitForChild("Remotes") :: Folder
		end
	end

	if RunService:IsServer() and folder then
		for _, remoteName in ipairs(REMOTE_NAMES) do
			if not folder:FindFirstChild(remoteName) then
				local remote = Instance.new("RemoteEvent")
				remote.Name = remoteName
				remote.Parent = folder
			end
		end
	end

	return folder :: Folder
end

function RemotesInit.GetEvent(name: string): RemoteEvent
	local folder = RemotesInit.GetFolder()
	if RunService:IsServer() then
		local existing = folder:FindFirstChild(name) :: RemoteEvent?
		if existing then
			return existing
		end
		local created = Instance.new("RemoteEvent")
		created.Name = name
		created.Parent = folder
		return created
	else
		return folder:WaitForChild(name) :: RemoteEvent
	end
end

return RemotesInit

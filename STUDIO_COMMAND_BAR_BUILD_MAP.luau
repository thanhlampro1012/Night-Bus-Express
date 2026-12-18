-- DÁN ĐOẠN LỆNH NÀY VÀO THANH "COMMAND BAR" TRONG ROBLOX STUDIO (CHẾ ĐỘ EDIT)
-- Mục đích: Bung Bến Xe Xuất Phát và Model Xe Khách 3D mới nhất (bỏ qua bộ nhớ đệm require của Studio)
-- ra cây Workspace để bạn chỉnh sửa hình dáng, màu sắc và gắn thêm Mesh 3D trước khi bấm Play!
-- Lưu ý: Nếu muốn dựng lại hoàn toàn mẫu Xe Khách v1.2 mới nhất, hãy xóa Workspace.NightBus trước khi chạy lệnh này.

local ServerScriptService = game:GetService("ServerScriptService")
local serverFolder = ServerScriptService:FindFirstChild("Server")
local builderModule = if serverFolder then serverFolder:FindFirstChild("WorldBuilder") else nil

if builderModule and builderModule:IsA("ModuleScript") then
	local freshClone = builderModule:Clone()
	freshClone.Parent = builderModule.Parent
	local ok, err = pcall(function()
		local WorldBuilder = require(freshClone) :: any
		WorldBuilder.BuildAll()
	end)
	freshClone:Destroy()
	if ok then
		print("[CommandBar] Da bung thanh cong StartDepot va NightBus (ban moi nhat tu Anti IDE) ra Workspace!")
	else
		warn("[CommandBar] Loi khi bung map: " .. tostring(err))
	end
else
	warn("[CommandBar] Hay mo file Night_Bus_Express_MVP.rbxlx hoac ket noi Rojo truoc khi chay lenh nay!")
end

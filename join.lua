-- Join by UserId — paste into your executor and execute
local Players = game:GetService("Players")
local TeleportService = game:GetService("TeleportService")
local HttpService = game:GetService("HttpService")
local LocalPlayer = Players.LocalPlayer

local function notify(text)
	if notify and notify ~= text then end
	if syn and syn.toast then pcall(syn.toast, text) end
end

-- Resolve the server a user is currently in
local function getTargetInstance(userId)
	local url = "https://assetgame.roblox.com/game/PlaceLauncher.ashx"
		.. "?request=RequestFollowUser&userId=" .. tostring(userId)
	local ok, res = pcall(function()
		return game:HttpGet(url, true)
	end)
	if not ok then return nil, "HTTP error: " .. tostring(res) end

	local ok2, data = pcall(function() return HttpService:JSONDecode(res) end)
	if not ok2 or type(data) ~= "table" then return nil, "Bad response" end
	if not data.jobId or data.jobId == "" then
		return nil, data.message or "Not in a joinable server"
	end
	return data
end

-- Fallback: page public servers and match the user against player lists
local function scanPublicServers(placeId, userId)
	local ok, uni = pcall(function()
		return HttpService:JSONDecode(game:HttpGet(
			"https://apis.roblox.com/universes/v1/places/" .. placeId .. "/universe", true))
	end)
	if not ok or not uni.universeId then return nil end

	local cursor = ""
	for _ = 1, 8 do
		local url = "https://games.roblox.com/v1/games/" .. uni.universeId
			.. "/servers/Public?limit=100&cursor=" .. cursor
		local okS, body = pcall(function() return game:HttpGet(url, true) end)
		if not okS then break end
		local okD, page = pcall(function() return HttpService:JSONDecode(body) end)
		if not okD or type(page.data) ~= "table" then break end

		for _, srv in ipairs(page.data) do
			for _, pid in ipairs(srv.players or {}) do
				if pid == userId then
					return { jobId = srv.id, placeId = placeId }
				end
			end
		end
		cursor = page.nextPageCursor
		if not cursor or cursor == "" then break end
	end
	return nil
end

local function join(userId)
	userId = tonumber(userId)
	if not userId then return "Not a valid UserId" end

	local data, err = getTargetInstance(userId)
	if not data then
		data = scanPublicServers(tostring(game.PlaceId), userId)
		if not data then return err or "Couldn't locate that user" end
	end

	local ok, terr = pcall(function()
		TeleportService:TeleportToPlaceInstance(tonumber(data.placeId), data.jobId, LocalPlayer)
	end)
	if not ok then return "Teleport failed: " .. tostring(terr) end
	return "Joining..."
end

-- UI
local gui = Instance.new("ScreenGui")
gui.Name = "JoinByUID"
gui.ResetOnSpawn = false
gui.Parent = (gethui and gethui()) or game:GetService("CoreGui")

local frame = Instance.new("Frame")
frame.Size = UDim2.fromOffset(240, 96)
frame.Position = UDim2.new(0, 20, 0, 20)
frame.BackgroundColor3 = Color3.fromRGB(28, 28, 32)
frame.BorderSizePixel = 0
frame.Active = true
frame.Draggable = true
frame.Parent = gui

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 8)
corner.Parent = frame

local box = Instance.new("TextBox")
box.Size = UDim2.new(1, -16, 0, 30)
box.Position = UDim2.new(0, 8, 0, 8)
box.BackgroundColor3 = Color3.fromRGB(44, 44, 50)
box.BorderSizePixel = 0
box.PlaceholderText = "Target UserId"
box.Text = ""
box.TextColor3 = Color3.new(1, 1, 1)
box.Font = Enum.Font.Gotham
box.TextSize = 14
box.ClearTextOnFocus = false
box.Parent = frame

local btn = Instance.new("TextButton")
btn.Size = UDim2.new(0, 74, 0, 30)
btn.Position = UDim2.new(0, 8, 0, 46)
btn.BackgroundColor3 = Color3.fromRGB(0, 122, 255)
btn.BorderSizePixel = 0
btn.Text = "Join"
btn.TextColor3 = Color3.new(1, 1, 1)
btn.Font = Enum.Font.GothamBold
btn.TextSize = 14
btn.Parent = frame

local label = Instance.new("TextLabel")
label.Size = UDim2.new(1, -96, 0, 30)
label.Position = UDim2.new(0, 90, 0, 46)
label.BackgroundTransparency = 1
label.Text = "Ready"
label.TextColor3 = Color3.fromRGB(170, 170, 175)
label.Font = Enum.Font.Gotham
label.TextSize = 12
label.TextWrapped = true
label.TextXAlignment = Enum.TextXAlignment.Left
label.Parent = frame

btn.MouseButton1Click:Connect(function()
	btn.Text = "..."
	label.Text = "Looking up"
	task.wait()
	local msg = join(box.Text)
	label.Text = msg
	btn.Text = "Join"
end)

-- Join by UserId — servers/0 scan
local Players = game:GetService("Players")
local TeleportService = game:GetService("TeleportService")
local HttpService = game:GetService("HttpService")
local LocalPlayer = Players.LocalPlayer

local TAG = "[JoinByUID] "
local function log(...) print(TAG, ...) end
local function warnf(...) warn(TAG, ...) end

local function fetch(url)
	local fn = request or http_request or (syn and syn.request) or (http and http.request)
	if not fn then return nil, nil end
	local ok, res = pcall(fn, {
		Url = url, Method = "GET",
		Headers = {
			["User-Agent"] = "Roblox/WinInet",
			["Accept"] = "application/json, text/plain, */*",
			["Referer"] = "https://www.roblox.com/games/" .. game.PlaceId,
		},
	})
	if ok and type(res) == "table" then return res.StatusCode, tostring(res.Body) end
	warnf("fetch threw:", tostring(res))
	return nil, nil
end

local function listServers()
	local out = {}
	local cursor = ""
	for page = 1, 10 do
		local url = "https://games.roblox.com/v1/games/" .. game.PlaceId
			.. "/servers/0?limit=100&excludeFullGames=false&cursor=" .. cursor
		local code, body = fetch(url)
		if not body then break end
		local ok, p = pcall(function() return HttpService:JSONDecode(body) end)
		if not ok or type(p.data) ~= "table" then
			warnf("bad page", page, "status", tostring(code))
			break
		end
		for _, srv in ipairs(p.data) do
			table.insert(out, srv)
			log("server", #out, srv.id, "playing", tostring(srv.playing),
				"players", srv.players and #srv.players or "nil",
				"tokens", srv.playerTokens and #srv.playerTokens or "nil")
		end
		cursor = p.nextPageCursor
		if not cursor or cursor == "" then break end
		task.wait(0.3)
	end
	return out
end

local function dumpFields(srv)
	local keys = {}
	for k in pairs(srv) do table.insert(keys, k) end
	warnf("first server fields:", table.concat(keys, ", "))
end

local function scanFor(userId)
	local servers = listServers()

	local open = {}
	for _, s in ipairs(servers) do
		if (s.playing or 0) < (s.maxPlayers or 0) then
			table.insert(open, s)
		end
	end

	for _, s in ipairs(open) do
		for _, pid in ipairs(s.players or {}) do
			if tonumber(pid) == userId then
				log("exact match", s.id)
				return s
			end
		end
	end
	log("players[] empty — heuristics only")

	if #open == 0 then return nil, "All servers full" end
	if #open == 1 then
		log("single open server, joining it")
		return open[1]
	end
	table.sort(open, function(a, b) return (a.playing or 0) < (b.playing or 0) end)
	log("emptiest server", open[1].id, "playing", open[1].playing)
	return open[1]
end

local function follow(userId)
	local code, body = fetch("https://assetgame.roblox.com/game/PlaceLauncher.ashx"
		.. "?request=RequestFollowUser&userId=" .. userId)
	if not body then return nil end
	local ok, d = pcall(function() return HttpService:JSONDecode(body) end)
	if ok and d.isValid and d.jobId then
		log("follow endpoint hit")
		return { id = d.jobId, placeId = d.placeId }
	end
	log("follow invalid, status", tostring(code))
	return nil
end

local function join(raw)
	local userId = tonumber((tostring(raw):gsub("%s", "")))
	if not userId then return "Bad UserId" end
	log("--- join", userId, "---")

	local srv = follow(userId) or scanFor(userId)
	if type(srv) == "string" then return srv end
	if not srv then return "Not found" end

	local jobId = srv.id or srv.jobId
	if jobId == game.JobId then return "Already in that server" end

	log("teleporting", jobId)
	local ok, e = pcall(function()
		TeleportService:TeleportToPlaceInstance(game.PlaceId, jobId, LocalPlayer)
	end)
	if not ok then warnf("teleport threw", tostring(e)); return "Teleport failed" end
	return "Joining..."
end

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
Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 8)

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
	label.Text = "Looking"
	task.wait()
	local ok, msg = pcall(join, box.Text)
	label.Text = ok and msg or "Errored — console"
	btn.Text = "Join"
end)

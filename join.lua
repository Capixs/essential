-- Join by UserId — console-instrumented
local Players = game:GetService("Players")
local TeleportService = game:GetService("TeleportService")
local HttpService = game:GetService("HttpService")
local LocalPlayer = Players.LocalPlayer

local TAG = "[JoinByUID] "
local function log(...) print(TAG, ...) end
local function warnf(...) warn(TAG, ...) end

-- Raw HTTP with status code when the executor supports request()
local function fetch(url)
	log("GET", url)
	local fn = request or http_request or (syn and syn.request)
		or (http and http.request)
	if fn then
		local ok, res = pcall(fn, { Url = url, Method = "GET" })
		if ok and type(res) == "table" then
			log("status", res.StatusCode, "len", #tostring(res.Body))
			return res.StatusCode, tostring(res.Body)
		end
		warnf("request() threw:", tostring(res))
	end
	local ok, body = pcall(function() return game:HttpGet(url, true) end)
	if ok then return nil, body end
	warnf("HttpGet threw:", tostring(body))
	return nil, nil
end

local function userExists(userId)
	local code, body = fetch("https://users.roblox.com/v1/users/" .. userId)
	if code == 200 then
		local ok, d = pcall(function() return HttpService:JSONDecode(body) end)
		log("user exists:", ok and d.name or "?")
		return true
	end
	if code == 404 then
		warnf("no such UserId:", userId)
		return false
	end
	warnf("user check inconclusive, status", tostring(code))
	return true
end

local HOSTS = {
	"https://www.roblox.com/game/PlaceLauncher.ashx",
	"https://assetgame.roblox.com/game/PlaceLauncher.ashx",
}

local function getTargetInstance(userId)
	for _, host in ipairs(HOSTS) do
		local url = host .. "?request=RequestFollowUser&userId=" .. userId
		local code, body = fetch(url)
		if not body then
			warnf("no body from", host)
		else
			local ok, data = pcall(function() return HttpService:JSONDecode(body) end)
			if not ok or type(data) ~= "table" then
				warnf("undecodable response:", body:sub(1, 200))
			elseif data.jobId and data.jobId ~= "" then
				log("FOUND placeId", data.placeId, "jobId", data.jobId)
				return data
			else
				log("host", host, "-> status", tostring(code),
					"msg", tostring(data.message), "plStatus", tostring(data.status))
			end
		end
	end
	return nil
end

local function scanPublicServers(placeId, userId)
	log("scanning public servers of place", placeId)
	local _, uniBody = fetch("https://apis.roblox.com/universes/v1/places/"
		.. placeId .. "/universe")
	if not uniBody then return nil end
	local okU, uni = pcall(function() return HttpService:JSONDecode(uniBody) end)
	if not okU or not uni.universeId then
		warnf("could not resolve universeId")
		return nil
	end
	log("universeId", uni.universeId)

	local cursor = ""
	for page = 1, 8 do
		local _, body = fetch("https://games.roblox.com/v1/games/" .. uni.universeId
			.. "/servers/Public?limit=100&cursor=" .. cursor)
		if not body then break end
		local ok, p = pcall(function() return HttpService:JSONDecode(body) end)
		if not ok or type(p.data) ~= "table" then
			warnf("bad server page", page)
			break
		end
		log("page", page, "servers", #p.data)
		for _, srv in ipairs(p.data) do
			for _, pid in ipairs(srv.players or {}) do
				if pid == tonumber(userId) then
					log("FOUND in public scan, jobId", srv.id)
					return { jobId = srv.id, placeId = placeId }
				end
			end
		end
		cursor = p.nextPageCursor
		if not cursor or cursor == "" then break end
	end
	log("public scan exhausted, no match")
	return nil
end

local function join(userId)
	userId = tostring(userId):gsub("%s", "")
	if userId == "" then return "Empty UserId" end
	local asNum = tonumber(userId)
	if not asNum then
		warnf("non-numeric input:", userId)
		return "Not a valid UserId"
	end
	log("--- join attempt for", asNum, "---")
	log("current place", game.PlaceId)

	if not userExists(asNum) then return "UserId does not exist" end

	local data = getTargetInstance(asNum)
	if not data then
		warnf("follow lookup failed, trying public scan")
		data = scanPublicServers(tostring(game.PlaceId), asNum)
	end
	if not data then
		warnf("all methods exhausted")
		return "Couldn't locate (joins off or not in this place)"
	end

	log("teleporting to", data.placeId, data.jobId)
	local ok, terr = pcall(function()
		TeleportService:TeleportToPlaceInstance(tonumber(data.placeId), data.jobId, LocalPlayer)
	end)
	if not ok then
		warnf("teleport threw:", tostring(terr))
		return "Teleport failed"
	end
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
	label.Text = "Looking up"
	task.wait()
	local ok, msg = pcall(join, box.Text)
	label.Text = ok and msg or "Errored — see console"
	if not ok then warnf("uncaught:", tostring(msg)) end
	btn.Text = "Join"
end)

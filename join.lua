-- ENDPOINT PROBE — run once, paste me the output
local HttpService = game:GetService("HttpService")
local P = "[PROBE] "

local function fetch(url)
	local fn = request or http_request or (syn and syn.request) or (http and http.request)
	if not fn then return nil, "no request() in this executor" end
	local headers = {
		["User-Agent"] = "Roblox/WinInet",
		["Accept"] = "application/json, text/plain, */*",
		["Referer"] = "https://www.roblox.com/games/" .. game.PlaceId,
	}
	local ok, res = pcall(fn, { Url = url, Method = "GET", Headers = headers })
	if ok and type(res) == "table" then
		return res.StatusCode, tostring(res.Body)
	end
	return nil, tostring(res)
end

local _, uniBody = fetch("https://apis.roblox.com/universes/v1/places/"
	.. game.PlaceId .. "/universe")
local uni = HttpService:JSONDecode(uniBody).universeId
print(P, "universeId", uni)

local candidates = {
	"https://www.roblox.com/game/PlaceLauncher.ashx?request=RequestFollowUser&userId=2215925441&placeId=" .. game.PlaceId,
	"https://assetgame.roblox.com/game/PlaceLauncher.ashx?request=RequestFollowUser&userId=2215925441&placeId=" .. game.PlaceId,
	"https://www.roblox.com/game/PlaceLauncher.ashx?request=RequestFollowUser&userId=2215925441&browserTrackerId=1",
	"https://games.roblox.com/v1/games/" .. uni .. "/servers/Public?limit=100&sortOrder=Asc&excludeFullGames=false",
	"https://games.roblox.com/v1/games/" .. game.PlaceId .. "/servers/0?limit=100",
	"https://apis.roblox.com/matchmaking-orchestration/v1/games/" .. game.PlaceId .. "/servers",
	"https://games.roblox.com/v1/games?universeIds=" .. uni,
}

for i, url in ipairs(candidates) do
	local code, body = fetch(url)
	print(P, i, code, body and body:sub(1, 180))
	task.wait(0.4)
end
print(P, "done")

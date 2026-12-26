--!strict


local HttpService = game:GetService("HttpService")

local Connection = require(script.Parent.Connection)
local Hex = require(script.Parent.Hex)

local Uplink = {}

--> [`measures`]
Uplink.DEFAULT_PORT = 8080
Uplink.COMPAT_PORT = 38073
Uplink.PROTOCOL = "1.3.1"

export type ReuploadPetition = {
	placeId: number,
	creatorId: number,
	ids: { number },
	defaultPlaceIds: { number },
	pluginVersion: string,
	assetType: string,
	exportJson: boolean,
	isGroup: boolean,
}

export type StreamAnswer = {
	assetId: number,
	assetType: string,
	name: string,
}

--> [`connect`]
function Uplink.connect(port: number?): (any, string?, number?, string?)
	local candidates: { number } = {}
	local function add(p: number?)
		if p ~= nil and table.find(candidates, p) == nil then
			table.insert(candidates, p)
		end
	end
	add(port)
	add(Uplink.DEFAULT_PORT)
	add(Uplink.COMPAT_PORT)
	local lastErr: string? = nil
	for _, p in candidates do
		local link, seed, err = Connection.new(p)
		if link then
			return link, seed, p
		end
		lastErr = err
	end
	return nil, nil, nil, lastErr
end

--> [`reupload`]
function Uplink.reupload(link, petition: ReuploadPetition): (boolean, string)
	return link:Send("/reupload", HttpService:JSONEncode(petition))
end

--> [`poke`]
local function tryPost(path: string, body: string): (boolean, string)
	for _, port in { Uplink.DEFAULT_PORT, Uplink.COMPAT_PORT } do
		local ok, response = pcall(HttpService.PostAsync, HttpService, `http://localhost:{port}{path}`, body, Enum.HttpContentType.ApplicationJson)
		if ok then
			return true, response :: string
		end
	end
	return false, ""
end

function Uplink.setCache(mode: string): boolean
	local ok, _ = tryPost("/settings", HttpService:JSONEncode({ cache = mode }))
	return ok
end

function Uplink.refreshList(): boolean
	local ok, _ = tryPost("/refresh", "{}")
	return ok
end

--> [`stream`]
function Uplink.uploadBinary(link, assetType: string, name: string, raw: string | buffer, description: string?, groupId: number?): (boolean, StreamAnswer?)
	local hexed: string
	if typeof(raw) == "buffer" then
		hexed = Hex.fromBuffer(raw :: buffer)
	else
		hexed = Hex.fromString(raw :: string)
	end
	local payload = HttpService:JSONEncode({
		assetType = assetType,
		name = name,
		description = description or "",
		groupId = groupId,
		hex = hexed,
		encoding = "hex",
	})
	hexed = ""

	local sent, response = link:Send("/upload", payload)
	if not sent then
		return false, nil
	end
	local decoded, answer = pcall(HttpService.JSONDecode, HttpService, response)
	if not decoded then
		return false, nil
	end
	return true, answer :: StreamAnswer
end

--> [`health`]
function Uplink.health(port: number): (boolean, any)
	local ok, response = pcall(HttpService.GetAsync, HttpService, `http://localhost:{port}/health`)
	if not ok then
		return false, nil
	end
	local decoded, answer = pcall(HttpService.JSONDecode, HttpService, response)
	if not decoded then
		return false, nil
	end
	return true, answer
end

--> [`status`]
function Uplink.status(port: number): (boolean, any)
	local ok, response = pcall(HttpService.GetAsync, HttpService, `http://localhost:{port}/status`)
	if not ok then
		return false, nil
	end
	local decoded, answer = pcall(HttpService.JSONDecode, HttpService, response)
	if not decoded then
		return false, nil
	end
	return true, answer
end

return table.freeze(Uplink)

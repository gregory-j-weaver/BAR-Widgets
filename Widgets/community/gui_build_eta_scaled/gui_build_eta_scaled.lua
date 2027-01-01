-- Modified from https://github.com/beyond-all-reason/Beyond-All-Reason/blob/master/luaui/Widgets/gui_build_eta.lua
local widget = widget ---@type Widget

local WIDGET_NAME = "BuildETA (constant size)"

function widget:GetInfo()
	return {
		name = WIDGET_NAME,
		desc = "Displays estimated time of arrival for builds. The label keeps a constant on-screen size at every zoom; set the size in Settings > Custom.",
		author = "trepan (modified by jK and then by eeems)",
		date = "2007",
		license = "GNU GPL, v2 or later",
		layer = -9,
		enabled = true
	}
end

--------------------------------------------------------------------------------
-- User settings (Settings > Custom > BuildETA (constant size))
--------------------------------------------------------------------------------
local config = {
	textSize = 16, -- label height in screen pixels, the same at every zoom
}

local OPTION_SPECS = {
	{
		configVariable = "textSize",
		name = "ETA text size",
		description = "Height of the build ETA label in screen pixels. It stays this size at every zoom level.",
		type = "slider",
		min = 8,
		max = 48,
		step = 1,
	},
}

local function GetOptionId(spec)
	return "build_eta__" .. spec.configVariable
end

local function ClampOption(spec, value)
	value = tonumber(value)
	if not value then return nil end
	return math.max(spec.min, math.min(spec.max, value))
end

local registeredOptions
local function RegisterOptions()
	local options = WG.options
	if not options or not options.addOptions or options == registeredOptions then return end
	local list = {}
	for _, spec in ipairs(OPTION_SPECS) do
		list[#list + 1] = {
			id = GetOptionId(spec),
			widgetname = WIDGET_NAME,
			name = spec.name,
			description = spec.description,
			type = spec.type,
			min = spec.min,
			max = spec.max,
			step = spec.step,
			value = config[spec.configVariable],
			onchange = function(_, value)
				config[spec.configVariable] = ClampOption(spec, value) or config[spec.configVariable]
			end,
		}
	end
	options.addOptions(list)
	registeredOptions = options
end

local function UnregisterOptions()
	if not registeredOptions or registeredOptions ~= WG.options or not registeredOptions.removeOptions then return end
	local ids = {}
	for _, spec in ipairs(OPTION_SPECS) do
		ids[#ids + 1] = GetOptionId(spec)
	end
	registeredOptions.removeOptions(ids)
	registeredOptions = nil
end

--------------------------------------------------------------------------------
-- State
--------------------------------------------------------------------------------
local lastGameUpdate = Spring.GetGameSeconds()

local spGetUnitViewPosition = Spring.GetUnitViewPosition
local spGetGameSeconds = Spring.GetGameSeconds
local spGetUnitHealth = Spring.GetUnitHealth
local spGetUnitAllyTeam = Spring.GetUnitAllyTeam
local spGetSpectatingState = Spring.GetSpectatingState
local spWorldToScreenCoords = Spring.WorldToScreenCoords
local getAllyTeam = Spring.GetLocalAllyTeamID or Spring.GetMyAllyTeamID
local spec, fullview = spGetSpectatingState()
local myAllyTeam = getAllyTeam()
local i18n = (BAR and BAR.I18N) or Spring.I18N
local font
local vsx, vsy
local etaTable = {}
local LABEL_LIFT, LABEL_Z = 25, 10

local unitHeight = {}
for udid, unitDef in pairs(UnitDefs) do
	unitHeight[udid] = unitDef.height
end


function widget:ViewResize()
	vsx, vsy = Spring.GetViewGeometry()
	font = WG.fonts and WG.fonts.getFont(nil, 1, 0.2, 13.0)
end

local function getProgress(unitID)
	if Spring.GetUnitIsBeingBuilt then
		local building, progress = Spring.GetUnitIsBeingBuilt(unitID)
		if not building then return nil end
		if progress then return progress end
	end
	return select(5, spGetUnitHealth(unitID))
end

local function makeETA(unitID, unitDefID)
	if unitDefID == nil then
		return nil
	end
	local buildProgress = getProgress(unitID)
	if buildProgress == nil or buildProgress >= 1  then
		return nil
	end

	return {
		firstSet = true,
		lastTime = spGetGameSeconds(),
		lastProg = buildProgress,
		rate = nil,
		timeLeft = nil,
		yoffset = unitHeight[unitDefID] + 14
	}
end

local function init()
	etaTable = {}
	local units = Spring.GetAllUnits()
	for i=1, #units do
		local unitID = units[i]
		if fullview or spGetUnitAllyTeam(unitID) == myAllyTeam then
			etaTable[unitID] = makeETA(unitID, Spring.GetUnitDefID(unitID))
		end
	end
end

function widget:Initialize()
	widget:ViewResize()
	init()
	RegisterOptions()
end

function widget:Shutdown()
	UnregisterOptions()
end

function widget:GetConfigData()
	return { textSize = config.textSize }
end

function widget:SetConfigData(data)
	if type(data) ~= "table" then return end
	config.textSize = ClampOption(OPTION_SPECS[1], data.textSize) or config.textSize
end

function widget:Update(dt)
	-- The settings widget can initialize late or reload while paused.
	RegisterOptions()

	local gs = spGetGameSeconds()
	if gs == lastGameUpdate then
		return
	end
	lastGameUpdate = gs

	local killTable = {}
	local count = 0
	for unitID, bi in pairs(etaTable) do
		local buildProgress = getProgress(unitID)
		if not buildProgress or buildProgress >= 1.0 then
			count = count + 1
			killTable[count] = unitID
		else
			local dp = buildProgress - bi.lastProg
			local dt = gs - bi.lastTime
			if dt > 2 then
				bi.firstSet = true
				bi.rate = nil
				bi.timeLeft = nil
			end

			local rate = dt > 0 and dp / dt or 0

			if rate ~= 0 then
				if bi.firstSet then
					if (buildProgress > 0.001) then
						bi.firstSet = false
					end
				else
					local rf = 0.5
					if bi.rate == nil then
						bi.rate = rate
					else
						bi.rate = ((1 - rf) * bi.rate) + (rf * rate)
					end

					local tf = 0.1
					if rate > 0 then
						local newTime = (1 - buildProgress) / rate
						if bi.timeLeft and bi.timeLeft > 0 then
							bi.timeLeft = ((1 - tf) * bi.timeLeft) + (tf * newTime)
						else
							bi.timeLeft = (1 - buildProgress) / rate
						end
					elseif rate < 0 then
						local newTime = buildProgress / rate
						if bi.timeLeft and bi.timeLeft < 0 then
							bi.timeLeft = ((1 - tf) * bi.timeLeft) + (tf * newTime)
						else
							bi.timeLeft = buildProgress / rate
						end
					end
				end
				bi.lastTime = gs
				bi.lastProg = buildProgress
			end
		end
	end

	for _, unitID in pairs(killTable) do
		etaTable[unitID] = nil
	end
end

function widget:PlayerChanged()
	if myAllyTeam ~= getAllyTeam() or fullview ~= select(2, spGetSpectatingState()) then
		myAllyTeam = getAllyTeam()
		spec, fullview = spGetSpectatingState()
		init()
	end
end

function widget:UnitCreated(unitID, unitDefID, unitTeam)
	if fullview or spGetUnitAllyTeam(unitID) == myAllyTeam then
		etaTable[unitID] = makeETA(unitID, unitDefID)
	end
end

function widget:UnitDestroyed(unitID, unitDefID, unitTeam)
	etaTable[unitID] = nil
end

function widget:UnitTaken(unitID, unitDefID, unitTeam, newTeam)
	etaTable[unitID] = nil
end

function widget:UnitFinished(unitID, unitDefID, unitTeam)
	etaTable[unitID] = nil
end

-- Project the entire anchor, including the Z offset, so the engine handles
-- camera depth and FOV. Font sizes in DrawScreenEffects are already pixels.
function widget:DrawScreenEffects()
	if Spring.IsGUIHidden() or not next(etaTable) then return end
	if not font then
		self:ViewResize()
		if not font then return end
	end
	local size = config.textSize
	local prefix = "\255\255\255\1" .. (i18n and i18n("ui.buildEstimate.time") or "ETA") .. "\255\255\255\255 "
	font:Begin()
	for unitID, bi in pairs(etaTable) do
		local x, y, z = spGetUnitViewPosition(unitID)
		if x then
			local sx, sy, depth = spWorldToScreenCoords(x, y + bi.yoffset + LABEL_LIFT, z + LABEL_Z)
			if sx and sy and sx >= 0 and sx <= vsx and sy >= 0 and sy <= vsy
				and (not depth or (depth >= 0 and depth <= 1)) then
				local text = "\255\1\1\255???"
				if bi.timeLeft then
					local seconds = math.floor(math.abs(bi.timeLeft))
					text = string.format("\255\1\255\1%02d:%02d", math.floor(seconds / 60), seconds % 60)
				end
				font:Print(prefix .. text, sx, sy + size * 0.3, size, "co")
			end
		end
	end
	font:End()
end

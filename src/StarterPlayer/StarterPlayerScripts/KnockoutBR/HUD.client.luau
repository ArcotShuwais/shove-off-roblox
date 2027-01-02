--[[
	SHOVE OFF! - HUD (LocalScript, runs on each player's device)
	Location: StarterPlayer.StarterPlayerScripts.KnockoutBR.HUD

	Builds the whole phone HUD in code (no UI objects to add in Studio):
	  * Top bar:  ALIVE count, ROUND number, round timer.
	  * Coin pill under the top bar: total coins and coins earned this round.
	  * Quest panel on the left: the active quests with progress, for example
	    "KNOCK OUTS 1/3". A finished quest is swapped for a new one.
	  * Big round SHOVE button in the bottom-right corner, with a cooldown
	    fill and countdown number. (Desktop test key: E.)
	  * A second round button right above it for the Power Orb ability you
	    hold (DASH / SLAM / TORNADO / PUSH), in the ability's colour, with
	    its own cooldown fill. It is hidden until you pick up an orb.
	    (Desktop test key: Q.)
	  * Big centre banner for the 3-2-1 countdown, "SHOVE!", and the winner.
	  * "FLOOR CRUMBLING!" warning when a ring turns red.
	  * Small toasts for hits, knockouts, ability pickups and finished quests.
	  * A small "+N" popup next to the coin pill when you earn coins.
	  * Spectator camera: when you are out, the camera follows the fight
	    until the next round starts.

	The server is the boss for cool-downs: every RoundState message carries
	the real cool-down left for SHOVE and for the held ability. The buttons
	start counting down on the tap for instant feedback, then snap to the
	server value (so a rejected tap, like using Shockwave Push with nobody in
	range, does not leave the button stuck on cool-down).

	It also turns server messages into sounds and screen shake (see ClientFx).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("KnockoutBR"):WaitForChild("Shared"):WaitForChild("Config"))
local ClientFx = require(script.Parent:WaitForChild("ClientFx"))

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local requestShove = remotes:WaitForChild("RequestShove")
local requestAbility = remotes:WaitForChild("RequestAbility")
local requestGetUp = remotes:WaitForChild("RequestGetUp")
local roundStateEvent = remotes:WaitForChild("RoundState")
local gameFxEvent = remotes:WaitForChild("GameFx")
local toggleSpectateEvent = remotes:WaitForChild("ToggleSpectate")
local leaderboardStateEvent = remotes:WaitForChild("LeaderboardState")
local dailyStateEvent = remotes:WaitForChild("DailyState")

ClientFx.start()

-- ============================================================================
-- Colours and helpers
-- ============================================================================

local COLOR_WHITE = Color3.fromRGB(255, 255, 255)
local COLOR_GOLD = Color3.fromRGB(255, 214, 80)
local COLOR_GAIN = Color3.fromRGB(120, 235, 160) -- green: coins earned this round
local COLOR_RED = Color3.fromRGB(255, 90, 100)
local COLOR_SOFT = Color3.fromRGB(210, 212, 240)
local COLOR_STROKE = Color3.fromRGB(18, 12, 40)
local COLOR_PANEL = Color3.fromRGB(16, 16, 36)

local COLOR_BUTTON_READY = Color3.fromRGB(255, 110, 70)
local COLOR_BUTTON_COOLING = Color3.fromRGB(105, 80, 110)
local COLOR_BUTTON_OFF = Color3.fromRGB(95, 95, 120)

local FONT = Enum.Font.FredokaOne

local function newLabel(parent, name, text, textSize, color, position, size, anchorPoint, alignment)
	local label = Instance.new("TextLabel")
	label.Name = name
	label.Text = text
	label.Font = FONT
	label.TextSize = textSize
	label.TextColor3 = color
	label.BackgroundTransparency = 1
	label.BorderSizePixel = 0
	label.Position = position
	label.Size = size
	label.AnchorPoint = anchorPoint or Vector2.new(0, 0)
	label.TextXAlignment = alignment or Enum.TextXAlignment.Center
	label.Parent = parent
	return label
end

local function addCorner(guiObject, radiusScale)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(radiusScale, 0)
	corner.Parent = guiObject
	return corner
end

-- Sets the vertical fill fraction (0 = empty/ready, 1 = full) on a round button's
-- UIGradient cooldown overlay. Always stays a crisp circle on every device.
local function setRoundFill(gradient, fillDarkness, progress)
	if progress <= 0.002 then
		gradient.Transparency = NumberSequence.new(1)
	elseif progress >= 0.998 then
		gradient.Transparency = NumberSequence.new(fillDarkness)
	else
		local edge = math.clamp(progress, 0.002, 0.997)
		gradient.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, fillDarkness),
			NumberSequenceKeypoint.new(edge, fillDarkness),
			NumberSequenceKeypoint.new(edge + 0.001, 1),
			NumberSequenceKeypoint.new(1, 1),
		})
	end
end

-- Makes a round, thumb-friendly button with a dark cool-down fill and a label.
-- Returns the button, the fill gradient, the label and the UIStroke.
local function newRoundButton(parent, name, fillDarkness)
	local button = Instance.new("TextButton")
	button.Name = name
	button.Text = ""
	button.AutoButtonColor = true
	button.BackgroundColor3 = COLOR_BUTTON_READY
	button.BorderSizePixel = 0
	button.AnchorPoint = Vector2.new(1, 1)
	button.Parent = parent
	addCorner(button, 0.5) -- exact circle

	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 4
	stroke.Color = COLOR_WHITE
	stroke.Transparency = 0.35
	stroke.Parent = button

	-- Circular overlay with a bottom-to-top UIGradient step so the cooldown fill
	-- never pokes out as a square (ClipsDescendants and CanvasGroup do not
	-- reliably mask rounded shapes on all renderers).
	local fill = Instance.new("Frame")
	fill.Name = "CooldownFill"
	fill.BackgroundColor3 = Color3.fromRGB(10, 10, 25)
	fill.BackgroundTransparency = 0
	fill.BorderSizePixel = 0
	fill.Size = UDim2.fromScale(1, 1)
	fill.ZIndex = 2
	fill.Parent = button
	addCorner(fill, 0.5)

	local fillGradient = Instance.new("UIGradient")
	fillGradient.Rotation = -90 -- 0 at bottom, 1 at top
	fillGradient.Parent = fill
	setRoundFill(fillGradient, fillDarkness, 0)

	local label = newLabel(
		button,
		"ButtonLabel",
		"",
		30,
		COLOR_WHITE,
		UDim2.fromScale(0.5, 0.5),
		UDim2.fromScale(1, 1),
		Vector2.new(0.5, 0.5)
	)
	label.ZIndex = 3
	label.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
	label.TextStrokeTransparency = 0.55

	return button, fillGradient, label, stroke
end

-- ============================================================================
-- Screen GUI
-- ============================================================================

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "KnockoutHUD"
screenGui.ResetOnSpawn = false -- this script builds it once; keep it across respawns
screenGui.DisplayOrder = 5
screenGui.Parent = playerGui

-- Top bar: ALIVE count | ROUND number | timer
local topBar = Instance.new("Frame")
topBar.Name = "TopBar"
topBar.AnchorPoint = Vector2.new(0.5, 0)
topBar.Position = UDim2.new(0.5, 0, 0, 8)
topBar.Size = UDim2.fromOffset(430, 50)
topBar.BackgroundColor3 = COLOR_PANEL
topBar.BackgroundTransparency = 0.15
topBar.BorderSizePixel = 0
topBar.Parent = screenGui
addCorner(topBar, 0.5)
local topBarStroke = Instance.new("UIStroke")
topBarStroke.Color = COLOR_WHITE
topBarStroke.Transparency = 0.8
topBarStroke.Thickness = 2
topBarStroke.Parent = topBar

local aliveLabel = newLabel(
	topBar,
	"AliveLabel",
	"ALIVE 12/12",
	23,
	COLOR_GOLD,
	UDim2.new(0, 22, 0.5, 0),
	UDim2.fromOffset(132, 40),
	Vector2.new(0, 0.5),
	Enum.TextXAlignment.Left
)

local roundLabel = newLabel(
	topBar,
	"RoundLabel",
	"ROUND 1",
	14,
	COLOR_SOFT,
	UDim2.fromScale(0.5, 0.5),
	UDim2.fromOffset(96, 30),
	Vector2.new(0.5, 0.5)
)

local timerLabel = newLabel(
	topBar,
	"TimerLabel",
	"--:--",
	23,
	COLOR_WHITE,
	UDim2.new(1, -22, 0.5, 0),
	UDim2.fromOffset(110, 40),
	Vector2.new(1, 0.5),
	Enum.TextXAlignment.Right
)

-- Coin pill under the top bar: COINS total | +N THIS ROUND
local coinBar = Instance.new("Frame")
coinBar.Name = "CoinBar"
coinBar.AnchorPoint = Vector2.new(0.5, 0)
coinBar.Position = UDim2.new(0.5, 0, 0, 62)
coinBar.Size = UDim2.fromOffset(320, 30)
coinBar.BackgroundColor3 = COLOR_PANEL
coinBar.BackgroundTransparency = 0.25
coinBar.BorderSizePixel = 0
coinBar.Parent = screenGui
addCorner(coinBar, 0.5)
local coinBarStroke = Instance.new("UIStroke")
coinBarStroke.Color = COLOR_WHITE
coinBarStroke.Transparency = 0.85
coinBarStroke.Thickness = 1.5
coinBarStroke.Parent = coinBar

local coinTotalLabel = newLabel(
	coinBar,
	"CoinTotalLabel",
	"COINS 0",
	18,
	COLOR_GOLD,
	UDim2.new(0, 14, 0.5, 0),
	UDim2.fromOffset(135, 26),
	Vector2.new(0, 0.5),
	Enum.TextXAlignment.Left
)

local coinRoundLabel = newLabel(
	coinBar,
	"CoinRoundLabel",
	"+0 THIS ROUND",
	15,
	COLOR_GAIN,
	UDim2.new(1, -14, 0.5, 0),
	UDim2.fromOffset(155, 26),
	Vector2.new(1, 0.5),
	Enum.TextXAlignment.Right
)

-- Short "+5" popup that floats up beside the coin pill.
local coinPopup = newLabel(
	screenGui,
	"CoinPopup",
	"",
	26,
	COLOR_GOLD,
	UDim2.new(0.5, 172, 0, 62),
	UDim2.fromOffset(120, 32),
	Vector2.new(0, 0.5),
	Enum.TextXAlignment.Left
)
coinPopup.TextStrokeColor3 = COLOR_STROKE
coinPopup.TextStrokeTransparency = 0
coinPopup.Visible = false

-- Quest panel on the left: active quests with progress, e.g. "KNOCK OUTS 1/3".
local questPanel = Instance.new("Frame")
questPanel.Name = "QuestPanel"
questPanel.AnchorPoint = Vector2.new(0, 0.5)
questPanel.Position = UDim2.new(0, 10, 0.5, 12)
questPanel.Size = UDim2.fromOffset(204, 94)
questPanel.BackgroundColor3 = COLOR_PANEL
questPanel.BackgroundTransparency = 0.3
questPanel.BorderSizePixel = 0
questPanel.Parent = screenGui
addCorner(questPanel, 0.2)

local questHeader = newLabel(
	questPanel,
	"QuestHeader",
	"DAILY QUESTS",
	13,
	COLOR_GOLD,
	UDim2.fromOffset(12, 5),
	UDim2.new(1, -20, 0, 16),
	Vector2.new(0, 0),
	Enum.TextXAlignment.Left
)

local questRows = {}
local questRowCount = math.clamp(math.floor(Config.Quests.ActiveCount or 3), 1, 10)
for i = 1, questRowCount do
	local row = newLabel(
		questPanel,
		"QuestRow" .. i,
		"",
		14,
		COLOR_WHITE,
		UDim2.fromOffset(12, 24 + (i - 1) * 22),
		UDim2.new(1, -20, 0, 20),
		Vector2.new(0, 0),
		Enum.TextXAlignment.Left
	)
	row.TextScaled = true
	row.Visible = false
	local rLim = Instance.new("UITextSizeConstraint")
	rLim.MaxTextSize = 14
	rLim.MinTextSize = 8
	rLim.Parent = row
	questRows[i] = row
end
questPanel.Visible = false -- shown once the server sends quests

-- "FLOOR CRUMBLING!" label, shown under the coin pill during a ring warning.
local warningLabel = newLabel(
	screenGui,
	"WarningLabel",
	"FLOOR CRUMBLING!",
	26,
	COLOR_RED,
	UDim2.new(0.5, 0, 0, 120),
	UDim2.fromOffset(440, 34),
	Vector2.new(0.5, 0)
)
warningLabel.TextStrokeColor3 = COLOR_STROKE
warningLabel.TextStrokeTransparency = 0
warningLabel.Visible = false

-- Big centre banner (countdown, SHOVE!, winner)
local banner = newLabel(
	screenGui,
	"Banner",
	Config.GameName,
	84,
	COLOR_WHITE,
	UDim2.fromScale(0.5, 0.34),
	UDim2.fromScale(0.92, 0.3),
	Vector2.new(0.5, 0.5)
)
banner.TextScaled = true
banner.TextStrokeColor3 = COLOR_STROKE
banner.TextStrokeTransparency = 0
local bannerSizeLimit = Instance.new("UITextSizeConstraint")
bannerSizeLimit.MaxTextSize = 110
bannerSizeLimit.MinTextSize = 26
bannerSizeLimit.Parent = banner

local subtitle = newLabel(
	screenGui,
	"Subtitle",
	"",
	24,
	COLOR_SOFT,
	UDim2.fromScale(0.5, 0.54),
	UDim2.new(0.9, 0, 0, 36),
	Vector2.new(0.5, 0.5)
)
subtitle.TextStrokeColor3 = COLOR_STROKE
subtitle.TextStrokeTransparency = 0

-- Small toast for hits, knockouts and orb pickups
local toast = newLabel(
	screenGui,
	"Toast",
	"",
	28,
	COLOR_GOLD,
	UDim2.fromScale(0.5, 0.66),
	UDim2.new(0.56, 0, 0, 40),
	Vector2.new(0.5, 0.5)
)
toast.TextScaled = true
toast.TextStrokeColor3 = COLOR_STROKE
toast.TextStrokeTransparency = 0
toast.Visible = false
local toastSizeLimit = Instance.new("UITextSizeConstraint")
toastSizeLimit.MaxTextSize = 28
toastSizeLimit.MinTextSize = 14
toastSizeLimit.Parent = toast

-- "SPECTATING" / "LOBBY" pill + toggle button along the bottom edge
local spectateBar = Instance.new("Frame")
spectateBar.Name = "SpectateBar"
spectateBar.AnchorPoint = Vector2.new(0.5, 1)
spectateBar.Position = UDim2.new(0.5, 0, 1, -16)
spectateBar.Size = UDim2.fromOffset(420, 38)
spectateBar.BackgroundColor3 = COLOR_PANEL
spectateBar.BackgroundTransparency = 0.16
spectateBar.BorderSizePixel = 0
spectateBar.Visible = false
spectateBar.Parent = screenGui
addCorner(spectateBar, 0.5)
local spectateBarStroke = Instance.new("UIStroke")
spectateBarStroke.Color = Color3.fromRGB(56, 225, 255)
spectateBarStroke.Thickness = 1.5
spectateBarStroke.Transparency = 0.45
spectateBarStroke.Parent = spectateBar

local spectateLabel = newLabel(
	spectateBar,
	"SpectateLabel",
	"LOBBY  -  NEXT ROUND SOON",
	16,
	COLOR_SOFT,
	UDim2.new(0, 16, 0.5, 0),
	UDim2.new(1, -138, 1, 0),
	Vector2.new(0, 0.5),
	Enum.TextXAlignment.Left
)
spectateLabel.BackgroundTransparency = 1

local lobbyToggleButton = Instance.new("TextButton")
lobbyToggleButton.Name = "LobbyToggleButton"
lobbyToggleButton.AnchorPoint = Vector2.new(1, 0.5)
lobbyToggleButton.Position = UDim2.new(1, -6, 0.5, 0)
lobbyToggleButton.Size = UDim2.fromOffset(112, 28)
lobbyToggleButton.BackgroundColor3 = Color3.fromRGB(28, 178, 210)
lobbyToggleButton.BorderSizePixel = 0
lobbyToggleButton.Font = Enum.Font.GothamBlack
lobbyToggleButton.Text = "SPECTATE"
lobbyToggleButton.TextColor3 = COLOR_WHITE
lobbyToggleButton.TextSize = 14
lobbyToggleButton.AutoButtonColor = true
lobbyToggleButton.Parent = spectateBar
addCorner(lobbyToggleButton, 0.5)

-- ============================================================================
-- Buttons: SHOVE (bottom-right corner) and the Power Orb ability above it
-- ============================================================================

local SHOVE_FILL_DARKNESS = 0.35
local ABILITY_FILL_DARKNESS = 0.3
local shoveButton, cooldownFill, shoveLabel, shoveStroke = newRoundButton(screenGui, "ShoveButton", SHOVE_FILL_DARKNESS)

local abilityButton, abilityCooldownFill, abilityLabel, abilityStroke = newRoundButton(screenGui, "AbilityButton", ABILITY_FILL_DARKNESS)
abilityButton.Visible = false -- shown only while you hold an ability
abilityLabel.Text = ""
abilityLabel.TextScaled = true
local abilityLabelLimit = Instance.new("UITextSizeConstraint")
abilityLabelLimit.MaxTextSize = 26
abilityLabelLimit.MinTextSize = 10
abilityLabelLimit.Parent = abilityLabel

-- Ability emblem: the same white glyph that floats on the orb, drawn on the
-- ability's own colour button. The short name sits under it.
local abilityIcon = Instance.new("Frame")
abilityIcon.Name = "AbilityIcon"
abilityIcon.AnchorPoint = Vector2.new(0.5, 0.5)
abilityIcon.Position = UDim2.fromScale(0.5, 0.37)
abilityIcon.Size = UDim2.fromScale(0.74, 0.74)
abilityIcon.BackgroundTransparency = 1
abilityIcon.ZIndex = 3
abilityIcon.Parent = abilityButton
local abilityIconAspect = Instance.new("UIAspectRatioConstraint")
abilityIconAspect.AspectRatio = 1
abilityIconAspect.Parent = abilityIcon
abilityLabel.Position = UDim2.fromScale(0.5, 0.8)
abilityLabel.Size = UDim2.fromScale(1, 0.34)

local function abilityGlyphBar(parent, w, h, x, y, rot)
	local bar = Instance.new("Frame")
	bar.Size = UDim2.fromScale(w, h)
	bar.Position = UDim2.fromScale(x, y)
	bar.AnchorPoint = Vector2.new(0.5, 0.5)
	bar.Rotation = rot or 0
	bar.BackgroundColor3 = COLOR_WHITE
	bar.BorderSizePixel = 0
	bar.ZIndex = 4
	bar.Parent = parent
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 3)
	corner.Parent = bar
	return bar
end

local function drawAbilityGlyph(parent, glyph)
	if glyph == "magnet" then
		abilityGlyphBar(parent, 0.12, 0.44, 0.3, 0.42, 0)
		abilityGlyphBar(parent, 0.12, 0.44, 0.7, 0.42, 0)
		abilityGlyphBar(parent, 0.52, 0.14, 0.5, 0.72, 0)
	elseif glyph == "tornado" then
		abilityGlyphBar(parent, 0.62, 0.1, 0.5, 0.3, 8)
		abilityGlyphBar(parent, 0.44, 0.1, 0.5, 0.5, -6)
		abilityGlyphBar(parent, 0.26, 0.1, 0.5, 0.7, 8)
	elseif glyph == "slam" then
		abilityGlyphBar(parent, 0.56, 0.09, 0.5, 0.78, 0)
		abilityGlyphBar(parent, 0.09, 0.38, 0.5, 0.44, 0)
		abilityGlyphBar(parent, 0.08, 0.26, 0.3, 0.56, -35)
		abilityGlyphBar(parent, 0.08, 0.26, 0.7, 0.56, 35)
	else
		-- dashfist: fist with speed lines
		abilityGlyphBar(parent, 0.28, 0.07, 0.22, 0.34, 0)
		abilityGlyphBar(parent, 0.34, 0.07, 0.26, 0.5, 0)
		abilityGlyphBar(parent, 0.28, 0.07, 0.22, 0.66, 0)
		abilityGlyphBar(parent, 0.34, 0.34, 0.66, 0.5, 0)
	end
end

local shownAbilityKey = nil
local function refreshAbilityIcon(abilityId)
	local cfg = if abilityId and abilityId ~= "Order" then Config.Abilities[abilityId] else nil
	local glyph = if type(cfg) == "table" then cfg.Glyph else nil
	local emblemImages = Config.Orbs and Config.Orbs.EmblemImages
	local imageId = if type(cfg) == "table" and emblemImages then emblemImages[abilityId] else nil
	local hasImage = type(imageId) == "string" and imageId ~= ""
	local key = if hasImage then "img:" .. imageId elseif glyph then "glyph:" .. glyph else nil
	if key == shownAbilityKey then
		return
	end
	shownAbilityKey = key
	for _, child in abilityIcon:GetChildren() do
		if not child:IsA("UIAspectRatioConstraint") then
			child:Destroy()
		end
	end
	if hasImage then
		-- Clip uploaded PNG into a clean circle over the ability-coloured button.
		local wrap = Instance.new("Frame")
		wrap.Name = "LogoWrap"
		wrap.AnchorPoint = Vector2.new(0.5, 0.5)
		wrap.Position = UDim2.fromScale(0.5, 0.5)
		wrap.Size = UDim2.fromScale(0.86, 0.86)
		wrap.BackgroundTransparency = 1
		wrap.ClipsDescendants = true
		wrap.ZIndex = 4
		wrap.Parent = abilityIcon
		local wrapCorner = Instance.new("UICorner")
		wrapCorner.CornerRadius = UDim.new(0.5, 0)
		wrapCorner.Parent = wrap
		local image = Instance.new("ImageLabel")
		image.Name = "Logo"
		image.AnchorPoint = Vector2.new(0.5, 0.5)
		image.Position = UDim2.fromScale(0.5, 0.5)
		image.Size = UDim2.fromScale(1.04, 1.04)
		image.BackgroundTransparency = 1
		image.Image = imageId
		image.ScaleType = Enum.ScaleType.Crop
		image.ZIndex = 4
		image.Parent = wrap
		local imgCorner = Instance.new("UICorner")
		imgCorner.CornerRadius = UDim.new(0.5, 0)
		imgCorner.Parent = image
	elseif glyph then
		drawAbilityGlyph(abilityIcon, glyph)
	end
end

-- Responsive HUD sizing: fits compact Android landscape phones (e.g. 705x338)
-- without overlapping TopBar, PlayerList, QuestPanel, thumbstick, or ability buttons.
local isCompactHud = false
local currentQuestCount = 0
local coinPopupBaseX = 224
local coinPopupBaseY = 62
local passButton = nil -- created right below; layoutHud guards nil
local shopButton = nil -- created right below; layoutHud guards nil
local dailyButton = nil -- created right below; layoutHud guards nil
local passTitleLabel = nil -- created right below; layoutHud guards nil
local shopPanel = nil -- created right below; passPanel Visible guard checks nil
local syncingPanels = false -- true while one panel is closing the other
local setPanelVisible = nil -- assigned once both panels exist; the only modal switch
local refreshShopUi = nil -- assigned with the Cosmetics panel

local function updateQuestPanelSize()
	if currentQuestCount <= 0 then
		questPanel.Visible = false
		return
	end
	local rowStep = if isCompactHud then 16 else 22
	local rowTop = if isCompactHud then 18 else 24
	local panelW = if isCompactHud then 178 else 230
	local rowTextSize = if isCompactHud then 11 else 14
	questHeader.TextSize = if isCompactHud then 10 else 13
	questHeader.Position = UDim2.fromOffset(10, if isCompactHud then 4 else 5)
	for i, row in questRows do
		local lim = row:FindFirstChildOfClass("UITextSizeConstraint")
		if lim then
			lim.MaxTextSize = rowTextSize
		end
		row.TextSize = rowTextSize
		row.Position = UDim2.fromOffset(10, rowTop + (i - 1) * rowStep)
		row.Size = UDim2.new(1, -18, 0, if isCompactHud then 15 else 20)
	end
	questPanel.Size = UDim2.fromOffset(panelW, rowTop + currentQuestCount * rowStep + 4)
	questPanel.Visible = true
end

local function layoutHud()
	local camera = Workspace.CurrentCamera
	local viewport = Vector2.new(1280, 720)
	if camera then
		viewport = camera.ViewportSize
	end
	isCompactHud = viewport.Y < 450 or viewport.X < 900

	if isCompactHud then
		topBar.Position = UDim2.new(0.5, 0, 0, 4)
		topBar.Size = UDim2.fromOffset(math.min(310, math.max(240, viewport.X - 200)), 36)
		aliveLabel.TextSize = 16
		aliveLabel.Position = UDim2.new(0, 14, 0.5, 0)
		aliveLabel.Size = UDim2.fromOffset(100, 28)
		roundLabel.TextSize = 11
		roundLabel.Size = UDim2.fromOffset(72, 24)
		timerLabel.TextSize = 16
		timerLabel.Position = UDim2.new(1, -14, 0.5, 0)
		timerLabel.Size = UDim2.fromOffset(72, 28)

		coinBar.Position = UDim2.new(0.5, 0, 0, 44)
		coinBar.Size = UDim2.fromOffset(244, 24)
		coinTotalLabel.TextSize = 14
		coinTotalLabel.Position = UDim2.new(0, 10, 0.5, 0)
		coinTotalLabel.Size = UDim2.fromOffset(102, 20)
		coinRoundLabel.TextSize = 12
		coinRoundLabel.Position = UDim2.new(1, -10, 0.5, 0)
		coinRoundLabel.Size = UDim2.fromOffset(120, 20)
		coinPopupBaseX = 162
		coinPopupBaseY = 44
		coinPopup.TextSize = 19

		if passTitleLabel then
			passTitleLabel.Position = UDim2.new(0.5, 0, 0, 70)
			passTitleLabel.Size = UDim2.fromOffset(260, 18)
			passTitleLabel.TextSize = 14
		end

		warningLabel.Position = UDim2.new(0.5, 0, 0, 90)
		warningLabel.Size = UDim2.fromOffset(280, 24)
		warningLabel.TextSize = 18

		-- Left column: PASS button at top-left, quests cleanly below it & above thumbstick.
		if passButton then
			passButton.AnchorPoint = Vector2.new(0, 0)
			passButton.Position = UDim2.fromOffset(8, 6)
			passButton.Size = UDim2.fromOffset(72, 28)
			passButton.TextSize = 15
		end
		if shopButton then
			shopButton.AnchorPoint = Vector2.new(0, 0)
			shopButton.Position = UDim2.fromOffset(8, 38)
			shopButton.Size = UDim2.fromOffset(72, 28)
			shopButton.TextSize = 15
		end
		if dailyButton then
			dailyButton.AnchorPoint = Vector2.new(0, 0)
			dailyButton.Position = UDim2.fromOffset(8, 70)
			dailyButton.Size = UDim2.fromOffset(72, 24)
			dailyButton.TextSize = 12
		end
		questPanel.AnchorPoint = Vector2.new(0, 0)
		questPanel.Position = UDim2.fromOffset(8, 100)

		spectateBar.Size = UDim2.fromOffset(math.max(250, math.min(340, viewport.X - 240)), 32)
		spectateLabel.TextSize = 12
		spectateLabel.Size = UDim2.new(1, -106, 1, 0)
		lobbyToggleButton.Size = UDim2.fromOffset(88, 24)
		lobbyToggleButton.TextSize = 11
		toast.Size = UDim2.new(0.52, 0, 0, 28)
		toastSizeLimit.MaxTextSize = 20

		local shoveSize = math.clamp(math.floor(viewport.Y * 0.25), 74, 88)
		local abilitySize = math.floor(shoveSize * 0.78)
		shoveButton.Size = UDim2.fromOffset(shoveSize, shoveSize)
		shoveButton.Position = UDim2.new(1, -16, 1, -14)
		shoveLabel.TextSize = math.floor(shoveSize * 0.24)
		abilityButton.Size = UDim2.fromOffset(abilitySize, abilitySize)
		abilityButton.Position = UDim2.new(1, -16, 1, -(14 + shoveSize + 10))
		abilityLabelLimit.MaxTextSize = math.max(11, math.floor(abilitySize * 0.24))
	else
		topBar.Position = UDim2.new(0.5, 0, 0, 8)
		topBar.Size = UDim2.fromOffset(430, 50)
		aliveLabel.TextSize = 23
		aliveLabel.Position = UDim2.new(0, 22, 0.5, 0)
		aliveLabel.Size = UDim2.fromOffset(132, 40)
		roundLabel.TextSize = 14
		roundLabel.Size = UDim2.fromOffset(96, 30)
		timerLabel.TextSize = 23
		timerLabel.Position = UDim2.new(1, -22, 0.5, 0)
		timerLabel.Size = UDim2.fromOffset(110, 40)

		coinBar.Position = UDim2.new(0.5, 0, 0, 62)
		coinBar.Size = UDim2.fromOffset(320, 30)
		coinTotalLabel.TextSize = 18
		coinTotalLabel.Position = UDim2.new(0, 14, 0.5, 0)
		coinTotalLabel.Size = UDim2.fromOffset(135, 26)
		coinRoundLabel.TextSize = 15
		coinRoundLabel.Position = UDim2.new(1, -14, 0.5, 0)
		coinRoundLabel.Size = UDim2.fromOffset(155, 26)
		coinPopupBaseX = 224
		coinPopupBaseY = 62
		coinPopup.TextSize = 26

		if passTitleLabel then
			passTitleLabel.Position = UDim2.new(0.5, 0, 0, 96)
			passTitleLabel.Size = UDim2.fromOffset(360, 22)
			passTitleLabel.TextSize = 19
		end

		warningLabel.Position = UDim2.new(0.5, 0, 0, 120)
		warningLabel.Size = UDim2.fromOffset(440, 34)
		warningLabel.TextSize = 26

		if passButton then
			passButton.AnchorPoint = Vector2.new(0, 0)
			passButton.Position = UDim2.fromOffset(12, 12)
			passButton.Size = UDim2.fromOffset(90, 36)
			passButton.TextSize = 20
		end
		if shopButton then
			shopButton.AnchorPoint = Vector2.new(0, 0)
			shopButton.Position = UDim2.fromOffset(12, 54)
			shopButton.Size = UDim2.fromOffset(90, 36)
			shopButton.TextSize = 20
		end
		if dailyButton then
			dailyButton.AnchorPoint = Vector2.new(0, 0)
			dailyButton.Position = UDim2.fromOffset(12, 96)
			dailyButton.Size = UDim2.fromOffset(90, 30)
			dailyButton.TextSize = 15
		end
		questPanel.AnchorPoint = Vector2.new(0, 0.5)
		questPanel.Position = UDim2.new(0, 10, 0.5, 12)

		spectateBar.Size = UDim2.fromOffset(456, 38)
		spectateLabel.TextSize = 16
		spectateLabel.Size = UDim2.new(1, -138, 1, 0)
		lobbyToggleButton.Size = UDim2.fromOffset(112, 28)
		lobbyToggleButton.TextSize = 14
		toast.Size = UDim2.new(0.56, 0, 0, 40)
		toastSizeLimit.MaxTextSize = 28

		local shoveSize = math.clamp(math.floor(viewport.Y * 0.27), 86, 132)
		local abilitySize = math.floor(shoveSize * 0.8)
		local margin = 22
		shoveButton.Size = UDim2.fromOffset(shoveSize, shoveSize)
		shoveButton.Position = UDim2.new(1, -24, 1, -margin)
		shoveLabel.TextSize = math.floor(shoveSize * 0.24)
		abilityButton.Size = UDim2.fromOffset(abilitySize, abilitySize)
		abilityButton.Position = UDim2.new(1, -24, 1, -(margin + shoveSize + 14))
		abilityLabelLimit.MaxTextSize = math.max(12, math.floor(abilitySize * 0.24))
	end
	updateQuestPanelSize()
end

local viewportConnection = nil

local function watchViewport()
	if viewportConnection then
		viewportConnection:Disconnect()
		viewportConnection = nil
	end
	local camera = Workspace.CurrentCamera
	if camera then
		viewportConnection = camera:GetPropertyChangedSignal("ViewportSize"):Connect(layoutHud)
	end
end

watchViewport()
Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
	watchViewport()
	layoutHud()
end)
layoutHud()

-- ============================================================================
-- Roblox-style tabbed panels: Battle Pass (Rewards / Premium) & Cosmetics (Shop / Equip)
-- The server owns all XP, claims, coin balance, ownership and equipping.
-- ============================================================================

-- Neutral dark surfaces keep text crisp. Colour only appears in accents:
-- header band, tab pill, strokes, tier badges, icon tiles and buttons.
local UI = {
	Panel = Color3.fromRGB(25, 27, 32),
	Card = Color3.fromRGB(40, 43, 51),
	CardLow = Color3.fromRGB(32, 34, 41),
	Track = Color3.fromRGB(54, 57, 67),
	Line = Color3.fromRGB(96, 101, 116),
	Text = Color3.fromRGB(245, 246, 250),
	TextSoft = Color3.fromRGB(178, 183, 196),
	TextOff = Color3.fromRGB(140, 145, 158),
	Gold = Color3.fromRGB(255, 190, 48),
	Green = Color3.fromRGB(46, 210, 122),
	Teal = Color3.fromRGB(38, 214, 208),
	Font = Enum.Font.GothamMedium,
	FontBold = Enum.Font.GothamBold,
}

-- Button looks per state: { background, text, enabled }
UI.Buttons = {
	claim = { Color3.fromRGB(0, 158, 84), Color3.fromRGB(255, 255, 255), true },
	premium = { UI.Gold, Color3.fromRGB(44, 27, 0), true },
	equip = { UI.Teal, Color3.fromRGB(0, 34, 38), true },
	remove = { Color3.fromRGB(214, 62, 72), Color3.fromRGB(255, 255, 255), true },
	locked = { Color3.fromRGB(58, 61, 71), Color3.fromRGB(164, 169, 182), false },
	claimed = { Color3.fromRGB(28, 52, 42), Color3.fromRGB(104, 230, 158), false },
	equipped = { Color3.fromRGB(20, 58, 62), Color3.fromRGB(110, 240, 234), false },
}

local PASS_THEME = {
	accent = UI.Gold,
	headerLeft = Color3.fromRGB(255, 208, 72),
	headerRight = Color3.fromRGB(255, 142, 44),
	onHeader = Color3.fromRGB(48, 28, 0),
}
local SHOP_THEME = {
	accent = UI.Teal,
	headerLeft = Color3.fromRGB(48, 226, 200),
	headerRight = Color3.fromRGB(0, 156, 236),
	onHeader = Color3.fromRGB(0, 32, 44),
}

local function addPixelCorner(guiObject, px)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, px)
	corner.Parent = guiObject
	return corner
end

local function addLightStroke(guiObject, transparency, thickness, color)
	local stroke = Instance.new("UIStroke")
	stroke.Color = color or UI.Line
	stroke.Transparency = transparency or 0.5
	stroke.Thickness = thickness or 1
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = guiObject
	return stroke
end

local function addGradient(guiObject, from, to, rotation)
	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new(from, to)
	gradient.Rotation = rotation or 0
	gradient.Parent = guiObject
	return gradient
end

local function makeRbxPanel(name, title, theme)
	local panel = Instance.new("Frame")
	panel.Name = name
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromScale(0.94, 0.92)
	panel.BackgroundColor3 = UI.Panel
	panel.BorderSizePixel = 0
	panel.Active = true -- taps on the panel never reach the game behind it
	panel.Visible = false
	panel.ZIndex = 20
	panel.Parent = screenGui
	addPixelCorner(panel, 14)
	addLightStroke(panel, 0.25, 2, theme.accent)
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(960, 390)
	limit.Parent = panel

	-- Bright header band: rounded on top, squared off at the bottom.
	local header = Instance.new("Frame")
	header.Name = "HeaderBand"
	header.Size = UDim2.new(1, 0, 0, 46)
	header.BackgroundColor3 = COLOR_WHITE
	header.BorderSizePixel = 0
	header.ZIndex = 21
	header.Parent = panel
	addPixelCorner(header, 14)
	addGradient(header, theme.headerLeft, theme.headerRight)
	local base = Instance.new("Frame")
	base.Name = "HeaderBase"
	base.Position = UDim2.fromOffset(0, 30)
	base.Size = UDim2.new(1, 0, 0, 16)
	base.BackgroundColor3 = COLOR_WHITE
	base.BorderSizePixel = 0
	base.ZIndex = 21
	base.Parent = panel
	addGradient(base, theme.headerLeft, theme.headerRight)

	local titleLabel = newLabel(panel, "PanelTitle", title, 17, theme.onHeader, UDim2.fromOffset(16, 8), UDim2.fromOffset(110, 30), Vector2.new(0, 0), Enum.TextXAlignment.Left)
	titleLabel.Font = UI.FontBold
	titleLabel.ZIndex = 22
	return panel
end

local function makeRbxTab(parent, name, text, posX, width)
	local tab = Instance.new("TextButton")
	tab.Name = name
	tab.Text = text
	tab.Font = UI.FontBold
	tab.TextSize = 14
	tab.BorderSizePixel = 0
	tab.Position = UDim2.fromOffset(posX, 8)
	tab.Size = UDim2.fromOffset(width, 30)
	tab.ZIndex = 22
	tab.Parent = parent
	addPixelCorner(tab, 15)
	return tab
end

local function setTabActive(tab, active, theme)
	tab.BackgroundColor3 = if active then UI.Panel else COLOR_WHITE
	tab.BackgroundTransparency = if active then 0 else 0.7
	tab.TextColor3 = if active then theme.accent else theme.onHeader
end

local function makeRbxClose(parent, name)
	local btn = Instance.new("TextButton")
	btn.Name = name
	btn.Text = "X"
	btn.Font = UI.FontBold
	btn.TextSize = 15
	btn.TextColor3 = COLOR_WHITE
	btn.BackgroundColor3 = UI.Panel
	btn.BorderSizePixel = 0
	btn.AnchorPoint = Vector2.new(1, 0)
	btn.Position = UDim2.new(1, -10, 0, 8)
	btn.Size = UDim2.fromOffset(30, 30)
	btn.ZIndex = 22
	btn.Parent = parent
	addPixelCorner(btn, 15)
	return btn
end

-- Dark pill at the right side of a header (pass XP, coin balance).
local function makeHeaderPill(parent, name, width, theme)
	local pill = newLabel(parent, name, "", 13, theme.accent, UDim2.new(1, -48, 0, 8), UDim2.fromOffset(width, 30), Vector2.new(1, 0))
	pill.Font = UI.FontBold
	pill.BackgroundColor3 = UI.Panel
	pill.BackgroundTransparency = 0
	pill.ZIndex = 22
	addPixelCorner(pill, 15)
	return pill
end

-- style is a key of UI.Buttons. The click handlers read it back from "State".
local function setTrackButton(button, text, style)
	local look = UI.Buttons[style]
	button.Text = text
	button.BackgroundColor3 = look[1]
	button.TextColor3 = look[2]
	button.AutoButtonColor = look[3]
	button:SetAttribute("State", style)
end

-- A tap on a locked button says what is missing for a moment, then the label returns.
function UI.tellMissing(button, text, coin)
	local old = button.Text
	if old == text then
		return
	end
	button.Text = text
	if coin then
		coin.Visible = false
	end
	task.delay(1.3, function()
		if button.Text == text then -- a refresh in between already put the right label back
			button.Text = old
			if coin then
				coin.Visible = true
			end
		end
	end)
end

function UI.tellMissingXp(button, tierNumber, xp)
	local need = (UI.PassThresholds[tierNumber] or 0) - math.floor(tonumber(xp) or 0)
	if need > 0 then
		UI.tellMissing(button, string.format("Need %d more XP", need))
	end
end

-- Every list scrolls the same way: wheel, touch drag, or a bar wide enough to grab.
-- Never nest one ScrollingFrame in another: the outer one takes the mouse wheel.
local SCROLL_BAR = 10
local function styleVerticalScroll(scroll, color)
	scroll.Active = true
	scroll.ScrollingEnabled = true
	scroll.ScrollingDirection = Enum.ScrollingDirection.Y
	scroll.ScrollBarThickness = SCROLL_BAR
	scroll.ScrollBarImageColor3 = color
	scroll.VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar -- content never sits under the bar
end

local function makeActionButton(parent, name, textSize)
	local btn = Instance.new("TextButton")
	btn.Name = name
	btn.Text = ""
	btn.Font = UI.FontBold
	btn.TextSize = textSize
	btn.BorderSizePixel = 0
	btn.ZIndex = 25
	btn.Parent = parent
	addPixelCorner(btn, 8)
	return btn
end

-- ============================================================================
-- Battle Pass panel (tabs: Rewards | Premium)
-- ============================================================================

local passAction = remotes:WaitForChild("PassAction")
local passStateEvent = remotes:WaitForChild("PassState")
local BP = Config.BattlePass

local passInfo = {
	xp = 0,
	claimed = {},
	premium = false,
	equipped = {},
	premiumActive = BP.PremiumGamePassId ~= 0,
	premiumPrice = BP.PremiumPriceRobux or 249,
}

local passThresholds = {}
do
	local sum = 0
	for _, tier in BP.Tiers do
		sum += math.floor(tier.XPRequired or 0)
		passThresholds[tier.Tier] = sum
	end
end
UI.PassThresholds = passThresholds

local function rewardKey(tierNumber, track, index, reward)
	return string.format("%d_%s_%d_%s", tierNumber, track, index, tostring(reward.Id))
end

local function rewardNames(list)
	local names = {}
	for _, reward in list or {} do
		table.insert(names, tostring(reward.Name or reward.Id))
	end
	if #names == 0 then
		return "-"
	end
	return table.concat(names, ", ")
end

local function resolveTitleName(titleId)
	if not titleId then
		return nil
	end
	for _, tier in BP.Tiers do
		for _, list in { tier.Free, tier.Premium } do
			for _, reward in list do
				if reward.Type == "Title" and reward.Id == titleId then
					return reward.Name
				end
			end
		end
	end
	if Config.Shop and type(Config.Shop.Items) == "table" then
		for _, item in Config.Shop.Items do
			if item.Type == "Title" and item.Id == titleId then
				return item.Name
			end
		end
	end
	return nil
end

-- Equipped title, shown under the coin pill.
passTitleLabel = newLabel(screenGui, "PlayerTitleLabel", "", 19, COLOR_GOLD, UDim2.new(0.5, 0, 0, 96), UDim2.fromOffset(360, 22), Vector2.new(0.5, 0))
passTitleLabel.TextStrokeColor3 = COLOR_STROKE
passTitleLabel.TextStrokeTransparency = 0
passTitleLabel.Visible = false
-- On a phone the big banner (3-2-1, YOU WIN!) covers this spot, so the label steps aside.
function UI.showTitleLabel()
	passTitleLabel.Visible = passTitleLabel.Text ~= "" and not (isCompactHud and banner.Visible)
end
banner:GetPropertyChangedSignal("Visible"):Connect(UI.showTitleLabel)

passButton = Instance.new("TextButton")
passButton.Name = "PassButton"
passButton.Text = "PASS"
passButton.Font = FONT
passButton.TextSize = 20
passButton.TextColor3 = COLOR_WHITE
passButton.BackgroundColor3 = Color3.fromRGB(240, 150, 20)
passButton.BorderSizePixel = 0
passButton.AnchorPoint = Vector2.new(0, 0)
passButton.Position = UDim2.fromOffset(12, 12)
passButton.Size = UDim2.fromOffset(90, 36)
passButton.Parent = screenGui
addCorner(passButton, 0.5)
layoutHud()

local passPanel = makeRbxPanel("PassPanel", "Battle Pass", PASS_THEME)
local passTabRewards = makeRbxTab(passPanel, "TabRewards", "Rewards", 128, 88)
local passTabPremium = makeRbxTab(passPanel, "TabPremium", "Premium", 222, 88)
local passClose = makeRbxClose(passPanel, "PassClose")
local passXpLabel = makeHeaderPill(passPanel, "PassXp", 126, PASS_THEME)

-- Solid coloured tile with a white glyph for each cosmetic, drawn in code (no
-- uploaded assets). One colour per Type; a few named rewards get their own.
-- One distinct icon for every named item: its own tile colour and its own white
-- glyph (shape), both drawn in code. Never one generic glyph for several items.
-- Format: [itemId] = { colour, glyph, text }
UI.TileColors = {
	-- Coin packs (Buy Coins tab): big coin tiles, one colour each.
	coins_300 = { Color3.fromRGB(250, 190, 50), "coin", "300" },
	coins_800 = { Color3.fromRGB(60, 200, 200), "coin", "800" },
	-- Chaos Actions (Config.Robux.Actions)
	action_revive = { Color3.fromRGB(40, 185, 105), "plus" },
	action_nuke = { Color3.fromRGB(245, 175, 30), "starburst" },
	action_meteor = { Color3.fromRGB(240, 90, 35), "meteor" },
	action_tornado = { Color3.fromRGB(30, 165, 150), "funnel" },
	action_collapse = { Color3.fromRGB(220, 55, 75), "ringbreak" },
	action_tier = { Color3.fromRGB(245, 170, 30), "tierup" },
	action_alltiers = { Color3.fromRGB(250, 150, 30), "tierup" },
	action_streak = { Color3.fromRGB(240, 105, 45), "flame" },
	action_quests = { Color3.fromRGB(65, 140, 245), "checklist" },
	action_coins2x = { Color3.fromRGB(235, 175, 30), "double" },
	action_gift_premium = { Color3.fromRGB(245, 190, 45), "gift" },
	action_gift_starter = { Color3.fromRGB(55, 185, 200), "gift" },
	action_gift_deluxe = { Color3.fromRGB(245, 145, 45), "gift" },
	action_gift_ultimate = { Color3.fromRGB(165, 95, 240), "gift" },
	coins_2000 = { Color3.fromRGB(170, 110, 240), "coin", "2000" },
	-- Coin grants: coin ring + the amount, a different colour for each grant.
	coins_25 = { Color3.fromRGB(255, 176, 32), "coin", "25" },
	coins_30 = { Color3.fromRGB(255, 140, 60), "coin", "30" },
	coins_40 = { Color3.fromRGB(250, 205, 80), "coin", "40" },
	coins_50 = { Color3.fromRGB(255, 110, 90), "coin", "50" },
	coins_60 = { Color3.fromRGB(180, 215, 60), "coin", "60" },
	coins_75 = { Color3.fromRGB(90, 200, 190), "coin", "75" },
	coins_100 = { Color3.fromRGB(160, 110, 245), "coin", "100" },
	coins_150 = { Color3.fromRGB(235, 120, 180), "coin", "150" },
	coins_200 = { Color3.fromRGB(240, 70, 110), "coin", "200" },
	-- Titles
	title_rookie = { Color3.fromRGB(56, 140, 255), "crown" },
	title_brawler = { Color3.fromRGB(30, 170, 150), "fist" },
	title_ring_king = { Color3.fromRGB(150, 90, 240), "crown_ring" },
	title_unstoppable = { Color3.fromRGB(255, 96, 56), "crown_flame" },
	title_gilded_legend = { Color3.fromRGB(226, 168, 20), "crown_gem" },
	-- Shove trails
	trail_shove_neon_cyan = { Color3.fromRGB(0, 190, 230), "comet" },
	trail_shove_crimson = { Color3.fromRGB(215, 45, 70), "slash" },
	trail_shove_gold = { Color3.fromRGB(240, 180, 30), "goldstar" },
	trail_shove_lava = { Color3.fromRGB(255, 84, 20), "lava" },
	-- Dash trails
	trail_dash_electric_spark = { Color3.fromRGB(255, 230, 90), "chevron2" },
	trail_dash_emerald = { Color3.fromRGB(40, 190, 120), "chevron3" },
	-- Ring-out effects
	ko_confetti_pop = { Color3.fromRGB(255, 95, 170), "confetti" },
	ko_ice_shatter = { Color3.fromRGB(120, 210, 255), "shards" },
	ko_lightning_strike = { Color3.fromRGB(250, 165, 0), "bolt" },
	ko_starburst = { Color3.fromRGB(255, 120, 80), "starburst" },
	ko_black_hole = { Color3.fromRGB(105, 65, 215), "hole" },
	ko_royal_eclipse = { Color3.fromRGB(70, 90, 220), "eclipse" },
	-- Poses
	pose_idle_hero = { Color3.fromRGB(70, 175, 220), "pose_idle" },
	pose_victory_flex = { Color3.fromRGB(230, 95, 45), "pose_flex" },
	pose_victory_cheer = { Color3.fromRGB(255, 145, 200), "pose_cheer" },
	pose_victory_bow = { Color3.fromRGB(130, 115, 235), "pose_bow" },
	pose_victory_legend = { Color3.fromRGB(205, 65, 235), "pose_legend" },
	-- Older / unused types keep a simple type default
	Title = Color3.fromRGB(56, 140, 255),
	ShoveTrail = Color3.fromRGB(0, 180, 216),
	DashTrail = Color3.fromRGB(122, 96, 255),
	AbilitySkin = Color3.fromRGB(64, 176, 255),
	ShoveSkin = Color3.fromRGB(236, 72, 78),
	RingOutEffect = Color3.fromRGB(255, 84, 146),
	Aura = Color3.fromRGB(172, 84, 255),
	VictoryEmote = Color3.fromRGB(38, 192, 112),
	VictoryPose = Color3.fromRGB(240, 128, 44),
	Pose = Color3.fromRGB(230, 120, 60),
}

local DEFAULT_GLYPH_BY_TYPE = {
	Coins = "coin",
	Title = "crown",
	ShoveTrail = "comet",
	DashTrail = "chevron2",
	RingOutEffect = "starburst",
	AbilitySkin = "diamond",
	ShoveSkin = "fist",
	Aura = "aura",
	VictoryEmote = "pose_cheer",
	VictoryPose = "pose_flex",
	Pose = "pose_idle",
}

local function makeIconShape(parent, w, h, x, y, rot, color, cornerPx)
	local f = Instance.new("Frame")
	f.Size = UDim2.fromOffset(w, h)
	f.Position = UDim2.fromScale(x, y)
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Rotation = rot
	f.BackgroundColor3 = color
	f.BorderSizePixel = 0
	f.ZIndex = 24
	f.Parent = parent
	if cornerPx then
		addPixelCorner(f, cornerPx)
	end
	return f
end

-- Draws the white glyph for one item on its tile. Every glyph below is a
-- different shape, so two items never share the same icon.
local function drawGlyph(badge, glyph, tint, dark, white, text)
	local function s(w, h, x, y, rot, color, corner)
		return makeIconShape(badge, w, h, x, y, rot or 0, color, corner)
	end

	if glyph == "coin" then
		s(27, 27, 0.5, 0.5, 0, white, 14)
		s(21, 21, 0.5, 0.5, 0, tint, 11)
		s(13, 2, 0.5, 0.76, 0, white, 1)
		local amount = Instance.new("TextLabel")
		amount.Name = "Amount"
		amount.BackgroundTransparency = 1
		amount.AnchorPoint = Vector2.new(0.5, 0.5)
		amount.Position = UDim2.fromScale(0.5, 0.49)
		amount.Size = UDim2.fromScale(if #tostring(text or "") > 3 then 0.56 else 0.68, 0.42) -- "2000" must stay inside the ring
		amount.Font = UI.FontBold
		amount.Text = tostring(text or "")
		amount.TextScaled = true
		amount.TextColor3 = white
		amount.ZIndex = 25
		amount.Parent = badge
		local limit = Instance.new("UITextSizeConstraint")
		limit.MaxTextSize = if #tostring(text or "") >= 3 then 11 else 14
		limit.MinTextSize = 6
		limit.Parent = amount
	elseif glyph == "crown" then
		for _, x in { 0.26, 0.5, 0.74 } do
			s(9, 9, x, 0.48, 45, white, 1)
			s(5, 5, x, 0.25, 0, white, 3)
		end
		s(26, 9, 0.5, 0.63, 0, white, 2)
		s(26, 3, 0.5, 0.81, 0, white, 1)
	elseif glyph == "crown_flame" then
		-- Flame diamond above a wider crown
		s(12, 12, 0.5, 0.2, 45, white, 2)
		s(6, 6, 0.5, 0.24, 45, tint, 1)
		s(9, 9, 0.22, 0.5, 45, white, 1)
		s(9, 9, 0.78, 0.5, 45, white, 1)
		s(28, 9, 0.5, 0.65, 0, white, 2)
		s(28, 3, 0.5, 0.82, 0, white, 1)
	elseif glyph == "crown_ring" then
		-- Crown sitting inside a ring
		s(30, 30, 0.5, 0.5, 0, white, 15)
		s(23, 23, 0.5, 0.5, 0, tint, 12)
		for _, x in { 0.36, 0.5, 0.64 } do
			s(6, 6, x, 0.43, 45, white, 1)
		end
		s(18, 6, 0.5, 0.58, 0, white, 2)
		s(18, 2, 0.5, 0.7, 0, white, 1)
	elseif glyph == "fist" then
		-- Boxing glove: big padded fist with a thumb
		s(22, 18, 0.46, 0.44, 0, white, 7)
		s(11, 10, 0.76, 0.5, 0, white, 5)
		s(18, 3, 0.46, 0.26, 0, dark, 1)
		s(15, 6, 0.46, 0.74, 0, white, 3)
		s(3, 12, 0.34, 0.5, 0, dark, 1)
	elseif glyph == "comet" then
		s(14, 4, 0.36, 0.3, 0, white, 2)
		s(20, 4, 0.32, 0.5, 0, white, 2)
		s(14, 4, 0.36, 0.7, 0, white, 2)
		s(18, 18, 0.66, 0.5, 0, white, 9)
		s(8, 8, 0.69, 0.5, 0, tint, 4)
	elseif glyph == "slash" then
		-- Three diagonal claw slashes
		for i, y in { 0.3, 0.5, 0.7 } do
			s(26 - i * 2, 4, 0.5, y, -32, white, 2)
		end
	elseif glyph == "goldstar" then
		-- Five-point star with speed streaks behind it
		s(16, 16, 0.62, 0.46, 45, white, 2)
		s(8, 8, 0.62, 0.46, 45, tint, 1)
		s(14, 3, 0.28, 0.32, 0, white, 2)
		s(18, 3, 0.3, 0.52, 0, white, 2)
		s(12, 3, 0.28, 0.72, 0, white, 2)
	elseif glyph == "chevron2" then
		-- Double forward arrow + spark dots
		for _, x in { 0.36, 0.6 } do
			s(15, 5, x, 0.39, 45, white, 2)
			s(15, 5, x, 0.61, -45, white, 2)
		end
		s(5, 5, 0.84, 0.32, 0, white, 3)
		s(4, 4, 0.86, 0.68, 0, white, 2)
	elseif glyph == "chevron3" then
		-- Triple forward arrow (leaf-like waves)
		for _, x in { 0.28, 0.48, 0.68 } do
			s(14, 4, x, 0.4, 45, white, 2)
			s(14, 4, x, 0.6, -45, white, 2)
		end
	elseif glyph == "confetti" then
		s(7, 7, 0.28, 0.3, 20, Color3.fromRGB(255, 232, 110), 1)
		s(7, 7, 0.7, 0.27, -18, white, 1)
		s(9, 9, 0.5, 0.52, 45, white, 1)
		s(6, 6, 0.27, 0.72, 10, white, 1)
		s(7, 7, 0.73, 0.7, -30, Color3.fromRGB(150, 240, 255), 1)
	elseif glyph == "shards" then
		-- Three ice shards (tall diamonds)
		s(12, 24, 0.32, 0.5, 18, white, 2)
		s(14, 28, 0.56, 0.48, -8, white, 2)
		s(10, 20, 0.78, 0.56, -22, white, 2)
	elseif glyph == "crown_gem" then
		-- Crown with a diamond gem and a double band
		for _, x in { 0.24, 0.76 } do
			s(9, 9, x, 0.46, 45, white, 1)
		end
		s(12, 12, 0.5, 0.28, 45, white, 2)
		s(6, 6, 0.5, 0.28, 45, tint, 1)
		s(28, 10, 0.5, 0.64, 0, white, 2)
		s(24, 3, 0.5, 0.84, 0, white, 1)
	elseif glyph == "lava" then
		-- Wavy lava flow: three flame bars of different height
		s(24, 5, 0.5, 0.32, -10, white, 3)
		s(28, 5, 0.5, 0.52, 8, white, 3)
		s(22, 5, 0.5, 0.72, -8, white, 3)
		s(6, 6, 0.82, 0.22, 45, white, 1)
		s(5, 5, 0.18, 0.82, 45, white, 1)
	elseif glyph == "eclipse" then
		-- Royal eclipse: a crescent moon ring around a dark core
		s(30, 30, 0.5, 0.5, 0, white, 15)
		s(22, 22, 0.5, 0.5, 0, tint, 11)
		s(16, 16, 0.44, 0.46, 0, white, 8)
		s(13, 13, 0.58, 0.54, 0, tint, 7)
	elseif glyph == "pose_legend" then
		-- Figure with one fist raised and a spark above it
		s(10, 10, 0.42, 0.3, 0, white, 5)
		s(12, 15, 0.42, 0.64, 0, white, 4)
		s(4, 18, 0.72, 0.38, -20, white, 2)
		s(7, 7, 0.8, 0.16, 45, white, 1)
		s(4, 12, 0.4, 0.86, 12, white, 2)
		s(4, 12, 0.58, 0.86, -12, white, 2)
	elseif glyph == "bolt" then
		s(6, 17, 0.55, 0.34, 28, white, 1)
		s(17, 5, 0.5, 0.5, 0, white, 1)
		s(6, 17, 0.45, 0.66, 28, white, 1)
	elseif glyph == "starburst" then
		-- Eight-point star burst
		for _, angle in { 0, 45, 90, 135 } do
			s(30, 4, 0.5, 0.5, angle, white, 2)
		end
		s(12, 12, 0.5, 0.5, 0, white, 6)
		s(5, 5, 0.5, 0.5, 0, tint, 3)
	elseif glyph == "hole" then
		s(28, 28, 0.5, 0.5, 0, white, 14)
		s(19, 19, 0.5, 0.5, 0, Color3.fromRGB(16, 10, 34), 10)
		s(7, 7, 0.82, 0.26, 45, white, 1)
	elseif glyph == "plus" then
		s(8, 26, 0.5, 0.5, 0, white, 2)
		s(26, 8, 0.5, 0.5, 0, white, 2)
	elseif glyph == "meteor" then
		-- Rock falling down-left with three fire streaks behind it
		s(4, 16, 0.62, 0.28, 42, white, 2)
		s(4, 20, 0.74, 0.44, 42, white, 2)
		s(4, 12, 0.44, 0.24, 42, white, 2)
		s(18, 18, 0.38, 0.62, 0, white, 9)
		s(5, 5, 0.34, 0.58, 0, tint, 3)
	elseif glyph == "funnel" then
		-- Tornado: bars that get narrower toward the ground
		for i, w in { 28, 23, 17, 11, 6 } do
			s(w, 4, 0.5 + (i % 2) * 0.05, 0.08 + i * 0.15, 0, white, 2)
		end
	elseif glyph == "ringbreak" then
		-- Outer ring with a piece breaking off
		s(30, 30, 0.5, 0.5, 0, white, 15)
		s(21, 21, 0.5, 0.5, 0, tint, 11)
		s(9, 9, 0.5, 0.5, 0, white, 5)
		s(4, 14, 0.8, 0.22, 45, tint, 0)
		s(4, 14, 0.2, 0.78, 45, tint, 0)
	elseif glyph == "tierup" then
		-- Two arrows pointing up
		for _, y in { 0.3, 0.6 } do
			s(16, 5, 0.33, y + 0.06, -40, white, 2)
			s(16, 5, 0.67, y + 0.06, 40, white, 2)
		end
	elseif glyph == "flame" then
		s(20, 20, 0.5, 0.62, 45, white, 7)
		s(12, 12, 0.56, 0.34, 45, white, 3)
		s(10, 10, 0.5, 0.68, 45, tint, 3)
	elseif glyph == "checklist" then
		for _, y in { 0.26, 0.5, 0.74 } do
			s(6, 6, 0.24, y, 0, white, 2)
			s(18, 4, 0.62, y, 0, white, 2)
		end
	elseif glyph == "double" then
		-- Two coins
		s(22, 22, 0.38, 0.42, 0, white, 11)
		s(15, 15, 0.38, 0.42, 0, tint, 8)
		s(22, 22, 0.62, 0.6, 0, white, 11)
		s(15, 15, 0.62, 0.6, 0, tint, 8)
	elseif glyph == "gift" then
		-- Wrapped gift box with ribbon and bow
		s(24, 16, 0.5, 0.64, 0, white, 3)
		s(26, 6, 0.5, 0.38, 0, white, 2)
		s(5, 22, 0.5, 0.56, 0, tint, 0)
		s(9, 6, 0.36, 0.24, -22, white, 3)
		s(9, 6, 0.64, 0.24, 22, white, 3)
	elseif glyph == "diamond" then
		s(20, 20, 0.5, 0.5, 45, white, 3)
		s(10, 10, 0.5, 0.5, 45, tint, 2)
	elseif glyph == "aura" then
		s(28, 28, 0.5, 0.5, 0, white, 14)
		s(21, 21, 0.5, 0.5, 0, tint, 11)
		s(10, 10, 0.5, 0.5, 0, white, 5)
	elseif glyph == "pose_flex" then
		-- Figure with both arms bent up in a flex
		s(10, 10, 0.46, 0.24, 0, white, 5)
		s(12, 16, 0.46, 0.6, 0, white, 4)
		s(4, 12, 0.24, 0.44, 20, white, 2)
		s(11, 4, 0.24, 0.3, 0, white, 2)
		s(4, 12, 0.68, 0.44, -20, white, 2)
		s(11, 4, 0.68, 0.3, 0, white, 2)
	elseif glyph == "pose_cheer" then
		-- Figure with both arms straight up in a V
		s(10, 10, 0.46, 0.34, 0, white, 5)
		s(12, 14, 0.46, 0.68, 0, white, 4)
		s(4, 18, 0.24, 0.4, 24, white, 2)
		s(4, 18, 0.68, 0.4, -24, white, 2)
	elseif glyph == "pose_bow" then
		-- Figure bowing: head low, body bent flat
		s(9, 9, 0.26, 0.62, 0, white, 5)
		s(22, 9, 0.54, 0.46, 24, white, 4)
		s(4, 12, 0.84, 0.72, 0, white, 2)
		s(10, 4, 0.3, 0.8, 0, white, 2)
	elseif glyph == "pose_idle" then
		-- Figure standing with hands on hips
		s(10, 10, 0.5, 0.24, 0, white, 5)
		s(12, 15, 0.5, 0.56, 0, white, 4)
		s(4, 11, 0.3, 0.52, 32, white, 2)
		s(4, 11, 0.7, 0.52, -32, white, 2)
		s(4, 12, 0.4, 0.82, 12, white, 2)
		s(4, 12, 0.6, 0.82, -12, white, 2)
	end
end

UI.LogoImages = {} -- every logo ImageLabel built at startup, preloaded below

-- Returns the 40x40 tile and a shade frame that mutes it while locked.
local function buildRewardIcon(parent, reward, pos, scale)
	local id = tostring(reward.Id or "")
	local t = reward.Type
	local entry = UI.TileColors[id]
	local tint = UI.Line
	local glyph = DEFAULT_GLYPH_BY_TYPE[t] or "diamond"
	local text = nil
	if type(entry) == "table" then
		tint = entry[1]
		glyph = entry[2] or glyph
		text = entry[3]
	elseif typeof(entry) == "Color3" then
		tint = entry
	elseif t == "Coins" then
		tint = Color3.fromRGB(255, 176, 32)
		text = tostring(reward.Amount or "")
	elseif typeof(reward.Color) == "Color3" then
		tint = reward.Color
	end
	local dark = tint:Lerp(Color3.new(0, 0, 0), 0.5)
	local white = COLOR_WHITE

	local badge = Instance.new("Frame")
	badge.Name = "Icon_" .. id
	badge.Size = UDim2.fromOffset(40, 40)
	badge.Position = pos
	badge.AnchorPoint = Vector2.new(0.5, 0.5)
	badge.BackgroundColor3 = tint
	badge.BorderSizePixel = 0
	badge.ZIndex = 23
	badge.Parent = parent
	addPixelCorner(badge, 10)
	addGradient(badge, COLOR_WHITE, Color3.fromRGB(205, 205, 215), 90)
	if scale and scale ~= 1 then
		local uiScale = Instance.new("UIScale")
		uiScale.Scale = scale
		uiScale.Parent = badge
	end

	-- An uploaded logo (Config.ItemIcons) replaces the code-drawn tile.
	local logo = Config.ItemIcons and Config.ItemIcons[id]
	if logo then
		badge.BackgroundTransparency = 1
		local image = Instance.new("ImageLabel")
		image.Name = "Logo"
		image.Size = UDim2.fromScale(1, 1)
		image.BackgroundTransparency = 1
		image.Image = logo
		-- Title logos are wide badges: show all of them. The rest are square tiles.
		image.ScaleType = if t == "Title" then Enum.ScaleType.Fit else Enum.ScaleType.Crop
		image.ZIndex = 24
		image.Parent = badge
		if UI.LogoImages then
			table.insert(UI.LogoImages, image)
		end
		addPixelCorner(image, 8)
	else
		drawGlyph(badge, glyph, tint, dark, white, text)
	end

	-- Shop trails and effects show their own colour as a dot on the tile.
	if not logo and typeof(reward.Color) == "Color3" then
		local dot = makeIconShape(badge, 13, 13, 0.93, 0.93, 0, reward.Color, 7)
		dot.ZIndex = 26
		addLightStroke(dot, 0, 2, UI.Card)
	end

	local shade = Instance.new("Frame")
	shade.Name = "LockedShade"
	shade.Size = UDim2.fromScale(1, 1)
	shade.BackgroundColor3 = UI.CardLow
	shade.BackgroundTransparency = 0.45
	shade.BorderSizePixel = 0
	shade.Visible = false
	shade.ZIndex = 27
	shade.Parent = badge
	addPixelCorner(shade, 10)
	return badge, shade
end

-- Rewards tab content: one vertical list, a row per tier (Premium card | Free card)
local passRewardsPage = Instance.new("Frame")
passRewardsPage.Name = "RewardsPage"
passRewardsPage.Position = UDim2.fromOffset(12, 56)
passRewardsPage.Size = UDim2.new(1, -24, 1, -62)
passRewardsPage.BackgroundTransparency = 1
passRewardsPage.ZIndex = 21
passRewardsPage.Parent = passPanel

-- Premium perks strip near the top: what Premium gives, readable before buying.
do
	local perks = BP.PremiumPerks or {}
	local coinPct = math.round(((tonumber(perks.CoinMultiplier) or 1) - 1) * 100)
	local xpPct = math.round(((tonumber(perks.XpMultiplier) or 1) - 1) * 100)
	local strip = Instance.new("Frame")
	strip.Name = "PerksStrip"
	strip.Position = UDim2.fromOffset(0, 0)
	strip.Size = UDim2.new(1, 0, 0, 20)
	strip.BackgroundColor3 = UI.Card
	strip.BorderSizePixel = 0
	strip.ZIndex = 21
	strip.Parent = passRewardsPage
	addPixelCorner(strip, 10)
	addLightStroke(strip, 0.2, 1, UI.Gold)
	local text = string.format("PREMIUM PERKS: +%d%% COINS • +%d%% XP", coinPct, xpPct)
	local label = newLabel(strip, "PerksLabel", text, 12, UI.Gold, UDim2.fromOffset(12, 0), UDim2.new(1, -24, 1, 0), Vector2.new(0, 0), Enum.TextXAlignment.Left)
	label.Font = UI.FontBold
	label.TextScaled = true
	label.ZIndex = 22
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = 12
	limit.MinTextSize = 8
	limit.Parent = label
end

local passXpBar = Instance.new("Frame")
passXpBar.Name = "PassXpBar"
passXpBar.Position = UDim2.fromOffset(0, 24)
passXpBar.Size = UDim2.new(1, 0, 0, 8)
passXpBar.BackgroundColor3 = UI.Track
passXpBar.BorderSizePixel = 0
passXpBar.ZIndex = 21
passXpBar.Parent = passRewardsPage
addPixelCorner(passXpBar, 4)
local passXpFill = Instance.new("Frame")
passXpFill.Name = "Fill"
passXpFill.Size = UDim2.fromScale(0, 1)
passXpFill.BackgroundColor3 = COLOR_WHITE
passXpFill.BorderSizePixel = 0
passXpFill.ZIndex = 22
passXpFill.Parent = passXpBar
addPixelCorner(passXpFill, 4)
addGradient(passXpFill, PASS_THEME.headerLeft, PASS_THEME.headerRight)

local passScroll = Instance.new("ScrollingFrame")
passScroll.Name = "PassTiers"
passScroll.Position = UDim2.fromOffset(0, 68)
passScroll.Size = UDim2.new(1, 0, 1, -68)
passScroll.BackgroundTransparency = 1
passScroll.BorderSizePixel = 0
styleVerticalScroll(passScroll, PASS_THEME.accent)
passScroll.ZIndex = 21
passScroll.Parent = passRewardsPage

-- Compact Skip buttons (shared state/IDs with Shop -> Actions -> Boosts).
local function getBoostDef(id)
	for _, b in (Config.Robux and Config.Robux.Boosts or {}) do
		if b.Id == id then
			return b
		end
	end
	return nil
end

local passSkipButtons = {}
local passShopAction = remotes:WaitForChild("ShopAction")
local function buildPassSkipBar(parent, name, y, widthOffset)
	local bar = Instance.new("Frame")
	bar.Name = name
	bar.Position = UDim2.fromOffset(0, y)
	bar.Size = UDim2.new(1, widthOffset or 0, 0, 26)
	bar.BackgroundTransparency = 1
	bar.ZIndex = 22
	bar.Parent = parent

	local skip1Btn = makeActionButton(bar, "Skip1Button", 12)
	skip1Btn.Position = UDim2.fromScale(0, 0)
	skip1Btn.Size = UDim2.new(0.5, -3, 1, 0)
	skip1Btn.ZIndex = 23
	skip1Btn.Activated:Connect(function()
		if skip1Btn:GetAttribute("State") == "premium" then
			passShopAction:FireServer("buyBoost", "tier")
		end
	end)

	local skipAllBtn = makeActionButton(bar, "SkipAllButton", 12)
	skipAllBtn.Position = UDim2.new(0.5, 3, 0, 0)
	skipAllBtn.Size = UDim2.new(0.5, -3, 1, 0)
	skipAllBtn.ZIndex = 23
	skipAllBtn.Activated:Connect(function()
		if skipAllBtn:GetAttribute("State") == "premium" then
			passShopAction:FireServer("buyBoost", "alltiers")
		end
	end)

	table.insert(passSkipButtons, { skip1 = skip1Btn, skipAll = skipAllBtn })
	return bar
end

buildPassSkipBar(passRewardsPage, "PassSkipBar", 36, 0)

-- Shared confirmation modal when tapping Claim on an unreached tier.
local skipPromptBg = Instance.new("Frame")
skipPromptBg.Name = "SkipTierPrompt"
skipPromptBg.Size = UDim2.fromScale(1, 1)
skipPromptBg.BackgroundColor3 = Color3.new(0, 0, 0)
skipPromptBg.BackgroundTransparency = 0.45
skipPromptBg.BorderSizePixel = 0
skipPromptBg.Visible = false
skipPromptBg.ZIndex = 60
skipPromptBg.Parent = screenGui

local skipPromptCard = Instance.new("Frame")
skipPromptCard.Name = "Card"
skipPromptCard.AnchorPoint = Vector2.new(0.5, 0.5)
skipPromptCard.Position = UDim2.fromScale(0.5, 0.5)
skipPromptCard.Size = UDim2.fromOffset(332, 124)
skipPromptCard.BackgroundColor3 = Color3.fromRGB(24, 18, 46)
skipPromptCard.BorderSizePixel = 0
skipPromptCard.ZIndex = 61
skipPromptCard.Parent = skipPromptBg
addPixelCorner(skipPromptCard, 12)
addLightStroke(skipPromptCard, 0.2, 1.5, UI.Gold)

local skipPromptText = newLabel(skipPromptCard, "PromptText", "", 15, UI.Text, UDim2.fromOffset(14, 12), UDim2.new(1, -28, 0, 52), Vector2.new(0, 0), Enum.TextXAlignment.Center)
skipPromptText.Font = UI.FontBold
skipPromptText.TextWrapped = true
skipPromptText.ZIndex = 62

local skipConfirmBtn = makeActionButton(skipPromptCard, "SkipConfirmButton", 13)
skipConfirmBtn.Position = UDim2.new(0, 14, 1, -48)
skipConfirmBtn.Size = UDim2.new(0.5, -18, 0, 36)
skipConfirmBtn.ZIndex = 62

local skipNotNowBtn = makeActionButton(skipPromptCard, "NotNowButton", 13)
skipNotNowBtn.Position = UDim2.new(0.5, 4, 1, -48)
skipNotNowBtn.Size = UDim2.new(0.5, -18, 0, 36)
skipNotNowBtn.ZIndex = 62
setTrackButton(skipNotNowBtn, "Not now", "locked")

skipConfirmBtn.Activated:Connect(function()
	if skipConfirmBtn:GetAttribute("State") == "premium" then
		skipPromptBg.Visible = false
		passShopAction:FireServer("buyBoost", "tier")
	end
end)
skipNotNowBtn.Activated:Connect(function()
	skipPromptBg.Visible = false
end)

function UI.showSkipPrompt(tierNumber)
	local def = getBoostDef("tier")
	local price = def and math.floor(tonumber(def.RobuxPrice) or 49) or 49
	local active = def ~= nil and def.ProductId ~= nil and def.ProductId ~= 0
	if active then
		skipPromptText.Text = string.format("Tier %d is not unlocked yet. Skip to it for %d R$?", tierNumber, price)
		setTrackButton(skipConfirmBtn, string.format("Skip 1 Tier %d R$", price), "premium")
	else
		skipPromptText.Text = string.format("Tier %d is not unlocked yet. Skip 1 Tier is coming soon!", tierNumber)
		setTrackButton(skipConfirmBtn, "Coming soon", "locked")
	end
	skipPromptBg.Visible = true
	local gs = game:GetService("GuiService")
	if gs:IsTenFootInterface() or UserInputService:GetLastInputType().Name:find("Gamepad") ~= nil then
		gs.SelectedObject = skipConfirmBtn
	end
end

function UI.refreshPassSkipButtons()
	local maxXp = UI.PassThresholds[#BP.Tiers] or math.huge
	local atMax = passInfo.xp >= maxXp
	local d1 = getBoostDef("tier")
	local da = getBoostDef("alltiers")
	local p1 = d1 and math.floor(tonumber(d1.RobuxPrice) or 49) or 49
	local pa = da and math.floor(tonumber(da.RobuxPrice) or 399) or 399
	local a1 = d1 ~= nil and d1.ProductId ~= nil and d1.ProductId ~= 0
	local aa = da ~= nil and da.ProductId ~= nil and da.ProductId ~= 0
	for _, pair in passSkipButtons do
		if not a1 then
			setTrackButton(pair.skip1, "Coming soon", "locked")
		elseif atMax then
			setTrackButton(pair.skip1, "Top tier", "locked")
		else
			setTrackButton(pair.skip1, string.format("Skip 1 Tier  %d R$", p1), "premium")
		end
		if not aa then
			setTrackButton(pair.skipAll, "Coming soon", "locked")
		elseif atMax then
			setTrackButton(pair.skipAll, "All tiers unlocked", "locked")
		else
			setTrackButton(pair.skipAll, string.format("Skip All Tiers  %d R$", pa), "premium")
		end
	end
end

local TIER_BADGE_W = 66 -- space for the tier badge on the left of every row

-- Put something in the left (0) or right (1) half of the space beside the badge.
local function placeTierColumn(guiObject, column, y, height)
	guiObject.Position = UDim2.new(column * 0.5, TIER_BADGE_W - column * (TIER_BADGE_W / 2 - 4), 0, y)
	guiObject.Size = UDim2.new(0.5, -(TIER_BADGE_W / 2) - 8, 0, height)
end

-- Returns a table with the parts refreshPassUi restyles, or nil for an empty slot.
local function buildRewardCard(parent, name, list, column, accent)
	local card = Instance.new("Frame")
	card.Name = name
	placeTierColumn(card, column, 1, 70)
	card.BackgroundColor3 = UI.Card
	card.BorderSizePixel = 0
	card.ZIndex = 22
	card.Parent = parent
	addPixelCorner(card, 10)

	if not list or #list == 0 then
		card.BackgroundColor3 = UI.CardLow
		card.BackgroundTransparency = 0.4
		addLightStroke(card, 0.75, 1)
		local emptyLbl = newLabel(card, "Empty", "—", 16, UI.Line, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1), Vector2.new(0.5, 0.5))
		emptyLbl.Font = UI.Font
		emptyLbl.ZIndex = 23
		return nil
	end

	local stroke = addLightStroke(card, 0.3, 1, accent)

	-- Icon tile(s) on the left, reward name + claim button on the right.
	local shades = {}
	if #list == 1 then
		local _, shade = buildRewardIcon(card, list[1], UDim2.new(0, 30, 0.5, 0))
		shades[1] = shade
	else
		for i = 1, 2 do
			local _, shade = buildRewardIcon(card, list[i], UDim2.new(0, 30, 0.5, if i == 1 then -12 else 12), 0.55)
			shades[i] = shade
		end
	end

	local nameLbl = newLabel(card, "RewardName", rewardNames(list), 12, UI.Text, UDim2.fromOffset(60, 5), UDim2.new(1, -68, 1, -39), Vector2.new(0, 0), Enum.TextXAlignment.Left)
	nameLbl.Font = UI.Font
	nameLbl.TextWrapped = true
	nameLbl.TextScaled = true -- long names shrink to two lines instead of being cut
	nameLbl.ZIndex = 23
	local nameLimit = Instance.new("UITextSizeConstraint")
	nameLimit.MaxTextSize = 12
	nameLimit.MinTextSize = 8
	nameLimit.Parent = nameLbl

	local btn = makeActionButton(card, name .. "Button", 13)
	btn.AnchorPoint = Vector2.new(0, 1)
	btn.Position = UDim2.new(0, 60, 1, -7)
	btn.Size = UDim2.new(1, -68, 0, 26)
	return { card = card, stroke = stroke, shades = shades, name = nameLbl, button = btn, accent = accent }
end

-- Column headings plus one row per tier, starting at y = top inside a vertical list.
-- Used by the PASS panel and the shop Pass tab, so both look and scroll the same.
local function buildTierList(scroll, top)
	local rows = {}
	for column, info in { { "Premium", UI.Gold }, { "Free", UI.Green } } do
		local heading = newLabel(scroll, info[1] .. "Heading", info[1], 12, info[2], UDim2.new(), UDim2.new(), Vector2.new(0, 0))
		placeTierColumn(heading, column - 1, top, 18)
		heading.Font = UI.FontBold
		heading.ZIndex = 23
	end
	for index, tier in BP.Tiers do
		local row = Instance.new("Frame")
		row.Name = "Tier" .. tostring(tier.Tier)
		row.Position = UDim2.fromOffset(0, top + 24 + (index - 1) * 80)
		row.Size = UDim2.new(1, 0, 0, 72)
		row.BackgroundTransparency = 1
		row.ZIndex = 22
		row.Parent = scroll

		-- Tier badge + total XP required
		local badge = newLabel(row, "TierBadge", "Tier " .. tostring(tier.Tier), 12, UI.TextOff, UDim2.fromOffset(1, 13), UDim2.fromOffset(58, 22), Vector2.new(0, 0))
		badge.Font = UI.FontBold
		badge.BackgroundTransparency = 0
		badge.ZIndex = 23
		addPixelCorner(badge, 12)
		local xpLabel = newLabel(row, "TierXp", tostring(passThresholds[tier.Tier] or 0) .. " XP", 11, UI.TextOff, UDim2.fromOffset(1, 39), UDim2.fromOffset(58, 18), Vector2.new(0, 0))
		xpLabel.Font = UI.FontBold
		xpLabel.ZIndex = 23

		rows[index] = {
			tier = tier,
			badge = badge,
			xpLabel = xpLabel,
			Premium = buildRewardCard(row, "PremiumCard", tier.Premium, 0, UI.Gold),
			Free = buildRewardCard(row, "FreeCard", tier.Free, 1, UI.Green),
		}
	end
	scroll.CanvasSize = UDim2.fromOffset(0, top + 24 + #BP.Tiers * 80)
	return rows
end

local passRows = buildTierList(passScroll, 0)

-- Premium tab content
local passPremiumPage = Instance.new("Frame")
passPremiumPage.Name = "PremiumPage"
passPremiumPage.Position = UDim2.fromOffset(12, 58)
passPremiumPage.Size = UDim2.new(1, -24, 1, -70)
passPremiumPage.BackgroundColor3 = UI.Card
passPremiumPage.BorderSizePixel = 0
passPremiumPage.Visible = false
passPremiumPage.ZIndex = 21
passPremiumPage.Parent = passPanel
addPixelCorner(passPremiumPage, 12)
addLightStroke(passPremiumPage, 0.3, 1, UI.Gold)

local function summarizePassTrack(trackKey)
	local coins = 0
	local counts = {}
	for _, tier in BP.Tiers do
		for _, reward in tier[trackKey] or {} do
			if reward.Type == "Coins" then
				coins += math.floor(tonumber(reward.Amount) or 0)
			else
				counts[reward.Type] = (counts[reward.Type] or 0) + 1
			end
		end
	end
	local parts = {}
	if coins > 0 then
		table.insert(parts, string.format("%d Coins", coins))
	end
	local labels = {
		{ "Title", "Title", "Titles" },
		{ "ShoveTrail", "Shove Trail", "Shove Trails" },
		{ "DashTrail", "Dash Trail", "Dash Trails" },
		{ "RingOutEffect", "Ring-Out FX", "Ring-Out FX" },
		{ "Pose", "Pose", "Poses" },
	}
	for _, info in labels do
		local n = counts[info[1]] or 0
		if n == 1 then
			table.insert(parts, "1 " .. info[2])
		elseif n > 1 then
			table.insert(parts, string.format("%d %s", n, info[3]))
		end
	end
	return table.concat(parts, ", ")
end

do
	local perks = BP.PremiumPerks or {}
	local coinPct = math.round(((tonumber(perks.CoinMultiplier) or 1) - 1) * 100)
	local xpPct = math.round(((tonumber(perks.XpMultiplier) or 1) - 1) * 100)
	local price = math.floor(tonumber(BP.PremiumPriceRobux) or 249)
	local freeText = summarizePassTrack("Free")
	local premText = summarizePassTrack("Premium")

	local title = newLabel(passPremiumPage, "PremTitle", "Season 1 Premium Pass — " .. tostring(price) .. " Robux", 19, UI.Gold, UDim2.fromOffset(18, 10), UDim2.new(1, -36, 0, 24), Vector2.new(0, 0), Enum.TextXAlignment.Left)
	title.Font = UI.FontBold
	title.ZIndex = 22

	local desc = newLabel(
		passPremiumPage,
		"PremDesc",
		string.format(
			"PERMANENT PERKS: +%d%% COINS on everything you earn  •  +%d%% BATTLE PASS XP\n"
				.. "10 TIERS — Free: %s\n"
				.. "PREMIUM (gold row): %s\n"
				.. "Rewards stay forever — no time limit, one-time purchase!",
			coinPct,
			xpPct,
			freeText,
			premText
		),
		12,
		UI.TextSoft,
		UDim2.fromOffset(18, 34),
		UDim2.new(1, -36, 0, 62),
		Vector2.new(0, 0),
		Enum.TextXAlignment.Left
	)
	desc.Font = UI.Font
	desc.TextWrapped = true
	desc.TextYAlignment = Enum.TextYAlignment.Top
	desc.ZIndex = 22

	-- One tile per kind of reward in the Premium row.
	local shown = {}
	local x = 38
	for _, tier in BP.Tiers do
		for _, reward in tier.Premium or {} do
			if not shown[reward.Type] then
				shown[reward.Type] = true
				buildRewardIcon(passPremiumPage, reward, UDim2.new(0, x, 1, -80))
				x += 50
			end
		end
	end
end

local premBuyButton = makeActionButton(passPremiumPage, "PremBuyButton", 16)
premBuyButton.AnchorPoint = Vector2.new(0, 1)
premBuyButton.Position = UDim2.new(0, 18, 1, -14)
premBuyButton.Size = UDim2.fromOffset(230, 42)

local premStatusLabel = newLabel(passPremiumPage, "PremStatus", "", 12, UI.TextSoft, UDim2.new(0, 262, 1, -56), UDim2.new(1, -280, 0, 42), Vector2.new(0, 0), Enum.TextXAlignment.Left)
premStatusLabel.Font = UI.Font
premStatusLabel.TextWrapped = true
premStatusLabel.ZIndex = 22

local function setPassTab(tabName)
	UI.currentPassTab = tabName
	local isRewards = tabName == "Rewards"
	passRewardsPage.Visible = isRewards
	passPremiumPage.Visible = not isRewards
	setTabActive(passTabRewards, isRewards, PASS_THEME)
	setTabActive(passTabPremium, not isRewards, PASS_THEME)
end
setPassTab("Rewards")

passTabRewards.Activated:Connect(function()
	setPassTab("Rewards")
end)
passTabPremium.Activated:Connect(function()
	setPassTab("Premium")
end)

local function hasUnclaimed(tierNumber, track, list, claimed)
	for index, reward in list or {} do
		if not claimed[rewardKey(tierNumber, track, index, reward)] then
			return true
		end
	end
	return false
end

-- One card: which button it shows and how bright it is.
local function refreshRewardCard(card, reached, trackOpen, soon, unclaimed)
	if not card then
		return
	end
	local claimable = reached and trackOpen and unclaimed
	if soon then
		setTrackButton(card.button, "Soon", "locked")
	elseif not reached then
		setTrackButton(card.button, "Locked", "locked")
	elseif not trackOpen then
		setTrackButton(card.button, "Buy", "premium")
	elseif unclaimed then
		setTrackButton(card.button, "Claim", "claim")
	else
		setTrackButton(card.button, "Claimed", "claimed")
	end
	card.card.BackgroundColor3 = if reached then UI.Card else UI.CardLow
	card.stroke.Color = if reached then card.accent else UI.Line
	card.stroke.Transparency = if claimable then 0 elseif reached then 0.45 else 0.6
	card.stroke.Thickness = if claimable then 2 else 1
	card.name.TextColor3 = if reached then UI.Text else UI.TextOff
	for _, shade in card.shades do
		shade.Visible = not reached
	end
end

-- Widgets of the shop's Pass tab. They are filled in with the shop panel
-- below and share the same passInfo state as the Pass panel.
local shopPassRows = {}
local shopPassTierLabel = nil
local shopPassXpFill = nil
local shopPassBuyButton = nil
local shopPassBuyNote = nil

-- One track row (used by both the Pass panel track and the shop Pass tab).
local function refreshTrackRow(row, xp, premium, soon, claimed)
	local tier = row.tier
	local number = tier.Tier
	local reached = xp >= (passThresholds[number] or math.huge)
	row.badge.BackgroundColor3 = if reached then UI.Gold else UI.Track
	row.badge.TextColor3 = if reached then PASS_THEME.onHeader else UI.TextSoft
	row.xpLabel.TextColor3 = if reached then UI.Gold else UI.TextOff
	refreshRewardCard(row.Free, reached, true, false, hasUnclaimed(number, "Free", tier.Free, claimed))
	refreshRewardCard(row.Premium, reached, premium, soon, hasUnclaimed(number, "Premium", tier.Premium, claimed))
end

local function refreshPassUi()
	local xp = math.floor(tonumber(passInfo.xp) or 0)
	local maxXp = passThresholds[#BP.Tiers] or 0
	local percent = if maxXp > 0 then math.clamp(xp / maxXp, 0, 1) else 0
	passXpLabel.Text = string.format("%d / %d XP", xp, maxXp)
	passXpFill.Size = UDim2.fromScale(percent, 1)
	passXpFill.Visible = percent > 0

	local price = math.floor(tonumber(passInfo.premiumPrice) or BP.PremiumPriceRobux or 249)
	if passInfo.premium then
		setTrackButton(premBuyButton, "Owned", "claimed")
		premStatusLabel.Text = "Premium unlocked! Rewards stay forever — claim reached tiers in Rewards."
		if shopPassBuyButton then
			setTrackButton(shopPassBuyButton, "Owned", "claimed")
		end
		if shopPassBuyNote then
			shopPassBuyNote.Text = "Premium unlocked forever! Claim your reached rewards below."
		end
	elseif passInfo.premiumActive then
		setTrackButton(premBuyButton, "Buy for " .. tostring(price) .. " Robux", "premium")
		premStatusLabel.Text = "One-time purchase • Rewards stay forever, no time limit."
		if shopPassBuyButton then
			setTrackButton(shopPassBuyButton, "Buy Premium — " .. tostring(price) .. " Robux", "premium")
		end
		if shopPassBuyNote then
			shopPassBuyNote.Text = tostring(price) .. " Robux one-time  •  Rewards stay forever, no time limit."
		end
	else
		setTrackButton(premBuyButton, "Coming soon", "locked")
		premStatusLabel.Text = "Not for sale yet."
		if shopPassBuyButton then
			setTrackButton(shopPassBuyButton, "Coming soon", "locked")
		end
		if shopPassBuyNote then
			shopPassBuyNote.Text = "Not for sale yet."
		end
	end

	local claimed = passInfo.claimed or {}
	local soon = not passInfo.premiumActive and not passInfo.premium
	for _, row in passRows do
		refreshTrackRow(row, xp, passInfo.premium, soon, claimed)
	end

	-- Shop Pass tab: same state, shown inside the shop panel.
	local tierNow = 0
	for number in passThresholds do
		if xp >= passThresholds[number] and number > tierNow then
			tierNow = number
		end
	end
	if shopPassTierLabel then
		shopPassTierLabel.Text = string.format("Tier %d / %d  •  %d / %d XP", tierNow, #BP.Tiers, xp, maxXp)
	end
	if shopPassXpFill then
		shopPassXpFill.Size = UDim2.fromScale(percent, 1)
		shopPassXpFill.Visible = percent > 0
	end
	for _, row in shopPassRows do
		refreshTrackRow(row, xp, passInfo.premium, soon, claimed)
	end
	UI.refreshPassSkipButtons()

	-- Equipped title, shown under the coin pill (checks Battle Pass and Shop).
	local titleText = resolveTitleName(passInfo.equipped and passInfo.equipped.Title)
	passTitleLabel.Text = if titleText then "TITLE: " .. titleText else ""
	UI.showTitleLabel()
end

premBuyButton.Activated:Connect(function()
	if passInfo.premiumActive and not passInfo.premium then
		passAction:FireServer("buyPremium")
	end
end)

for _, row in passRows do
	for _, track in { "Free", "Premium" } do
		local card = row[track]
		if card then
			card.button.Activated:Connect(function()
				local state = card.button:GetAttribute("State")
				if state == "claim" then
					passAction:FireServer("claim", row.tier.Tier, track)
				elseif state == "premium" then
					passAction:FireServer("buyPremium")
				elseif state == "locked" then
					if passInfo.xp < (UI.PassThresholds[row.tier.Tier] or math.huge) then
						UI.showSkipPrompt(row.tier.Tier)
					else
						UI.tellMissingXp(card.button, row.tier.Tier, passInfo.xp)
					end
				end
			end)
		end
	end
end

passPanel:GetPropertyChangedSignal("Visible"):Connect(function()
	if passPanel.Visible then
		if syncingPanels then
			return
		end
		if shopPanel and shopPanel.Visible then
			syncingPanels = true
			shopPanel.Visible = false
			syncingPanels = false
		end
		refreshPassUi()
	end
end)

passButton.Activated:Connect(function()
	if not setPanelVisible then
		return
	end
	setPanelVisible(if passPanel.Visible then nil else "Pass")
end)
passClose.Activated:Connect(function()
	if setPanelVisible then
		setPanelVisible(nil)
	else
		passPanel.Visible = false
	end
end)

-- ============================================================================
-- Cosmetics panel (tabs: Shop | Equip)
-- ============================================================================

local shopAction = remotes:WaitForChild("ShopAction")
local shopStateEvent = remotes:WaitForChild("ShopState")
local SHOP_ITEMS = (Config.Shop and Config.Shop.Items) or {}

local shopInfo = { coins = 0, owned = {}, passClaimed = {}, equipped = {}, bundlesOwned = {}, heldGifts = {}, vipOwned = false, vipActive = (Config.Robux and Config.Robux.VipGamePassId or 0) ~= 0 }

shopButton = Instance.new("TextButton")
shopButton.Name = "ShopButton"
shopButton.Text = "SHOP"
shopButton.Font = FONT
shopButton.TextSize = 20
shopButton.TextColor3 = COLOR_WHITE
shopButton.BackgroundColor3 = Color3.fromRGB(0, 164, 176)
shopButton.BorderSizePixel = 0
shopButton.AnchorPoint = Vector2.new(0, 0)
shopButton.Position = UDim2.fromOffset(12, 54)
shopButton.Size = UDim2.fromOffset(90, 36)
shopButton.Parent = screenGui
addCorner(shopButton, 0.5)
layoutHud()

shopPanel = makeRbxPanel("ShopPanel", "Shop", SHOP_THEME)
local shopTabShop = makeRbxTab(shopPanel, "TabCosmetics", "Cosmetics", 66, 82)
local shopTabEquip = makeRbxTab(shopPanel, "TabEquip", "Equip", 152, 52)
local shopTabBundles = makeRbxTab(shopPanel, "TabBundles", "Bundles", 208, 66)
local shopTabPass = makeRbxTab(shopPanel, "TabPass", "Pass", 278, 46)
local shopTabBuyCoins = makeRbxTab(shopPanel, "TabBuyCoins", "Buy Coins", 328, 80)
UI.TabActions = makeRbxTab(shopPanel, "TabActions", "Actions", 412, 66)
local shopClose = makeRbxClose(shopPanel, "ShopClose")

local shopCoinsLabel = makeHeaderPill(shopPanel, "ShopCoins", 126, SHOP_THEME)
shopCoinsLabel.TextColor3 = UI.Gold
local ROBUX = Config.Robux or { Bundles = {}, CoinPacks = {} }

-- Small "How to get" line at the top of every tab (one per tab, only the
-- active tab's line is visible).
local shopHowToLines = {}
local function makeHowToGetLine(tabName, text)
	local line = newLabel(shopPanel, "HowToGet_" .. tabName, text, 11, UI.TextSoft, UDim2.fromOffset(14, 52), UDim2.new(1, -28, 0, 14), Vector2.new(0, 0), Enum.TextXAlignment.Left)
	line.Font = UI.Font
	line.ZIndex = 22
	line.Visible = false
	shopHowToLines[tabName] = line
	return line
end

-- Cosmetics tab content (the existing coin shop list, unchanged)
local shopScroll = Instance.new("ScrollingFrame")
shopScroll.Name = "ShopItems"
shopScroll.Position = UDim2.fromOffset(12, 70)
shopScroll.Size = UDim2.new(1, -24, 1, -80)
shopScroll.BackgroundTransparency = 1
shopScroll.BorderSizePixel = 0
styleVerticalScroll(shopScroll, SHOP_THEME.accent)
shopScroll.CanvasSize = UDim2.new()
shopScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
shopScroll.ZIndex = 21
shopScroll.Parent = shopPanel
makeHowToGetLine("Cosmetics", "How to get: coins from matches and quests. Unlocked items can be equipped in Equip.")

-- Equip tab content (rebuilt dynamically from owned Shop + claimed Pass items)
local equipScroll = Instance.new("ScrollingFrame")
equipScroll.Name = "EquipItems"
equipScroll.Position = UDim2.fromOffset(12, 70)
equipScroll.Size = UDim2.new(1, -24, 1, -80)
equipScroll.BackgroundTransparency = 1
equipScroll.BorderSizePixel = 0
styleVerticalScroll(equipScroll, SHOP_THEME.accent)
equipScroll.Visible = false
equipScroll.ZIndex = 21
equipScroll.Parent = shopPanel
makeHowToGetLine("Equip", "How to get: coins from matches and quests, Battle Pass rewards and Robux bundles.")

-- Pass tab content: Season 1 pass inside the shop (shares passInfo with the Pass panel).
-- One vertical list: the Premium benefits card + buy button first, then one row per
-- tier (Premium card | Free card), so the same scroll reaches Tier 10 on every device.
local shopPassPage = Instance.new("ScrollingFrame")
shopPassPage.Name = "ShopPassPage"
shopPassPage.Position = UDim2.fromOffset(12, 70)
shopPassPage.Size = UDim2.new(1, -24, 1, -80)
shopPassPage.BackgroundTransparency = 1
shopPassPage.BorderSizePixel = 0
styleVerticalScroll(shopPassPage, PASS_THEME.accent)
shopPassPage.Visible = false
shopPassPage.ZIndex = 21
shopPassPage.Parent = shopPanel
makeHowToGetLine("Pass", "Earn XP in matches & quests. Scroll down for all 10 tiers.")

do
	local perks = BP.PremiumPerks or {}
	local coinPct = math.round(((tonumber(perks.CoinMultiplier) or 1) - 1) * 100)
	local xpPct = math.round(((tonumber(perks.XpMultiplier) or 1) - 1) * 100)
	local price = math.floor(tonumber(BP.PremiumPriceRobux) or 249)
	local freeText = summarizePassTrack("Free")
	local premText = summarizePassTrack("Premium")

	local benefits = Instance.new("Frame")
	benefits.Name = "ShopPassBenefits"
	benefits.Position = UDim2.fromOffset(0, 0)
	benefits.Size = UDim2.new(1, -6, 0, 98)
	benefits.BackgroundColor3 = UI.Card
	benefits.BorderSizePixel = 0
	benefits.ZIndex = 22
	benefits.Parent = shopPassPage
	addPixelCorner(benefits, 12)
	addLightStroke(benefits, 0.15, 1.5, UI.Gold)

	local perkLine = newLabel(
		benefits,
		"PerksLine",
		string.format("PREMIUM PASS PERKS:  +%d%% COINS on everything you earn  •  +%d%% BATTLE PASS XP", coinPct, xpPct),
		12,
		UI.Gold,
		UDim2.fromOffset(12, 6),
		UDim2.new(1, -24, 0, 18),
		Vector2.new(0, 0),
		Enum.TextXAlignment.Left
	)
	perkLine.Font = UI.FontBold
	perkLine.TextScaled = true
	perkLine.ZIndex = 23
	local pLim = Instance.new("UITextSizeConstraint")
	pLim.MaxTextSize = 12
	pLim.MinTextSize = 8
	pLim.Parent = perkLine

	local tierSummary = newLabel(
		benefits,
		"TierSummary",
		string.format("10 Tiers — Free: %s   •   [PREMIUM]: %s", freeText, premText),
		11,
		UI.Text,
		UDim2.fromOffset(12, 26),
		UDim2.new(1, -24, 0, 30),
		Vector2.new(0, 0),
		Enum.TextXAlignment.Left
	)
	tierSummary.Font = UI.Font
	tierSummary.TextWrapped = true
	tierSummary.TextScaled = true
	tierSummary.TextYAlignment = Enum.TextYAlignment.Top
	tierSummary.ZIndex = 23
	local tLim = Instance.new("UITextSizeConstraint")
	tLim.MaxTextSize = 11
	tLim.MinTextSize = 8
	tLim.Parent = tierSummary

	shopPassBuyButton = makeActionButton(benefits, "ShopPassBuyButton", 13)
	shopPassBuyButton.Position = UDim2.fromOffset(12, 61)
	shopPassBuyButton.Size = UDim2.fromOffset(218, 29)
	shopPassBuyButton.ZIndex = 24
	shopPassBuyButton.Activated:Connect(function()
		if passInfo.premiumActive and not passInfo.premium then
			passAction:FireServer("buyPremium")
		end
	end)

	shopPassBuyNote = newLabel(
		benefits,
		"ShopPassBuyNote",
		tostring(price) .. " Robux one-time  •  Rewards stay forever, no time limit.",
		11,
		UI.TextSoft,
		UDim2.fromOffset(240, 61),
		UDim2.new(1, -252, 0, 29),
		Vector2.new(0, 0),
		Enum.TextXAlignment.Left
	)
	shopPassBuyNote.Font = UI.Font
	shopPassBuyNote.TextWrapped = true
	shopPassBuyNote.TextScaled = true
	shopPassBuyNote.ZIndex = 23
	local nLim = Instance.new("UITextSizeConstraint")
	nLim.MaxTextSize = 11
	nLim.MinTextSize = 8
	nLim.Parent = shopPassBuyNote

	local xpBar = Instance.new("Frame")
	xpBar.Name = "ShopPassXpBar"
	xpBar.Position = UDim2.fromOffset(0, 106)
	xpBar.Size = UDim2.new(1, -6, 0, 8)
	xpBar.BackgroundColor3 = UI.Track
	xpBar.BorderSizePixel = 0
	xpBar.ZIndex = 22
	xpBar.Parent = shopPassPage
	addPixelCorner(xpBar, 4)

	shopPassXpFill = Instance.new("Frame")
	shopPassXpFill.Name = "Fill"
	shopPassXpFill.Size = UDim2.fromScale(0, 1)
	shopPassXpFill.BackgroundColor3 = COLOR_WHITE
	shopPassXpFill.BorderSizePixel = 0
	shopPassXpFill.ZIndex = 23
	shopPassXpFill.Parent = xpBar
	addPixelCorner(shopPassXpFill, 4)
	addGradient(shopPassXpFill, PASS_THEME.headerLeft, PASS_THEME.headerRight)

	shopPassTierLabel = newLabel(shopPassPage, "ShopPassTier", "Tier 0 / 10  •  0 / 3300 XP", 11, UI.Gold, UDim2.new(1, -8, 0, 116), UDim2.fromOffset(230, 14), Vector2.new(1, 0), Enum.TextXAlignment.Right)
	shopPassTierLabel.Font = UI.FontBold
	shopPassTierLabel.ZIndex = 23

	buildPassSkipBar(shopPassPage, "ShopPassSkipBar", 134, -6)

	shopPassRows = buildTierList(shopPassPage, 166)

	for _, row in shopPassRows do
		for _, track in { "Free", "Premium" } do
			local card = row[track]
			if card then
				card.button.Activated:Connect(function()
					local state = card.button:GetAttribute("State")
					if state == "claim" then
						passAction:FireServer("claim", row.tier.Tier, track)
					elseif state == "premium" then
						passAction:FireServer("buyPremium")
					elseif state == "locked" then
						if passInfo.xp < (UI.PassThresholds[row.tier.Tier] or math.huge) then
							UI.showSkipPrompt(row.tier.Tier)
						else
							UI.tellMissingXp(card.button, row.tier.Tier, passInfo.xp)
						end
					end
				end)
			end
		end
	end
end

-- Bundles tab content (one-time GamePass bundles, built from Config.Robux)
local bundlesScroll = Instance.new("ScrollingFrame")
bundlesScroll.Name = "BundleItems"
bundlesScroll.Position = UDim2.fromOffset(12, 70)
bundlesScroll.Size = UDim2.new(1, -24, 1, -80)
bundlesScroll.BackgroundTransparency = 1
bundlesScroll.BorderSizePixel = 0
styleVerticalScroll(bundlesScroll, SHOP_THEME.accent)
bundlesScroll.CanvasSize = UDim2.new()
bundlesScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
bundlesScroll.Visible = false
bundlesScroll.ZIndex = 21
bundlesScroll.Parent = shopPanel
makeHowToGetLine("Bundles", "How to get: Robux. One-time GamePasses; each bundle unlocks its cosmetics forever.")

-- Buy Coins tab content (repeatable Developer Product coin packs)
local packsScroll = Instance.new("ScrollingFrame")
packsScroll.Name = "CoinPackItems"
packsScroll.Position = UDim2.fromOffset(12, 70)
packsScroll.Size = UDim2.new(1, -24, 1, -80)
packsScroll.BackgroundTransparency = 1
packsScroll.BorderSizePixel = 0
styleVerticalScroll(packsScroll, SHOP_THEME.accent)
packsScroll.CanvasSize = UDim2.new()
packsScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
packsScroll.Visible = false
packsScroll.ZIndex = 21
packsScroll.Parent = shopPanel
makeHowToGetLine("Buy Coins", "How to get: Robux. Repeatable coin packs; the coins stay in your saved total.")

-- Actions tab content (repeatable Chaos Actions: one compact row each)
UI.ActionsScroll = packsScroll:Clone()
UI.ActionsScroll.Name = "ActionItems"
UI.ActionsScroll.Parent = shopPanel
makeHowToGetLine("Actions", "Instant, repeatable. Actions fire right away; Boosts and Gifts are below.")
UI.ActionRows = {}
UI.GiftRows = {}
function UI.addActionRow(action, y, remoteAction)
	local card = Instance.new("Frame")
	card.Name = "Action_" .. tostring(action.Id)
	card.Position = UDim2.fromOffset(0, y)
	card.Size = UDim2.new(1, -8, 0, 52)
	card.BackgroundColor3 = UI.Card
	card.BorderSizePixel = 0
	card.ZIndex = 22
	card.Parent = UI.ActionsScroll
	addPixelCorner(card, 10)
	addLightStroke(card, 0.5, 1, action.Color)

	buildRewardIcon(card, { Id = "action_" .. action.Id }, UDim2.fromOffset(30, 26))

	local nameLbl = newLabel(card, "ActionName", action.Title, 15, UI.Text, UDim2.fromOffset(60, 7), UDim2.new(1, -196, 0, 20), Vector2.new(0, 0), Enum.TextXAlignment.Left)
	nameLbl.Font = UI.FontBold
	nameLbl.ZIndex = 23
	local infoLbl = newLabel(card, "ActionInfo", action.Info, 12, UI.TextSoft, UDim2.fromOffset(60, 27), UDim2.new(1, -196, 0, 17), Vector2.new(0, 0), Enum.TextXAlignment.Left)
	infoLbl.Font = UI.Font
	infoLbl.ZIndex = 23

	local btn = makeActionButton(card, "ActionButton", 14)
	btn.AnchorPoint = Vector2.new(1, 0.5)
	btn.Position = UDim2.new(1, -10, 0.5, 0)
	btn.Size = UDim2.fromOffset(112, 34)
	btn.Activated:Connect(function()
		if btn:GetAttribute("State") == "premium" or (remoteAction == "giftList" and btn:GetAttribute("State") == "claim") then
			shopAction:FireServer(remoteAction, action.Id) -- opens the Roblox prompt or gift picker
		end
	end)
	if not action.ProductId or action.ProductId == 0 then
		setTrackButton(btn, "Coming soon", "locked")
	else
		setTrackButton(btn, tostring(action.RobuxPrice) .. " Robux", "premium")
	end
	local row = { action = action, info = infoLbl, button = btn }
	table.insert(UI.ActionRows, row)
	return row
end
do
	local y = 0
	for _, action in ROBUX.Actions or {} do
		UI.addActionRow(action, y, "buyAction")
		y += 58
	end
	local heading = newLabel(UI.ActionsScroll, "BoostsHeading", "BOOSTS", 14, UI.Gold, UDim2.fromOffset(4, y + 2), UDim2.new(1, -12, 0, 20), Vector2.new(0, 0), Enum.TextXAlignment.Left)
	heading.Font = UI.FontBold
	heading.ZIndex = 23
	y += 26
	for _, boost in ROBUX.Boosts or {} do
		UI.addActionRow(boost, y, "buyBoost")
		y += 58
	end
	local giftHeading = newLabel(UI.ActionsScroll, "GiftsHeading", "GIFTS", 14, UI.Gold, UDim2.fromOffset(4, y + 2), UDim2.new(1, -12, 0, 20), Vector2.new(0, 0), Enum.TextXAlignment.Left)
	giftHeading.Font = UI.FontBold
	giftHeading.ZIndex = 23
	y += 26
	for _, gift in ROBUX.Gifts or {} do
		local row = UI.addActionRow(gift, y, "giftList")
		UI.GiftRows[gift.Id] = row
		y += 58
	end
end

-- Compact player picker for Gifts (fits inside desktop and 663x311 phone shop panel).
local giftPicker = Instance.new("Frame")
giftPicker.Name = "GiftPicker"
giftPicker.AnchorPoint = Vector2.new(0.5, 0.5)
giftPicker.Position = UDim2.fromScale(0.5, 0.54)
giftPicker.Size = UDim2.fromScale(0.86, 0.8)
giftPicker.BackgroundColor3 = Color3.fromRGB(22, 18, 42)
giftPicker.BorderSizePixel = 0
giftPicker.Visible = false
giftPicker.ZIndex = 35
giftPicker.Parent = shopPanel
addPixelCorner(giftPicker, 12)
addLightStroke(giftPicker, 0.25, 1.5, UI.Gold)
local giftPickerSizeConstraint = Instance.new("UISizeConstraint")
giftPickerSizeConstraint.MaxSize = Vector2.new(380, 252)
giftPickerSizeConstraint.Parent = giftPicker

local giftPickerTitle = newLabel(giftPicker, "Title", "Gift to...", 16, UI.Gold, UDim2.fromOffset(12, 8), UDim2.new(1, -24, 0, 24), Vector2.new(0, 0), Enum.TextXAlignment.Left)
giftPickerTitle.Font = UI.FontBold
giftPickerTitle.ZIndex = 36

local giftPickerScroll = Instance.new("ScrollingFrame")
giftPickerScroll.Name = "Players"
giftPickerScroll.Position = UDim2.fromOffset(12, 36)
giftPickerScroll.Size = UDim2.new(1, -24, 1, -84)
giftPickerScroll.BackgroundColor3 = Color3.fromRGB(16, 13, 30)
giftPickerScroll.BorderSizePixel = 0
giftPickerScroll.ScrollBarThickness = 6
giftPickerScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
giftPickerScroll.CanvasSize = UDim2.fromOffset(0, 0)
giftPickerScroll.ZIndex = 36
giftPickerScroll.Parent = giftPicker
addPixelCorner(giftPickerScroll, 8)
local giftListLayout = Instance.new("UIListLayout")
giftListLayout.Padding = UDim.new(0, 5)
giftListLayout.SortOrder = Enum.SortOrder.LayoutOrder
giftListLayout.Parent = giftPickerScroll
local giftListPad = Instance.new("UIPadding")
giftListPad.PaddingTop = UDim.new(0, 5)
giftListPad.PaddingBottom = UDim.new(0, 5)
giftListPad.PaddingLeft = UDim.new(0, 5)
giftListPad.PaddingRight = UDim.new(0, 5)
giftListPad.Parent = giftPickerScroll

local giftCancelBtn = makeActionButton(giftPicker, "CancelButton", 14)
giftCancelBtn.AnchorPoint = Vector2.new(0.5, 1)
giftCancelBtn.Position = UDim2.new(0.5, 0, 1, -8)
giftCancelBtn.Size = UDim2.fromOffset(112, 32)
giftCancelBtn.ZIndex = 36
setTrackButton(giftCancelBtn, "Cancel", "locked")
giftCancelBtn.Activated:Connect(function()
	giftPicker.Visible = false
end)

UI.GiftPicker = giftPicker
function UI.showGiftPicker(payload)
	if type(payload) ~= "table" then
		return
	end
	local giftId = payload.giftId
	local held = tonumber(payload.held) or 0
	giftPickerTitle.Text = if held > 0
		then string.format("Send saved %s (%d):", tostring(payload.title or "GIFT"), held)
		else string.format("Gift %s to:", tostring(payload.title or "GIFT"))
	for _, child in giftPickerScroll:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	local playersList = payload.players or {}
	if #playersList == 0 then
		local empty = newLabel(giftPickerScroll, "Empty", "No other players in this server.", 13, UI.TextSoft, UDim2.fromOffset(0, 0), UDim2.new(1, -4, 0, 44), Vector2.new(0, 0), Enum.TextXAlignment.Center)
		empty.Font = UI.Font
		empty.ZIndex = 37
	else
		for index, entry in playersList do
			local row = Instance.new("Frame")
			row.Name = "Player_" .. tostring(entry.userId)
			row.LayoutOrder = index
			row.Size = UDim2.new(1, -6, 0, 38)
			row.BackgroundColor3 = if entry.hasIt then Color3.fromRGB(28, 24, 44) else UI.Card
			row.BorderSizePixel = 0
			row.ZIndex = 37
			row.Parent = giftPickerScroll
			addPixelCorner(row, 8)
			local labelText = if entry.displayName and entry.displayName ~= entry.name
				then string.format("%s (@%s)", tostring(entry.displayName), tostring(entry.name))
				else tostring(entry.name or entry.displayName)
			local pLbl = newLabel(row, "PlayerName", labelText, 13, if entry.hasIt then UI.TextSoft else UI.Text, UDim2.fromOffset(10, 0), UDim2.new(1, -104, 1, 0), Vector2.new(0, 0), Enum.TextXAlignment.Left)
			pLbl.Font = UI.FontBold
			pLbl.TextTruncate = Enum.TextTruncate.AtEnd
			pLbl.ZIndex = 38
			local pickBtn = makeActionButton(row, "PickButton", 12)
			pickBtn.AnchorPoint = Vector2.new(1, 0.5)
			pickBtn.Position = UDim2.new(1, -6, 0.5, 0)
			pickBtn.Size = UDim2.fromOffset(82, 28)
			pickBtn.ZIndex = 38
			if entry.hasIt then
				setTrackButton(pickBtn, "has it", "locked")
			else
				setTrackButton(pickBtn, if held > 0 then "Send" else "Gift", if held > 0 then "claim" else "premium")
				pickBtn.Activated:Connect(function()
					giftPicker.Visible = false
					shopAction:FireServer("buyGift", giftId, entry.userId)
				end)
			end
		end
	end
	giftPicker.Visible = true
	local gs = game:GetService("GuiService")
	if gs:IsTenFootInterface() or UserInputService:GetLastInputType().Name:find("Gamepad") ~= nil then
		gs.SelectedObject = giftCancelBtn
	end
end

function UI.refreshGiftRows()
	local heldGifts = shopInfo.heldGifts or {}
	for giftId, row in UI.GiftRows do
		local count = heldGifts[giftId] or 0
		if count > 0 then
			row.info.Text = string.format("SAVED x%d: tap to send for free!", count)
			row.info.TextColor3 = UI.Gold
			setTrackButton(row.button, string.format("Send x%d", count), "claim")
		else
			row.info.Text = row.action.Info
			row.info.TextColor3 = UI.TextSoft
			if not row.action.ProductId or row.action.ProductId == 0 then
				setTrackButton(row.button, "Coming soon", "locked")
			else
				setTrackButton(row.button, tostring(row.action.RobuxPrice) .. " Robux", "premium")
			end
		end
	end
end

-- Boosts that would do nothing right now cannot be bought.
function UI.boostBlocked(id)
	if id == "tier" then
		return if passInfo.xp >= (UI.PassThresholds[#BP.Tiers] or math.huge) then "Top tier" else nil
	elseif id == "alltiers" then
		return if passInfo.xp >= (UI.PassThresholds[#BP.Tiers] or math.huge) then "All tiers unlocked" else nil
	elseif id == "streak" then
		return if not player:GetAttribute("BrokenStreak") then "Not needed" else nil
	end
	return nil
end

-- Paid actions that wait for their moment show that on their row.
function UI.showHeldActions(held)
	for _, row in UI.ActionRows do
		if UI.GiftRows[row.action.Id] then
			continue
		end
		local count = held and held[row.action.Id] or 0
		local text = row.action.Info
		local lost = player:GetAttribute("BrokenStreak")
		if row.action.Id == "streak" and lost then
			text = string.format("You lost your day %d streak. Get it back today!", lost)
		end
		row.info.Text = if count > 0 then string.format("SAVED x%d: fires by itself", count) else text
		row.info.TextColor3 = if count > 0 then UI.Gold else UI.TextSoft

		local blocked = UI.boostBlocked(row.action.Id)
		if row.blocked ~= blocked and row.action.ProductId and row.action.ProductId ~= 0 then
			row.blocked = blocked
			setTrackButton(row.button, blocked or tostring(row.action.RobuxPrice) .. " Robux", if blocked then "locked" else "premium")
		end
	end
end

local bundleRows = {}
for index, bundle in ROBUX.Bundles or {} do
	local card = Instance.new("Frame")
	card.Name = "Bundle_" .. tostring(bundle.Id)
	card.Position = UDim2.fromOffset(0, (index - 1) * 106)
	card.Size = UDim2.new(1, -8, 0, 98)
	card.BackgroundColor3 = UI.Card
	card.BorderSizePixel = 0
	card.ZIndex = 22
	card.Parent = bundlesScroll
	addPixelCorner(card, 10)
	local stroke = addLightStroke(card, 0.35, 1, UI.Gold)

	local items = bundle.Items or {}
	for i, item in items do
		buildRewardIcon(card, item, UDim2.fromOffset(32 + (i - 1) * 44, 36), 0.9)
	end
	local nameX = 32 + math.max(1, #items) * 44 + 6
	local nameLbl = newLabel(card, "BundleName", tostring(bundle.Name), 16, UI.Gold, UDim2.fromOffset(nameX, 12), UDim2.new(1, -(nameX + 190), 0, 20), Vector2.new(0, 0), Enum.TextXAlignment.Left)
	nameLbl.Font = UI.FontBold
	nameLbl.ZIndex = 23
	local names = {}
	for _, item in items do
		table.insert(names, tostring(item.Name or item.Id))
	end
	if (tonumber(bundle.CoinBonus) or 0) > 0 then
		table.insert(names, "+" .. tostring(math.floor(bundle.CoinBonus)) .. " Coins bonus (once)")
	end
	local itemsLbl = newLabel(card, "BundleItems", table.concat(names, "  •  "), 12, UI.TextSoft, UDim2.fromOffset(nameX, 38), UDim2.new(1, -(nameX + 190), 0, 48), Vector2.new(0, 0), Enum.TextXAlignment.Left)
	itemsLbl.Font = UI.Font
	itemsLbl.TextWrapped = true
	itemsLbl.TextYAlignment = Enum.TextYAlignment.Top
	itemsLbl.ZIndex = 23

	local btn = makeActionButton(card, "BundleButton", 14)
	btn.AnchorPoint = Vector2.new(1, 0.5)
	btn.Position = UDim2.new(1, -12, 0.5, 0)
	btn.Size = UDim2.fromOffset(172, 38)
	btn.Activated:Connect(function()
		if btn:GetAttribute("State") == "premium" then
			shopAction:FireServer("buyBundle", bundle.Id)
		end
	end)

	bundleRows[index] = { bundle = bundle, button = btn, stroke = stroke }
end
if #bundleRows == 0 then
	local empty = newLabel(bundlesScroll, "EmptyBundles", "No bundles yet.", 14, UI.TextSoft, UDim2.fromOffset(12, 24), UDim2.new(1, -24, 0, 40), Vector2.new(0, 0))
	empty.Font = UI.Font
	empty.ZIndex = 23
end

-- Compact VIP Status GamePass card right below the bundles (no coin bonus).
local vipCard = Instance.new("Frame")
vipCard.Name = "VipStatusCard"
vipCard.Position = UDim2.fromOffset(0, #bundleRows * 106)
vipCard.Size = UDim2.new(1, -8, 0, 82)
vipCard.BackgroundColor3 = UI.Card
vipCard.BorderSizePixel = 0
vipCard.ZIndex = 22
vipCard.Parent = bundlesScroll
addPixelCorner(vipCard, 10)
local vipStroke = addLightStroke(vipCard, 0.25, 1.5, UI.Gold)

local vipBadge = Instance.new("Frame")
vipBadge.Name = "VipBadge"
vipBadge.AnchorPoint = Vector2.new(0, 0.5)
vipBadge.Position = UDim2.new(0, 14, 0.5, 0)
vipBadge.Size = UDim2.fromOffset(72, 34)
vipBadge.BackgroundColor3 = Color3.fromRGB(36, 26, 12)
vipBadge.BorderSizePixel = 0
vipBadge.ZIndex = 23
vipBadge.Parent = vipCard
addPixelCorner(vipBadge, 8)
addLightStroke(vipBadge, 0.1, 1.5, UI.Gold)
local vipBadgeLbl = newLabel(vipBadge, "Tag", "[VIP]", 17, UI.Gold, UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), Vector2.new(0, 0), Enum.TextXAlignment.Center)
vipBadgeLbl.Font = UI.FontBold
vipBadgeLbl.ZIndex = 24
local vipBadgeStroke = Instance.new("UIStroke")
vipBadgeStroke.Color = Color3.fromRGB(22, 14, 4)
vipBadgeStroke.Thickness = 2
vipBadgeStroke.Parent = vipBadgeLbl

local vipNameLbl = newLabel(vipCard, "VipName", "VIP Status", 16, UI.Gold, UDim2.fromOffset(98, 13), UDim2.new(1, -288, 0, 20), Vector2.new(0, 0), Enum.TextXAlignment.Left)
vipNameLbl.Font = UI.FontBold
vipNameLbl.ZIndex = 23
local vipInfoLbl = newLabel(vipCard, "VipInfo", "Gold [VIP] tag, gold chat & VIP Lounge seats. No coin bonus.", 12, UI.TextSoft, UDim2.fromOffset(98, 36), UDim2.new(1, -288, 0, 34), Vector2.new(0, 0), Enum.TextXAlignment.Left)
vipInfoLbl.Font = UI.Font
vipInfoLbl.TextWrapped = true
vipInfoLbl.TextYAlignment = Enum.TextYAlignment.Top
vipInfoLbl.ZIndex = 23

local vipBuyBtn = makeActionButton(vipCard, "VipButton", 14)
vipBuyBtn.AnchorPoint = Vector2.new(1, 0.5)
vipBuyBtn.Position = UDim2.new(1, -12, 0.5, 0)
vipBuyBtn.Size = UDim2.fromOffset(172, 38)
vipBuyBtn.ZIndex = 24
vipBuyBtn.Activated:Connect(function()
	if vipBuyBtn:GetAttribute("State") == "premium" then
		shopAction:FireServer("buyVip")
	end
end)
UI.VipCard = { card = vipCard, button = vipBuyBtn, stroke = vipStroke }

local packRows = {}
for index, pack in ROBUX.CoinPacks or {} do
	local card = Instance.new("Frame")
	card.Name = "Pack_" .. tostring(pack.Id)
	card.Position = UDim2.fromOffset(0, (index - 1) * 98)
	card.Size = UDim2.new(1, -8, 0, 90)
	card.BackgroundColor3 = UI.Card
	card.BorderSizePixel = 0
	card.ZIndex = 22
	card.Parent = packsScroll
	addPixelCorner(card, 10)
	local stroke = addLightStroke(card, 0.5, 1, UI.Teal)

	buildRewardIcon(card, { Id = tostring(pack.Id), Type = "Coins", Amount = pack.Coins }, UDim2.fromOffset(36, 45), 1.15)

	local nameLbl = newLabel(card, "PackName", tostring(pack.Name), 17, UI.Text, UDim2.fromOffset(72, 16), UDim2.new(1, -270, 0, 22), Vector2.new(0, 0), Enum.TextXAlignment.Left)
	nameLbl.Font = UI.FontBold
	nameLbl.ZIndex = 23
	local subLbl = newLabel(card, "PackSub", "Adds " .. tostring(pack.Coins) .. " coins for good. Repeatable.", 12, UI.TextSoft, UDim2.fromOffset(72, 42), UDim2.new(1, -270, 0, 20), Vector2.new(0, 0), Enum.TextXAlignment.Left)
	subLbl.Font = UI.Font
	subLbl.ZIndex = 23

	local btn = makeActionButton(card, "PackButton", 14)
	btn.AnchorPoint = Vector2.new(1, 0.5)
	btn.Position = UDim2.new(1, -12, 0.5, 0)
	btn.Size = UDim2.fromOffset(172, 38)
	btn.Activated:Connect(function()
		if btn:GetAttribute("State") == "premium" then
			shopAction:FireServer("buyCoins", pack.Id)
		end
	end)

	packRows[index] = { pack = pack, button = btn, stroke = stroke }
end

local function refreshRobuxPages()
	local ownedBundles = shopInfo.bundlesOwned or {}
	for _, row in bundleRows do
		local bundle = row.bundle
		if ownedBundles[bundle.Id] then
			setTrackButton(row.button, "Owned", "claimed")
			row.stroke.Color = UI.Green
			row.stroke.Transparency = 0.2
		elseif not bundle.GamePassId or bundle.GamePassId == 0 then
			setTrackButton(row.button, "Coming soon", "locked")
			row.stroke.Color = UI.Gold
			row.stroke.Transparency = 0.55
		else
			setTrackButton(row.button, "Buy for " .. tostring(bundle.RobuxPrice or 0) .. " Robux", "premium")
			row.stroke.Color = UI.Gold
			row.stroke.Transparency = 0.25
		end
	end
	for _, row in packRows do
		local pack = row.pack
		if not pack.ProductId or pack.ProductId == 0 then
			setTrackButton(row.button, "Coming soon", "locked")
			row.stroke.Color = UI.Teal
			row.stroke.Transparency = 0.6
		else
			setTrackButton(row.button, "Buy for " .. tostring(pack.RobuxPrice or 0) .. " Robux", "premium")
			row.stroke.Color = UI.Teal
			row.stroke.Transparency = 0.25
		end
	end
	if UI.VipCard then
		local vipPrice = math.floor(tonumber(ROBUX.VipPriceRobux) or 249)
		if shopInfo.vipOwned then
			setTrackButton(UI.VipCard.button, "Owned", "claimed")
			UI.VipCard.stroke.Color = UI.Green
			UI.VipCard.stroke.Transparency = 0.2
		elseif not shopInfo.vipActive then
			setTrackButton(UI.VipCard.button, "Coming soon", "locked")
			UI.VipCard.stroke.Color = UI.Gold
			UI.VipCard.stroke.Transparency = 0.55
		else
			setTrackButton(UI.VipCard.button, "Buy for " .. tostring(vipPrice) .. " Robux", "premium")
			UI.VipCard.stroke.Color = UI.Gold
			UI.VipCard.stroke.Transparency = 0.25
		end
	end
end

local shopPages = {
	Cosmetics = shopScroll,
	Equip = equipScroll,
	Bundles = bundlesScroll,
	Pass = shopPassPage,
	["Buy Coins"] = packsScroll,
	Actions = UI.ActionsScroll,
}

local function setShopTab(tabName)
	UI.currentShopTab = tabName
	for pageName, page in shopPages do
		page.Visible = pageName == tabName
	end
	for name, line in shopHowToLines do
		line.Visible = name == tabName
	end
	setTabActive(shopTabShop, tabName == "Cosmetics", SHOP_THEME)
	setTabActive(shopTabEquip, tabName == "Equip", SHOP_THEME)
	setTabActive(shopTabBundles, tabName == "Bundles", SHOP_THEME)
	setTabActive(shopTabPass, tabName == "Pass", SHOP_THEME)
	setTabActive(shopTabBuyCoins, tabName == "Buy Coins", SHOP_THEME)
	setTabActive(UI.TabActions, tabName == "Actions", SHOP_THEME)
	if tabName == "Bundles" or tabName == "Buy Coins" then
		refreshRobuxPages()
	elseif tabName == "Pass" then
		refreshPassUi()
	end
end
setShopTab("Cosmetics")

shopTabShop.Activated:Connect(function()
	setShopTab("Cosmetics")
end)
shopTabEquip.Activated:Connect(function()
	setShopTab("Equip")
end)
shopTabBundles.Activated:Connect(function()
	setShopTab("Bundles")
end)
shopTabPass.Activated:Connect(function()
	setShopTab("Pass")
end)
shopTabBuyCoins.Activated:Connect(function()
	setShopTab("Buy Coins")
end)
UI.TabActions.Activated:Connect(function()
	setShopTab("Actions")
end)

local cosmeticTypeOrder = {
	"Title",
	"ShoveTrail",
	"DashTrail",
	"AbilitySkin",
	"ShoveSkin",
	"RingOutEffect",
	"Aura",
	"Pose",
	"VictoryEmote",
	"VictoryPose",
}

local cosmeticGroupTitles = {
	Title = "Titles",
	ShoveTrail = "Shove trails",
	DashTrail = "Dash trails",
	AbilitySkin = "Ability skins",
	ShoveSkin = "Shove skins",
	RingOutEffect = "Ring-out effects",
	Aura = "Auras",
	Pose = "Victory poses & stances",
	VictoryEmote = "Victory emotes",
	VictoryPose = "Victory poses",
}

local shopTypeLabels = {
	Title = "Title",
	ShoveTrail = "Shove trail",
	DashTrail = "Dash trail",
	AbilitySkin = "Ability skin",
	ShoveSkin = "Shove skin",
	RingOutEffect = "Ring-out effect",
	Aura = "Aura",
	Pose = "Pose",
	VictoryEmote = "Victory emote",
	VictoryPose = "Victory pose",
}

do
	-- Catalog grid: 4 cards per row on phones and desktop.
	local grid = Instance.new("UIGridLayout")
	grid.CellPadding = UDim2.fromOffset(8, 8)
	grid.CellSize = UDim2.new(0.25, -9, 0, 148)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = shopScroll
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 2)
	pad.PaddingTop = UDim.new(0, 2)
	pad.PaddingBottom = UDim.new(0, 4)
	pad.PaddingRight = UDim.new(0, 8)
	pad.Parent = shopScroll
end

local shopRows = {}
for index, item in SHOP_ITEMS do
	local card = Instance.new("Frame")
	card.Name = "Item_" .. tostring(item.Id)
	card.LayoutOrder = index
	card.BackgroundColor3 = UI.Card
	card.BorderSizePixel = 0
	card.ZIndex = 22
	card.Parent = shopScroll
	addPixelCorner(card, 10)
	local stroke = addLightStroke(card, 0.6, 1)

	buildRewardIcon(card, item, UDim2.new(0.5, 0, 0, 34), 1.15)

	local nameLbl = newLabel(card, "NameLabel", tostring(item.Name), 14, UI.Text, UDim2.fromOffset(6, 64), UDim2.new(1, -12, 0, 18), Vector2.new(0, 0))
	nameLbl.Font = UI.FontBold
	nameLbl.TextScaled = true
	nameLbl.ZIndex = 23
	local nameLimit = Instance.new("UITextSizeConstraint")
	nameLimit.MaxTextSize = 14
	nameLimit.MinTextSize = 10
	nameLimit.Parent = nameLbl

	local typeLbl = newLabel(card, "TypeLabel", shopTypeLabels[item.Type] or tostring(item.Type), 11, UI.TextSoft, UDim2.fromOffset(6, 84), UDim2.new(1, -12, 0, 14), Vector2.new(0, 0))
	typeLbl.Font = UI.Font
	typeLbl.ZIndex = 23

	local actionBtn = makeActionButton(card, "ActionButton", 14)
	actionBtn.AnchorPoint = Vector2.new(0.5, 1)
	actionBtn.Position = UDim2.new(0.5, 0, 1, -8)
	actionBtn.Size = UDim2.new(1, -16, 0, 32)

	-- Small coin beside the price; hidden once the item is owned.
	local coin = makeIconShape(actionBtn, 16, 16, 0.5, 0.5, 0, UI.Gold, 8)
	coin.Position = UDim2.new(0.5, -22, 0.5, 0)
	coin.ZIndex = 26
	addLightStroke(coin, 0, 1, Color3.fromRGB(120, 74, 0))
	local mark = makeIconShape(coin, 3, 8, 0.5, 0.5, 0, Color3.fromRGB(140, 88, 0), 1)
	mark.ZIndex = 27

	shopRows[index] = {
		item = item,
		button = actionBtn,
		stroke = stroke,
		coin = coin,
	}
end

-- Every cosmetic the game knows, so anything in shopOwned (bought, bundle or
-- pass) can be listed and equipped even when it is not a coin shop item.
local cosmeticById = {}
do
	local function register(item, source)
		if type(item) == "table" and type(item.Id) == "string" and type(item.Type) == "string" then
			if not cosmeticById[item.Id] then
				cosmeticById[item.Id] = {
					Id = item.Id,
					Type = item.Type,
					Name = item.Name,
					Color = item.Color,
					Source = source,
				}
			end
		end
	end
	for _, item in SHOP_ITEMS do
		register(item, "Shop")
	end
	for _, tier in BP.Tiers do
		for _, track in { "Free", "Premium" } do
			for _, reward in tier[track] or {} do
				if reward.Type ~= "Coins" then
					register(reward, "Pass")
				end
			end
		end
	end
	for _, bundle in ROBUX.Bundles or {} do
		for _, item in bundle.Items or {} do
			register(item, "Bundle")
		end
	end
end

local function collectOwnedByType()
	local byType = {}
	local seen = {}
	local owned = shopInfo.owned or {}
	local claimed = shopInfo.passClaimed or passInfo.claimed or {}

	local function addItem(itemType, itemId, name, color, source)
		if seen[itemId] then
			return
		end
		seen[itemId] = true
		byType[itemType] = byType[itemType] or {}
		table.insert(byType[itemType], {
			Id = itemId,
			Type = itemType,
			Name = name,
			Color = color,
			Source = source,
		})
	end

	-- Battle Pass claimed cosmetics
	for _, tier in BP.Tiers do
		for _, track in { "Free", "Premium" } do
			for idx, reward in tier[track] or {} do
				if reward.Type ~= "Coins" and claimed[rewardKey(tier.Tier, track, idx, reward)] == true then
					addItem(reward.Type, reward.Id, reward.Name, reward.Color, "Pass")
				end
			end
		end
	end

	-- Anything in shopOwned: coin shop purchases and Robux bundle unlocks
	for itemId in owned do
		local meta = cosmeticById[itemId]
		if meta and owned[itemId] == true then
			addItem(meta.Type, meta.Id, meta.Name, meta.Color, meta.Source)
		end
	end

	return byType
end

local function rebuildEquipTab()
	local byType = collectOwnedByType()
	local equipped = shopInfo.equipped or passInfo.equipped or {}

	-- Coins and XP arrive all the time. Rebuild only when the list itself changes:
	-- a rebuild under a finger throws the tap away.
	local parts = {}
	for _, itemType in cosmeticTypeOrder do
		for _, item in byType[itemType] or {} do
			table.insert(parts, item.Id .. (if equipped[itemType] == item.Id then "*" else ""))
		end
	end
	table.sort(parts)
	local key = table.concat(parts, ",")
	if key == UI.EquipListKey then -- what the list shows now
		return
	end
	UI.EquipListKey = key

	for _, child in equipScroll:GetChildren() do
		child:Destroy()
	end
	local y = 0

	for _, itemType in cosmeticTypeOrder do
		local list = byType[itemType]
		if list and #list > 0 then
			-- Group header + Unequip button
			local header = Instance.new("Frame")
			header.Name = "Group_" .. itemType
			header.Position = UDim2.fromOffset(0, y)
			header.Size = UDim2.new(1, -8, 0, 28)
			header.BackgroundTransparency = 1
			header.ZIndex = 22
			header.Parent = equipScroll

			local titleLbl = newLabel(header, "GroupTitle", cosmeticGroupTitles[itemType] or itemType, 14, UI.Text, UDim2.fromOffset(4, 4), UDim2.new(1, -110, 0, 20), Vector2.new(0, 0), Enum.TextXAlignment.Left)
			titleLbl.Font = UI.FontBold
			titleLbl.ZIndex = 23

			if equipped[itemType] ~= nil then
				local unequipBtn = makeActionButton(header, "Unequip_" .. itemType, 12)
				unequipBtn.AnchorPoint = Vector2.new(1, 0.5)
				unequipBtn.Position = UDim2.fromScale(1, 0.5)
				unequipBtn.Size = UDim2.fromOffset(82, 24)
				setTrackButton(unequipBtn, "Unequip", "remove")
				unequipBtn.Activated:Connect(function()
					shopAction:FireServer("unequip", itemType)
				end)
			end
			y += 34

			for _, item in list do
				local isEq = equipped[itemType] == item.Id
				local row = Instance.new("Frame")
				row.Name = "Owned_" .. item.Id
				row.Position = UDim2.fromOffset(2, y)
				row.Size = UDim2.new(1, -10, 0, 54)
				row.BackgroundColor3 = UI.Card
				row.BorderSizePixel = 0
				row.ZIndex = 22
				row.Parent = equipScroll
				addPixelCorner(row, 10)
				addLightStroke(row, if isEq then 0 else 0.6, if isEq then 2 else 1, if isEq then UI.Teal else UI.Line)

				buildRewardIcon(row, item, UDim2.new(0, 30, 0.5, 0))

				local nameLbl = newLabel(row, "NameLabel", tostring(item.Name), 14, UI.Text, UDim2.fromOffset(60, 9), UDim2.new(1, -172, 0, 18), Vector2.new(0, 0), Enum.TextXAlignment.Left)
				nameLbl.Font = UI.FontBold
				nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
				nameLbl.ZIndex = 23
				local sourceText = if item.Source == "Pass" then "Battle Pass" elseif item.Source == "Bundle" then "Bundle" else "Shop"
				local sourceColor = if item.Source == "Pass" then UI.Gold elseif item.Source == "Bundle" then Color3.fromRGB(255, 130, 80) else UI.Teal
				local sourceLbl = newLabel(row, "SourceLabel", sourceText, 11, sourceColor, UDim2.fromOffset(60, 28), UDim2.new(1, -172, 0, 15), Vector2.new(0, 0), Enum.TextXAlignment.Left)
				sourceLbl.Font = UI.Font
				sourceLbl.ZIndex = 23

				local eqBtn = makeActionButton(row, "EquipBtn", 13)
				eqBtn.AnchorPoint = Vector2.new(1, 0.5)
				eqBtn.Position = UDim2.new(1, -10, 0.5, 0)
				eqBtn.Size = UDim2.fromOffset(96, 32)
				if isEq then
					setTrackButton(eqBtn, "Equipped", "equipped")
				else
					setTrackButton(eqBtn, "Equip", "equip")
					eqBtn.Activated:Connect(function()
						shopAction:FireServer("equip", item.Id)
					end)
				end

				y += 62
			end
			y += 8
		end
	end

	if y == 0 then
		local emptyLbl = newLabel(equipScroll, "EmptyLabel", "No cosmetics owned yet. Claim Battle Pass rewards or buy items in the Cosmetics tab!", 14, UI.TextSoft, UDim2.fromOffset(12, 24), UDim2.new(1, -24, 0, 48), Vector2.new(0, 0), Enum.TextXAlignment.Center)
		emptyLbl.Font = UI.Font
		emptyLbl.TextWrapped = true
		emptyLbl.ZIndex = 22
		y = 80
	end

	equipScroll.CanvasSize = UDim2.fromOffset(0, y)
end

refreshShopUi = function()
	local coins = math.floor(tonumber(shopInfo.coins) or 0)
	shopCoinsLabel.Text = string.format("Coins: %d", coins)
	local owned = shopInfo.owned or {}
	local equipped = shopInfo.equipped or {}

	-- Items claimed from the Battle Pass count as owned here too.
	local passOwned = {}
	for key, value in shopInfo.passClaimed or {} do
		local id = value == true and string.match(key, "^%d+_%a+_%d+_(.+)$")
		if id then
			passOwned[id] = true
		end
	end

	for _, row in shopRows do
		local item = row.item
		local isEquipped = equipped[item.Type] == item.Id
		local isOwned = isEquipped or owned[item.Id] == true or passOwned[item.Id] == true
		if isEquipped then
			setTrackButton(row.button, "Equipped", "equipped")
		elseif isOwned then
			setTrackButton(row.button, "Equip", "equip")
		else
			-- Leading spaces leave room for the coin.
			setTrackButton(row.button, "     " .. tostring(item.Price), if coins >= (item.Price or 0) then "claim" else "locked")
		end
		row.coin.Visible = not isOwned
		row.stroke.Color = if isEquipped then UI.Teal else UI.Line
		row.stroke.Transparency = if isEquipped then 0 else 0.6
		row.stroke.Thickness = if isEquipped then 2 else 1
	end

	refreshRobuxPages()
	rebuildEquipTab()
end

for _, row in shopRows do
	row.button.Activated:Connect(function()
		local state = row.button:GetAttribute("State")
		if state == "equip" then
			shopAction:FireServer("equip", row.item.Id)
		elseif state == "claim" then
			shopAction:FireServer("buy", row.item.Id)
		elseif state == "locked" then
			local need = (row.item.Price or 0) - math.floor(tonumber(shopInfo.coins) or 0)
			if need > 0 then
				UI.tellMissing(row.button, string.format("Need %d more", need), row.coin)
			end
		end
	end)
end

shopPanel:GetPropertyChangedSignal("Visible"):Connect(function()
	if shopPanel.Visible then
		if syncingPanels then
			return
		end
		if passPanel.Visible then
			syncingPanels = true
			passPanel.Visible = false
			syncingPanels = false
		end
		refreshShopUi()
	end
end)

-- Only one modal panel can ever be visible. Opening one closes and redraws the other.
local dailyPanel = nil
local refreshDailyUi = nil
setPanelVisible = function(target)
	if syncingPanels then
		return
	end
	syncingPanels = true
	local showPass = target == "Pass"
	local showShop = target == "Shop"
	local showDaily = target == "Daily"
	if dailyPanel then
		dailyPanel.Visible = showDaily
	end
	if showPass then
		if shopPanel then
			shopPanel.Visible = false
		end
		passPanel.Visible = true
		refreshPassUi()
	elseif showShop then
		passPanel.Visible = false
		shopPanel.Visible = true
		refreshShopUi()
	elseif showDaily then
		passPanel.Visible = false
		if shopPanel then
			shopPanel.Visible = false
		end
		if refreshDailyUi then
			refreshDailyUi()
		end
	else
		passPanel.Visible = false
		shopPanel.Visible = false
	end
	syncingPanels = false
	if showShop then
		shopAction:FireServer("refresh")
	end
	local gs = game:GetService("GuiService")
	local onGamepad = gs:IsTenFootInterface() or UserInputService:GetLastInputType().Name:find("Gamepad") ~= nil
	if onGamepad then
		if showPass then
			gs.SelectedObject = passTabRewards
		elseif showShop then
			gs.SelectedObject = shopTabShop
		elseif showDaily and dailyPanel then
			gs.SelectedObject = dailyPanel:FindFirstChildWhichIsA("TextButton", true)
		else
			gs.SelectedObject = nil
		end
	end
end

-- ============================================================================
-- Daily Retention UI: 7-day Login Streak panel + reopen button + First Win popup
-- ============================================================================

local dailyState = {
	day = 1,
	reward = 25,
	claimedToday = false,
	rewards = (Config.Daily and Config.Daily.StreakRewards) or { 25, 50, 75, 100, 125, 150, 200 },
	firstWinClaimed = false,
	firstWinBonus = (Config.Daily and Config.Daily.FirstWinBonus) or 50,
}

dailyButton = Instance.new("TextButton")
dailyButton.Name = "DailyButton"
dailyButton.Position = UDim2.fromOffset(12, 96)
dailyButton.Size = UDim2.fromOffset(90, 30)
dailyButton.BackgroundColor3 = Color3.fromRGB(245, 158, 36)
dailyButton.BorderSizePixel = 0
dailyButton.Font = UI.FontBold
dailyButton.Text = "DAILY"
dailyButton.TextColor3 = Color3.fromRGB(44, 24, 0)
dailyButton.TextSize = 15
dailyButton.ZIndex = 10
dailyButton.Parent = screenGui
addCorner(dailyButton, 0.5)
addLightStroke(dailyButton, 0.25, 1.5, Color3.fromRGB(255, 232, 160))

dailyPanel = Instance.new("Frame")
dailyPanel.Name = "DailyPanel"
dailyPanel.AnchorPoint = Vector2.new(0.5, 0.5)
dailyPanel.Position = UDim2.fromScale(0.5, 0.5)
dailyPanel.Size = UDim2.fromOffset(440, 224)
dailyPanel.BackgroundColor3 = UI.Panel
dailyPanel.BorderSizePixel = 0
dailyPanel.Visible = false
dailyPanel.ZIndex = 30
dailyPanel.Parent = screenGui
addPixelCorner(dailyPanel, 14)
addLightStroke(dailyPanel, 0.15, 2, UI.Gold)

local dailyHeader = Instance.new("Frame")
dailyHeader.Size = UDim2.new(1, 0, 0, 42)
dailyHeader.BackgroundColor3 = UI.Gold
dailyHeader.BorderSizePixel = 0
dailyHeader.ZIndex = 31
dailyHeader.Parent = dailyPanel
addPixelCorner(dailyHeader, 14)
addGradient(dailyHeader, Color3.fromRGB(255, 212, 76), Color3.fromRGB(255, 138, 40), 0)
local dailyHeaderMask = Instance.new("Frame")
dailyHeaderMask.Position = UDim2.new(0, 0, 1, -14)
dailyHeaderMask.Size = UDim2.new(1, 0, 0, 14)
dailyHeaderMask.BackgroundColor3 = Color3.fromRGB(255, 166, 52)
dailyHeaderMask.BorderSizePixel = 0
dailyHeaderMask.ZIndex = 31
dailyHeaderMask.Parent = dailyHeader
addGradient(dailyHeaderMask, Color3.fromRGB(255, 212, 76), Color3.fromRGB(255, 138, 40), 0)

local dailyHeaderTitle = newLabel(dailyHeader, "Title", "DAILY LOGIN STREAK", 19, Color3.fromRGB(48, 28, 0), UDim2.fromOffset(16, 0), UDim2.new(1, -60, 1, 0), Vector2.new(0, 0), Enum.TextXAlignment.Left)
dailyHeaderTitle.ZIndex = 32
local dailyClose = Instance.new("TextButton")
dailyClose.Name = "Close"
dailyClose.AnchorPoint = Vector2.new(1, 0.5)
dailyClose.Position = UDim2.new(1, -10, 0.5, 0)
dailyClose.Size = UDim2.fromOffset(28, 28)
dailyClose.BackgroundColor3 = Color3.fromRGB(48, 28, 0)
dailyClose.BackgroundTransparency = 0.2
dailyClose.BorderSizePixel = 0
dailyClose.Font = UI.FontBold
dailyClose.Text = "X"
dailyClose.TextColor3 = COLOR_WHITE
dailyClose.TextSize = 14
dailyClose.ZIndex = 33
dailyClose.Parent = dailyHeader
addCorner(dailyClose, 0.5)

local dailyStreakTitle = newLabel(dailyPanel, "StreakTitle", "DAY 1 STREAK", 22, COLOR_GOLD, UDim2.new(0.5, 0, 0, 52), UDim2.new(1, -24, 0, 26), Vector2.new(0.5, 0))
dailyStreakTitle.ZIndex = 32
local dailyRewardLine = newLabel(dailyPanel, "RewardLine", "+25 COINS", 15, UI.Green, UDim2.new(0.5, 0, 0, 78), UDim2.new(1, -24, 0, 20), Vector2.new(0.5, 0))
dailyRewardLine.ZIndex = 32

local dotRow = Instance.new("Frame")
dotRow.Name = "StreakRow"
dotRow.AnchorPoint = Vector2.new(0.5, 0)
dotRow.Position = UDim2.new(0.5, 0, 0, 106)
dotRow.Size = UDim2.new(1, -24, 0, 68)
dotRow.BackgroundTransparency = 1
dotRow.ZIndex = 32
dotRow.Parent = dailyPanel
local dotLayout = Instance.new("UIListLayout")
dotLayout.FillDirection = Enum.FillDirection.Horizontal
dotLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
dotLayout.VerticalAlignment = Enum.VerticalAlignment.Center
dotLayout.Padding = UDim.new(0, 6)
dotLayout.Parent = dotRow

local dailyDots = {}
for i = 1, 7 do
	local card = Instance.new("Frame")
	card.Name = "Day_" .. i
	card.Size = UDim2.fromOffset(52, 62)
	card.BackgroundColor3 = UI.CardLow
	card.BorderSizePixel = 0
	card.ZIndex = 32
	card.Parent = dotRow
	addPixelCorner(card, 9)
	local st = Instance.new("UIStroke")
	st.Color = UI.Line
	st.Thickness = 1.5
	st.Parent = card

	local dLbl = newLabel(card, "DayLabel", "D" .. i, 12, UI.TextSoft, UDim2.new(0.5, 0, 0, 6), UDim2.new(1, -4, 0, 14), Vector2.new(0.5, 0))
	dLbl.ZIndex = 33
	local dot = Instance.new("Frame")
	dot.Name = "Dot"
	dot.AnchorPoint = Vector2.new(0.5, 0.5)
	dot.Position = UDim2.new(0.5, 0, 0, 31)
	dot.Size = UDim2.fromOffset(14, 14)
	dot.BackgroundColor3 = UI.Track
	dot.BorderSizePixel = 0
	dot.ZIndex = 33
	dot.Parent = card
	addCorner(dot, 0.5)
	local amtLbl = newLabel(card, "AmtLabel", tostring(dailyState.rewards[i] or 25), 13, UI.Text, UDim2.new(0.5, 0, 1, -6), UDim2.new(1, -4, 0, 16), Vector2.new(0.5, 1))
	amtLbl.ZIndex = 33
	dailyDots[i] = { card = card, stroke = st, dot = dot, dayLbl = dLbl, amtLbl = amtLbl }
end

local dailyFirstWinLine = newLabel(dailyPanel, "FirstWinLine", "Daily First Win (+50 coins): AVAILABLE", 13, UI.TextSoft, UDim2.new(0.5, 0, 1, -22), UDim2.new(1, -24, 0, 20), Vector2.new(0.5, 1))
dailyFirstWinLine.ZIndex = 32
local dailyResetNote = newLabel(dailyPanel, "ResetNote", "Resets daily at 00:00 UTC • One reward per day", 11, UI.TextOff, UDim2.new(0.5, 0, 1, -6), UDim2.new(1, -24, 0, 14), Vector2.new(0.5, 1))
dailyResetNote.ZIndex = 32

-- Small floating popup for Daily First Win Bonus
local firstWinPopup = Instance.new("Frame")
firstWinPopup.Name = "FirstWinPopup"
firstWinPopup.AnchorPoint = Vector2.new(0.5, 0)
firstWinPopup.Position = UDim2.new(0.5, 0, 0, 102)
firstWinPopup.Size = UDim2.fromOffset(300, 74)
firstWinPopup.BackgroundColor3 = Color3.fromRGB(26, 22, 48)
firstWinPopup.BorderSizePixel = 0
firstWinPopup.Visible = false
firstWinPopup.ZIndex = 35
firstWinPopup.Parent = screenGui
addPixelCorner(firstWinPopup, 14)
addLightStroke(firstWinPopup, 0, 2, UI.Gold)
local fwTitle = newLabel(firstWinPopup, "Title", "DAILY FIRST WIN BONUS!", 15, COLOR_GOLD, UDim2.new(0.5, 0, 0, 8), UDim2.new(1, -16, 0, 20), Vector2.new(0.5, 0))
fwTitle.ZIndex = 36
local fwCoins = newLabel(firstWinPopup, "Coins", "+50 COINS", 22, UI.Green, UDim2.new(0.5, 0, 0, 28), UDim2.new(1, -16, 0, 26), Vector2.new(0.5, 0))
fwCoins.ZIndex = 36
local fwSub = newLabel(firstWinPopup, "Sub", "Once per day • Resets 00:00 UTC", 11, UI.TextSoft, UDim2.new(0.5, 0, 1, -6), UDim2.new(1, -16, 0, 14), Vector2.new(0.5, 1))
fwSub.ZIndex = 36
local fwCloseBtn = Instance.new("TextButton")
fwCloseBtn.Size = UDim2.fromScale(1, 1)
fwCloseBtn.BackgroundTransparency = 1
fwCloseBtn.Text = ""
fwCloseBtn.ZIndex = 37
fwCloseBtn.Parent = firstWinPopup
local firstWinPopupUntil = 0
fwCloseBtn.Activated:Connect(function()
	firstWinPopup.Visible = false
end)

refreshDailyUi = function()
	local rewards = dailyState.rewards or { 25, 50, 75, 100, 125, 150, 200 }
	local day = math.clamp(math.floor(dailyState.day or 1), 1, 7)
	dailyStreakTitle.Text = string.format("DAY %d STREAK", day)
	local amt = math.floor(dailyState.reward or rewards[day] or 25)
	if dailyState.claimedToday then
		dailyRewardLine.Text = string.format("+%d COINS CLAIMED TODAY!", amt)
		dailyRewardLine.TextColor3 = UI.Green
	else
		dailyRewardLine.Text = string.format("+%d COINS READY", amt)
		dailyRewardLine.TextColor3 = COLOR_GOLD
	end
	for i = 1, 7 do
		local slot = dailyDots[i]
		slot.amtLbl.Text = tostring(rewards[i] or 25)
		local isDone = (i < day) or (i == day and dailyState.claimedToday)
		local isToday = (i == day)
		if isDone then
			slot.card.BackgroundColor3 = Color3.fromRGB(28, 56, 44)
			slot.stroke.Color = if isToday then UI.Gold else UI.Green
			slot.stroke.Thickness = if isToday then 2.5 else 1.5
			slot.dot.BackgroundColor3 = if isToday then UI.Gold else UI.Green
			slot.dayLbl.TextColor3 = COLOR_WHITE
			slot.amtLbl.TextColor3 = COLOR_GOLD
		elseif isToday then
			slot.card.BackgroundColor3 = Color3.fromRGB(64, 52, 22)
			slot.stroke.Color = UI.Gold
			slot.stroke.Thickness = 2.5
			slot.dot.BackgroundColor3 = UI.Gold
			slot.dayLbl.TextColor3 = COLOR_WHITE
			slot.amtLbl.TextColor3 = COLOR_GOLD
		else
			slot.card.BackgroundColor3 = UI.CardLow
			slot.stroke.Color = UI.Line
			slot.stroke.Thickness = 1
			slot.dot.BackgroundColor3 = UI.Track
			slot.dayLbl.TextColor3 = UI.TextSoft
			slot.amtLbl.TextColor3 = UI.TextSoft
		end
	end
	local bonus = math.floor(dailyState.firstWinBonus or 50)
	if dailyState.firstWinClaimed then
		dailyFirstWinLine.Text = string.format("Daily First Win (+%d coins): CLAIMED TODAY", bonus)
		dailyFirstWinLine.TextColor3 = UI.Green
	else
		dailyFirstWinLine.Text = string.format("Daily First Win (+%d coins): AVAILABLE", bonus)
		dailyFirstWinLine.TextColor3 = COLOR_GOLD
	end
end

dailyButton.Activated:Connect(function()
	setPanelVisible(if dailyPanel.Visible then nil else "Daily")
end)
dailyClose.Activated:Connect(function()
	setPanelVisible(nil)
end)

dailyStateEvent.OnClientEvent:Connect(function(msg)
	if type(msg) ~= "table" then
		return
	end
	if msg.kind == "Streak" then
		dailyState.day = msg.day or 1
		dailyState.reward = msg.reward or 25
		dailyState.claimedToday = msg.claimedToday == true
		if type(msg.rewards) == "table" then
			dailyState.rewards = msg.rewards
		end
		dailyState.firstWinClaimed = msg.firstWinClaimed == true
		dailyState.firstWinBonus = msg.firstWinBonus or 50
		refreshDailyUi()
		if msg.justClaimed and not passPanel.Visible and not shopPanel.Visible then
			setPanelVisible("Daily")
		end
	elseif msg.kind == "FirstWinBonus" then
		dailyState.firstWinClaimed = true
		local bonus = math.floor(msg.amount or dailyState.firstWinBonus or 50)
		fwCoins.Text = string.format("+%d COINS", bonus)
		firstWinPopup.Visible = true
		firstWinPopupUntil = os.clock() + 4.5
		ClientFx.play("Orb", 0.9, 1.25)
		refreshDailyUi()
	end
end)

-- Ensure layoutHud positions the new DAILY button properly right away.
layoutHud()

shopButton.Activated:Connect(function()
	setPanelVisible(if shopPanel.Visible then nil else "Shop")
end)
shopClose.Activated:Connect(function()
	setPanelVisible(nil)
end)

-- Load the logos up front so the panels never open with empty tiles.
do
	local logos = UI.LogoImages
	UI.LogoImages = nil
	task.spawn(function()
		pcall(function()
			game:GetService("ContentProvider"):PreloadAsync(logos)
		end)
	end)
end

passStateEvent.OnClientEvent:Connect(function(state)
	if type(state) ~= "table" then
		return
	end
	passInfo.xp = tonumber(state.xp) or 0
	passInfo.claimed = state.claimed or {}
	passInfo.premium = state.premium == true
	passInfo.equipped = state.equipped or {}
	passInfo.premiumActive = state.premiumActive == true
	passInfo.premiumPrice = tonumber(state.premiumPrice) or BP.PremiumPriceRobux or 249
	shopInfo.passClaimed = passInfo.claimed
	shopInfo.equipped = passInfo.equipped
	refreshPassUi()
	refreshShopUi()
end)

shopStateEvent.OnClientEvent:Connect(function(state)
	if type(state) ~= "table" then
		return
	end
	shopInfo.coins = tonumber(state.coins) or 0
	shopInfo.owned = state.owned or {}
	shopInfo.bundlesOwned = state.bundlesOwned or {}
	shopInfo.heldGifts = state.heldGifts or {}
	shopInfo.vipOwned = state.vipOwned == true
	if state.vipActive ~= nil then
		shopInfo.vipActive = state.vipActive == true
	end
	if type(state.passClaimed) == "table" then
		shopInfo.passClaimed = state.passClaimed
	end
	shopInfo.equipped = state.equipped or {}
	passInfo.equipped = shopInfo.equipped
	UI.refreshGiftRows()
	refreshPassUi()
	refreshShopUi()
end)

refreshPassUi()
refreshShopUi()

-- ============================================================================
-- Local state
-- ============================================================================

local roundInfo = {
	state = "Waiting",
	round = 0,
	alive = 0,
	total = 0,
	timeLeft = 0,
	youAreFighter = false,
	youAlive = false,
	ability = nil,
	shoveCooldownLeft = 0,
	abilityCooldownLeft = 0,
	winnerName = nil,
	winnerUserId = nil,
	suddenDeath = false,
	coinsTotal = 0,
	coinsRound = 0,
	quests = {},
}

-- Local cool-down clocks for the two buttons. They start on the tap (instant
-- feedback) and are snapped to the server value on every RoundState message.
local shoveCooldownEndsAt = 0
local lastShoveRequestAt = 0
local heldAbility = nil -- ability id from the server, e.g. "DashStrike"

local goFlashUntil = 0 -- "SHOVE!" flash after the countdown
local toastUntil = 0
local warningUntil = 0
local lastCountdownNumber = nil

-- Coin popup state
local COIN_POPUP_TIME = 0.9 -- seconds the "+N" popup floats up
local coinPopupAmount = 0
local coinPopupStartedAt = 0
local coinPopupUntil = 0

local function showToast(text, color, duration)
	toast.Text = text
	toast.TextColor3 = color
	toast.Visible = true
	toastUntil = os.clock() + (duration or 1.7)
end

-- Show "+N" beside the coin pill. Gains that arrive together (for example an
-- orb pickup that also finishes a quest) add up into one popup.
local function showCoinPopup(amount)
	amount = math.floor(tonumber(amount) or 0)
	if amount <= 0 then
		return
	end
	local now = os.clock()
	if now < coinPopupUntil then
		coinPopupAmount += amount
	else
		coinPopupAmount = amount
	end
	coinPopupStartedAt = now
	coinPopupUntil = now + COIN_POPUP_TIME
	coinPopup.Text = "+" .. tostring(coinPopupAmount)
	coinPopup.Position = UDim2.new(0.5, coinPopupBaseX, 0, coinPopupBaseY)
	coinPopup.TextTransparency = 0
	coinPopup.TextStrokeTransparency = 0
	coinPopup.Visible = true
end

-- Coin total, coins this round, and the active quest lines from the server.
local function refreshRewards(info)
	coinTotalLabel.Text = "COINS " .. tostring(info.coinsTotal or 0)
	coinRoundLabel.Text = "+" .. tostring(info.coinsRound or 0) .. " THIS ROUND"
	local liveCoins = math.floor(tonumber(info.coinsTotal) or 0)
	if shopInfo.coins ~= liveCoins then
		shopInfo.coins = liveCoins
		refreshShopUi()
	end

	local quests = info.quests or {}
	local dailiesDone = info.dailiesDone == true
	if dailiesDone then
		questHeader.Text = "DAILIES DONE • REPEAT"
		questHeader.TextColor3 = UI.Green
	else
		questHeader.Text = "DAILY QUESTS"
		questHeader.TextColor3 = COLOR_GOLD
	end
	local shown = 0
	for i, row in questRows do
		local quest = quests[i]
		if quest then
			local label = tostring(quest.label or "QUEST")
			local prog = math.floor(tonumber(quest.progress) or 0)
			local goal = math.max(1, math.floor(tonumber(quest.goal) or 1))
			local reward = math.floor(tonumber(quest.reward) or 0)
			if quest.claimed then
				row.Text = "✓ " .. label
				row.TextColor3 = UI.Green
			elseif quest.repeatable then
				row.Text = string.format("%s %d/%d (+%dc)", label, prog, goal, reward)
				row.TextColor3 = COLOR_GOLD
			else
				row.Text = string.format("%s %d/%d", label, prog, goal)
				row.TextColor3 = COLOR_WHITE
			end
			row.Visible = true
			shown = i
		else
			row.Visible = false
		end
	end
	currentQuestCount = shown
	updateQuestPanelSize()
end

local function showFloorWarning(duration)
	warningLabel.Visible = true
	warningUntil = os.clock() + duration
end

local function abilityConfigFor(abilityId)
	if not abilityId or abilityId == "Order" then
		return nil
	end
	local abilityConfig = Config.Abilities[abilityId]
	if type(abilityConfig) ~= "table" then
		return nil
	end
	return abilityConfig
end

-- ============================================================================
-- Tapping the buttons
-- ============================================================================

local function tryShove()
	if roundInfo.state ~= "Active" or not roundInfo.youAlive then
		return
	end
	local now = os.clock()
	if now < shoveCooldownEndsAt then
		return
	end

	-- Start the cool-down right away, so the button reacts on the same frame.
	lastShoveRequestAt = now
	shoveCooldownEndsAt = now + Config.Shove.Cooldown
	requestShove:FireServer()
	ClientFx.play("Shove", 0.6, 0.95 + math.random() * 0.1)
end

local FALLEN_STATES = {
	[Enum.HumanoidStateType.FallingDown] = true,
	[Enum.HumanoidStateType.GettingUp] = true,
	[Enum.HumanoidStateType.Ragdoll] = true,
	[Enum.HumanoidStateType.Physics] = true,
}

local function isLocalFallen()
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not hum or hum.Health <= 0 then
		return false
	end
	if hum.PlatformStand or FALLEN_STATES[hum:GetState()] then
		return true
	end
	if root and root.CFrame.UpVector.Y < 0.72 then
		return true
	end
	return false
end

local function tryGetUp()
	if roundInfo.state ~= "Active" or not roundInfo.youAlive then
		return
	end
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not hum or not root or hum.Health <= 0 or not isLocalFallen() then
		return
	end
	-- Do not bypass the initial knockback launch velocity.
	if root:FindFirstChild("LaunchVelocity") then
		return
	end
	hum.Jump = false
	hum.PlatformStand = false
	root.AssemblyAngularVelocity = Vector3.zero
	local v = root.AssemblyLinearVelocity
	if v.Y > 0 then
		root.AssemblyLinearVelocity = Vector3.new(v.X, 0, v.Z)
	end
	if root.CFrame.UpVector.Y < 0.72 then
		local look = root.CFrame.LookVector
		local flatLook = Vector3.new(look.X, 0, look.Z)
		if flatLook.Magnitude < 0.05 then
			flatLook = Vector3.new(0, 0, -1)
		end
		local standY = (if hum.HipHeight > 0 then hum.HipHeight else 2) + root.Size.Y / 2
		local pos = root.Position + Vector3.new(0, 0.4, 0)
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { char }
		local floorHit = Workspace:Raycast(root.Position + Vector3.new(0, 3, 0), Vector3.new(0, -8, 0), params)
		if floorHit then
			pos = Vector3.new(pos.X, math.max(pos.Y, floorHit.Position.Y + standY + 0.05), pos.Z)
		end
		root.CFrame = CFrame.lookAt(pos, pos + flatLook.Unit)
		root.AssemblyLinearVelocity = Vector3.new(v.X, 0, v.Z)
	end
	pcall(function()
		hum:ChangeState(Enum.HumanoidStateType.Running)
	end)
	requestGetUp:FireServer()
end

local function tryAbility()
	if roundInfo.state ~= "Active" or not roundInfo.youAlive then
		return
	end
	if isLocalFallen() then
		return -- keep the charge while knocked down or getting up
	end
	local abilityConfig = abilityConfigFor(heldAbility)
	if not abilityConfig then
		return
	end
	-- One-time use: the server spends the charge when the ability fires and
	-- says so with the "Ability" effect. Dash Strike goes the way we face.
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	requestAbility:FireServer(root and root.CFrame.LookVector or nil)
end

-- Phone jump-stand button: Roblox hides the default touch jump button during a
-- match (Jumping disabled), so show a compact STAND UP button while fallen.
local getUpButton = Instance.new("TextButton")
getUpButton.Name = "GetUpButton"
getUpButton.AnchorPoint = Vector2.new(1, 1)
getUpButton.Size = UDim2.fromOffset(78, 40)
getUpButton.Position = UDim2.new(1, -118, 1, -24)
getUpButton.BackgroundColor3 = Color3.fromRGB(245, 190, 45)
getUpButton.BorderSizePixel = 0
getUpButton.Font = FONT
getUpButton.Text = "STAND UP"
getUpButton.TextSize = 13
getUpButton.TextColor3 = Color3.fromRGB(36, 22, 4)
getUpButton.Visible = false
getUpButton.ZIndex = 12
getUpButton.Parent = screenGui
addCorner(getUpButton, 0.5)
getUpButton.Activated:Connect(tryGetUp)

shoveButton.Activated:Connect(tryShove)
abilityButton.Activated:Connect(tryAbility)
lobbyToggleButton.Activated:Connect(function()
	toggleSpectateEvent:FireServer()
end)

-- Jump input while fallen stands the character right back up (no jump during match).
UserInputService.JumpRequest:Connect(function()
	if UserInputService:GetFocusedTextBox() then
		return
	end
	tryGetUp()
end)

-- Console / Gamepad support wrapped in its own scope so we add zero top-level locals.
do
	local GuiService = game:GetService("GuiService")

	local function isGamepadMode()
		if GuiService:IsTenFootInterface() then
			return true
		end
		if UserInputService:GetLastInputType().Name:find("Gamepad") ~= nil then
			return true
		end
		return UserInputService.GamepadEnabled and not UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	end

	-- Show the STAND UP button on phone touch OR console/gamepad when knocked down past the punch hold.
	RunService.Heartbeat:Connect(function()
		local allowPrompt = UserInputService.TouchEnabled or isGamepadMode()
		if not allowPrompt or roundInfo.state ~= "Active" or not roundInfo.youAlive then
			getUpButton.Visible = false
			return
		end
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		getUpButton.Visible = isLocalFallen() and not (root and root:FindFirstChild("LaunchVelocity"))
	end)

	local function makeGlyphBadge(parent, name, text, pos, size)
		local lbl = Instance.new("TextLabel")
		lbl.Name = name
		lbl.AnchorPoint = Vector2.new(0.5, 1)
		lbl.Position = pos
		lbl.Size = size
		lbl.BackgroundColor3 = Color3.fromRGB(16, 14, 34)
		lbl.BackgroundTransparency = 0.1
		lbl.BorderSizePixel = 0
		lbl.Font = Enum.Font.GothamBlack
		lbl.Text = text
		lbl.TextSize = 12
		lbl.TextColor3 = COLOR_GOLD
		lbl.Visible = false
		lbl.ZIndex = (parent.ZIndex or 1) + 4
		lbl.Parent = parent
		addCorner(lbl, 0.5)
		local st = Instance.new("UIStroke")
		st.Color = COLOR_GOLD
		st.Thickness = 1.2
		st.Transparency = 0.3
		st.Parent = lbl
		return lbl
	end

	local shoveGlyph = makeGlyphBadge(shoveButton, "GamepadGlyph", "X", UDim2.new(0.5, 0, 1, 6), UDim2.fromOffset(26, 18))
	local abilityGlyph = makeGlyphBadge(abilityButton, "GamepadGlyph", "Y", UDim2.new(0.5, 0, 1, 6), UDim2.fromOffset(26, 18))

	local consoleHintBar = Instance.new("TextLabel")
	consoleHintBar.Name = "ConsoleHintBar"
	consoleHintBar.AnchorPoint = Vector2.new(0, 1)
	consoleHintBar.Position = UDim2.new(0, 28, 1, -24) -- inside 10-foot TV safe area
	consoleHintBar.Size = UDim2.fromOffset(470, 26)
	consoleHintBar.BackgroundColor3 = COLOR_PANEL
	consoleHintBar.BackgroundTransparency = 0.25
	consoleHintBar.BorderSizePixel = 0
	consoleHintBar.Font = Enum.Font.GothamBold
	consoleHintBar.Text = "D-Pad: Shop / Pass / Daily  •  LB/RB: Tabs  •  L2: Spectate  •  R2: Revive  •  B: Back"
	consoleHintBar.TextSize = 12
	consoleHintBar.TextColor3 = COLOR_SOFT
	consoleHintBar.Visible = false
	consoleHintBar.ZIndex = 11
	consoleHintBar.Parent = screenGui
	addCorner(consoleHintBar, 0.5)

	local shopConsoleHint = newLabel(shopPanel, "ConsoleTabHint", "LB / RB: Switch Tabs  •  B: Close", 11, COLOR_GOLD, UDim2.new(1, -178, 0, 38), UDim2.fromOffset(170, 14), Vector2.new(0, 0), Enum.TextXAlignment.Right)
	shopConsoleHint.Font = Enum.Font.GothamBold
	shopConsoleHint.ZIndex = 24
	shopConsoleHint.Visible = false

	local passConsoleHint = newLabel(passPanel, "ConsoleTabHint", "LB / RB: Switch Tabs  •  B: Close", 11, COLOR_GOLD, UDim2.new(1, -178, 0, 38), UDim2.fromOffset(170, 14), Vector2.new(0, 0), Enum.TextXAlignment.Right)
	passConsoleHint.Font = Enum.Font.GothamBold
	passConsoleHint.ZIndex = 24
	passConsoleHint.Visible = false

	local function refreshGamepadUi()
		local active = isGamepadMode()
		shoveGlyph.Visible = active
		abilityGlyph.Visible = active
		consoleHintBar.Visible = active
		shopConsoleHint.Visible = active
		passConsoleHint.Visible = active
		getUpButton.Text = if active then "[A] STAND UP" else "STAND UP"
		getUpButton.Size = if active then UDim2.fromOffset(112, 40) else UDim2.fromOffset(78, 40)
	end

	UserInputService.LastInputTypeChanged:Connect(refreshGamepadUi)
	UserInputService.GamepadConnected:Connect(refreshGamepadUi)
	UserInputService.GamepadDisconnected:Connect(refreshGamepadUi)
	refreshGamepadUi()

	local SHOP_TAB_ORDER = { "Cosmetics", "Equip", "Bundles", "Pass", "Buy Coins", "Actions" }
	local PASS_TAB_ORDER = { "Rewards", "Premium" }

	local function cycleTab(order, current, delta)
		local idx = table.find(order, current or order[1]) or 1
		idx = ((idx - 1 + delta) % #order) + 1
		return order[idx]
	end

	local function isAnyModalOpen()
		local launchPop = screenGui:FindFirstChild("LaunchGiftPopup")
		return (launchPop and launchPop.Visible)
			or skipPromptBg.Visible
			or (UI.GiftPicker and UI.GiftPicker.Visible)
			or (shopPanel and shopPanel.Visible)
			or (passPanel and passPanel.Visible)
			or (dailyPanel and dailyPanel.Visible)
			or false
	end

	local function closeTopModal()
		local launchPop = screenGui:FindFirstChild("LaunchGiftPopup")
		if launchPop and launchPop.Visible then
			launchPop.Visible = false
			GuiService.SelectedObject = nil
			return true
		end
		if skipPromptBg.Visible then
			skipPromptBg.Visible = false
			GuiService.SelectedObject = if isGamepadMode() and passPanel.Visible then passTabRewards else nil
			return true
		end
		if UI.GiftPicker and UI.GiftPicker.Visible then
			UI.GiftPicker.Visible = false
			GuiService.SelectedObject = if isGamepadMode() and shopPanel.Visible then UI.TabActions else nil
			return true
		end
		if (shopPanel and shopPanel.Visible) or (passPanel and passPanel.Visible) or (dailyPanel and dailyPanel.Visible) then
			setPanelVisible(nil)
			GuiService.SelectedObject = nil
			return true
		end
		return false
	end

	-- Desktop & Console shortcuts:
	--   E / X = SHOVE | Q / Y = held ability | Space / A = stand up when fallen
	--   B = close menu (or SHOVE when no menu open) | LB/RB = cycle tabs
	--   L2 = Spectate/Lobby toggle | R2 = Quick Revive | View/Select = toggle Shop/close
	--   D-Pad Up = Shop | D-Pad Right = Pass | D-Pad Down = Daily (when no menu open)
	UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if UserInputService:GetFocusedTextBox() then
			return
		end
		local code = input.KeyCode
		if code == Enum.KeyCode.ButtonB then
			if closeTopModal() then
				return
			end
			tryShove()
			return
		elseif code == Enum.KeyCode.ButtonL1 then
			if shopPanel and shopPanel.Visible then
				setShopTab(cycleTab(SHOP_TAB_ORDER, UI.currentShopTab, -1))
			elseif passPanel and passPanel.Visible then
				setPassTab(cycleTab(PASS_TAB_ORDER, UI.currentPassTab, -1))
			end
			return
		elseif code == Enum.KeyCode.ButtonR1 then
			if shopPanel and shopPanel.Visible then
				setShopTab(cycleTab(SHOP_TAB_ORDER, UI.currentShopTab, 1))
			elseif passPanel and passPanel.Visible then
				setPassTab(cycleTab(PASS_TAB_ORDER, UI.currentPassTab, 1))
			end
			return
		elseif code == Enum.KeyCode.ButtonSelect then
			if isAnyModalOpen() then
				closeTopModal()
			else
				setPanelVisible("Shop")
			end
			return
		elseif code == Enum.KeyCode.ButtonL2 then
			if not isAnyModalOpen() and not roundInfo.youAlive and (roundInfo.state == "Active" or roundInfo.state == "Podium") then
				toggleSpectateEvent:FireServer()
			end
			return
		elseif code == Enum.KeyCode.ButtonR2 then
			local qRev = spectateBar:FindFirstChild("QuickReviveButton")
			if not isAnyModalOpen() and qRev and qRev.Visible then
				shopAction:FireServer("buyAction", "revive")
			end
			return
		end

		if not isAnyModalOpen() then
			if code == Enum.KeyCode.DPadUp then
				setPanelVisible("Shop")
				return
			elseif code == Enum.KeyCode.DPadRight then
				setPanelVisible("Pass")
				return
			elseif code == Enum.KeyCode.DPadDown then
				setPanelVisible("Daily")
				return
			end
		end

		if gameProcessed then
			return
		end
		if code == Enum.KeyCode.E or code == Enum.KeyCode.ButtonX then
			if not isAnyModalOpen() then
				tryShove()
			end
		elseif code == Enum.KeyCode.Q or code == Enum.KeyCode.ButtonY then
			if not isAnyModalOpen() then
				tryAbility()
			end
		elseif code == Enum.KeyCode.Space or code == Enum.KeyCode.ButtonA then
			if not isAnyModalOpen() then
				tryGetUp()
			end
		end
	end)
end

-- ============================================================================
-- Spectator camera: follow the fight while you are out
-- ============================================================================

local spectating = false
local spectateTarget = nil -- HumanoidRootPart of the fighter we watch
local spectateCFrame = nil -- smoothed camera CFrame
local nextTargetScan = 0

local function findSpectateTarget()
	local center = Config.Arena.Center
	local bestRoot = nil
	local bestDistance = math.huge

	local function consider(character)
		if not character or character == player.Character then
			return
		end
		-- Skip eliminated players hanging out in the lobby (same Y height as the arena).
		if character:GetAttribute("InLobby") == true then
			return
		end
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		local root = character:FindFirstChild("HumanoidRootPart")
		local maxHeight = Config.Round.SpectatePosition.Y - 20
		if humanoid and root and humanoid.Health > 0 and root.Position.Y > Config.Round.FallKillY and root.Position.Y < maxHeight then
			local flatDist = Vector3.new(root.Position.X - center.X, 0, root.Position.Z - center.Z).Magnitude
			if flatDist <= Config.Arena.TotalRadius + 15 and flatDist < bestDistance then
				bestRoot = root
				bestDistance = flatDist
			end
		end
	end

	for _, other in Players:GetPlayers() do
		consider(other.Character)
	end

	local gameFolder = Workspace:FindFirstChild("KnockoutBR")
	local botsFolder = gameFolder and gameFolder:FindFirstChild("Bots")
	if botsFolder then
		for _, model in botsFolder:GetChildren() do
			if model:IsA("Model") then
				consider(model)
			end
		end
	end

	return bestRoot
end

-- On arrival in the lobby, point the camera once at the arena, the pad and the
-- leaderboard. Before, it kept whatever direction you were knocked out in.
function UI.faceLobby(character)
	task.spawn(function()
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local deadline = os.clock() + 1
		while root and (root.Position - Config.Lobby.Center).Magnitude > 25 and os.clock() < deadline do
			task.wait() -- the teleport has not arrived yet
		end
		local camera = Workspace.CurrentCamera
		if root and camera and not spectating and character:GetAttribute("InLobby") == true then
			local head = root.Position + Vector3.new(0, 1.5, 0)
			local look = Config.Lobby.ArriveLook.Unit
			camera.CFrame = CFrame.lookAt(head - look * 12.5, head)
		end
	end)
end

local function setSpectating(value)
	if spectating == value then
		return
	end
	spectating = value
	local camera = Workspace.CurrentCamera

	if value then
		spectateTarget = nil
		spectateCFrame = nil
		nextTargetScan = 0
		if camera then
			camera.CameraType = Enum.CameraType.Scriptable
		end
	else
		if camera then
			camera.CameraType = Enum.CameraType.Custom
			local character = player.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if humanoid then
				camera.CameraSubject = humanoid
			end
		end
		UI.faceLobby(player.Character)
	end
end

RunService:BindToRenderStep("KnockoutBR_Spectate", Enum.RenderPriority.Camera.Value + 1, function(dt)
	if not spectating then
		return
	end
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end

	local now = os.clock()
	if now >= nextTargetScan or (spectateTarget and not spectateTarget.Parent) then
		local newTarget = findSpectateTarget()
		if newTarget ~= spectateTarget then
			spectateTarget = newTarget
			spectateCFrame = nil -- snap to the new fighter
		end
		nextTargetScan = now + 1
	end

	local focus = Config.Arena.Center + Vector3.new(0, 4, 0)
	if spectateTarget and spectateTarget.Parent then
		focus = spectateTarget.Position
	end

	local desired = CFrame.lookAt(focus + Vector3.new(0, 26, 34), focus + Vector3.new(0, 0, -2))
	if spectateCFrame then
		spectateCFrame = spectateCFrame:Lerp(desired, math.clamp(dt * 5, 0, 1))
	else
		spectateCFrame = desired
	end
	camera.CameraType = Enum.CameraType.Scriptable
	camera.CFrame = spectateCFrame
end)

-- When we get a fresh character, make sure the normal camera follows it again.
local function watchLobby(character)
	character:GetAttributeChangedSignal("InLobby"):Connect(function()
		if character:GetAttribute("InLobby") == true then
			UI.faceLobby(character)
		end
	end)
	if character:GetAttribute("InLobby") == true then
		UI.faceLobby(character)
	end
end
if player.Character then
	watchLobby(player.Character)
end
player.CharacterAdded:Connect(function(character)
	watchLobby(character)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if humanoid and not spectating then
		local camera = Workspace.CurrentCamera
		if camera then
			camera.CameraType = Enum.CameraType.Custom
			camera.CameraSubject = humanoid
		end
	end
end)

-- ============================================================================
-- Round state from the server (5 messages a second)
-- ============================================================================

roundStateEvent.OnClientEvent:Connect(function(info)
	local now = os.clock()
	local previousState = roundInfo.state
	roundInfo = info

	-- On a phone your own floating title sits right behind the top bar and shows
	-- through it. The HUD already names your title, so hide it from yourself only.
	local myHead = player.Character and player.Character:FindFirstChild("Head")
	local myTag = myHead and myHead:FindFirstChild("PassTitleTag")
	if myTag then
		myTag.Enabled = not isCompactHud
	end

	-- Top bar
	aliveLabel.Text = string.format("ALIVE %d/%d", info.alive, info.total)
	roundLabel.Text = "ROUND " .. tostring(info.round)

	-- Coins (session total, this round) and quest progress
	refreshRewards(info)
	UI.showHeldActions(info.heldActions)

	if info.state == "Active" then
		local seconds = math.max(0, math.ceil(info.timeLeft))
		timerLabel.Text = string.format("%d:%02d", math.floor(seconds / 60), seconds % 60)
		timerLabel.TextColor3 = info.suddenDeath and COLOR_RED or COLOR_WHITE
	else
		timerLabel.Text = "--:--"
		timerLabel.TextColor3 = COLOR_WHITE
	end

	-- Held Power Orb ability comes straight from the server.
	heldAbility = info.ability
	if info.state == "Active" then
		-- Only snap when the server says "on cool-down", or when our own tap is
		-- older than 0.45 s (so a tap that arrived after this message is not lost).
		local shoveLeft = info.shoveCooldownLeft or 0
		if shoveLeft > 0 or now - lastShoveRequestAt > 0.45 then
			shoveCooldownEndsAt = now + shoveLeft
		end
	else
		shoveCooldownEndsAt = 0
		lastShoveRequestAt = 0
	end

	-- Centre banner
	if info.state == "Intermission" then
		-- 3 ... 2 ... 1 countdown, with a rising tick for each number.
		local number = math.max(1, math.ceil(info.timeLeft))
		if number ~= lastCountdownNumber then
			lastCountdownNumber = number
			ClientFx.play("Tick", 0.55, 1.15 - (math.min(number, 3) - 1) * 0.15)
		end
		banner.Visible = true
		banner.Text = tostring(number)
		banner.TextColor3 = COLOR_GOLD
		subtitle.Visible = true
		subtitle.Text = "ROUND " .. tostring(info.round) .. "  -  GET READY"
	elseif info.state == "Active" then
		lastCountdownNumber = nil
		if previousState ~= "Active" then
			goFlashUntil = os.clock() + 0.75
			ClientFx.play("Tick", 0.9, 1.45)
		end
		if os.clock() < goFlashUntil then
			banner.Visible = true
			banner.Text = "SHOVE!"
			banner.TextColor3 = COLOR_GOLD
		else
			banner.Visible = false
		end
		subtitle.Visible = false
	elseif info.state == "Podium" then
		lastCountdownNumber = nil
		banner.Visible = true
		subtitle.Visible = true
		if info.winnerName == nil then
			banner.Text = "DRAW!"
			banner.TextColor3 = COLOR_SOFT
			subtitle.Text = "NOBODY SURVIVED"
		elseif info.winnerUserId == player.UserId then
			banner.Text = "YOU WIN!"
			banner.TextColor3 = COLOR_GOLD
			subtitle.Text = "LAST ONE STANDING"
		else
			banner.Text = info.winnerName .. " WINS!"
			banner.TextColor3 = COLOR_GOLD
			subtitle.Text = "NEXT ROUND STARTING SOON"
		end
	else
		-- Waiting for players
		lastCountdownNumber = nil
		banner.Visible = true
		banner.Text = Config.GameName
		banner.TextColor3 = COLOR_WHITE
		subtitle.Visible = false
	end

	-- Dead-player lobby & spectate toggle:
	-- When out during a round, players stay on the lobby platform (Custom camera,
	-- walking, jumping, chatting) unless they toggle into arena spectate view.
	local inLobby = info.inLobby == true
	local isOut = not info.youAlive
	local isRoundRunning = info.state == "Active" or info.state == "Podium"
	local wantSpectateCam = isOut and isRoundRunning and ((info.spectateView == true) or (not inLobby))
	setSpectating(wantSpectateCam)

	-- Sync jumping locally because Humanoid:SetStateEnabled does not replicate from server.
	local myChar = player.Character
	local myHum = myChar and myChar:FindFirstChildOfClass("Humanoid")
	if myHum then
		local allowJump = inLobby and info.spectateView ~= true
		myHum:SetStateEnabled(Enum.HumanoidStateType.Jumping, allowJump)
	end

	local showBar = isOut and isRoundRunning
	spectateBar.Visible = showBar
	if showBar then
		local prefix = if info.spectateView then "SPECTATING" else "LOBBY"
		if info.state == "Podium" then
			local secs = math.max(0, math.floor(tonumber(info.nextRoundIn) or math.ceil(tonumber(info.timeLeft) or 0)))
			if secs > 0 then
				spectateLabel.Text = if isCompactHud
					then string.format("NEXT ROUND IN %ds", secs)
					else string.format("%s  •  Next round in %ds", prefix, secs)
			else
				spectateLabel.Text = if isCompactHud
					then "STARTING..."
					else string.format("%s  •  Starting next round...", prefix)
			end
		else
			spectateLabel.Text = if isCompactHud
				then prefix .. "  •  NEXT SOON"
				else prefix .. "  •  NEXT ROUND SOON"
		end

		if info.spectateView then
			lobbyToggleButton.Text = "LOBBY"
			lobbyToggleButton.BackgroundColor3 = Color3.fromRGB(220, 150, 30)
		else
			lobbyToggleButton.Text = "SPECTATE"
			lobbyToggleButton.BackgroundColor3 = Color3.fromRGB(28, 178, 210)
		end
	end
end)

-- ============================================================================
-- Lobby Leaderboard (SurfaceGui populated locally so each player sees YOU highlighted)
-- ============================================================================

local latestLeaderboard = { wins = {}, kos = {} }

local function renderLeaderboardColumn(column, rows)
	if not column then
		return
	end
	local empty = column:FindFirstChild("Empty")
	if empty then
		empty.Visible = #rows == 0
	end
	for i = 1, 10 do -- the front board has only 8 rows
		local rowFrame = column:FindFirstChild("Row_" .. i)
		if rowFrame then
			local entry = rows[i]
			if entry then
				rowFrame.Visible = true
				local isMe = entry.userId == player.UserId
				rowFrame.BackgroundColor3 = if isMe
					then Color3.fromRGB(88, 68, 18)
					elseif i % 2 == 0 then Color3.fromRGB(26, 32, 70)
					else Color3.fromRGB(22, 28, 62)
				local nameLbl = rowFrame:FindFirstChild("PlayerName")
				if nameLbl then
					nameLbl.Text = if isMe and not nameLbl.TextScaled then (tostring(entry.name) .. " (YOU)") else tostring(entry.name)
					nameLbl.TextColor3 = if isMe then COLOR_GOLD else Color3.fromRGB(240, 244, 255)
				end
				local valLbl = rowFrame:FindFirstChild("Value")
				if valLbl then
					valLbl.Text = tostring(entry.value or 0)
					valLbl.TextColor3 = if isMe then COLOR_GOLD else COLOR_WHITE
				end
			else
				rowFrame.Visible = false
			end
		end
	end
end

local function refreshLobbyLeaderboard()
	local ko = Workspace:FindFirstChild("KnockoutBR")
	local lobby = ko and ko:FindFirstChild("Lobby")
	local board = lobby and lobby:FindFirstChild("LeaderboardFront")
	local gui = board and board:FindFirstChild("LeaderboardGui")
	local root = gui and gui:FindFirstChild("Root")
	if root then
		renderLeaderboardColumn(root:FindFirstChild("WinsColumn"), latestLeaderboard.wins or {})
		renderLeaderboardColumn(root:FindFirstChild("KOsColumn"), latestLeaderboard.kos or {})
	end
end

leaderboardStateEvent.OnClientEvent:Connect(function(payload)
	if type(payload) == "table" then
		latestLeaderboard = payload
		refreshLobbyLeaderboard()
	end
end)

task.defer(function()
	task.wait(1)
	refreshLobbyLeaderboard()
end)

-- ============================================================================
-- Effects from the server (hits, abilities, orbs, knockouts, crumbling rings)
-- ============================================================================

gameFxEvent.OnClientEvent:Connect(function(message)
	local kind = message.kind

	if kind == "Shove" then
		local iWasHit = false
		for _, userId in message.hitUserIds or {} do
			if userId == player.UserId then
				iWasHit = true
			end
		end

		if iWasHit then
			-- You got launched: loud hit, big shake.
			ClientFx.play("Hurt", 1.0, 0.92 + math.random() * 0.12)
			ClientFx.shake(1.3, 0.45)
			showToast("HIT BY " .. tostring(message.attackerName or "?") .. "!", COLOR_RED)
		elseif message.userId == player.UserId and (message.hitCount or 0) > 0 then
			-- Your shove landed: punchy hit sound and a quick shake.
			ClientFx.play("Hit", 1.0, 0.95 + math.random() * 0.15)
			ClientFx.shake(0.55, 0.22)
			if message.hitCount >= 2 then
				showToast("MULTI HIT x" .. tostring(message.hitCount) .. "!", COLOR_GOLD)
			else
				showToast("SMASH!", COLOR_WHITE, 1.0)
			end
		end
	elseif kind == "OrbPickup" then
		if message.userId == player.UserId then
			-- You grabbed a Power Orb: show and announce the new ability at once.
			local abilityConfig = abilityConfigFor(message.ability)
			heldAbility = message.ability
			ClientFx.play("Orb", 1.0, 1.0)
			ClientFx.shake(0.25, 0.18)
			showToast("GOT " .. (abilityConfig and abilityConfig.DisplayName or "ABILITY") .. "!", COLOR_WHITE, 2.0)
		end
	elseif kind == "Ability" then
		if message.userId == player.UserId then
			-- Your ability started: play its own sound cue.
			local abilityConfig = abilityConfigFor(message.ability)
			if abilityConfig then
				ClientFx.play(abilityConfig.Sound or "Shove", 1.0, 1.0)
				if message.ability == "GroundSlam" then
					ClientFx.shake(0.3, 0.22)
				elseif message.ability == "MagnetPull" then
					ClientFx.shake(0.35, 0.2)
				end
			end
			-- Turn to face the way the ability went (or was aimed), when it has a direction.
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			if root and typeof(message.aim) == "Vector3" then
				root.CFrame = CFrame.lookAt(root.Position, root.Position + message.aim)
			end
			-- One-time use: the charge is spent, so the button goes away.
			heldAbility = nil
			refreshAbilityIcon(nil)
		end
	elseif kind == "GiftList" then
		UI.showGiftPicker(message)
	elseif kind == "AbilityNoTarget" then
		if message.userId == player.UserId then
			-- Nobody in range (or at the rim facing out): the charge is kept. Show a clear cue.
			-- White, because the ability colours blend into the arena rings.
			showToast(if message.reason == "edge" then "TOO CLOSE TO THE EDGE" else "NO TARGET IN RANGE", COLOR_WHITE, 1.1)
			ClientFx.play("Tick", 0.6, 0.7)
		end
	elseif kind == "AbilityImpact" then
		if message.userId == player.UserId and message.ability == "GroundSlam" then
			-- Your Ground Slam hit the floor: heavy thud and a big shake.
			ClientFx.play("Drop", 0.95, 0.85)
			ClientFx.shake(0.95, 0.38)
		end
	elseif kind == "AbilityHit" then
		if message.victimUserId == player.UserId then
			-- An ability launched you.
			ClientFx.play("Hurt", 1.0, 0.92 + math.random() * 0.12)
			ClientFx.shake(1.3, 0.45)
			showToast("HIT BY " .. tostring(message.attackerName or "?") .. "!", COLOR_RED)
		elseif message.byUserId == player.UserId then
			-- Your ability landed on someone.
			ClientFx.play("Hit", 0.9, 0.95 + math.random() * 0.15)
			ClientFx.shake(0.5, 0.22)
			showToast("SMASH!", COLOR_WHITE, 0.9)
		end
	elseif kind == "Coins" then
		-- Sent only to the player who earned the coins.
		ClientFx.play("Coin", 1.0, 1.0 + math.random() * 0.08)
		showCoinPopup(message.amount or 0)
	elseif kind == "QuestComplete" then
		ClientFx.play("QuestDone", 0.9, 1.0)
		local coinsPaid = math.floor(tonumber(message.reward) or 0)
		local xpPaid = math.floor(tonumber(message.xp) or 0)
		local prefix = if message.repeatable then "REPEAT DONE!  " else "QUEST DONE!  "
		local body = if xpPaid > 0
			then string.format("+%d COINS • +%d XP", coinsPaid, xpPaid)
			else string.format("+%d COINS", coinsPaid)
		showToast(prefix .. body, COLOR_GOLD, 2.4)
	elseif kind == "PassXp" then
		local amount = math.floor(tonumber(message.amount) or 0)
		if amount > 0 then
			if message.tierUp then
				showToast("BATTLE PASS +" .. tostring(amount) .. " XP  -  TIER " .. tostring(message.tierUp) .. "!", COLOR_GOLD, 2.4)
			else
				showToast("BATTLE PASS +" .. tostring(amount) .. " XP", COLOR_GOLD, 1.6)
			end
		end
	elseif kind == "Eliminated" then
		if message.userId == player.UserId then
			-- You fell: the fall whoosh and a shake.
			ClientFx.play("Fall", 1.0, 0.8)
			ClientFx.shake(0.8, 0.6)
			if message.byName then
				showToast("KNOCKED OUT BY " .. message.byName .. "!", COLOR_RED, 2.2)
			else
				showToast("KNOCKED OUT!", COLOR_RED, 2.2)
			end
		elseif message.byUserId == player.UserId then
			showToast("KNOCKED OUT " .. tostring(message.name) .. "!", COLOR_GOLD, 2.0)
		end
	elseif kind == "RingWarning" then
		local duration = message.duration or Config.Crumble.WarningTime
		showFloorWarning(duration)
		local ticks = message.ticks or Config.Crumble.WarningTicks
		for i = 0, ticks - 1 do
			task.delay(i, function()
				ClientFx.play("Tick", 0.6, 0.9 + i * 0.15)
			end)
		end
	elseif kind == "RingDrop" then
		ClientFx.play("Drop", 0.75, 0.75)
		ClientFx.shake(0.3, 0.25)
	elseif kind == "Victory" then
		if message.hasWinner ~= false then
			ClientFx.play("Victory", 0.8, 1.0)
		end
	end
end)

-- ============================================================================
-- Per-frame HUD updates (button cool-downs, pulses, timed labels)
-- ============================================================================

RunService.RenderStepped:Connect(function()
	local now = os.clock()
	local canAct = roundInfo.state == "Active" and roundInfo.youAlive

	-- SHOVE button
	local shoveRemaining = shoveCooldownEndsAt - now
	if shoveRemaining > 0 then
		local progress = math.clamp(shoveRemaining / Config.Shove.Cooldown, 0, 1)
		setRoundFill(cooldownFill, SHOVE_FILL_DARKNESS, progress)
		shoveLabel.Text = string.format("%.1f", shoveRemaining)
	else
		setRoundFill(cooldownFill, SHOVE_FILL_DARKNESS, 0)
		shoveLabel.Text = "SHOVE"
	end

	if not canAct then
		shoveButton.BackgroundColor3 = COLOR_BUTTON_OFF
		shoveButton.BackgroundTransparency = 0.35
		shoveStroke.Transparency = 0.6
	elseif shoveRemaining > 0 then
		shoveButton.BackgroundColor3 = COLOR_BUTTON_COOLING
		shoveButton.BackgroundTransparency = 0
		shoveStroke.Transparency = 0.6
	else
		shoveButton.BackgroundColor3 = COLOR_BUTTON_READY
		shoveButton.BackgroundTransparency = 0
		shoveStroke.Transparency = 0.3 + 0.25 * math.sin(now * 6) -- ready pulse
	end

	-- Power Orb ability button (hidden when no ability is held; one-time use,
	-- so there is no cool-down fill: the orb respawn is the only limit).
	local abilityConfig = abilityConfigFor(heldAbility)
	refreshAbilityIcon(heldAbility)
	if abilityConfig then
		abilityButton.Visible = true
		setRoundFill(abilityCooldownFill, ABILITY_FILL_DARKNESS, 0)
		abilityLabel.Text = abilityConfig.ShortName

		if not canAct then
			abilityButton.BackgroundColor3 = COLOR_BUTTON_OFF
			abilityButton.BackgroundTransparency = 0.35
			abilityStroke.Transparency = 0.6
		else
			abilityButton.BackgroundColor3 = abilityConfig.Color
			abilityButton.BackgroundTransparency = 0
			abilityStroke.Transparency = 0.3 + 0.25 * math.sin(now * 6 + 1.5) -- ready pulse
		end
	else
		abilityButton.Visible = false
	end

	-- Keep every Power Orb emblem capped to a small readable pixel size on both
	-- phones and desktops, and shrink gently with distance (never fills screen up close).
	local cam = Workspace.CurrentCamera
	local koFolder = Workspace:FindFirstChild("KnockoutBR")
	local orbsFolder = koFolder and koFolder:FindFirstChild("Orbs")
	if cam and orbsFolder then
		local camPos = cam.CFrame.Position
		local baseSize = (Config.Orbs and Config.Orbs.EmblemSize) or 42
		local maxDist = (Config.Orbs and Config.Orbs.EmblemMaxDistance) or 120
		local vpScale = math.clamp(cam.ViewportSize.Y / 720, 0.65, 1.0)
		local distSpan = math.max(maxDist - 22, 1)
		for _, child in orbsFolder:GetChildren() do
			if child.Name == "PowerOrb" then
				local emb = child:FindFirstChild("Emblem")
				if emb and emb:IsA("BillboardGui") then
					local dist = (child.Position - camPos).Magnitude
					local factor = 1.0
					if dist < 4 then
						factor = math.clamp(0.75 + (dist / 4) * 0.25, 0.75, 1.0)
					elseif dist > 22 then
						factor = math.clamp(1.0 - ((dist - 22) / distSpan) * 0.45, 0.55, 1.0)
					end
					local px = math.clamp(math.round(baseSize * vpScale * factor), 20, baseSize)
					if emb.Size.X.Offset ~= px then
						emb.Size = UDim2.fromOffset(px, px)
					end
				end
			end
		end
	end

	-- Timed labels
	if toast.Visible and now >= toastUntil then
		toast.Visible = false
	end
	if warningLabel.Visible and now >= warningUntil then
		warningLabel.Visible = false
	end
	if firstWinPopup.Visible and now >= firstWinPopupUntil then
		firstWinPopup.Visible = false
	end

	-- Coin popup: float up and fade out
	if coinPopup.Visible then
		local elapsed = now - coinPopupStartedAt
		if now >= coinPopupUntil then
			coinPopup.Visible = false
		else
			local t = math.clamp(elapsed / COIN_POPUP_TIME, 0, 1)
			coinPopup.Position = UDim2.new(0.5, coinPopupBaseX, 0, coinPopupBaseY - math.floor(26 * t))
			local fade = math.clamp((t - 0.55) / 0.45, 0, 1)
			coinPopup.TextTransparency = fade
			coinPopup.TextStrokeTransparency = fade
		end
	end
end)

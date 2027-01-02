--[[
	SHOVE OFF! - Shared Config (ModuleScript)
	Location: ReplicatedStorage.KnockoutBR.Shared.Config

	Every number that changes how the game FEELS lives in this one file.
	Both the server and the phone HUD read this module, so a change here
	always stays in sync.

	Tip: change one value at a time, press Play in Studio, and feel the difference.
]]

local Config = {}

-- The game name players see (HUD banner) and logs use. It is one value to
-- change. Internal names stay "KnockoutBR" (folders, modules, the DataStore
-- name and the place file) so nothing breaks.
Config.GameName = "SHOVE OFF!"

-- ============================================================================
-- ARENA
-- A round arena made of rings of separate tiles, floating over a void.
-- Ring 1 is the inner ring. Ring "RingCount" is the outer edge.
-- Ring 0 is the solid centre core. It crumbles last.
-- ============================================================================
Config.Arena = {
	Center = Vector3.new(0, 0, 0), -- top surface of the arena sits at Y = 0
	CoreRadius = 16, -- radius of the solid centre disc (studs)
	RingCount = 8, -- number of tile rings around the core (was 12: tighter arena)
	TileDepth = 12, -- width of one ring (also the tile size) in studs
	TileThickness = 2, -- how thick the floor is
	TileGap = 0.4, -- small gap between tiles so the void shows through

	-- CoreRadius + RingCount * TileDepth must equal TotalRadius.
	-- 16 + 8 * 12 = 112 studs radius = 224 studs across.
	-- At the default walk speed of 16 studs/s, edge to edge takes 14 seconds.
	TotalRadius = 112,

	WarningColor = Color3.fromRGB(255, 45, 60), -- bright red warning state
	WarningTweenTime = 0.2, -- seconds for the tile to turn red
	ShakeAmplitude = 0.22, -- studs the warning tiles jitter
	ShakeFrequency = 30, -- shakes per second

	CoreColor = Color3.fromRGB(24, 28, 68),
	EmblemColor = Color3.fromRGB(80, 235, 255),

	-- Safe-core-to-danger-outer colour ramp across the 8 crumble rings.
	RingColors = {
		Color3.fromRGB(40, 225, 255), -- Ring 1 (safest): cyan
		Color3.fromRGB(42, 175, 255), -- Ring 2: electric aqua-blue
		Color3.fromRGB(65, 120, 255), -- Ring 3: cobalt blue
		Color3.fromRGB(112, 82, 255), -- Ring 4: indigo
		Color3.fromRGB(168, 70, 255), -- Ring 5: vivid violet
		Color3.fromRGB(222, 68, 225), -- Ring 6: neon orchid
		Color3.fromRGB(255, 65, 175), -- Ring 7: hot magenta
		Color3.fromRGB(255, 58, 128), -- Ring 8 (outer edge): crimson-magenta
	},

	VoidColor = Color3.fromRGB(6, 3, 16), -- deep cosmic abyss below the arena
	VoidHazeColor = Color3.fromRGB(92, 34, 185), -- soft nebula glow beneath the core
}

-- ============================================================================
-- CRUMBLE
-- The outermost remaining ring warns for WarningTime seconds, then falls.
-- A ring drops every Interval seconds, so a full round lasts about
-- (RingCount + 1) * Interval = 9 * 9.5 = 85.5 seconds (about 1.5 minutes).
-- ============================================================================
Config.Crumble = {
	Interval = 9.5, -- seconds between ring drops (keep between 8 and 11)
	WarningTime = 2.5, -- seconds the ring turns red and shakes before it falls
	WarningTicks = 3, -- warning tick sounds played during the warning
	TileFallLifetime = 5, -- seconds a falling tile stays in the world
}

-- ============================================================================
-- ROUND
-- ============================================================================
Config.Round = {
	Fighters = 12, -- every round fills up to this many fighters with bots
	IntermissionTime = 3, -- seconds of countdown before a round starts
	PodiumTime = 3, -- seconds the winner stands on the podium
	MaxDuration = 95, -- safety timer: a little above the ~85.5 s crumble, then the whole arena drops
	FallKillY = -45, -- fall below this height and you are out
	KillCreditWindow = 5, -- seconds a hit (or ability hit) counts for the ring-out credit
	SpawnRingRadius = 94, -- mid-Ring 7 (88..100): wide 360° spread inside Ring 8 (which drops first)
	SpectateDelay = 1.1, -- seconds a knocked-out player watches their fall
	SpectatePosition = Vector3.new(0, 90, 0), -- fallback height window used by spectator camera
}

-- ============================================================================
-- DEAD-PLAYER LOBBY
-- A separate floating viewing island beside the arena (parallel, same Y height,
-- well clear of TotalRadius). Eliminated players walk, jump and chat here with
-- a clear view of the fight, and use the teleport pad (or HUD button) to toggle
-- between the lobby and arena spectate view.
-- ============================================================================
Config.Lobby = {
	Center = Vector3.new(158, 0, 0), -- front edge at X = 142 (30 studs clear of TotalRadius 112)
	Size = Vector3.new(32, 2, 44), -- top surface sits at Y = 0 (same height as the arena)
	SpawnOffset = Vector3.new(0, 3.5, 0), -- standing spot on the main deck, facing the arena
	PadOffset = Vector3.new(-10, 0.14, 11), -- front-left corner of the lobby, facing the arena
	PadRadius = 3.4,
	PadCooldown = 1.5, -- seconds before the same player can trigger the pad again
	BoardOffset = Vector3.new(-13.5, 11.6, -15.5), -- leaderboard in the front corner away from the pad
	BoardTurn = Vector3.new(1, 0, -0.42), -- direction that board faces (straight against ArriveLook)
	BoardSize = Vector3.new(15, 11.7, 0.7),
	ArriveLook = Vector3.new(-1, 0, 0), -- faces the arena with the spectate pad left and the single board right
	WalkSpeed = 16,
	JumpPower = 50,
	JumpHeight = 7.2,
	WallHeight = 36, -- invisible barrier height so players can never jump off into the void
	SafetyMinY = -20, -- snap lobby players back if they ever slip below this height
}

-- ============================================================================
-- SHOVE  (your basic 1-tap attack, always available)
-- A short forward blast. Everything about its feel is here.
-- ============================================================================
Config.Shove = {
	Range = 11, -- studs in front of you that the blast reaches
	VerticalRange = 8, -- studs above/below you that the blast reaches
	ConeDegrees = 70, -- total width of the forward cone
	TargetRadius = 2.5, -- extra forgiveness around each target
	MaxTargets = 3, -- one shove can launch at most this many fighters
	Cooldown = 2.5, -- seconds before you can shove again

	-- Knockback (the main feel knobs)
	Knockback = 68, -- horizontal launch speed in studs/second
	Upward = 32, -- upward launch speed in studs/second
	HoldTime = 0.16, -- seconds the LinearVelocity pushes at full power
	StunTime = 0.35, -- extra seconds the victim cannot steer after the push
	MaxForce = 100000, -- LinearVelocity strength (keep this high)

	-- Visuals
	ShockwaveSize = 12, -- studs, the blast ring that bursts out in front
	ShockwaveLife = 0.22, -- seconds
}

-- ============================================================================
-- POWER ORBS
-- Glowing pedestals on the three inner rings. Each pedestal holds ONE known
-- ability (see AbilityCycle): the orb takes that ability's colour and shows
-- its drawn emblem, so no orb is a mystery. Walk into an orb to grab that
-- ability. The orb comes back a few seconds later; the respawn is the only
-- limit, because every ability is one-time use.
-- ============================================================================
Config.Orbs = {
	-- How many pedestals sit on each ring. Rings 1-3 are the inner rings.
	-- 2 + 4 + 4 = 10 pedestals. Keep the total between 8 and 12.
	SpotsPerRing = { [1] = 2, [2] = 4, [3] = 4 },
	RespawnTime = 6, -- seconds until a picked-up orb comes back
	PickupRadius = 4, -- studs (sideways distance from the pedestal)
	PickupHeight = 9, -- studs above/below the pedestal that can still grab it
	OrbHeight = 4.2, -- studs the glowing orb floats above the floor
	OrbSize = 3, -- diameter of the glowing orb
	BaseColor = Color3.fromRGB(60, 66, 120), -- pedestal base (tinted by the ability)
	OrbColor = Color3.fromRGB(120, 240, 255), -- fallback colour if an ability has none
	LightBrightness = 2.5,
	LightRange = 12,
	BobHeight = 0.25, -- studs the orb bobs up and down
	BobSpeed = 2, -- bobbing speed
	BotSeekChance = 0.4, -- 0-1: chance a wandering bot heads for a free orb

	-- Which ability each pedestal holds, in pedestal order (pedestal 1, 2, 3 ...),
	-- cycling when there are more pedestals than entries. Change the order to
	-- move abilities around the arena. Every orb shows its ability colour and emblem.
	AbilityCycle = { "DashStrike", "GroundSlam", "TornadoPush", "MagnetPull" },
	EmblemSize = 42, -- max pixels of the emblem badge on each orb (never scales past this up close)
	EmblemOffsetY = 2.4, -- studs above the orb centre (world-space, so it never clips into the camera)
	EmblemMaxDistance = 120, -- studs beyond which the orb emblem hides

	-- Uploaded orb logo images (assets/orbs/*.png), keyed by ability Id.
	-- Leave "" to keep the drawn glyph fallback. When set to a Roblox image
	-- asset ID (e.g. "rbxassetid://12345678"), both the orb emblem and the
	-- HUD ability button show that image over the ability's colour.
	EmblemImages = {
		DashStrike = "rbxassetid://140407851459832", -- assets/orbs/dash.png (from Decal 82027450018631)
		GroundSlam = "rbxassetid://115037579709707", -- assets/orbs/slam.png (from Decal 86971771135000)
		TornadoPush = "rbxassetid://121853117797072", -- assets/orbs/tornado.png (from Decal 82136312442660)
		MagnetPull = "rbxassetid://79513636383397", -- assets/orbs/magnetpull.png (from Decal 108898717393648)
	},
}

-- ============================================================================
-- ABILITIES (from Power Orbs)
-- Picking up an orb gives you ONE extra 1-tap button next to SHOVE, in that
-- ability's colour and emblem. Every ability is ONE-TIME USE: tapping it
-- spends the charge, the button disappears, and you need another orb. The orb
-- respawn is the only limit. Dash Strike always works and goes the way you face.
-- The other three aim at the nearest rival in range, not at where you face, and
-- are not used up if nobody is in range.
-- Every ability also has BotRange: bots only try it when a rival is that close.
-- ============================================================================
Config.Abilities = {
	Order = { "DashStrike", "GroundSlam", "TornadoPush", "MagnetPull" },

	-- Dash Strike: a snappy, flat dash the way you face, rivals or not. No lift
	-- and no self knockback. Hard-stops before the arena edge so it can never throw
	-- you into the void. Hits rivals you pass.
	DashStrike = {
		DisplayName = "DASH STRIKE",
		ShortName = "DASH",
		Glyph = "dashfist",
		Color = Color3.fromRGB(30, 135, 255),
		Sound = "Dash",
		AimRange = 24, -- studs: bots only dash at a rival this close (Distance + HitRadius, so it always reaches)
		AimVertical = 8, -- studs above/below you that can be aimed at
		Distance = 20, -- studs you travel (2.5x the old 8-stud lunge)
		Duration = 0.25, -- seconds the lunge lasts (20 / 0.25 = 80 studs/s)
		HitGrace = 0.15, -- seconds after the lunge that still count as a hit (covers network lag)
		EdgeMargin = 5, -- studs inside the floor's current edge where the lunge hard-stops
		WarnedMargin = 1.5, -- studs before a red (about to fall) ring where a dash from inside stops
		EdgeBrake = 0.2, -- seconds the dasher stands still after a dash that an edge cut short
		HitRadius = 4, -- studs around you that knock rivals aside
		HitHeight = 8, -- studs above/below you that still get hit
		Knockback = 62, -- sideways push on rivals you pass
		Upward = 28,
		StunTime = 0.38,
		BotRange = 22,
	},

	-- Ground Slam: hop up, smash down, and blast everyone around you outward.
	-- Needs a rival within Radius (+ Shove.TargetRadius) to start.
	GroundSlam = {
		DisplayName = "GROUND SLAM",
		ShortName = "SLAM",
		Glyph = "slam",
		Color = Color3.fromRGB(240, 110, 25),
		Sound = "Slam",
		JumpSpeed = 70, -- upward speed of the hop
		RiseTime = 0.2, -- seconds the hop is pushed upward
		SlamSpeed = 68, -- downward speed of the smash (kept low so nobody clips the floor)
		FallTime = 0.09, -- seconds the downward push lasts before gravity takes over
		LandTimeout = 0.7, -- seconds after the hop starts when the slam gives up
		Radius = 15, -- studs from the landing spot that get launched
		Height = 9, -- studs above/below the landing spot that get launched
		Knockback = 80,
		Upward = 42,
		StunTime = 0.45,
		BotRange = 12,
	},

	-- Tornado Push: send a wide wall of wind toward the nearest rival that
	-- sweeps everyone it touches. Needs a rival within AimRange to start.
	TornadoPush = {
		DisplayName = "TORNADO PUSH",
		ShortName = "TORNADO",
		Glyph = "tornado",
		Color = Color3.fromRGB(20, 165, 100),
		Sound = "Tornado",
		AimRange = 30, -- studs: nearest rival the wall is aimed at
		AimVertical = 8, -- studs above/below you that can be aimed at
		StartOffset = 4, -- studs in front of you where the wall appears
		Distance = 46, -- studs the wall travels
		Speed = 36, -- studs per second
		HalfWidth = 8, -- half the wall width (so 16 studs wide in total)
		Depth = 2.5, -- studs of thickness in the travel direction
		WallHeight = 9, -- height of the wind wall
		Knockback = 62,
		Upward = 24,
		StunTime = 0.4,
		BotRange = 24,
	},

	-- Shockwave Push (internal ID kept as MagnetPull so orb/emblem mappings stay
	-- intact): Smash-style 360-degree AoE shockwave that shoves every rival
	-- within Radius radially away from you. Needs at least one rival in range.
	MagnetPull = {
		DisplayName = "SHOCKWAVE PUSH",
		ShortName = "PUSH",
		Glyph = "magnet",
		Color = Color3.fromRGB(230, 50, 165),
		Sound = "Magnet",
		Radius = 20, -- studs around you that get shoved outward
		VerticalRange = 10, -- studs above/below you that get pushed
		TargetRadius = 2.5, -- extra forgiveness around each rival
		Knockback = 66, -- strong radial push away from you (not an instant KO from center)
		Upward = 30, -- Smash-style pop upward
		StunTime = 0.4, -- seconds rivals are helpless after the shockwave
		BotRange = 18,
	},
}

-- ============================================================================
-- COINS
-- Real players earn coins during a round. Coins are spent in the
-- cosmetic shop (Config.Shop). Bots never earn or keep coins.
-- Each player's coin total is saved with DataStoreService. If saving is not
-- available (for example in Studio with API access off), the game still runs
-- and coins last for the session only.
-- ============================================================================
Config.Coins = {
	-- Match pay is kept small so coins matter next to the rare shop shelf
	-- (500 / 1000 / 2000). A good round pays roughly 12-20 coins.
	Elimination = 2, -- coins when your hit causes a ring-out (within KillCreditWindow)
	RoundWin = 10, -- bonus coins for winning the round (last one standing)
	OrbPickup = 1, -- coins for each Power Orb you grab (Premium owners get 2: +25% never rounds back to 1)
	SaveMinInterval = 6, -- seconds between round-end saves, so DataStore is not spammed
	DataStoreName = "KnockoutBR_Coins_v1", -- DataStore name (change it to start from zero)
}

-- ============================================================================
-- DAILY RETENTION (server UTC calendar days, saved inside KnockoutBR_Coins_v1)
-- ============================================================================
Config.Daily = {
	-- 7-day login streak bonuses in coins. Missing a day or finishing day 7
	-- resets back to day 1. Paid once per UTC day on join (never twice).
	StreakRewards = { 25, 50, 75, 100, 125, 150, 200 },
	-- Daily First Win Bonus: extra coins paid once per UTC day on your first win.
	FirstWinBonus = 50,
}

-- ============================================================================
-- QUESTS
-- Each real player gets ActiveCount (3) daily quests per UTC day, picked from
-- Pool (seeded per player + UTC day, saved inside KnockoutBR_Coins_v1 so they
-- never reset on reconnect inside the same day and never double-pay).
-- Once all 3 daily quests for the day are done, Repeatable unlocks and can be
-- earned again and again with a smaller payout.
-- Progress is tracked strictly on the server from real gameplay events:
--   Eliminations, OrbPickups, RoundsSurvived (reach Top 6), RoundWins,
--   ShoveHits, RoundsPlayed, AbilitiesUsed, Top3Finishes.
-- ============================================================================
Config.Quests = {
	ActiveCount = 3,
	Pool = {
		{ id = "daily_kos_5",       kind = "Eliminations",   label = "SHOVE 5 OFF",     goal = 5,  reward = 45, xp = 50 },
		{ id = "daily_orbs_3",      kind = "OrbPickups",     label = "GRAB 3 ORBS",     goal = 3,  reward = 25, xp = 35 },
		{ id = "daily_survive_3",   kind = "RoundsSurvived", label = "REACH TOP 6",     goal = 3,  reward = 40, xp = 45 },
		{ id = "daily_win_1",       kind = "RoundWins",      label = "WIN 1 ROUND",     goal = 1,  reward = 40, xp = 50 },
		{ id = "daily_hits_10",     kind = "ShoveHits",      label = "LAND 10 HITS",    goal = 10, reward = 30, xp = 40 },
		{ id = "daily_play_2",      kind = "RoundsPlayed",   label = "PLAY 2 ROUNDS",   goal = 2,  reward = 25, xp = 35 },
		{ id = "daily_abilities_3", kind = "AbilitiesUsed",  label = "USE 3 ABILITIES", goal = 3,  reward = 25, xp = 35 },
		{ id = "daily_top3_1",      kind = "Top3Finishes",   label = "REACH TOP 3",     goal = 1,  reward = 35, xp = 45 },
	},
	-- Unlocks after all 3 daily quests are completed; resets to 0 on each claim.
	Repeatable = {
		id = "repeat_kos_3",
		kind = "Eliminations",
		label = "KO 3 RIVALS",
		goal = 3,
		reward = 15,
		xp = 50,
		repeatable = true,
	},
}

-- ============================================================================
-- BOTS
-- They fill empty slots, stay on safe tiles, grab orbs, and fight with a
-- human-like delay.
-- ============================================================================
Config.Bot = {
	AggroRange = 24, -- studs: a bot walks toward a rival inside this range
	AggroHeight = 8, -- studs: ignore rivals far above/below
	WalkSpeedMin = 13.5, -- bots are a little slower than players (16)
	WalkSpeedMax = 15,
	SafeZoneRatio = 0.6, -- bots wander inside this share of the safe radius
	RetreatRatio = 0.8, -- closer than this to the danger edge? run for the middle
	WanderMin = 1.5, -- seconds between picking a new safe spot
	WanderMax = 3.5,
	ThinkInterval = 0.1, -- seconds between AI ticks (0.1 = 10 ticks a second)
	ReactionMin = 0.45, -- shortest delay before a bot shoves after seeing you
	ReactionMax = 1.15, -- longest delay first time it sees you
	FirstReactionMin = 0.8, -- slower first reaction when the round starts
	FirstReactionMax = 1.8,
	ShoveCooldownMin = 2.8, -- bot shove cooldown is slightly longer than yours
	ShoveCooldownMax = 3.6,
	NameDisplayDistance = 50, -- studs you can read a bot's name from

	-- Default Roblox R15 animations (public Roblox assets). Leave "" to disable.
	AnimationIdle = "rbxassetid://507766951",
	AnimationRun = "rbxassetid://507767714",

	-- Random names. A number is sometimes added, for example "Zap 42".
	Names = {
		"Zap", "Mochi", "Turbo", "Kiwi", "Bolt", "Pixel", "Noodle", "Bubbles",
		"Rocket", "Fang", "Dizzy", "Waffle", "Comet", "Juno", "Rex", "Suki",
		"Tango", "Nova", "Pepper", "Ghost", "Duke", "Mango", "Echo", "Fizz",
		"Bandit", "Cosmo", "Lucky", "Pogo", "Sparx", "Yuzu", "Blitz", "Dumpling",
	},

	-- Random avatar colours
	SkinTones = {
		Color3.fromRGB(255, 224, 196), Color3.fromRGB(241, 194, 152),
		Color3.fromRGB(214, 160, 110), Color3.fromRGB(170, 116, 76),
		Color3.fromRGB(120, 80, 56), Color3.fromRGB(255, 205, 170),
	},
	ShirtColors = {
		Color3.fromRGB(255, 86, 86), Color3.fromRGB(255, 150, 60),
		Color3.fromRGB(255, 214, 70), Color3.fromRGB(90, 210, 120),
		Color3.fromRGB(60, 190, 235), Color3.fromRGB(90, 110, 255),
		Color3.fromRGB(180, 100, 255), Color3.fromRGB(255, 100, 190),
	},
	PantsColors = {
		Color3.fromRGB(40, 44, 70), Color3.fromRGB(70, 70, 90),
		Color3.fromRGB(30, 60, 90), Color3.fromRGB(90, 50, 80),
		Color3.fromRGB(50, 80, 60), Color3.fromRGB(120, 90, 60),
	},
}

-- ============================================================================
-- PLAYER
-- ============================================================================
Config.Player = {
	WalkSpeed = 16, -- default Roblox walk speed. Edge to edge = 14 seconds.
}

-- ============================================================================
-- PODIUM
-- ============================================================================
Config.Podium = {
	Height = 14, -- studs above the arena centre
	Size = 18, -- deck width and depth
	Color = Color3.fromRGB(255, 205, 60),
	Facing = Vector3.new(0, 0, 1), -- the winner faces this direction
}

-- ============================================================================
-- LOOK
-- ============================================================================
Config.Look = {
	Ambient = Color3.fromRGB(82, 74, 128),
	OutdoorAmbient = Color3.fromRGB(104, 94, 162),
	Brightness = 1.65,
	ClockTime = 0.35, -- deep starry night sky (no pale-blue daytime sky)
	FogColor = Color3.fromRGB(12, 6, 28),
	FogStart = 280,
	FogEnd = 1100,

	-- Cosmic sky, atmosphere and glow settings (used by Main.server.luau)
	StarCount = 4000,
	AtmosphereDensity = 0.22,
	AtmosphereOffset = 0.08,
	AtmosphereColor = Color3.fromRGB(22, 10, 48),
	AtmosphereDecay = Color3.fromRGB(4, 2, 12),
	AtmosphereHaze = 1.2,
	AtmosphereGlare = 0.1,
	BloomIntensity = 0.30,
	BloomSize = 18,
	BloomThreshold = 1.15,
	ColorContrast = 0.14,
	ColorSaturation = 0.22,
	ColorTint = Color3.fromRGB(240, 234, 255),
}

-- ============================================================================
-- SOUNDS  (played on the player's device, 2D, so they are loud and clear)
-- Every sound is a public Roblox Creator Store asset from the licensed
-- Pro Sound Effects / APMOfficial libraries. If one ever goes quiet,
-- paste a different rbxassetid:// ID here. The game still works without sound.
-- ============================================================================
Config.Sounds = {
	Shove = { id = "rbxassetid://9120710054", volume = 0.65, pitch = 1.15 }, -- fast whoosh
	Hit = { id = "rbxassetid://9113523853", volume = 1.0, pitch = 1.05 }, -- body impact
	Hurt = { id = "rbxassetid://9117969584", volume = 1.0, pitch = 0.9 }, -- beefy punch
	Fall = { id = "rbxassetid://9120703361", volume = 1.0, pitch = 0.62 }, -- long fall whoosh
	Tick = { id = "rbxassetid://9119717523", volume = 0.65, pitch = 1.15 }, -- warning / countdown tick
	Drop = { id = "rbxassetid://9117969584", volume = 0.7, pitch = 0.55 }, -- heavy ring drop thud
	Victory = { id = "rbxassetid://1836473422", volume = 0.75, pitch = 1.0 }, -- victory fanfare

	-- Power Orb and ability cues
	Orb = { id = "rbxassetid://9125646918", volume = 0.8, pitch = 1.35 }, -- sparkly pickup
	Dash = { id = "rbxassetid://9119466852", volume = 0.85, pitch = 1.25 }, -- fast pass-by whoosh
	Slam = { id = "rbxassetid://9120703361", volume = 0.95, pitch = 0.62 }, -- heavy downward whoosh
	Tornado = { id = "rbxassetid://9120703361", volume = 0.9, pitch = 0.85 }, -- long wind wall whoosh
	Magnet = { id = "rbxassetid://9125646918", volume = 0.85, pitch = 0.8 }, -- shockwave push shimmer

	-- Coin and quest cues (same public assets, higher pitch)
	Coin = { id = "rbxassetid://9125646918", volume = 0.75, pitch = 1.7 }, -- short bright coin chime
	QuestDone = { id = "rbxassetid://1836473422", volume = 0.7, pitch = 1.3 }, -- short quest complete sting
}

-- ============================================================================
-- BATTLE PASS
-- Season 1: SHOVE OFF!
--
-- Progress is one XP total per player, saved in the same DataStore record as
-- coins (see Economy.luau). Tier 1 needs XPRequired XP; each later tier needs
-- its own XPRequired MORE XP on top of the tiers before it (so the whole pass
-- is the sum of every XPRequired = 3300 XP). Claimed reward keys and the
-- equipped cosmetic per reward Type are saved too. Every claim is checked on
-- the server.
--
-- The pass ID (0 = not for sale yet). The tier skip product is in Config.Robux:
--   PremiumGamePassId  - the "Season 1 Premium Pass" GamePass (249 Robux)
-- With PremiumGamePassId = 0 nobody owns Premium and the panel shows the
-- Premium track as "SOON". With a real ID the pass checks ownership on join
-- and listens to PromptGamePassPurchaseFinished.
-- ============================================================================
Config.BattlePass = {
	SeasonId = "S1",
	SeasonName = "Season 1: Shove Off!",
	PremiumGamePassId = 2136138874, -- Season 1 Premium Pass
	PremiumPriceRobux = 249,

	-- Permanent Premium Pass perks (GamePass owners only, checked on join).
	-- Applied on the server inside the existing award functions:
	--   CoinMultiplier  - +25% coins on knockout credit, round win, orb pickup
	--                     and quest rewards (rounded with math.round).
	--   XpMultiplier    - +20% pass XP from every source.
	-- Combat is never changed (no shove force, cooldown, speed or knockback).
	-- A free player gets the base amounts exactly as before.
	PremiumPerks = {
		CoinMultiplier = 1.25,
		XpMultiplier = 1.2,
	},

	-- Pass XP for real players only (server-granted).
	-- 20 per knockout, 100 per win, 40 per finished quest: a good round is about
	-- 150-250 XP, so the full 3300 XP pass takes roughly 15-25 good rounds.
	XP = {
		Knockout = 20, -- per ring-out you get credit for
		RoundWin = 100, -- for winning the round (last one standing)
		Quest = 40, -- for each finished quest
	},

	-- Rewards are coins, titles, shove trails, dash trails or ring-out effects.
	-- Pass items are never sold in the coin shop: do not add them to
	-- Config.Shop.Items.
	-- Fixed coins paid when a claimed item is already owned (bought
	-- back when the shop sold it, or from a Robux bundle). Not linked to any price.
	DuplicateCoins = {
		trail_shove_gold = 80,
		trail_dash_emerald = 90,
		trail_shove_crimson = 100,
		ko_starburst = 110,
		title_ring_king = 120,
		ko_ice_shatter = 130,
	},
	Tiers = {
		{ Tier = 1, XPRequired = 100, Free = { { Type = "Coins", Id = "coins_25", Amount = 25, Name = "25 Coins" } }, Premium = { { Type = "ShoveTrail", Id = "trail_shove_neon_cyan", Name = "Neon Cyan Shove Blast Trail" } } },
		{ Tier = 2, XPRequired = 150, Free = { { Type = "Title", Id = "title_rookie", Name = "Rookie" } }, Premium = { { Type = "Coins", Id = "coins_100", Amount = 100, Name = "100 Coins" }, { Type = "DashTrail", Id = "trail_dash_electric_spark", Name = "Electric Spark Dash Trail" } } },
		{ Tier = 3, XPRequired = 200, Free = { { Type = "Coins", Id = "coins_30", Amount = 30, Name = "30 Coins" } }, Premium = { { Type = "RingOutEffect", Id = "ko_confetti_pop", Name = "Confetti Pop" } } },
		{ Tier = 4, XPRequired = 250, Free = { { Type = "Coins", Id = "coins_40", Amount = 40, Name = "40 Coins" } }, Premium = { { Type = "Coins", Id = "coins_150", Amount = 150, Name = "150 Coins" }, { Type = "RingOutEffect", Id = "ko_ice_shatter", Name = "Ice Shatter Ring-Out" } } },
		{ Tier = 5, XPRequired = 300, Free = { { Type = "Coins", Id = "coins_50", Amount = 50, Name = "50 Coins" } }, Premium = { { Type = "RingOutEffect", Id = "ko_lightning_strike", Name = "Lightning Strike" } } },
		{ Tier = 6, XPRequired = 350, Free = { { Type = "Coins", Id = "coins_50", Amount = 50, Name = "50 Coins" } }, Premium = { { Type = "DashTrail", Id = "trail_dash_emerald", Name = "Emerald Dash Trail" } } },
		{ Tier = 7, XPRequired = 400, Free = { { Type = "Coins", Id = "coins_50", Amount = 50, Name = "50 Coins" } }, Premium = { { Type = "Coins", Id = "coins_200", Amount = 200, Name = "200 Coins" }, { Type = "Title", Id = "title_unstoppable", Name = "Unstoppable" } } },
		{ Tier = 8, XPRequired = 450, Free = { { Type = "Coins", Id = "coins_60", Amount = 60, Name = "60 Coins" } }, Premium = { { Type = "ShoveTrail", Id = "trail_shove_crimson", Name = "Crimson Blast Trail" } } },
		{ Tier = 9, XPRequired = 500, Free = { { Type = "Coins", Id = "coins_75", Amount = 75, Name = "75 Coins" } }, Premium = { { Type = "RingOutEffect", Id = "ko_starburst", Name = "Starburst Ring-Out" } } },
		{ Tier = 10, XPRequired = 600, Free = { { Type = "ShoveTrail", Id = "trail_shove_gold", Name = "Gold Burst Trail" } }, Premium = { { Type = "Title", Id = "title_ring_king", Name = "Ring King" }, { Type = "RingOutEffect", Id = "ko_black_hole", Name = "Black Hole Ring-Out" } } },
	},
}

-- ============================================================================
-- COSMETIC SHOP (spend earned coins on titles, trails and ring-out effects)
-- Battle Pass rewards are earned in the pass only and must never be listed here.
-- Uses the same cosmetic Type names as Config.BattlePass, saved in Economy's
-- DataStore record (shopOwned + passEquipped). Server checks every purchase.
-- ============================================================================
Config.Shop = {
	Items = {
		{ Id = "title_brawler", Type = "Title", Name = "Brawler", Price = 50 },
		-- Top shelf: rare coin-shop items (never in the Battle Pass).
		{ Id = "title_gilded_legend", Type = "Title", Name = "Gilded Legend", Price = 1500 },
		{ Id = "trail_shove_lava", Type = "ShoveTrail", Name = "Lava Shove Trail", Price = 3000, Color = Color3.fromRGB(255, 110, 30) },
		{ Id = "ko_royal_eclipse", Type = "RingOutEffect", Name = "Royal Eclipse Ring-Out", Price = 6000, Color = Color3.fromRGB(70, 90, 220) },
		{ Id = "pose_victory_legend", Type = "Pose", Name = "Legend Pose", Price = 6000 },
		{ Id = "pose_idle_hero", Type = "Pose", Name = "Hero Stance", Price = 60 },
		{ Id = "pose_victory_flex", Type = "Pose", Name = "Victory Flex", Price = 80 },
		{ Id = "pose_victory_cheer", Type = "Pose", Name = "Champion Cheer", Price = 100 },
		{ Id = "pose_victory_bow", Type = "Pose", Name = "Winner's Bow", Price = 120 },
	},
}

-- ============================================================================
-- ITEM ICONS (uploaded logos from assets/logos/, one per item Id)
-- An item listed here shows its logo in the Shop, Equip tab and Battle Pass.
-- Items without an entry keep their code-drawn tile (UI.TileColors in the HUD).
-- ============================================================================
Config.ItemIcons = {
	title_rookie = "rbxassetid://127737876861484",
	title_unstoppable = "rbxassetid://86307921885836",
	title_ring_king = "rbxassetid://76115553551147",
	trail_shove_neon_cyan = "rbxassetid://79694301178925",
	trail_shove_crimson = "rbxassetid://79304695657744",
	trail_shove_gold = "rbxassetid://89253766231266",
	trail_dash_electric_spark = "rbxassetid://98713202784502",
	trail_dash_emerald = "rbxassetid://94527235784302",
	ko_confetti_pop = "rbxassetid://93329672631955",
	ko_lightning_strike = "rbxassetid://92966364090949",
	ko_ice_shatter = "rbxassetid://71820128208170",
	ko_starburst = "rbxassetid://95513176382890",
	ko_black_hole = "rbxassetid://118747751129466",
	pose_idle_hero = "rbxassetid://78457611861516", -- image inside Decal 135086972075828
	pose_victory_flex = "rbxassetid://137985105161307", -- image inside Decal 113717908556620
	pose_victory_cheer = "rbxassetid://102328499548762", -- image inside Decal 73887704290051
	title_brawler = "rbxassetid://106075810392928", -- image inside Decal 122920354930493
	title_gilded_legend = "rbxassetid://120921859281062", -- image inside Decal 104489020199127
	trail_shove_lava = "rbxassetid://95609720487828", -- image inside Decal 105620238740269
	ko_royal_eclipse = "rbxassetid://93317385456719", -- image inside Decal 79169280263717
	pose_victory_bow = "rbxassetid://134510036335704", -- image inside Decal 115473371520101
	pose_victory_legend = "rbxassetid://97231359888224", -- image inside Decal 77125968187190
}

-- ============================================================================
-- POSES (code-built character poses, no animation assets)
-- One entry per pose Id sold in Config.Shop. The pose must look like its logo card.
--   idle / idleR15     - the stance while standing still (pads, match and lobby)
--   podium / podiumR15 - the pose played on the podium after winning a round
-- Joint angles are degrees { X, Y, Z }, keyed by joint name.
--   R15 limbs: +Z lifts a right limb outward (-Z a left one), +X swings it forward.
--   R6 limbs:  -X lifts either limb outward; +Z swings a right limb forward (-Z a left one).
--   Bending forward: R15 Waist / Neck use -X, R6 RootJoint / Neck use +X.
-- Optional podium extras:
--   Motion / MotionR15 - extra degrees added as a steady wave (arms pumping)
--   Trophy = true      - a gold cup in the right hand
--   Sparkle            - colours of the particles around the winner
-- Cape = true hangs a gold cape behind the shoulders the whole time the pose is equipped.
-- ============================================================================
Config.Poses = {
	-- Hands on hips, chest out, feet apart.
	pose_idle_hero = {
		Sparkle = { Color3.fromRGB(70, 220, 255) },
		idle = {
			["Right Shoulder"] = { -38, 0, 0 },
			["Left Shoulder"] = { -38, 0, 0 },
			["Right Hip"] = { -12, 0, 0 },
			["Left Hip"] = { -12, 0, 0 },
			["Neck"] = { -6, 0, 0 },
		},
		podium = {
			["Right Shoulder"] = { -38, 0, 0 },
			["Left Shoulder"] = { -38, 0, 0 },
			["Right Hip"] = { -14, 0, 0 },
			["Left Hip"] = { -14, 0, 0 },
			["Neck"] = { -8, 0, 0 },
		},
		idleR15 = {
			RightShoulder = { -8, 0, 54 },
			RightElbow = { 0, 0, -108 },
			LeftShoulder = { -8, 0, -54 },
			LeftElbow = { 0, 0, 108 },
			RightHip = { 0, 0, 13 },
			LeftHip = { 0, 0, -13 },
			Waist = { 6, 0, 0 },
			Neck = { 4, 0, 0 },
		},
		podiumR15 = {
			RightShoulder = { -8, 0, 54 },
			RightElbow = { 0, 0, -108 },
			LeftShoulder = { -8, 0, -54 },
			LeftElbow = { 0, 0, 108 },
			RightHip = { 0, 0, 15 },
			LeftHip = { 0, 0, -15 },
			Waist = { 9, 0, 0 },
			Neck = { 5, 0, 0 },
		},
	},
	-- Double biceps: upper arms level, fists up beside the head.
	pose_victory_flex = {
		Sparkle = { Color3.fromRGB(255, 205, 60) },
		Motion = { ["Right Shoulder"] = { 7, 0, 0 }, ["Left Shoulder"] = { 7, 0, 0 } },
		MotionR15 = { RightElbow = { 0, 0, 10 }, LeftElbow = { 0, 0, -10 } },
		idle = {
			["Right Shoulder"] = { -24, 0, 0 },
			["Left Shoulder"] = { -24, 0, 0 },
			["Right Hip"] = { -8, 0, 0 },
			["Left Hip"] = { -8, 0, 0 },
		},
		podium = {
			["Right Shoulder"] = { 50, 0, 180 }, -- swung up past the front, so it never cuts the head
			["Left Shoulder"] = { 50, 0, -180 },
			["Right Hip"] = { -14, 0, 0 },
			["Left Hip"] = { -14, 0, 0 },
			["Neck"] = { -6, 0, 0 },
		},
		idleR15 = {
			RightShoulder = { 0, 0, 34 },
			RightElbow = { 25, 0, 0 },
			LeftShoulder = { 0, 0, -34 },
			LeftElbow = { 25, 0, 0 },
			RightHip = { 0, 0, 8 },
			LeftHip = { 0, 0, -8 },
		},
		podiumR15 = {
			RightShoulder = { 0, 0, 98 },
			RightElbow = { 0, 0, 104 },
			LeftShoulder = { 0, 0, -98 },
			LeftElbow = { 0, 0, -104 },
			RightHip = { 0, 0, 15 },
			LeftHip = { 0, 0, -15 },
			Waist = { 7, 0, 0 },
			Neck = { 4, 0, 0 },
		},
	},
	-- Both arms thrown up, trophy in the right hand, knees bent like a jump.
	pose_victory_cheer = {
		Trophy = true,
		Sparkle = { Color3.fromRGB(255, 80, 190), Color3.fromRGB(255, 210, 70), Color3.fromRGB(80, 225, 140), Color3.fromRGB(80, 170, 255) },
		Motion = { ["Right Shoulder"] = { 12, 0, 0 }, ["Left Shoulder"] = { 12, 0, 0 } },
		MotionR15 = { RightShoulder = { 0, 0, 13 }, LeftShoulder = { 0, 0, -13 } },
		idle = {
			["Right Shoulder"] = { -14, 0, 0 },
			["Left Shoulder"] = { -14, 0, 0 },
		},
		podium = {
			["Right Shoulder"] = { 18, 0, 180 },
			["Left Shoulder"] = { 18, 0, -180 },
			["Right Hip"] = { -22, 0, 0 },
			["Left Hip"] = { -22, 0, 0 },
			["Neck"] = { -14, 0, 0 },
		},
		idleR15 = {
			RightShoulder = { 0, 0, 14 },
			RightElbow = { 70, 0, 0 },
			LeftShoulder = { 0, 0, -14 },
			LeftElbow = { 70, 0, 0 },
		},
		podiumR15 = {
			RightShoulder = { 0, 0, 138 },
			RightElbow = { 0, 0, 18 },
			LeftShoulder = { 0, 0, -138 },
			LeftElbow = { 0, 0, -18 },
			RightHip = { 30, 0, 20 },
			RightKnee = { -48, 0, 0 },
			LeftHip = { 12, 0, -20 },
			LeftKnee = { -30, 0, 0 },
			Waist = { 8, 0, 0 },
			Neck = { 12, 0, 0 },
		},
	},
	-- Deep stage bow: back bent, one arm across the belly, the other swept back.
	pose_victory_bow = {
		Sparkle = { Color3.fromRGB(170, 150, 255) },
		idle = {
			["Right Shoulder"] = { 0, 0, -22 },
			["Left Shoulder"] = { 0, 0, 22 },
		},
		podium = {
			["RootJoint"] = { 52, 0, 0 },
			["Right Hip"] = { 0, 0, 52 }, -- keeps the legs upright under the bend
			["Left Hip"] = { 0, 0, -52 },
			["Neck"] = { 14, 0, 0 },
			["Right Shoulder"] = { 0, 35, 55 },
			["Left Shoulder"] = { -35, 0, 40 },
		},
		idleR15 = {
			RightShoulder = { -25, 0, 0 },
			RightElbow = { 40, 0, 0 },
			LeftShoulder = { -25, 0, 0 },
			LeftElbow = { 40, 0, 0 },
		},
		podiumR15 = {
			Waist = { -72, 0, 0 },
			Neck = { -16, 0, 0 },
			RightShoulder = { 42, 0, 0 },
			RightElbow = { 88, 0, -62 },
			LeftShoulder = { -40, 0, -48 },
			RightHip = { 8, 0, 4 },
			LeftHip = { -12, 0, -4 },
		},
	},
	-- Arms crossed high over the chest, chin up, wide power stance, gold cape.
	pose_victory_legend = {
		Cape = true,
		Sparkle = { Color3.fromRGB(255, 215, 80), Color3.fromRGB(215, 90, 255) },
		idle = {
			["Right Shoulder"] = { -16, 63, 90 },
			["Left Shoulder"] = { -4, -48, -90 },
			["Right Hip"] = { -14, 0, 0 },
			["Left Hip"] = { -14, 0, 0 },
			["Neck"] = { -10, 0, 0 },
		},
		podium = {
			["Right Shoulder"] = { -16, 63, 90 },
			["Left Shoulder"] = { -4, -48, -90 },
			["Right Hip"] = { -20, 0, 0 },
			["Left Hip"] = { -20, 0, 0 },
			["Neck"] = { -14, 0, 0 },
		},
		idleR15 = {
			RightShoulder = { 116, 67, -73 },
			RightElbow = { 80, 0, 0 },
			LeftShoulder = { 132, -72, 75 },
			LeftElbow = { 82, 0, 0 },
			RightHip = { 0, 0, 15 },
			LeftHip = { 0, 0, -15 },
			Waist = { 6, 0, 0 },
			Neck = { 10, 0, 0 },
		},
		podiumR15 = {
			RightShoulder = { 116, 67, -73 },
			RightElbow = { 80, 0, 0 },
			LeftShoulder = { 132, -72, 75 },
			LeftElbow = { 82, 0, 0 },
			RightHip = { 0, 0, 21 },
			LeftHip = { 0, 0, -21 },
			Waist = { 6, 0, 0 },
			Neck = { 14, 0, 0 },
		},
	},
}

-- ============================================================================
-- ROBUX SHOP (Bundles = one-time GamePasses, Buy Coins = Developer Products)
--
-- The three bundle GamePasses and the three coin pack Developer Products are
-- REAL (created by Kitler in the Creator Hub) and wired below.
-- With an ID of 0 the matching button says "Coming soon" and does nothing.
-- Nothing is time-limited: every bundle unlocks permanent cosmetics and a
-- one-time coin bonus, and every coin pack adds its coins for good.
--
-- Creator Hub items (see README section 13):
--   GamePasses (one-time purchase, cosmetics + one-time coin bonus):
--     BundleStarterGamePassId  = 2135975296 - "Starter Bundle"  (199 Robux, +250 coins)
--     BundleDeluxeGamePassId   = 2135991222 - "Deluxe Bundle"   (399 Robux, +600 coins)
--     BundleUltimateGamePassId = 2136300584 - "Ultimate Bundle" (799 Robux, +1500 coins)
--   Developer Products (repeatable, add coins):
--     CoinPack300ProductId  = 3757517068 - "300 Coins"   (49 Robux)
--     CoinPack800ProductId  = 3757517825 - "800 Coins"   (99 Robux)
--     CoinPack2000ProductId = 3757518785 - "2,000 Coins" (199 Robux)
--   Developer Products (repeatable, Chaos Actions): the five Action... lines below.
--     See README section 14.
--   Developer Products (repeatable, Boosts): the five Boost... lines below.
--     See README section 15.
--   Developer Products (repeatable, Gifts): the four Gift... lines below.
--     See README section 16.
--   GamePass (one-time, VIP Status): VipGamePassId below.
--     See README section 17.
-- ============================================================================
Config.Robux = {
	BundleStarterGamePassId = 2135975296,
	BundleDeluxeGamePassId = 2135991222,
	BundleUltimateGamePassId = 2136300584,
	CoinPack300ProductId = 3757517068,
	CoinPack800ProductId = 3757517825,
	CoinPack2000ProductId = 3757518785,

	-- Chaos Actions: the real Developer Product IDs from Creator Hub.
	-- While an ID is 0 its button says "Coming soon".
	ActionReviveProductId = 3757906154, -- "Revive Now" (49 Robux)
	ActionNukeShoveProductId = 3757906853, -- "Nuke Shove" (79 Robux)
	ActionMeteorShowerProductId = 3757907316, -- "Meteor Shower" (99 Robux)
	ActionMegaTornadoProductId = 3757907834, -- "Mega Tornado" (59 Robux)
	ActionCollapseRingProductId = 3757908549, -- "Collapse Outer Ring" (99 Robux)

	-- Boosts: the real Developer Product IDs from Creator Hub.
	-- While an ID is 0 its button says "Coming soon".
	BoostTierSkipProductId = 3758107788, -- "Skip 1 Tier" (49 Robux)
	BoostSkipAllTiersProductId = 3758113622, -- "Skip All Pass Tiers" (399 Robux)
	BoostStreakSaverProductId = 3758108722, -- "Streak Saver" (29 Robux)
	BoostQuestRerollProductId = 3758109257, -- "Quest Reroll" (19 Robux)
	BoostDoubleCoinsProductId = 3758109703, -- "2x Coins Server Boost" (99 Robux)

	-- Gifts: the real Developer Product IDs from Creator Hub.
	-- While an ID is 0 its button says "Coming soon".
	GiftPremiumProductId = 3758110537, -- "Gift Premium Pass" (249 Robux)
	GiftStarterProductId = 3758110812, -- "Gift Starter Bundle" (199 Robux)
	GiftDeluxeProductId = 3758111046, -- "Gift Deluxe Bundle" (399 Robux)
	GiftUltimateProductId = 3758111254, -- "Gift Ultimate Bundle" (799 Robux)

	-- VIP Status: the real GamePass ID from Creator Hub.
	-- While 0, all VIP features stay off and the buy button says "Coming soon".
	-- No coin bonus (the Premium pass already gives +25% coins).
	VipGamePassId = 2136542855, -- "VIP Status" (249 Robux)
	VipPriceRobux = 249, -- button label only; keep equal to the Creator Hub GamePass price

	-- One-time GamePass bundles. Items are cosmetic Ids from the shop and the
	-- Battle Pass; owning the bundle puts them in shopOwned so they can be
	-- equipped from the Equip tab like any other cosmetic. CoinBonus is paid ONCE
	-- per player and recorded in the player's save record. RobuxPrice is only a
	-- label for the button: keep it equal to the price set in the Creator Hub.
	Bundles = {
		{
			Id = "bundle_starter",
			Name = "Starter Bundle",
			RobuxPrice = 199,
			CoinBonus = 250,
			Items = {
				{ Type = "Pose", Id = "pose_idle_hero", Name = "Hero Stance" },
				{ Type = "ShoveTrail", Id = "trail_shove_neon_cyan", Name = "Neon Cyan Shove Blast Trail" },
				{ Type = "RingOutEffect", Id = "ko_confetti_pop", Name = "Confetti Pop" },
			},
		},
		{
			Id = "bundle_deluxe",
			Name = "Deluxe Bundle",
			RobuxPrice = 399,
			CoinBonus = 600,
			Items = {
				{ Type = "Pose", Id = "pose_victory_flex", Name = "Victory Flex" },
				{ Type = "ShoveTrail", Id = "trail_shove_gold", Name = "Gold Burst Trail" },
				{ Type = "RingOutEffect", Id = "ko_ice_shatter", Name = "Ice Shatter Ring-Out" },
			},
		},
		{
			Id = "bundle_ultimate",
			Name = "Ultimate Bundle",
			RobuxPrice = 799,
			CoinBonus = 1500,
			Items = {
				{ Type = "Pose", Id = "pose_victory_cheer", Name = "Champion Cheer" },
				{ Type = "ShoveTrail", Id = "trail_shove_crimson", Name = "Crimson Blast Trail" },
				{ Type = "RingOutEffect", Id = "ko_lightning_strike", Name = "Lightning Strike" },
				{ Type = "Title", Id = "title_unstoppable", Name = "Unstoppable" },
			},
		},
	},

	-- Repeatable Developer Products that add coins. Coins are saved with the
	-- player record before the receipt is granted, and each PurchaseId is
	-- recorded in the same save so a receipt can never pay twice.
	CoinPacks = {
		{ Id = "coins_300", Name = "300 Coins", Coins = 300, RobuxPrice = 49 },
		{ Id = "coins_800", Name = "800 Coins", Coins = 800, RobuxPrice = 99 },
		{ Id = "coins_2000", Name = "2,000 Coins", Coins = 2000, RobuxPrice = 199 },
	},

	-- Chaos Actions: repeatable Developer Products that fire one effect each.
	-- RobuxPrice is only the button label: keep it equal to the Creator Hub price.
	-- Name is what the server-wide banner says. Tuning is in Config.Actions.
	Actions = {
		{ Id = "revive", Title = "Revive Now", Name = "REVIVE", RobuxPrice = 49, Color = Color3.fromRGB(70, 215, 130), Info = "Knocked out? Jump back in with a 2 s shield." },
		{ Id = "nuke", Title = "Nuke Shove", Name = "NUKE SHOVE", RobuxPrice = 79, Color = Color3.fromRGB(255, 200, 60), Info = "One huge blast that launches every rival near you." },
		{ Id = "meteor", Title = "Meteor Shower", Name = "METEOR SHOWER", RobuxPrice = 99, Color = Color3.fromRGB(255, 110, 50), Info = "6 meteors smash holes in the floor." },
		{ Id = "tornado", Title = "Mega Tornado", Name = "MEGA TORNADO", RobuxPrice = 59, Color = Color3.fromRGB(70, 205, 190), Info = "A giant tornado sweeps the arena for 6 s." },
		{ Id = "collapse", Title = "Collapse Outer Ring", Name = "RING COLLAPSE", RobuxPrice = 99, Color = Color3.fromRGB(240, 70, 90), Info = "The outer ring starts crumbling right now." },
	},

	-- Boosts: repeatable Developer Products run by BoostService.
	-- RobuxPrice is only the button label: keep it equal to the Creator Hub price.
	Boosts = {
		{ Id = "tier", Title = "Skip 1 Pass Tier", RobuxPrice = 49, Color = Color3.fromRGB(255, 190, 50), Info = "Unlock your next Battle Pass tier right now." },
		{ Id = "alltiers", Title = "Skip All Tiers", RobuxPrice = 399, Color = Color3.fromRGB(255, 165, 35), Info = "Unlock every remaining Battle Pass tier right now." },
		{ Id = "streak", Title = "Streak Saver", RobuxPrice = 29, Color = Color3.fromRGB(255, 130, 60), Info = "Missed a day? Get your login streak back." },
		{ Id = "quests", Title = "Quest Reroll", RobuxPrice = 19, Color = Color3.fromRGB(90, 170, 255), Info = "Swap your 3 daily quests for 3 new ones." },
		{ Id = "coins2x", Title = "2x Coins Server Boost", RobuxPrice = 99, Color = Color3.fromRGB(255, 215, 70), Info = "Everyone here earns 2x coins for 15 minutes." },
	},

	-- Gifts: repeatable Developer Products run by GiftService.
	-- RobuxPrice is only the button label: keep it equal to the Creator Hub price.
	-- Kind is "premium" or "bundle" (with BundleId pointing into Config.Robux.Bundles).
	Gifts = {
		{ Id = "gift_premium", Title = "Gift Premium Pass", Name = "PREMIUM PASS", Kind = "premium", RobuxPrice = 249, Color = Color3.fromRGB(255, 200, 60), Info = "Gift the Season 1 Premium Pass to another player." },
		{ Id = "gift_starter", Title = "Gift Starter Bundle", Name = "STARTER BUNDLE", Kind = "bundle", BundleId = "bundle_starter", RobuxPrice = 199, Color = Color3.fromRGB(70, 205, 220), Info = "Gift Starter Bundle cosmetics + 250 coins." },
		{ Id = "gift_deluxe", Title = "Gift Deluxe Bundle", Name = "DELUXE BUNDLE", Kind = "bundle", BundleId = "bundle_deluxe", RobuxPrice = 399, Color = Color3.fromRGB(255, 165, 60), Info = "Gift Deluxe Bundle cosmetics + 600 coins." },
		{ Id = "gift_ultimate", Title = "Gift Ultimate Bundle", Name = "ULTIMATE BUNDLE", Kind = "bundle", BundleId = "bundle_ultimate", RobuxPrice = 799, Color = Color3.fromRGB(190, 110, 255), Info = "Gift Ultimate Bundle cosmetics + 1500 coins." },
	},
}

-- ============================================================================
-- CHAOS ACTIONS (tuning for Config.Robux.Actions, run by ActionService)
-- ============================================================================
Config.Actions = {
	StartDelay = 1.5, -- seconds into a round before a held action may fire
	HeldGap = 1.5, -- seconds between two held actions, so every banner can be read

	Revive = {
		ShieldTime = 2, -- seconds nobody can knock the revived player, counted from when
		                -- Roblox's purchase window closes (the shield is already on before that)
		MaxWindowWait = 8, -- the 2 seconds start after this long even if the window never reports closing
		Timeout = 5, -- seconds the round waits for a revive that is on its way
	},
	Nuke = {
		Radius = 40, -- studs around the buyer
		Height = 14, -- studs above/below the buyer
		Knockback = 105, -- a basic SHOVE is 68
		Upward = 46,
		StunTime = 0.6,
	},
	Meteor = {
		Count = 6,
		Duration = 4, -- seconds from the first warning to the last impact
		WarnTime = 1.2, -- seconds the warning ring shows before each impact
		HitRadius = 8, -- studs around the impact that get thrown (a tile is 12 wide)
		NearRadius = 16, -- every second meteor lands this close to a random rival
		BuyerClear = 14, -- never aimed this close to the buyer
		Height = 12,
		Knockback = 46,
		Upward = 58,
		StunTime = 0.5,
	},
	Tornado = {
		Duration = 6, -- seconds to cross the whole arena
		Sway = 26, -- studs the path bends sideways
		Radius = 11, -- studs from the eye: picked up and thrown
		PullRadius = 28, -- studs from the eye: dragged toward it
		PullSpeed = 15, -- studs/second of drag (walking is 16)
		Height = 30,
		Knockback = 74,
		Upward = 44,
		StunTime = 0.5,
		HitAgain = 1.5, -- seconds before the same player can be thrown again
	},
}

-- ============================================================================
-- BOOSTS (tuning for Config.Robux.Boosts, run by BoostService)
-- ============================================================================
Config.Boosts = {
	DoubleCoins = {
		Duration = 900, -- seconds (15 minutes); a second purchase adds this much time
		Multiplier = 2, -- on coins from knockouts, round wins, orbs and quests; never stacks
	},
}

-- ============================================================================
-- VIP STATUS (tuning for Config.Robux.VipGamePassId, run by VipService)
-- No coin bonus and no XP bonus (Premium already gives +25% coins / +20% XP).
-- ============================================================================
Config.Vip = {
	TagText = "[VIP]",
	Color = Color3.fromRGB(255, 214, 80), -- gold
	OutlineColor = Color3.fromRGB(22, 14, 4), -- thin dark outline for bright rings
	ChatColor = Color3.fromRGB(255, 220, 95),
	LoungeCenter = Vector3.new(1.5, 0, 14.3), -- elevated south-east terrace (clear of pad, single board, spawn & steps)
}

-- ============================================================================
-- LAUNCH PROMO (first 100 real players get Season 1 Premium Pass free)
-- Shared across all servers via DataStore:UpdateAsync.
-- Never touches Config.BattlePass.PremiumGamePassId or the purchase flow.
-- ============================================================================
Config.LaunchPromo = {
	Enabled = true,
	DataStoreName = "KnockoutBR_LaunchPromo_v1",
	Key = "season1_play5_first100", -- fresh 0/100 run requiring 5 completed games
	LegacyKeys = { "season1_first100" }, -- read-only prior runs: winners keep Premium & skip new spots
	Limit = 100,
	GamesRequired = 5, -- completed matches before a real player earns the free pass
	RefreshInterval = 30, -- seconds between passive counter refreshes
	BannerText = "FREE PREMIUM PASS RECEIVED! You played 5 games and claimed 1 of the first 100!",
	ChatText = "[LAUNCH GIFT] You played 5 games and claimed a FREE Season 1 Premium Pass (1 of the first 100)!",
}

-- Flat offset of the tornado's eye from the arena centre, t seconds after it
-- appeared. Server (hits) and clients (drawing) both use this one path.
function Config.Actions.tornadoOffset(path, t)
	local p = t / path.duration
	local side = Vector3.new(-path.direction.Z, 0, path.direction.X)
	return path.direction * (path.length * (2 * p - 1)) + side * (path.sway * math.sin(2 * math.pi * p))
end

-- Link each bundle, coin pack, action, boost and gift to the ID fields at the top of
-- Config.Robux, so Kitler only ever edits those ID lines.
do
	local R = Config.Robux
	R.Bundles[1].GamePassId = R.BundleStarterGamePassId
	R.Bundles[2].GamePassId = R.BundleDeluxeGamePassId
	R.Bundles[3].GamePassId = R.BundleUltimateGamePassId
	R.CoinPacks[1].ProductId = R.CoinPack300ProductId
	R.CoinPacks[2].ProductId = R.CoinPack800ProductId
	R.CoinPacks[3].ProductId = R.CoinPack2000ProductId
	R.Actions[1].ProductId = R.ActionReviveProductId
	R.Actions[2].ProductId = R.ActionNukeShoveProductId
	R.Actions[3].ProductId = R.ActionMeteorShowerProductId
	R.Actions[4].ProductId = R.ActionMegaTornadoProductId
	R.Actions[5].ProductId = R.ActionCollapseRingProductId
	R.Boosts[1].ProductId = R.BoostTierSkipProductId
	R.Boosts[2].ProductId = R.BoostSkipAllTiersProductId
	R.Boosts[3].ProductId = R.BoostStreakSaverProductId
	R.Boosts[4].ProductId = R.BoostQuestRerollProductId
	R.Boosts[5].ProductId = R.BoostDoubleCoinsProductId
	R.Gifts[1].ProductId = R.GiftPremiumProductId
	R.Gifts[2].ProductId = R.GiftStarterProductId
	R.Gifts[3].ProductId = R.GiftDeluxeProductId
	R.Gifts[4].ProductId = R.GiftUltimateProductId
end

return Config

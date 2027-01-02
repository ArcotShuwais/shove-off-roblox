--[[
	SHOVE OFF! - Abilities (ModuleScript)
	Location: ServerScriptService.KnockoutBR.Abilities

	The four Power Orb abilities. Each orb holds ONE known ability (see
	Config.Orbs.AbilityCycle). A fighter holds at most ONE ability at a time
	(fighter.ability). Picking up another orb swaps it.

	  1. DashStrike  - snappy flat dash the way you face, knock aside anyone in the path.
	  2. GroundSlam  - hop up, smash down, blast everyone nearby outward.
	  3. TornadoPush - send a wide wind wall toward the nearest rival that sweeps everyone it touches.
	  4. MagnetPull  - Shockwave Push: 360-degree AoE blast shoving every nearby rival outward.

	Every ability is ONE-TIME USE: a successful tap spends the charge
	(fighter.ability becomes nil), the HUD button disappears, and the player
	must grab another orb. Dash Strike always works, rivals or not. The other
	three are NOT used up if nobody is in range, and they aim at the nearest
	valid rival in range, not at wherever the player happens to face.

	The server runs every ability. It checks the fighter and the stun state, and
	it does every hit check. Knockback always goes through ShoveService.launch /
	push, so it behaves exactly like a basic SHOVE.

	RoundManager calls:
		Abilities.configure({ isActive = fn, onHit = fn(attacker, victim, abilityId), onImpact = fn(fighter, abilityId) })
		Abilities.reset()
		Abilities.give(fighter, abilityId) -> abilityId
		Abilities.use(fighter, fighters) -> ok, abilityId, reason
		Abilities.getCooldownLeft(fighter) -> seconds (always 0: one-time use)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("KnockoutBR"):WaitForChild("Shared"):WaitForChild("Config"))
local Arena = require(script.Parent:WaitForChild("Arena"))
local ShoveService = require(script.Parent:WaitForChild("ShoveService"))

local A = Config.Abilities
local Shove = Config.Shove
local Workspace = game:GetService("Workspace")

local Abilities = {}

local hooks = nil -- { isActive = fn, onHit = fn, onImpact = fn }

-- ============================================================================
-- Setup and bookkeeping
-- ============================================================================

function Abilities.configure(newHooks)
	hooks = newHooks
end

-- Called at the start of each round. Nothing to clear: every charge is on the
-- fighter and there are no ability cool-downs any more.
function Abilities.reset()
	-- Kept so RoundManager can call it safely.
end

-- Seconds until this fighter's held ability is ready (0 = ready now).
-- Abilities are one-time use, so the answer is always 0.
function Abilities.getCooldownLeft(_fighter)
	return 0
end

local function isRoundActive()
	return hooks ~= nil and hooks.isActive ~= nil and hooks.isActive() == true
end

local function reportHit(attacker, victim, abilityId)
	if hooks and hooks.onHit then
		hooks.onHit(attacker, victim, abilityId)
	end
end

local function reportImpact(fighter, abilityId)
	if hooks and hooks.onImpact then
		hooks.onImpact(fighter, abilityId)
	end
end

-- One shared "you got hit" step: credit, knockback, spark, HUD message.
local function hitVictim(attacker, victim, abilityId, direction, power, upward, stunTime, sparkColor)
	local now = os.clock()
	ShoveService.credit(attacker, victim, now)
	ShoveService.push(victim, direction, power, upward, stunTime)
	if victim.root and victim.root.Parent then
		ShoveService.createBlast(victim.root.Position + Vector3.new(0, 1, 0), sparkColor or Color3.fromRGB(255, 255, 255), 1.2, 6, 0.2)
	end
	reportHit(attacker, victim, abilityId)
end

-- Give a fighter the ability from the orb they just touched.
function Abilities.give(fighter, abilityId)
	fighter.ability = abilityId
	return fighter.ability
end

-- Nearest targetable rival within range, ignoring where the caster faces.
-- Returns the findTargets hit entry { fighter, distance, flat } or nil.
local function findNearest(fighters, origin, range, verticalRange, targetRadius, exclude)
	local hits = ShoveService.findTargets(fighters, origin, Vector3.new(1, 0, 0), {
		range = range,
		coneDegrees = 360, -- full circle: no facing check
		verticalRange = verticalRange,
		targetRadius = targetRadius or 0,
		maxTargets = 1,
	}, exclude)
	return hits[1]
end

-- ============================================================================
-- 1. Dash Strike
-- ============================================================================

-- Studs you can move from "offset" (measured from the arena centre) along the
-- flat unit vector "direction" before leaving a circle of "radius". Someone
-- already outside it may still move inward, but never further out.
local function distanceToEdge(offset, direction, radius)
	local flat = Vector3.new(offset.X, 0, offset.Z)
	local along = flat:Dot(direction)
	local inside = radius * math.max(radius, 0) - flat:Dot(flat)
	local root = along * along + inside
	if root < 0 then
		return math.max(-along, 0) -- misses the circle: stop at the closest point
	end
	return math.max(-along + math.sqrt(root), 0)
end

local function startDashStrike(fighter, fighters, _now)
	if ShoveService.isFallen(fighter) then
		return false, "fallen" -- never dash while knocked down or getting up
	end
	local cfg = A.DashStrike
	local root = fighter.root
	local origin = root.Position
	-- Players dash the way they face. Their own client reports it (already checked
	-- by RoundManager), because the server sees a quick turn late.
	local facing = ShoveService.flatDirection(root.CFrame.LookVector, Vector3.new(1, 0, 0))
	local direction = ShoveService.flatDirection(fighter.requestedAim or facing, facing)
	local reach = cfg.HitRadius + Shove.TargetRadius
	local hit = nil
	if fighter.isBot then
		-- Bots only dash at a rival, never into empty space.
		hit = findNearest(fighters, origin, cfg.AimRange, cfg.AimVertical, Shove.TargetRadius, fighter)
		if not hit then
			return false
		end
		direction = ShoveService.flatDirection(hit.flat, facing)
	end

	-- How far we may go before the floor's current edge. Worked out up front, so
	-- the stop does not depend on how late the server sees a player move.
	local fromCenter = origin - Config.Arena.Center
	local maxRadius = Arena.getFloorRadius() - cfg.EdgeMargin
	local warnedEdge = Arena.getWarnedRingRadius()
	if warnedEdge and Vector3.new(fromCenter.X, 0, fromCenter.Z).Magnitude < warnedEdge then
		maxRadius = math.min(maxRadius, warnedEdge - cfg.WarnedMargin) -- never onto a ring that is about to fall
	end
	local room = distanceToEdge(fromCenter, direction, maxRadius)
	local travel = math.min(cfg.Distance, room)
	if hit and hit.distance > travel + reach then
		return false -- the edge is in the way: the bot could not reach them
	end
	if travel < 1 and not findNearest(fighters, origin, cfg.HitRadius, cfg.HitHeight, Shove.TargetRadius, fighter) then
		return false, "edge" -- already at the rim facing out: nowhere safe to go, keep the charge
	end

	-- Short, flat dash: no upward lift, no self knockback, stays on its feet.
	-- Cut short by the edge? Then also stand still for a moment, so neither the
	-- dash speed nor a held run key carries the dasher over it.
	local speed = cfg.Distance / math.max(cfg.Duration, 0.05)
	local duration = math.max(travel / speed, 0.03)
	local brake = if room < cfg.Distance then cfg.EdgeBrake else 0.06
	local velocity = if travel > 0.5 then direction * speed else Vector3.zero
	if not ShoveService.launch(fighter, velocity, duration + brake, 0, true) then
		return false
	end
	fighter.abilityAim = direction
	local token = fighter.knockToken
	local push = root:FindFirstChild("LaunchVelocity")
	if push then
		-- Plane mode leaves Y physics completely free so a dash can never force
		-- the character down into or through an arena tile.
		push.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
		push.PrimaryTangentAxis = Vector3.xAxis
		push.SecondaryTangentAxis = Vector3.zAxis
		push.PlaneVelocity = Vector2.new(velocity.X, velocity.Z)
		push:SetAttribute("MaxRadius", maxRadius) -- the player's own DashGuard holds this line too
	end
	if brake > 0 then
		task.delay(duration, function()
			if push and push.Parent and fighter.knockToken == token then
				push.PlaneVelocity = Vector2.zero
			end
		end)
	end

	task.spawn(function()
		local startedAt = os.clock()
		local lastTrailPosition = origin
		local hitSet = {} -- every fighter is knocked aside only once per dash
		local side = Vector3.new(-direction.Z, 0, direction.X)

		while isRoundActive() and fighter.alive and fighter.knockToken == token do
			local currentRoot = fighter.root
			if not currentRoot or not currentRoot.Parent then
				break
			end
			if ShoveService.isFallen(fighter) then
				if push and push.Parent and fighter.knockToken == token then
					push.PlaneVelocity = Vector2.zero
					push:Destroy()
				end
				break
			end
			local position = currentRoot.Position
			-- Where the lunge should be by now (a player's own position arrives late).
			local lunged = origin + direction * math.min(speed * (os.clock() - startedAt), travel)

			-- Leave a streak along the planned lunge so replication lag never cuts
			-- the trail short before the full dash distance (stops cleanly at travel).
			local elapsed = os.clock() - startedAt
			if (lunged - lastTrailPosition).Magnitude >= 3 or (elapsed >= duration and (lunged - lastTrailPosition).Magnitude >= 0.5) then
				ShoveService.createBeam(
					lastTrailPosition + Vector3.new(0, 3, 0),
					lunged + Vector3.new(0, 3, 0),
					cfg.Color,
					3,
					0.28,
					0.3
				)
				lastTrailPosition = lunged
			end

			-- Knock aside anyone we pass.
			for _, target in fighters do
				if target ~= fighter and not hitSet[target] and ShoveService.canBeHit(target) then
					local offset = target.root.Position - position
					local flat = Vector3.new(offset.X, 0, offset.Z)
					local fromLunge = target.root.Position - lunged
					local distance = math.min(flat.Magnitude, Vector3.new(fromLunge.X, 0, fromLunge.Z).Magnitude)
					if distance <= cfg.HitRadius + Shove.TargetRadius and math.abs(offset.Y) <= cfg.HitHeight then
						hitSet[target] = true
						-- Push them out to the side of the dash line. If they are
						-- dead centre in the path, push them straight ahead instead.
						local pushDirection = direction
						local sideways = side:Dot(flat)
						if math.abs(sideways) >= 1 then
							pushDirection = side * (if sideways > 0 then 1 else -1)
						end
						hitVictim(fighter, target, "DashStrike", pushDirection, cfg.Knockback, cfg.Upward, cfg.StunTime, cfg.Color)
					end
				end
			end

			if os.clock() - startedAt >= duration + cfg.HitGrace then
				break
			end
			RunService.Heartbeat:Wait()
		end
	end)

	return true
end

-- ============================================================================
-- 2. Ground Slam
-- ============================================================================

local function startGroundSlam(fighter, fighters, _now)
	local cfg = A.GroundSlam
	local root = fighter.root
	local startPosition = root.Position

	-- Needs at least one rival inside the blast radius to spend the charge.
	local near = findNearest(fighters, root.Position, cfg.Radius, cfg.Height, Shove.TargetRadius, fighter)
	if not near then
		return false
	end

	-- Hop up. PlatformStand stays on until after the smash (not jump-cancellable).
	if not ShoveService.launch(fighter, Vector3.new(0, cfg.JumpSpeed, 0), cfg.RiseTime, cfg.FallTime + 0.25, false, true) then
		return false
	end

	task.spawn(function()
		task.wait(cfg.RiseTime)
		if not isRoundActive() or not fighter.alive then
			return
		end
		local currentRoot = fighter.root
		if not currentRoot or not currentRoot.Parent then
			return
		end

		-- Smash down. The downward push is short and gentle (gravity does the
		-- rest), so the feet never get a chance to clip through the floor.
		if not ShoveService.launch(fighter, Vector3.new(0, -cfg.SlamSpeed, 0), cfg.FallTime, 0.3, false, true) then
			return
		end
		local token = fighter.knockToken

		-- Wait until we are back at floor height (or give up after a moment).
		local deadline = os.clock() + cfg.LandTimeout
		local landed = false
		while os.clock() < deadline do
			if not isRoundActive() or not fighter.alive or fighter.knockToken ~= token then
				return -- got hit away, or the round ended
			end
			local r = fighter.root
			if not r or not r.Parent then
				return
			end
			if r.Position.Y <= startPosition.Y + 1.5 then
				landed = true
				break
			end
			task.wait(0.02)
		end
		if not landed then
			return -- the floor under us is gone
		end

		-- Shockwave! Launch everyone around the landing spot outward.
		local landRoot = fighter.root
		if not landRoot or not landRoot.Parent then
			return
		end
		local center = landRoot.Position
		local floorCenter = Vector3.new(center.X, startPosition.Y, center.Z)
		ShoveService.createRing(floorCenter + Vector3.new(0, 0.4, 0), cfg.Color, 2, cfg.Radius, 0.35, 0.8)
		ShoveService.createBlast(floorCenter + Vector3.new(0, 1.2, 0), Color3.fromRGB(255, 240, 200), 2, cfg.Radius * 0.75, 0.25)
		reportImpact(fighter, "GroundSlam")

		local fallbackDirection = ShoveService.flatDirection(landRoot.CFrame.LookVector, Vector3.new(1, 0, 0))
		for _, target in fighters do
			if target ~= fighter and ShoveService.canBeHit(target) then
				local offset = target.root.Position - center
				local flat = Vector3.new(offset.X, 0, offset.Z)
				if flat.Magnitude <= cfg.Radius + Shove.TargetRadius and math.abs(offset.Y) <= cfg.Height then
					local direction = ShoveService.flatDirection(flat, fallbackDirection)
					hitVictim(fighter, target, "GroundSlam", direction, cfg.Knockback, cfg.Upward, cfg.StunTime, cfg.Color)
				end
			end
		end
	end)

	return true
end

-- ============================================================================
-- 3. Tornado Push
-- ============================================================================

local function newWallPart(name, size, color, transparency, folder)
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CastShadow = false
	part.Massless = true
	part.Material = Enum.Material.Neon
	part.Color = color
	part.Size = size
	part.Transparency = transparency
	part.Parent = folder
	return part
end

local function startTornadoPush(fighter, fighters, _now)
	local cfg = A.TornadoPush
	local root = fighter.root
	local floorY = root.Position.Y - 3 -- roughly the floor height under the caster

	-- Aim the wall at the nearest rival in range; never fire into empty space.
	local hit = findNearest(fighters, root.Position, cfg.AimRange, cfg.AimVertical, Shove.TargetRadius, fighter)
	if not hit then
		return false
	end
	local direction = ShoveService.flatDirection(hit.flat, ShoveService.flatDirection(root.CFrame.LookVector, Vector3.new(1, 0, 0)))
	fighter.abilityAim = direction
	local startPosition = Vector3.new(root.Position.X, floorY, root.Position.Z) + direction * cfg.StartOffset

	-- Two see-through walls: a wide coloured one and a bright thin core,
	-- so the wall reads clearly on a small phone screen.
	local wallFolder = Instance.new("Folder")
	wallFolder.Name = "TornadoWall"
	wallFolder.Parent = Workspace

	local wall = newWallPart("Wall", Vector3.new(cfg.HalfWidth * 2, cfg.WallHeight, 1.0), cfg.Color, 0.45, wallFolder)
	local core = newWallPart(
		"WallCore",
		Vector3.new(cfg.HalfWidth * 2 - 3, cfg.WallHeight - 2.5, 0.5),
		Color3.fromRGB(240, 255, 250),
		0.2,
		wallFolder
	)

	-- Put the wall in its starting place right away, so it never flashes at (0, 0, 0).
	local firstMid = startPosition + Vector3.new(0, cfg.WallHeight / 2, 0)
	local firstCFrame = CFrame.lookAt(firstMid, firstMid + direction)
	wall.CFrame = firstCFrame
	core.CFrame = firstCFrame

	local hitSet = {} -- every fighter is swept only once by this wall

	task.spawn(function()
		local lastTick = os.clock()
		local traveled = 0

		while traveled < cfg.Distance and isRoundActive() do
			task.wait(0.04)
			local current = os.clock()
			local dt = math.min(current - lastTick, 0.1) -- never jump far after a lag spike
			lastTick = current
			traveled += cfg.Speed * dt

			local center = startPosition + direction * traveled
			local mid = center + Vector3.new(0, cfg.WallHeight / 2, 0)
			local wallCFrame = CFrame.lookAt(mid, mid + direction) -- wall faces the way it travels
			wall.CFrame = wallCFrame
			core.CFrame = wallCFrame

			-- Sweep: anyone inside the wall gets pushed along with it.
			for _, target in fighters do
				if target ~= fighter and not hitSet[target] and ShoveService.canBeHit(target) then
					local offset = target.root.Position - center
					local along = offset.X * direction.X + offset.Z * direction.Z
					local sideVector = Vector3.new(offset.X, 0, offset.Z) - direction * along
					if
						math.abs(along) <= cfg.Depth + 2
						and sideVector.Magnitude <= cfg.HalfWidth + 2
						and math.abs(offset.Y) <= cfg.WallHeight
					then
						hitSet[target] = true
						hitVictim(fighter, target, "TornadoPush", direction, cfg.Knockback, cfg.Upward, cfg.StunTime, cfg.Color)
					end
				end
			end
		end

		if wallFolder.Parent then
			wallFolder:Destroy()
		end
	end)

	return true
end

-- ============================================================================
-- 4. Shockwave Push (internal ID: MagnetPull)
-- ============================================================================

local function startMagnetPull(fighter, fighters, _now)
	local cfg = A.MagnetPull
	local root = fighter.root
	local origin = root.Position
	local forward = ShoveService.flatDirection(root.CFrame.LookVector, Vector3.new(1, 0, 0))

	-- Gather every targetable rival within the radial shockwave area.
	local hits = {}
	for _, target in fighters do
		if target ~= fighter and ShoveService.canBeHit(target) then
			local offset = target.root.Position - origin
			local flat = Vector3.new(offset.X, 0, offset.Z)
			if flat.Magnitude <= cfg.Radius + cfg.TargetRadius and math.abs(offset.Y) <= cfg.VerticalRange then
				table.insert(hits, { fighter = target, flat = flat })
			end
		end
	end
	if #hits == 0 then
		return false -- nothing in reach: the charge is kept
	end

	-- Readable radial AoE VFX so everyone sees the exact shockwave radius.
	local floorCenter = Vector3.new(origin.X, origin.Y - 2.6, origin.Z)
	ShoveService.createRing(floorCenter, cfg.Color, 2, cfg.Radius, 0.36, 0.9)
	ShoveService.createRing(floorCenter + Vector3.new(0, 0.25, 0), Color3.fromRGB(255, 220, 245), 1.5, cfg.Radius * 0.72, 0.26, 0.6)
	ShoveService.createBlast(origin, cfg.Color, 2, cfg.Radius * 0.85, 0.24)
	reportImpact(fighter, "MagnetPull")

	-- Shove every rival in range radially away from the caster.
	for _, entry in hits do
		local target = entry.fighter
		local targetRoot = target.root
		if targetRoot and targetRoot.Parent then
			local pushDirection = ShoveService.flatDirection(entry.flat, forward)
			ShoveService.createBeam(
				origin + Vector3.new(0, 1.5, 0),
				targetRoot.Position + Vector3.new(0, 1.5, 0),
				cfg.Color,
				1.4,
				0.22,
				0.2
			)
			hitVictim(fighter, target, "MagnetPull", pushDirection, cfg.Knockback, cfg.Upward, cfg.StunTime, cfg.Color)
		end
	end

	return true
end

-- ============================================================================
-- Use the held ability
-- ============================================================================

-- Try to use "fighter"'s held ability.
-- Returns: success (boolean), abilityId, reason ("noTarget" = nobody in range, "edge" = no safe room to dash)
function Abilities.use(fighter, fighters)
	if not ShoveService.isTargetable(fighter) then
		return false, nil
	end
	if not isRoundActive() then
		return false, nil
	end
	if ShoveService.isFallen(fighter) then
		return false, nil, "fallen" -- in the air / fallen / getting up / mid-ability
	end

	local abilityId = fighter.ability
	if not abilityId or abilityId == "Order" or type(A[abilityId]) ~= "table" then
		return false, nil
	end

	fighter.abilityAim = nil -- set by the abilities that aim one way
	local started, reason = false, nil
	if abilityId == "DashStrike" then
		started, reason = startDashStrike(fighter, fighters, os.clock())
	elseif abilityId == "GroundSlam" then
		started = startGroundSlam(fighter, fighters, os.clock())
	elseif abilityId == "TornadoPush" then
		started = startTornadoPush(fighter, fighters, os.clock())
	elseif abilityId == "MagnetPull" then
		started = startMagnetPull(fighter, fighters, os.clock())
	end

	if not started then
		return false, abilityId, reason or "noTarget" -- keep the charge
	end

	-- One-time use: the charge is spent and the button goes away until the
	-- player grabs another orb.
	fighter.ability = nil
	return true, abilityId
end

return Abilities

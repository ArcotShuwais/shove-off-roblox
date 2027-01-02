--[[
	SHOVE OFF! - ShoveService (ModuleScript)
	Location: ServerScriptService.KnockoutBR.ShoveService

	The basic SHOVE attack, plus the shared "knockback toolbox" that the
	Power Orb abilities use too, so every push in the game feels the same way.

	* The server decides what gets hit, so a modified phone or PC cannot cheat.
	* A launch applies a LinearVelocity constraint (pushed for a short
	  "holdTime", then released so the victim flies and slides).
	* While the victim is launched, Humanoid.PlatformStand is true, so they
	  cannot steer for a moment. That is what makes a hit feel heavy.
	* Cool-downs are stored per fighter on the server.

	Other scripts use:
		ShoveService.tryShove(attacker, fighters) -> ok, hitFighters
		ShoveService.launch(target, velocity, holdTime, stunTime)
		ShoveService.push(target, direction, power, upward, stunTime)
		ShoveService.findTargets(fighters, origin, forward, params, exclude)
		ShoveService.credit(attacker, target, now)
		ShoveService.cancel(fighter)
		ShoveService.isTargetable(fighter) / canBeHit(fighter) / isStunned(fighter) / flatDirection(v, fallback)
		ShoveService.createRing / createBlast / createBeam / createForwardRing
		ShoveService.reset() / getCooldownLeft(fighter)

	All numbers come from Config.Shove and Config.Abilities.
]]

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("KnockoutBR"):WaitForChild("Shared"):WaitForChild("Config"))
local Shove = Config.Shove

local ShoveService = {}

local readyAt = {} -- [fighter.id] = os.clock() time when this fighter can shove again

-- ============================================================================
-- Cooldown bookkeeping
-- ============================================================================

-- Forget every cool-down (call at the start of each round).
function ShoveService.reset()
	table.clear(readyAt)
end

-- Seconds until this fighter can shove again (0 = ready now).
function ShoveService.getCooldownLeft(fighter)
	local left = (readyAt[fighter.id] or 0) - os.clock()
	if left < 0 then
		return 0
	end
	return left
end

-- ============================================================================
-- Small shared helpers
-- ============================================================================

-- Drop the Y part of a vector and make it length 1. Uses "fallback" if the
-- vector is too short to have a direction.
function ShoveService.flatDirection(vector, fallback)
	local flat = Vector3.new(vector.X, 0, vector.Z)
	if flat.Magnitude < 0.01 then
		local flatFallback = Vector3.new(fallback.X, 0, fallback.Z)
		if flatFallback.Magnitude < 0.01 then
			return Vector3.new(1, 0, 0)
		end
		return flatFallback.Unit
	end
	return flat.Unit
end

-- Can this fighter be hit right now?
function ShoveService.isTargetable(fighter)
	if not fighter.alive then
		return false
	end
	local root = fighter.root
	local humanoid = fighter.humanoid
	if not root or not root.Parent or not humanoid or not humanoid.Parent then
		return false
	end
	return humanoid.Health > 0
end

-- Can this fighter be knocked right now? (A freshly revived player has a short shield.)
function ShoveService.canBeHit(fighter)
	return ShoveService.isTargetable(fighter) and os.clock() >= (fighter.shieldUntil or 0)
end

local FALLEN_STATES = {
	[Enum.HumanoidStateType.FallingDown] = true,
	[Enum.HumanoidStateType.GettingUp] = true,
	[Enum.HumanoidStateType.Ragdoll] = true,
	[Enum.HumanoidStateType.Physics] = true,
}

-- Is this fighter in the middle of being launched (stunned / mid-ability)?
function ShoveService.isStunned(fighter)
	local humanoid = fighter.humanoid
	return humanoid ~= nil and humanoid.PlatformStand == true
end

-- Is this fighter knocked down / fallen / getting up / tilted on the floor?
-- Checks Humanoid states AND torso tilt (handles client-to-server state lag).
function ShoveService.isFallen(fighter)
	local humanoid = fighter and fighter.humanoid
	if not humanoid or not humanoid.Parent or humanoid.Health <= 0 then
		return false
	end
	if humanoid.PlatformStand then
		return true
	end
	if FALLEN_STATES[humanoid:GetState()] then
		return true
	end
	local root = fighter.root
	if root and root.Parent and root.CFrame.UpVector.Y < 0.72 then
		return true
	end
	return false
end

-- Stand a fallen character upright immediately without granting a jump or shield.
local function standUpNow(root, humanoid)
	if not humanoid or not humanoid.Parent or humanoid.Health <= 0 then
		return
	end
	humanoid.Jump = false
	humanoid.PlatformStand = false
	if root and root.Parent then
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
			local standY = (if humanoid.HipHeight > 0 then humanoid.HipHeight else 2) + root.Size.Y / 2
			local pos = root.Position + Vector3.new(0, 0.4, 0)
			local params = RaycastParams.new()
			params.FilterType = Enum.RaycastFilterType.Exclude
			params.FilterDescendantsInstances = { humanoid.Parent }
			local floorHit = Workspace:Raycast(root.Position + Vector3.new(0, 3, 0), Vector3.new(0, -8, 0), params)
			if floorHit then
				pos = Vector3.new(pos.X, math.max(pos.Y, floorHit.Position.Y + standY + 0.05), pos.Z)
			end
			root.CFrame = CFrame.lookAt(pos, pos + flatLook.Unit)
			root.AssemblyLinearVelocity = Vector3.new(v.X, 0, v.Z)
		end
	end
	pcall(function()
		humanoid:ChangeState(Enum.HumanoidStateType.Running)
	end)
end

-- Remember who hit whom, for the ring-out credit window.
function ShoveService.credit(attacker, target, now)
	target.lastHitBy = attacker
	target.lastHitTime = now or os.clock()
end

-- ============================================================================
-- Visual effects (server parts, so every player sees them)
-- ============================================================================

local function makeEffectPart(name, position, size, color, shape)
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CastShadow = false
	part.Massless = true
	part.Material = Enum.Material.Neon
	part.Color = color
	part.Shape = shape
	part.Size = size
	part.Position = position
	part.Transparency = 0.25
	part.Parent = Workspace
	return part
end

-- Flat ring on the floor that grows outward. Used by Ground Slam.
function ShoveService.createRing(position, color, startRadius, endRadius, lifetime, thickness)
	local ring = makeEffectPart(
		"ShockRing",
		position,
		Vector3.new(thickness or 0.6, startRadius * 2, startRadius * 2),
		color,
		Enum.PartType.Cylinder
	)
	-- A Cylinder lies along X. Turn it so the flat faces are up and down.
	ring.CFrame = CFrame.new(position) * CFrame.Angles(0, 0, math.rad(90))
	ring.Transparency = 0.15

	local tweenInfo = TweenInfo.new(lifetime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(ring, tweenInfo, {
		Size = Vector3.new(0.2, endRadius * 2, endRadius * 2),
		Transparency = 1,
	}):Play()
	Debris:AddItem(ring, lifetime + 0.05)
end

-- Ball (or other shape) that pops up and grows fast. Used for hit sparks,
-- Ground Slam dust, Dash hits and so on.
function ShoveService.createBlast(position, color, startSize, endSize, lifetime, shape)
	local blast = makeEffectPart("Blast", position, Vector3.new(startSize, startSize, startSize), color, shape or Enum.PartType.Ball)
	local tweenInfo = TweenInfo.new(lifetime, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	TweenService:Create(blast, tweenInfo, {
		Size = Vector3.new(endSize, endSize, endSize),
		Transparency = 1,
	}):Play()
	Debris:AddItem(blast, lifetime + 0.05)
end

-- Straight neon streak between two points. Used for the Dash trail and the
-- Shockwave Push radial streaks.
function ShoveService.createBeam(from, to, color, thickness, lifetime, transparency)
	local delta = to - from
	local length = delta.Magnitude
	if length < 0.05 then
		return nil
	end
	local middle = (from + to) / 2
	local beam = makeEffectPart("Beam", middle, Vector3.new(thickness, thickness, length), color, Enum.PartType.Block)
	beam.CFrame = CFrame.lookAt(middle, to) -- the long Z side points at "to"
	beam.Transparency = transparency or 0.15

	local tweenInfo = TweenInfo.new(lifetime, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	TweenService:Create(beam, tweenInfo, {
		Size = Vector3.new(0.1, 0.1, length),
		Transparency = 1,
	}):Play()
	Debris:AddItem(beam, lifetime + 0.05)
	return beam
end

-- The flat ring that bursts forward from the attacker on a basic SHOVE.
function ShoveService.createForwardRing(origin, direction)
	local startPosition = origin + direction * 2.5
	local ring = makeEffectPart(
		"ShoveShockwave",
		startPosition,
		Vector3.new(1.5, Shove.ShockwaveSize, Shove.ShockwaveSize),
		Color3.fromRGB(255, 235, 150),
		Enum.PartType.Cylinder
	)
	-- A Cylinder lies along X. Turn it so the flat face points forward.
	ring.CFrame = CFrame.lookAt(startPosition, startPosition + direction) * CFrame.Angles(0, math.rad(90), 0)

	local tweenInfo = TweenInfo.new(Shove.ShockwaveLife, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(ring, tweenInfo, {
		Size = Vector3.new(0.5, Shove.ShockwaveSize * 2.1, Shove.ShockwaveSize * 2.1),
		Transparency = 1,
	}):Play()
	Debris:AddItem(ring, Shove.ShockwaveLife + 0.05)
end

-- ============================================================================
-- Knockback
-- ============================================================================

-- Hold a fighter at a fixed velocity for "holdTime" seconds, then let physics
-- take over. Humanoid.PlatformStand stays true for "stunTime" more seconds,
-- so the fighter cannot steer while flying.
-- keepStanding = true skips the limp body (Dash Strike stays on its feet).
-- blockEarlyGetUp = true prevents jump-cancel during self-ability hops (Ground Slam).
-- Returns false if the fighter cannot be launched right now.
function ShoveService.launch(target, velocity, holdTime, stunTime, keepStanding, blockEarlyGetUp)
	local root = target.root
	local humanoid = target.humanoid
	if not root or not root.Parent or not humanoid or not humanoid.Parent or humanoid.Health <= 0 then
		return false
	end

	-- Bump the token so older delayed tasks from a previous launch do nothing.
	target.knockToken = (target.knockToken or 0) + 1
	local token = target.knockToken
	if target.knockCleanup then
		target.knockCleanup()
	end

	local attachment = Instance.new("Attachment")
	attachment.Name = "LaunchAttachment"
	attachment.Parent = root

	local linearVelocity = Instance.new("LinearVelocity")
	linearVelocity.Name = "LaunchVelocity"
	linearVelocity.Attachment0 = attachment
	linearVelocity.RelativeTo = Enum.ActuatorRelativeTo.World
	linearVelocity.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
	linearVelocity.VectorVelocity = velocity
	linearVelocity.MaxForce = Shove.MaxForce
	linearVelocity.Parent = root

	-- Limp body = no steering while in the air or stunned.
	humanoid.PlatformStand = not keepStanding
	target.knockHoldUntil = if not keepStanding then os.clock() + holdTime else 0
	target.blockEarlyGetUp = blockEarlyGetUp == true

	local released = false
	local function releaseVelocity()
		if released then
			return
		end
		released = true
		if linearVelocity.Parent then
			linearVelocity:Destroy()
		end
		if attachment.Parent then
			attachment:Destroy()
		end
		if target.knockCleanup == releaseVelocity then
			target.knockCleanup = nil
		end
	end
	target.knockCleanup = releaseVelocity

	-- Phase 1: hold the launch speed for a split second (punchy start).
	task.delay(holdTime, function()
		if target.knockToken ~= token then
			return
		end
		releaseVelocity()
	end)

	-- Phase 2: give control back cleanly after the stun (skips Roblox's long getup).
	task.delay(holdTime + stunTime, function()
		if target.knockToken ~= token then
			return
		end
		target.blockEarlyGetUp = false
		standUpNow(root, humanoid)
	end)

	return true
end

-- Early jump-to-get-up while fallen. Never bypasses the initial knockback hold,
-- never grants invincibility, never clears ring-out credit, and never jumps.
function ShoveService.tryGetUp(fighter)
	if not fighter or not fighter.alive then
		return false
	end
	if not ShoveService.isFallen(fighter) then
		return false
	end
	if fighter.blockEarlyGetUp then
		return false
	end
	if os.clock() < (fighter.knockHoldUntil or 0) then
		return false -- cannot skip the initial knockback launch
	end
	fighter.knockToken = (fighter.knockToken or 0) + 1
	fighter.knockHoldUntil = 0
	fighter.blockEarlyGetUp = false
	standUpNow(fighter.root, fighter.humanoid)
	return true
end

-- Push a fighter along a flat direction. The upward part never goes negative,
-- so a push can never drive someone down into the floor.
function ShoveService.push(target, direction, power, upward, stunTime)
	local flat = ShoveService.flatDirection(direction, Vector3.new(1, 0, 0))
	local velocity = flat * power + Vector3.new(0, math.max(upward or 0, 0), 0)
	return ShoveService.launch(target, velocity, Shove.HoldTime, stunTime or Shove.StunTime)
end

-- Stop any launch that is running on this fighter and give control back.
-- Used on ring-out and when the round ends (nobody stays frozen or stunned).
function ShoveService.cancel(fighter)
	fighter.knockToken = (fighter.knockToken or 0) + 1
	if fighter.knockCleanup then
		fighter.knockCleanup()
	end
	local humanoid = fighter.humanoid
	if humanoid and humanoid.Parent and humanoid.Health > 0 then
		humanoid.PlatformStand = false
	end
end

-- ============================================================================
-- Hit detection
-- ============================================================================

-- Find fighters inside a forward cone.
--   origin  : Vector3 the cone starts from (the attacker's root position)
--   forward : flat unit vector the cone points along
--   params  : { range, coneDegrees, verticalRange, targetRadius, maxTargets }
-- Returns a list of { fighter, distance, flat } sorted nearest first.
function ShoveService.findTargets(fighters, origin, forward, params, exclude)
	params = params or {}
	local cosHalfCone = math.cos(math.rad((params.coneDegrees or Shove.ConeDegrees) / 2))
	local reach = (params.range or Shove.Range) + (params.targetRadius or 0)
	local verticalRange = params.verticalRange or Shove.VerticalRange
	local maxTargets = params.maxTargets or Shove.MaxTargets

	local hits = {}
	for _, target in fighters do
		if target ~= exclude and ShoveService.canBeHit(target) then
			local offset = target.root.Position - origin
			local flat = Vector3.new(offset.X, 0, offset.Z)
			local distance = flat.Magnitude
			if distance <= reach and math.abs(offset.Y) <= verticalRange then
				local facing = true
				if distance > 0.01 then
					facing = forward:Dot(flat.Unit) >= cosHalfCone
				end
				if facing then
					table.insert(hits, { fighter = target, distance = distance, flat = flat })
				end
			end
		end
	end

	-- Nearest targets first, up to maxTargets.
	table.sort(hits, function(a, b)
		return a.distance < b.distance
	end)
	while #hits > maxTargets do
		table.remove(hits)
	end
	return hits
end

-- ============================================================================
-- Basic SHOVE
-- ============================================================================

-- Try to shove with "attacker".
-- "fighters" is the list of every fighter in the round (players and bots).
-- Returns: success (boolean), hits (list of fighters that got launched)
function ShoveService.tryShove(attacker, fighters)
	local now = os.clock()

	if not ShoveService.isTargetable(attacker) then
		return false, {}
	end
	if ShoveService.isStunned(attacker) then
		return false, {} -- in the air / stunned: no actions yet
	end
	if (readyAt[attacker.id] or 0) > now then
		return false, {} -- still on cool-down
	end

	-- Start the cool-down. (Players use Config.Shove.Cooldown, bots use their own.)
	readyAt[attacker.id] = now + (attacker.cooldown or Shove.Cooldown)

	local origin = attacker.root.Position
	local forward = ShoveService.flatDirection(attacker.root.CFrame.LookVector, Vector3.new(1, 0, 0))
	local hits = ShoveService.findTargets(fighters, origin, forward, {}, attacker)

	-- Apply knockback and remember who hit whom (for the 5 second credit window).
	local hitFighters = {}
	for _, hit in hits do
		local target = hit.fighter
		local direction = ShoveService.flatDirection(hit.flat, forward)
		ShoveService.credit(attacker, target, now)
		ShoveService.push(target, direction, Shove.Knockback, Shove.Upward, Shove.StunTime)
		if target.root and target.root.Parent then
			ShoveService.createBlast(target.root.Position + Vector3.new(0, 1, 0), Color3.fromRGB(255, 255, 255), 1, 6, 0.18)
		end
		table.insert(hitFighters, target)
	end

	-- The blast itself is always visible, even when it misses.
	ShoveService.createForwardRing(origin, forward)

	return true, hitFighters
end

return ShoveService

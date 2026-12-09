-- PlatformerController: 2.5D movement and input for the local player.
-- The client simulates its own character, so all movement feel lives here:
-- double jump, wall jump/slide, coyote time, jump buffering, variable jump height,
-- ice, bounce pads, one-way clouds, teleporters, hazard deaths, being carried / thrown.
-- (What the player SEES is drawn by Renderer2D.)
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Tags = Config.Tags
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local ActionRemote = Remotes:WaitForChild("Action")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

-- The default control module is optional: when present we read its move vector
-- (covers the mobile thumbstick), otherwise we read input ourselves.
local controls
local controlsChecked = false
task.spawn(function()
	local module = player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule", 5)
	if module then
		local ok, result = pcall(function()
			return require(module):GetControls()
		end)
		if ok then
			controls = result
		end
	end
	controlsChecked = true
end)

-- Fallback touch buttons (only when there is no default thumbstick)
local touchX, touchDown = 0, false
local function buildTouchButtons()
	local gui = Instance.new("ScreenGui")
	gui.Name = "GooberTouchMove"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 10
	gui.Parent = player:WaitForChild("PlayerGui")
	local function makeButton(text, pos, onDown, onUp)
		local b = Instance.new("TextButton")
		b.Text = text
		b.TextSize = 32
		b.Font = Enum.Font.GothamBlack
		b.TextColor3 = Color3.new(1, 1, 1)
		b.BackgroundColor3 = Color3.fromRGB(255, 160, 60)
		b.Size = UDim2.fromOffset(80, 80)
		b.Position = pos
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0.5, 0)
		c.Parent = b
		local s = Instance.new("UIStroke")
		s.Thickness = 4
		s.Color = Color3.fromRGB(28, 20, 40)
		s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		s.Parent = b
		b.Parent = gui
		b.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
				onDown()
			end
		end)
		b.InputEnded:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
				onUp()
			end
		end)
	end
	makeButton("<", UDim2.new(0, 90, 1, -120), function() touchX = -1 end, function() if touchX < 0 then touchX = 0 end end)
	makeButton(">", UDim2.new(0, 180, 1, -120), function() touchX = 1 end, function() if touchX > 0 then touchX = 0 end end)
	makeButton("v", UDim2.new(0, 135, 1, -205), function() touchDown = true end, function() touchDown = false end)
end
task.spawn(function()
	while not controlsChecked do
		task.wait(0.2)
	end
	if UserInputService.TouchEnabled and not controls then
		buildTouchButtons()
	end
end)

------------------------------------------------------------------------
-- State
------------------------------------------------------------------------
local character, humanoid, root
local jumpsUsed = 0
local lastGroundedTime = -math.huge
local jumpBufferedAt = -math.huge
local jumpHeld = false
local canCutJump = false
local lockUntil = 0
local lockVx = 0
local iceVx = 0
local lastBounce = 0
local lastTeleport = 0
local cloudDropUntil = 0
local lastCasJump = -math.huge
local lastJumpRequest = -math.huge
local ignoreCarryUntil = 0
local lastPunchSent = 0

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

local hazardParams = OverlapParams.new()
hazardParams.FilterType = Enum.RaycastFilterType.Include

local function rebuildHazards()
	local list = {}
	for _, tag in Config.HazardTags do
		for _, p in CollectionService:GetTagged(tag) do
			if p:IsA("BasePart") then
				table.insert(list, p)
			end
		end
	end
	hazardParams.FilterDescendantsInstances = list
end
for _, tag in Config.HazardTags do
	CollectionService:GetInstanceAddedSignal(tag):Connect(rebuildHazards)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(rebuildHazards)
end
rebuildHazards()

local function setupCharacter(char)
	character = char
	humanoid = char:WaitForChild("Humanoid")
	root = char:WaitForChild("HumanoidRootPart")
	rayParams.FilterDescendantsInstances = { char }

	humanoid.UseJumpPower = true
	humanoid.JumpPower = 0
	humanoid.WalkSpeed = Config.WALK_SPEED
	humanoid.AutoJumpEnabled = false
	for _, st in {
		Enum.HumanoidStateType.Climbing,
		Enum.HumanoidStateType.Swimming,
		Enum.HumanoidStateType.FallingDown,
		Enum.HumanoidStateType.Ragdoll,
		Enum.HumanoidStateType.Seated,
	} do
		humanoid:SetStateEnabled(st, false)
	end

	jumpsUsed = 0
	lockUntil = 0
	iceVx = 0
	jumpBufferedAt = -math.huge
end

player.CharacterAdded:Connect(setupCharacter)
if player.Character then
	task.spawn(setupCharacter, player.Character)
end

------------------------------------------------------------------------
-- Helpers
------------------------------------------------------------------------
local function alive()
	return character and humanoid and root and humanoid.Health > 0 and root.Parent ~= nil
end

local function feetY()
	return root.Position.Y - (root.Size.Y / 2 + humanoid.HipHeight)
end

local function floorPart()
	local len = root.Size.Y / 2 + humanoid.HipHeight + 0.8
	for _, dx in { 0, -0.8, 0.8 } do
		local hit = workspace:Raycast(root.Position + Vector3.new(dx, 0, 0), Vector3.new(0, -len, 0), rayParams)
		if hit and hit.Instance.CanCollide then
			return hit.Instance
		end
	end
	return nil
end

local function isGrounded()
	return humanoid.FloorMaterial ~= Enum.Material.Air
end

-- -1 = wall on the left, 1 = wall on the right, 0 = none
local function wallDir()
	local reach = root.Size.X / 2 + Config.WALL_CHECK_DIST
	for _, d in { -1, 1 } do
		for _, yOff in { 0.6, -1.4 } do
			local hit = workspace:Raycast(root.Position + Vector3.new(0, yOff, 0), Vector3.new(d * reach, 0, 0), rayParams)
			if hit then
				local part = hit.Instance
				if part.CanCollide and not part:HasTag(Tags.Cloud) and not part:HasTag(Tags.Crate)
					and not (part.Parent and part.Parent:FindFirstChildOfClass("Humanoid")) then
					return d
				end
			end
		end
	end
	return 0
end

local function rawMove()
	local mv = Vector3.zero
	if controls then
		local ok, v = pcall(function()
			return controls:GetMoveVector()
		end)
		if ok and v then
			mv = v
		end
	end
	local x = mv.X
	local down = mv.Z > 0.5 or touchDown
	if math.abs(x) < 0.05 then
		-- keyboard (works without the control module)
		if UserInputService:GetFocusedTextBox() == nil then
			if UserInputService:IsKeyDown(Enum.KeyCode.Left) or UserInputService:IsKeyDown(Enum.KeyCode.A) then
				x -= 1
			end
			if UserInputService:IsKeyDown(Enum.KeyCode.Right) or UserInputService:IsKeyDown(Enum.KeyCode.D) then
				x += 1
			end
			down = down or UserInputService:IsKeyDown(Enum.KeyCode.S) or UserInputService:IsKeyDown(Enum.KeyCode.Down)
		end
		-- gamepad stick / d-pad
		if math.abs(x) < 0.05 and UserInputService.GamepadEnabled then
			for _, input in UserInputService:GetGamepadState(Enum.UserInputType.Gamepad1) do
				if input.KeyCode == Enum.KeyCode.Thumbstick1 then
					if math.abs(input.Position.X) > 0.25 then
						x = input.Position.X
					end
					down = down or input.Position.Y < -0.6
				elseif input.KeyCode == Enum.KeyCode.DPadLeft and input.UserInputState == Enum.UserInputState.Begin then
					x = -1
				elseif input.KeyCode == Enum.KeyCode.DPadRight and input.UserInputState == Enum.UserInputState.Begin then
					x = 1
				elseif input.KeyCode == Enum.KeyCode.DPadDown and input.UserInputState == Enum.UserInputState.Begin then
					down = true
				end
			end
		end
		if math.abs(x) < 0.05 then
			x = touchX
		end
	end
	return math.clamp(x, -1, 1), down
end

-- the loose crate right in front of us in direction d (1 or -1), if any
local function crateAhead(d)
	local reach = root.Size.X / 2 + 0.8
	for _, yOff in { 0.4, -1.2 } do
		local hit = workspace:Raycast(root.Position + Vector3.new(0, yOff, 0), Vector3.new(d * reach, 0, 0), rayParams)
		if hit and hit.Instance:HasTag(Tags.Crate) and hit.Instance.CanCollide and not hit.Instance.Anchored then
			return hit.Instance
		end
	end
	return nil
end
local lastPushSent = 0

-- Drive horizontal speed through the Humanoid so it stays in charge of the
-- character state, but with whatever speed we want (ice, knockback, throws).
local function driveX(vx)
	if math.abs(vx) < 0.5 then
		humanoid.WalkSpeed = Config.WALK_SPEED
		humanoid:Move(Vector3.zero, false)
	else
		humanoid.WalkSpeed = math.abs(vx)
		humanoid:Move(Vector3.new(math.sign(vx), 0, 0), false)
	end
end

local function setVelocity(v)
	root.AssemblyLinearVelocity = v
end

local function doJump(vy)
	local v = root.AssemblyLinearVelocity
	humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
	setVelocity(Vector3.new(v.X, vy, 0))
end

local function carrierRoot()
	local id = player:GetAttribute("CarriedBy")
	if not id or os.clock() < ignoreCarryUntil then
		return nil
	end
	local carrier = Players:GetPlayerByUserId(id)
	local c = carrier and carrier.Character
	return c and c:FindFirstChild("HumanoidRootPart")
end

------------------------------------------------------------------------
-- Jumping
------------------------------------------------------------------------
local function tryConsumeJump(t, grounded)
	if t - jumpBufferedAt > Config.JUMP_BUFFER then
		return
	end

	if grounded or (t - lastGroundedTime <= Config.COYOTE_TIME and jumpsUsed == 0) then
		doJump(Config.JUMP_VELOCITY)
		jumpsUsed = 1
		lastGroundedTime = -math.huge
		jumpBufferedAt = -math.huge
		canCutJump = jumpHeld
		return
	end

	local wd = wallDir()
	if wd ~= 0 then
		lockVx = -wd * Config.WALL_JUMP_VELOCITY.X
		lockUntil = t + Config.WALL_JUMP_LOCK
		humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
		setVelocity(Vector3.new(lockVx, Config.WALL_JUMP_VELOCITY.Y, 0))
		jumpsUsed = 1 -- wall jumps refresh the double jump
		jumpBufferedAt = -math.huge
		canCutJump = jumpHeld
		return
	end

	if jumpsUsed < Config.MAX_JUMPS then
		doJump(Config.DOUBLE_JUMP_VELOCITY)
		jumpsUsed = math.max(jumpsUsed, 1) + 1
		jumpBufferedAt = -math.huge
		canCutJump = jumpHeld
	end
end

local function pressJump()
	if not alive() then
		return
	end
	if carrierRoot() then
		ActionRemote:FireServer("Release")
		return
	end
	jumpBufferedAt = os.clock()
end

------------------------------------------------------------------------
-- Per-frame update
------------------------------------------------------------------------
local function checkHazards()
	local box = CFrame.new(root.Position + Vector3.new(0, -0.6, 0))
	local parts = workspace:GetPartBoundsInBox(box, Vector3.new(2.3, 5.2, 1.6), hazardParams)
	for _, part in parts do
		if part:HasTag(Tags.Laser) and not part:GetAttribute("Active") then
			continue
		end
		if part.Transparency >= 1 then
			continue
		end
		if part:HasTag(Tags.Water) or part:HasTag(Tags.RisingWater) then
			-- acid / water only gets you once you're really in it: your middle over the
			-- pool and your feet down past the (wavy) surface, not just brushing its edge
			local rel = part.CFrame:PointToObjectSpace(root.Position)
			local feetY = rel.Y - root.Size.Y / 2 - humanoid.HipHeight
			if math.abs(rel.X) > part.Size.X / 2 - 0.4 or feetY > part.Size.Y / 2 - 0.5 then
				continue
			end
		end
		humanoid.Health = 0
		return true
	end
	return false
end

local function updateClouds(t, down, standingOn)
	if down and standingOn and standingOn:HasTag(Tags.Cloud) then
		cloudDropUntil = t + 0.3
	end
	local feet = feetY()
	for _, cloud in CollectionService:GetTagged(Tags.Cloud) do
		if cloud:IsA("BasePart") then
			local solid
			if cloud:GetAttribute("Ramp") then
				-- a sloped one-way flight of stairs: solid once the feet are on or above its surface
				local lp = cloud.CFrame:PointToObjectSpace(Vector3.new(root.Position.X, feet, cloud.Position.Z))
				solid = t >= cloudDropUntil and lp.Y >= cloud.Size.Y / 2 - 0.6
			else
				local top = cloud.Position.Y + cloud.Size.Y / 2
				solid = t >= cloudDropUntil and feet >= top - 0.6
			end
			if cloud.CanCollide ~= solid then
				cloud.CanCollide = solid
			end
		end
	end
end

local arrivedAt -- teleporter we just came out of; ignored until we step off it

-- holding up (W / Up arrow / stick or d-pad up): walks through lobby doorways
local function upHeld()
	if UserInputService:GetFocusedTextBox() then
		return false
	end
	if UserInputService:IsKeyDown(Enum.KeyCode.W) or UserInputService:IsKeyDown(Enum.KeyCode.Up) then
		return true
	end
	if UserInputService.GamepadEnabled then
		for _, input in UserInputService:GetGamepadState(Enum.UserInputType.Gamepad1) do
			if input.KeyCode == Enum.KeyCode.Thumbstick1 and input.Position.Y > 0.6 then
				return true
			elseif input.KeyCode == Enum.KeyCode.DPadUp and input.UserInputState == Enum.UserInputState.Begin then
				return true
			end
		end
	end
	-- touch screens have no up key: doorways stay walk-in there
	return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
end

local touchPassageFn -- (set further down)
local function updateTeleporters(t)
	if arrivedAt then
		local d = arrivedAt.Position - root.Position
		if Vector3.new(d.X, d.Y, 0).Magnitude > 4 then
			arrivedAt = nil
		end
	end
	if t - lastTeleport < Config.TELEPORT_COOLDOWN then
		return
	end
	for _, tp in CollectionService:GetTagged(Tags.Teleporter) do
		if tp:IsA("BasePart") and tp ~= arrivedAt and not tp:GetAttribute("Passage") then -- (doorways: see tryPassage)
			local d = tp.Position - root.Position
			if Vector3.new(d.X, d.Y, 0).Magnitude < 2.8 then
				local pair = tp:GetAttribute("Pair")
				for _, other in CollectionService:GetTagged(Tags.Teleporter) do
					if other ~= tp and other:GetAttribute("Pair") == pair then
						lastTeleport = t
						arrivedAt = other
						local v = root.AssemblyLinearVelocity
						character:PivotTo(CFrame.new(other.Position.X, other.Position.Y + 1, Config.LANE_Z) * root.CFrame.Rotation)
						setVelocity(Vector3.new(v.X, math.max(v.Y, 0), 0))
						return
					end
				end
			end
		end
	end
end

local function step(dt)
	if not alive() then
		return
	end
	local t = os.clock()

	-- keep on the lane (the PlaneConstraint does most of the work)
	local pos = root.Position
	if math.abs(pos.Z - Config.LANE_Z) > 0.3 then
		root.CFrame += Vector3.new(0, 0, Config.LANE_Z - pos.Z)
	end
	local v = root.AssemblyLinearVelocity

	-- being carried: ride on the carrier's head
	local cr = carrierRoot()
	if cr then
		driveX(0)
		root.CFrame = CFrame.new(cr.Position + Vector3.new(0, 5.2, 0)) * root.CFrame.Rotation
		setVelocity(cr.AssemblyLinearVelocity)
		jumpsUsed = 1
		return
	end

	if player:GetAttribute("Frozen") then
		driveX(0)
		return
	end
	-- going in through a lobby door: walk to the middle of the doorway by yourself
	local doorX = player:GetAttribute("DoorEnter") and player:GetAttribute("DoorX")
	if doorX then
		local dx = doorX - pos.X
		driveX(math.abs(dx) > 0.25 and math.sign(dx) * math.min(Config.WALK_SPEED * 0.3, math.abs(dx) * 6) or 0)
		return
	end

	if checkHazards() then
		return
	end
	-- fell out of the level
	if pos.Y < -30 then
		humanoid.Health = 0
		return
	end

	local inputX, down = rawMove()
	local grounded = isGrounded()
	local standingOn = floorPart()

	if grounded then
		lastGroundedTime = t
		if v.Y <= 1 then
			jumpsUsed = 0
		end
	end

	updateClouds(t, down, standingOn)
	updateTeleporters(t)
	if touchPassageFn then
		touchPassageFn()
	end

	-- bounce pads
	if standingOn and standingOn:HasTag(Tags.Bounce) and v.Y <= 2 and t - lastBounce > 0.2 then
		lastBounce = t
		humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
		v = Vector3.new(v.X, standingOn:GetAttribute("Power") or Config.BOUNCE_DEFAULT, 0)
		setVelocity(v)
		jumpsUsed = 1
		canCutJump = false
		grounded = false
	end

	tryConsumeJump(t, grounded)
	v = root.AssemblyLinearVelocity

	-- variable jump height: let go early for a short hop
	if canCutJump and not jumpHeld and v.Y > 8 then
		setVelocity(Vector3.new(v.X, v.Y * Config.JUMP_CUT, 0))
		canCutJump = false
	elseif v.Y <= 0 then
		canCutJump = false
	end
	v = root.AssemblyLinearVelocity

	-- wall slide
	if not grounded and v.Y < -Config.WALL_SLIDE_SPEED and inputX ~= 0 and wallDir() == math.sign(inputX) then
		setVelocity(Vector3.new(v.X, -Config.WALL_SLIDE_SPEED, 0))
	end

	-- terminal velocity
	v = root.AssemblyLinearVelocity
	if v.Y < -Config.MAX_FALL_SPEED then
		setVelocity(Vector3.new(v.X, -Config.MAX_FALL_SPEED, 0))
	end

	-- horizontal control
	local onIce = grounded and standingOn and standingOn:HasTag(Tags.Ice)
	if t < lockUntil then
		driveX(lockVx)
		iceVx = lockVx
	elseif onIce then
		local target = inputX * Config.WALK_SPEED
		iceVx += (target - iceVx) * math.min(1, Config.ICE_ACCEL * dt)
		driveX(iceVx)
	else
		iceVx = root.AssemblyLinearVelocity.X
		-- walking into a crate on the ground shoves it along, a bit slower than walking
		local d = math.abs(inputX) > 0.2 and math.sign(inputX) or 0
		if grounded and d ~= 0 and crateAhead(d) then
			driveX(d * math.min(math.abs(inputX) * Config.WALK_SPEED, Config.PUSH_SPEED or 12))
			game:GetService("Players").LocalPlayer:SetAttribute("PushLocal", os.clock()) -- the push pose
			if t - lastPushSent > 0.1 then
				lastPushSent = t
				ActionRemote:FireServer("Push", d)
			end
		else
			driveX(inputX * Config.WALK_SPEED)
		end
	end
end

RunService:BindToRenderStep("GooberMovement", Enum.RenderPriority.Input.Value + 1, step)

------------------------------------------------------------------------
-- Launch (thrown, punched, released) from the server
------------------------------------------------------------------------
Remotes:WaitForChild("Launch").OnClientEvent:Connect(function(velocity, lockTime)
	if not alive() then
		return
	end
	ignoreCarryUntil = os.clock() + 0.3
	humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
	setVelocity(Vector3.new(velocity.X, velocity.Y, 0))
	lockVx = velocity.X
	lockUntil = os.clock() + (lockTime or 0.3)
	jumpsUsed = 1 -- you still get your double jump after being thrown
	canCutJump = false
end)

------------------------------------------------------------------------
-- 3D camera: kept beside the player (the 2D renderer covers the view)
------------------------------------------------------------------------
RunService:BindToRenderStep("GooberCamera", Enum.RenderPriority.Camera.Value + 1, function()
	camera.CameraType = Enum.CameraType.Scriptable
	if root and root.Parent then
		local p = root.Position
		camera.CFrame = CFrame.lookAt(p + Vector3.new(0, Config.CAMERA_HEIGHT, Config.CAMERA_DISTANCE), p)
	end
end)

------------------------------------------------------------------------
-- Input
------------------------------------------------------------------------
-- standing in a lobby doorway: the doorway's teleporter (or nil)
local function passageAt()
	if not alive() then
		return nil
	end
	for _, tp in CollectionService:GetTagged(Tags.Teleporter) do
		if tp:IsA("BasePart") and tp:GetAttribute("Passage") then
			local d = tp.Position - root.Position
			if Vector3.new(d.X, d.Y, 0).Magnitude < 2.8 then
				return tp
			end
		end
	end
	return nil
end

-- E (or d-pad up) in a doorway: the server walks the goober in (DoorEnter / DoorX,
-- drawn by DoorFx) and moves it through to the other side
local function tryPassage()
	if player:GetAttribute("DoorEnter") or (player:GetAttribute("InLevel") or 0) ~= 0 then
		return
	end
	local tp = passageAt()
	if tp then
		ActionRemote:FireServer("Passage", tp)
	end
end
UserInputService.InputBegan:Connect(function(input, processed)
	if processed or UserInputService:GetFocusedTextBox() then
		return
	end
	if input.KeyCode == Enum.KeyCode.E or input.KeyCode == Enum.KeyCode.DPadUp then
		tryPassage()
	end
end)
-- touch screens have no E key: standing in a doorway walks in by itself (once,
-- until you've stepped out of a doorway again)
local passBlock = false
local function touchPassage()
	if not (UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled) then
		return
	end
	local tp = passageAt()
	if not tp then
		passBlock = false
	elseif not passBlock then
		passBlock = true
		tryPassage()
	end
end
touchPassageFn = touchPassage

local function onJumpAction(_, state, input)
	if state == Enum.UserInputState.Begin then
		lastCasJump = os.clock()
		jumpHeld = true
		pressJump()
	elseif state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
		jumpHeld = false
	end
	return Enum.ContextActionResult.Sink
end
ContextActionService:BindActionAtPriority("GooberJump", onJumpAction, false, Enum.ContextActionPriority.High.Value,
	Enum.KeyCode.Space, Enum.KeyCode.W, Enum.KeyCode.Up, Enum.KeyCode.ButtonA)

-- Touch jump button (and anything else that requests a jump)
UserInputService.JumpRequest:Connect(function()
	local t = os.clock()
	local fresh = t - lastJumpRequest > 0.2
	lastJumpRequest = t
	if fresh and t - lastCasJump > 0.25 then
		jumpHeld = false
		pressJump()
	end
end)

local function onPunch(_, state)
	if state ~= Enum.UserInputState.Begin then
		return Enum.ContextActionResult.Pass
	end
	local t = os.clock()
	if t - lastPunchSent >= Config.PUNCH_COOLDOWN then
		lastPunchSent = t
		ActionRemote:FireServer("Punch")
	end
	return Enum.ContextActionResult.Sink
end

local function onGrab(_, state)
	if state ~= Enum.UserInputState.Begin then
		return Enum.ContextActionResult.Pass
	end
	if carrierRoot() then
		ActionRemote:FireServer("Release")
	else
		ActionRemote:FireServer("Grab")
	end
	return Enum.ContextActionResult.Sink
end

local function onRespawn(_, state)
	if state == Enum.UserInputState.Begin and alive() then
		humanoid.Health = 0
	end
	return Enum.ContextActionResult.Sink
end

-- Punch / grab only exist inside levels (the lobby is a safe zone and uses E for doors)
local levelBindings = false
local function refreshBindings()
	local inLevel = (player:GetAttribute("InLevel") or 0) > 0
	if inLevel and not levelBindings then
		levelBindings = true
		ContextActionService:BindActionAtPriority("GooberPunch", onPunch, true, Enum.ContextActionPriority.High.Value,
			Enum.KeyCode.F, Enum.UserInputType.MouseButton1, Enum.KeyCode.ButtonX)
		ContextActionService:BindActionAtPriority("GooberGrab", onGrab, true, Enum.ContextActionPriority.High.Value,
			Enum.KeyCode.E, Enum.KeyCode.ButtonY)
		ContextActionService:BindAction("GooberRespawn", onRespawn, true, Enum.KeyCode.R, Enum.KeyCode.ButtonSelect)
		ContextActionService:SetTitle("GooberPunch", "Punch")
		ContextActionService:SetTitle("GooberGrab", "Grab")
		ContextActionService:SetTitle("GooberRespawn", "Reset")
		ContextActionService:SetPosition("GooberPunch", UDim2.new(1, -170, 1, -150))
		ContextActionService:SetPosition("GooberGrab", UDim2.new(1, -230, 1, -90))
		ContextActionService:SetPosition("GooberRespawn", UDim2.new(1, -110, 1, -210))
	elseif not inLevel and levelBindings then
		levelBindings = false
		ContextActionService:UnbindAction("GooberPunch")
		ContextActionService:UnbindAction("GooberGrab")
		ContextActionService:UnbindAction("GooberRespawn")
	end
end
player:GetAttributeChangedSignal("InLevel"):Connect(refreshBindings)
refreshBindings()

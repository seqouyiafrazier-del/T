local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local character = player.Character or player.CharacterAdded:Wait()
local humanoid = character:WaitForChild("Humanoid")
local root = character:WaitForChild("HumanoidRootPart")

local enabled = false
local pullStrength = 1.6
local stickiness = 3.3

----------------------------------------------------
-- SETTINGS
----------------------------------------------------

-- lower = smoother/slower turning
local rotationSmoothness = 0.08

-- keeps jump movement smoother
local airControlSmoothing = 0.16

----------------------------------------------------
-- GUI
----------------------------------------------------

local gui = Instance.new("ScreenGui")
gui.ResetOnSpawn = false
gui.Parent = game.CoreGui

local frame = Instance.new("Frame")
frame.Size = UDim2.new(0,230,0,150)
frame.Position = UDim2.new(0.05,0,0.4,0)
frame.BackgroundColor3 = Color3.fromRGB(25,25,25)
frame.Parent = gui

local status = Instance.new("TextLabel")
status.Size = UDim2.new(1,0,0,30)
status.BackgroundTransparency = 1
status.TextColor3 = Color3.new(1,1,1)
status.Text = "Sticky Head: OFF"
status.Parent = frame

local pullLabel = Instance.new("TextLabel")
pullLabel.Size = UDim2.new(1,0,0,20)
pullLabel.Position = UDim2.new(0,0,0.3,0)
pullLabel.BackgroundTransparency = 1
pullLabel.TextColor3 = Color3.new(1,1,1)
pullLabel.Text = "Pull Strength: 2.0"
pullLabel.Parent = frame

local pullButton = Instance.new("TextButton")
pullButton.Size = UDim2.new(0.8,0,0,25)
pullButton.Position = UDim2.new(0.1,0,0.45,0)
pullButton.Text = "Adjust Pull"
pullButton.Parent = frame

local stickyLabel = Instance.new("TextLabel")
stickyLabel.Size = UDim2.new(1,0,0,20)
stickyLabel.Position = UDim2.new(0,0,0.65,0)
stickyLabel.BackgroundTransparency = 1
stickyLabel.TextColor3 = Color3.new(1,1,1)
stickyLabel.Text = "Stickiness: 2.0"
stickyLabel.Parent = frame

local stickyButton = Instance.new("TextButton")
stickyButton.Size = UDim2.new(0.8,0,0,25)
stickyButton.Position = UDim2.new(0.1,0,0.8,0)
stickyButton.Text = "Adjust Stickiness"
stickyButton.Parent = frame

----------------------------------------------------
-- Slider Logic
----------------------------------------------------

pullButton.MouseButton1Click:Connect(function()
	pullStrength += 0.1
	pullStrength = math.floor(pullStrength * 10 + 0.5) / 10

	if pullStrength > 4.1 then
		pullStrength = 1.0
	end

	pullLabel.Text = "Pull Strength: "..string.format("%.1f",pullStrength)
end)

stickyButton.MouseButton1Click:Connect(function()
	stickiness += 0.1
	stickiness = math.floor(stickiness * 10 + 0.5) / 10

	if stickiness > 4.1 then
		stickiness = 1.0
	end

	stickyLabel.Text = "Stickiness: "..string.format("%.1f",stickiness)
end)

----------------------------------------------------
-- Controls
----------------------------------------------------

UserInputService.InputBegan:Connect(function(input,gpe)
	if gpe then return end

	if input.KeyCode == Enum.KeyCode.ButtonR1 then
		enabled = not enabled
		status.Text = enabled and "Sticky Head: ON" or "Sticky Head: OFF"
	end

	if input.KeyCode == Enum.KeyCode.DPadRight then
		frame.Visible = not frame.Visible
	end
end)

----------------------------------------------------
-- Closest player
----------------------------------------------------

local function closestPlayer()
	local nearest
	local dist = 35

	for _,p in pairs(Players:GetPlayers()) do
		if p ~= player and p.Character then
			local hrp = p.Character:FindFirstChild("HumanoidRootPart")
			local hum = p.Character:FindFirstChild("Humanoid")

			if hrp and hum and hum.Health > 0 then
				local d = (hrp.Position - root.Position).Magnitude

				if d < dist then
					dist = d
					nearest = p
				end
			end
		end
	end

	return nearest
end

----------------------------------------------------
-- MAIN
----------------------------------------------------

RunService.RenderStepped:Connect(function(dt)
	if not enabled then return end

	local target = closestPlayer()
	if not target or not target.Character then return end

	local head = target.Character:FindFirstChild("Head")
	if not head then return end

	if humanoid.FloorMaterial == Enum.Material.Air then

		local headPos = head.Position + Vector3.new(0,1.6,0)
		local offset = headPos - root.Position
		local dist = offset.Magnitude
		local vel = root.AssemblyLinearVelocity

		----------------------------------------------------
		-- SMOOTHER ROTATION
		----------------------------------------------------

		local flatTarget = Vector3.new(
			headPos.X,
			root.Position.Y,
			headPos.Z
		)

		local targetCF = CFrame.lookAt(root.Position, flatTarget)

		-- smooth turning instead of instant snapping
		local alpha = math.clamp(rotationSmoothness * 60 * dt, 0, 1)

		root.CFrame = root.CFrame:Lerp(targetCF, alpha)

		----------------------------------------------------
		-- SMOOTH AIR PULL
		----------------------------------------------------

		if dist > 2.5 then
			local multiplier = pullStrength * 18
			local desired = offset.Unit * multiplier

			local targetVelocity = Vector3.new(
				desired.X,
				vel.Y,
				desired.Z
			)

			root.AssemblyLinearVelocity =
				vel:Lerp(targetVelocity, airControlSmoothing)
		end

		----------------------------------------------------
		-- STICKINESS
		----------------------------------------------------

		if dist <= 3 then
			local centerDir = (headPos - root.Position)

			local horizontal = Vector3.new(
				centerDir.X,
				0,
				centerDir.Z
			)

			if horizontal.Magnitude > 0 then

				local added =
					horizontal.Unit * (stickiness * 5)

				root.AssemblyLinearVelocity =
					root.AssemblyLinearVelocity:Lerp(
						root.AssemblyLinearVelocity + added,
						0.12
					)
			end
		end

		----------------------------------------------------
		-- BOOST MODE
		----------------------------------------------------

		if dist <= 2 then
			local boostOffset = headPos - root.Position

			local boostVel = Vector3.new(
				boostOffset.X * (stickiness * 5),
				root.AssemblyLinearVelocity.Y,
				boostOffset.Z * (stickiness * 5)
			)

			root.AssemblyLinearVelocity =
				root.AssemblyLinearVelocity:Lerp(
					boostVel,
					0.18
				)
		end

		----------------------------------------------------
		-- HEAD LOCK
		----------------------------------------------------

		if dist <= 1.2 then
			local lock = headPos - root.Position

			local lockVel = Vector3.new(
				lock.X * (stickiness * 6),
				root.AssemblyLinearVelocity.Y,
				lock.Z * (stickiness * 6)
			)

			root.AssemblyLinearVelocity =
				root.AssemblyLinearVelocity:Lerp(
					lockVel,
					0.15
				)
		end
	end
end)

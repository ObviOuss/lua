--[[ 
Basic FPS Viewmodel Gun System:
- Gun sway
- Animations (idle, shoot, reload)
- Firing modes (semi, auto)
- Muzzle flash
- Raycast shooting with bullet drop
- Tracer effects
- Ammo count with GUI
- Recoil
- Fire sound
]]--

--// Services
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

--// Player
local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local character = player.Character or player.CharacterAdded:Wait()
local humanoid = character:WaitForChild("Humanoid")
local playerGui = player:WaitForChild("PlayerGui")

--// Settings
local SENSITIVITY = 0.1
local DEFAULT_FOV = 70

--// Gun Related
local Viewmodel = script.Parent:WaitForChild("SR")
local gun = Viewmodel:WaitForChild("SR16")
local animations = gun:WaitForChild("Animations")
local gunData = require(gun:WaitForChild("GunData"))
local muzzle = gun:WaitForChild("Muzzle")
local tracerTemplate = ReplicatedStorage:WaitForChild("Tracer")
local fireSound = gun:WaitForChild("FireSound")
local reloadSound = gun:WaitForChild("ReloadSound")

--// Variables
local equipped = false
local firing = false
local canFire = true
local currentAnimTracks = {}
local ammo = gunData.MagazineSize
local maxAmmo = gunData.MagazineSize
local swayX, swayY = 0, 0
local baseCFrame = camera.CFrame * CFrame.new(0, -1.2, -1.5)

--// Create AnimController
local animController = Viewmodel.AnimationController

--// Ammo GUI Setup
local ammoGui = Instance.new("ScreenGui")
ammoGui.Name = "AmmoGui"
ammoGui.ResetOnSpawn = false
ammoGui.Parent = playerGui

local ammoLabel = Instance.new("TextLabel")
ammoLabel.Size = UDim2.new(0, 150, 0, 40)
ammoLabel.Position = UDim2.new(1, -160, 1, -50)
ammoLabel.BackgroundTransparency = 0.5
ammoLabel.BackgroundColor3 = Color3.new(0, 0, 0)
ammoLabel.TextColor3 = Color3.new(1, 1, 1)
ammoLabel.TextStrokeTransparency = 0
ammoLabel.Font = Enum.Font.GothamBold
ammoLabel.TextSize = 24
ammoLabel.Text = string.format("%d / %d", ammo, maxAmmo)
ammoLabel.Parent = ammoGui

--// Update ammo GUI
local function updateAmmoGui()
	ammoLabel.Text = string.format("%d / %d", ammo, maxAmmo)
end

--// Load Animations
local function loadAnimations()
	for _, anim in pairs(animations:GetChildren()) do
		if anim:IsA("Animation") then
			currentAnimTracks[anim.Name] = animController:LoadAnimation(anim)
		end
	end
end

--// Equip Viewmodel
local function equipGun()
	Viewmodel.Parent = camera
	Viewmodel:SetPrimaryPartCFrame(baseCFrame)
	equipped = true
	loadAnimations()
	currentAnimTracks["Idle"]:Play()
	updateAmmoGui()
end

--// Gun Sway
local function applySway()
	local mouseDelta = UserInputService:GetMouseDelta()
	swayX = swayX * 0.9 + mouseDelta.X * 0.0015
	swayY = swayY * 0.9 + mouseDelta.Y * 0.0015

	local swayCFrame = CFrame.Angles(-swayY, -swayX, 0)
	Viewmodel:SetPrimaryPartCFrame(baseCFrame * swayCFrame)
end

--// Muzzle Flash
local function playMuzzleFlash()
	local flash = Instance.new("PointLight")
	flash.Color = Color3.new(1, 1, 0.8)
	flash.Range = 6
	flash.Brightness = 8
	flash.Parent = muzzle
	game.Debris:AddItem(flash, 0.05)
end

--// Tracer
local function createTracer(origin: Vector3, hitPos: Vector3)
	local tracer = tracerTemplate:Clone()
	tracer.CFrame = CFrame.new(origin, hitPos) * CFrame.new(0, 0, -((origin - hitPos).Magnitude / 2))
	tracer.Size = Vector3.new(0.1, 0.1, (origin - hitPos).Magnitude)
	tracer.Parent = workspace
	game.Debris:AddItem(tracer, 0.1)
end

--// Raycast Fire
local function fireBullet()
	local origin = muzzle.Position
	local direction = (camera.CFrame.LookVector + Vector3.new(0, -gunData.BulletDrop, 0)).Unit * gunData.Range
	local raycastParams = RaycastParams.new()
	raycastParams.FilterDescendantsInstances = {Viewmodel, character}
	raycastParams.FilterType = Enum.RaycastFilterType.Blacklist
	local result = workspace:Raycast(origin, direction, raycastParams)

	if result then
		local hitPart = result.Instance
		local hitHumanoid = hitPart and hitPart.Parent and hitPart.Parent:FindFirstChildOfClass("Humanoid")
		if not hitHumanoid and hitPart and hitPart.Parent and hitPart.Parent.Parent then
		
			hitHumanoid = hitPart.Parent.Parent:FindFirstChildOfClass("Humanoid")
		end

		if hitHumanoid and hitHumanoid.Health > 0 then
			hitHumanoid:TakeDamage(gunData.Damage)
			print("Hit humanoid for", gunData.Damage, "damage")
		end

		createTracer(origin, result.Position)
	else
		createTracer(origin, origin + direction)
	end
end

--// Firing
local function shoot()
	if not canFire or not equipped or ammo <= 0 then return end

	if gunData.FireMode == "Semi" and firing then return end

	firing = true
	canFire = false
	ammo -= 1

	currentAnimTracks["Shoot"]:Play()
	playMuzzleFlash()
	fireBullet()

	--// Play fire sound
	if fireSound then
		fireSound:Play()
	end

	updateAmmoGui()
	print("Bang!", ammo .. "/" .. maxAmmo)

	task.wait(gunData.FireRate)
	canFire = true
	if gunData.FireMode == "Auto" and UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then
		shoot()
	end
end

--// Reload
local function reload()
	if ammo >= maxAmmo then return end
	currentAnimTracks["Reload"]:Play()
	reloadSound:Play()
	print("Reloading...")
	task.wait(1.5)
	ammo = maxAmmo
	updateAmmoGui()
	print("Reloaded!", ammo .. "/" .. maxAmmo)
end

--// Input Handling
UserInputService.InputBegan:Connect(function(input, gpe)
	if gpe then return end

	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		shoot()
	elseif input.KeyCode == Enum.KeyCode.R then
		reload()
	elseif input.KeyCode == Enum.KeyCode.Q then
		gunData.FireMode = gunData.FireMode == "Auto" and "Semi" or "Auto"
		print("Fire mode:", gunData.FireMode)
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		firing = false
	end
end)

--// Render Step
RunService.RenderStepped:Connect(function()
	if equipped then
		baseCFrame = camera.CFrame * CFrame.new(0, -1.2, -1.5)
		applySway()
	end
end)

--// Initialization
equipGun()



--[[
	CameraController : caméra de supervision (vue aérienne) pour construire et gérer.
	Touche Tab : bascule entre la caméra du personnage et la vue aérienne.
	Vue aérienne : ZQSD / flèches pour se déplacer, molette pour zoomer.
]]

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Layout = require(Shared.Layout)
local Config = require(Shared.Config)
local Store = require(Shared.ClientCore.Store)

local CameraController = {}

local active = false
local focus = Vector3.new()
local zoom = 90
local connection

local function setControls(enabled)
	local player = Players.LocalPlayer
	local ok, controls = pcall(function()
		local module = require(player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule"))
		return module:GetControls()
	end)
	if ok and controls then
		if enabled then
			controls:Enable()
		else
			controls:Disable()
		end
	end
end

local function plotCenter()
	local ctx = Store.ctx
	if not ctx then
		return Vector3.new()
	end
	local o = Layout.plotOrigin(ctx.plotIndex)
	local room = Store.state and Store.state.rooms[1]
	local w, d = room and room.w or 6, room and room.d or 6
	return Vector3.new(o.X + Config.ROOM_MARGIN + w * Config.CELL / 2, 0, o.Z + Config.ROOM_MARGIN + d * Config.CELL / 2)
end

function CameraController.toggle()
	local cam = Workspace.CurrentCamera
	if not active then
		if not Store.ctx then
			return
		end
		active = true
		focus = plotCenter()
		zoom = 90
		cam.CameraType = Enum.CameraType.Scriptable
		setControls(false)
		connection = RunService.RenderStepped:Connect(function(dt)
			local move = Vector3.new()
			local function down(k)
				return UserInputService:IsKeyDown(k)
			end
			if down(Enum.KeyCode.W) or down(Enum.KeyCode.Z) or down(Enum.KeyCode.Up) then
				move += Vector3.new(0, 0, -1)
			end
			if down(Enum.KeyCode.S) or down(Enum.KeyCode.Down) then
				move += Vector3.new(0, 0, 1)
			end
			if down(Enum.KeyCode.A) or down(Enum.KeyCode.Q) or down(Enum.KeyCode.Left) then
				move += Vector3.new(-1, 0, 0)
			end
			if down(Enum.KeyCode.D) or down(Enum.KeyCode.Right) then
				move += Vector3.new(1, 0, 0)
			end
			if move.Magnitude > 0 then
				focus += move.Unit * dt * (zoom * 0.9 + 20)
			end
			local pos = focus + Vector3.new(0, zoom, zoom * 0.62)
			cam.CFrame = CFrame.lookAt(pos, focus)
		end)
	else
		active = false
		if connection then
			connection:Disconnect()
			connection = nil
		end
		cam.CameraType = Enum.CameraType.Custom
		local char = Players.LocalPlayer.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if hum then
			cam.CameraSubject = hum
		end
		setControls(true)
	end
end

function CameraController.isActive()
	return active
end

function CameraController.start()
	-- Si on change de parcelle (visite / retour) en vue aérienne, recentre la caméra
	local lastPlot
	Store.changed:connect(function(kind)
		if kind == "state" and Store.ctx then
			if active and lastPlot and lastPlot ~= Store.ctx.plotIndex then
				focus = plotCenter()
			end
			lastPlot = Store.ctx.plotIndex
		end
	end)
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		if input.KeyCode == Enum.KeyCode.Tab then
			CameraController.toggle()
		end
	end)
	UserInputService.InputChanged:Connect(function(input, processed)
		if active and not processed and input.UserInputType == Enum.UserInputType.MouseWheel then
			zoom = math.clamp(zoom - input.Position.Z * 8, 25, 260)
		end
	end)
end

return CameraController

--!strict
-- Builds the landscape around the play area from Shared/Logic/Scenery: Terrain for the ground, the
-- hills, the Sázava and the railway tunnels, and plain Parts for trees, houses, the stone railway
-- bridge, the track and a "Čerčany" sign. Built once at server start, only when the place has no
-- "Scenery" yet, so a landscape made by hand in Studio later wins. The train itself runs on each
-- client (client/Train.luau), so it costs the server nothing.
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")

local Layout = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Logic.Scenery)

local Scenery = {}

local VOXEL = 4
local CHUNK = 64 -- voxel columns per WriteVoxels call along X and Z

type Props = { [string]: any }

-- `ClassName` in props picks another part class (WedgePart); plain Part otherwise.
local function part(parent: Instance, props: Props): BasePart
	local p: BasePart = Instance.new(props.ClassName or "Part") :: any
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	for key, value in props do
		if key ~= "ClassName" then
			(p :: any)[key] = value
		end
	end
	p.Parent = parent
	return p
end

-- Decoration you can see but not bump into, pick or touch: cheaper for physics.
local function ghost(p: BasePart): BasePart
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	return p
end

local GRASS = Color3.fromRGB(110, 170, 85)

local function ground(terrain: Terrain)
	terrain:SetMaterialColor(Enum.Material.Grass, GRASS)
	-- LeafyGrass is the dark forest floor on the upper slopes (Layout.isForestFloor).
	terrain:SetMaterialColor(Enum.Material.LeafyGrass, Color3.fromRGB(62, 108, 58))
	local tile = 400
	local x = -Layout.EXTENT
	while x < Layout.EXTENT do
		local z = -Layout.EXTENT
		while z < Layout.EXTENT do
			local depth = 16
			local cf = CFrame.new(x + tile / 2, Layout.GROUND_Y - depth / 2, z + tile / 2)
			terrain:FillBlock(cf, Vector3.new(tile, depth, tile), Enum.Material.Grass)
			z += tile
		end
		x += tile
	end
end

-- Hills: one WriteVoxels call per chunk of voxel columns, each voxel filled as far as the hill
-- height reaches into it, so the slopes come out smooth.
local function hills(terrain: Terrain)
	for _, hill in Layout.HILLS do
		local reach = Layout.footprint(hill)
		local top = Layout.GROUND_Y + hill.height
		local levels = math.ceil(top / VOXEL) + 1
		local x0 = math.floor((hill.x - reach) / VOXEL) * VOXEL
		local z0 = math.floor((hill.z - reach) / VOXEL) * VOXEL
		local x1 = math.ceil((hill.x + reach) / VOXEL) * VOXEL
		local z1 = math.ceil((hill.z + reach) / VOXEL) * VOXEL
		local cx = x0
		while cx < x1 do
			local cz = z0
			while cz < z1 do
				local nx = math.min(CHUNK, (x1 - cx) / VOXEL)
				local nz = math.min(CHUNK, (z1 - cz) / VOXEL)
				local heights, forest = {}, {}
				for i = 1, nx do
					heights[i], forest[i] = {}, {}
					for k = 1, nz do
						local wx, wz = cx + (i - 0.5) * VOXEL, cz + (k - 0.5) * VOXEL
						local y = Layout.heightAt(wx, wz)
						heights[i][k] = y
						forest[i][k] = Layout.isForestFloor(wx, wz, y)
					end
				end
				local materials, occupancy = {}, {}
				local any = false
				for i = 1, nx do
					local mi, oi = {}, {}
					materials[i], occupancy[i] = mi, oi
					for j = 1, levels do
						local mj, oj = {}, {}
						mi[j], oi[j] = mj, oj
						local y0 = (j - 1) * VOXEL
						for k = 1, nz do
							local fill = math.clamp((heights[i][k] - y0) / VOXEL, 0, 1)
							mj[k] = if fill <= 0
								then Enum.Material.Air
								elseif forest[i][k] then Enum.Material.LeafyGrass
								else Enum.Material.Grass
							oj[k] = fill
							any = any or fill > 0
						end
					end
				end
				if any then
					local region = Region3.new(
						Vector3.new(cx, 0, cz),
						Vector3.new(cx + nx * VOXEL, levels * VOXEL, cz + nz * VOXEL)
					)
					terrain:WriteVoxels(region, VOXEL, materials, occupancy)
				end
				cz += CHUNK * VOXEL
			end
			cx += CHUNK * VOXEL
		end
	end
end

-- The Sázava: a wide shallow ledge and a deeper channel cut into the ground, then filled with water.
local function river(terrain: Terrain)
	local path = Layout.riverPath(16)
	local w = Layout.RIVER_WIDTH
	for i = 1, #path - 1 do
		local a = Vector3.new(path[i].x, 0, path[i].z)
		local b = Vector3.new(path[i + 1].x, 0, path[i + 1].z)
		local length = (b - a).Magnitude + 10
		local mid = (a + b) / 2
		local along = CFrame.lookAt(mid, b) * CFrame.Angles(0, math.pi / 2, 0)
		local function block(width: number, yTop: number, yBottom: number, material: Enum.Material)
			local cf = along + Vector3.new(0, (yTop + yBottom) / 2, 0)
			terrain:FillBlock(cf, Vector3.new(length, yTop - yBottom, width), material)
		end
		block(w + 20, 2, -3, Enum.Material.Air)
		block(w + 20, -3, -4.5, Enum.Material.Mud)
		block(w, -3, -Layout.RIVER_DEPTH - 2, Enum.Material.Air)
		block(w, -Layout.RIVER_DEPTH - 2, -Layout.RIVER_DEPTH - 4, Enum.Material.Ground)
		block(w + 2, -2.6, -Layout.RIVER_DEPTH - 2, Enum.Material.Water)
	end
	terrain.WaterColor = Color3.fromRGB(70, 110, 95)
	terrain.WaterTransparency = 0.6
	terrain.WaterWaveSize = 0.08
	terrain.WaterWaveSpeed = 6
end

local STONE = Color3.fromRGB(165, 150, 130)

local function portal(parent: Instance, z: number, facing: number)
	local w, h = Layout.TUNNEL_WIDTH, Layout.TUNNEL_HEIGHT
	local base = CFrame.new(Layout.RAIL_X, Layout.GROUND_Y, z)
	for _, side in { -1, 1 } do
		part(parent, {
			Name = "PortalPillar",
			Size = Vector3.new(6, h + 4, 8),
			CFrame = base * CFrame.new(side * (w / 2 + 3), (h + 4) / 2, facing * 2),
			Color = STONE,
			Material = Enum.Material.Cobblestone,
		})
	end
	part(parent, {
		Name = "PortalTop",
		Size = Vector3.new(w + 12, 8, 8),
		CFrame = base * CFrame.new(0, h + 4, facing * 2),
		Color = STONE,
		Material = Enum.Material.Cobblestone,
	})
end

local function tunnels(terrain: Terrain, parent: Instance)
	-- Carve the whole line: where a hill is lower than the tunnel this is an open cutting, where it
	-- is taller the rest of the hill stays above as the tunnel roof.
	local length = Layout.EXTENT * 2
	local cf = CFrame.new(Layout.RAIL_X, Layout.GROUND_Y + Layout.TUNNEL_HEIGHT / 2, 0)
	terrain:FillBlock(cf, Vector3.new(Layout.TUNNEL_WIDTH, Layout.TUNNEL_HEIGHT, length), Enum.Material.Air)
	for _, t in Layout.tunnels() do
		portal(parent, t.zFrom, -1)
		portal(parent, t.zTo, 1)
	end
end

-- Ballast, sleepers and two rails from one end of the land to the other, and the stone bridge.
local function railway(parent: Instance)
	local model = Instance.new("Model")
	model.Name = "Railway"
	local x, y = Layout.RAIL_X, Layout.GROUND_Y
	local length = Layout.EXTENT * 2
	local bridgeZ = Layout.riverZ(x)
	local span = Layout.RIVER_WIDTH + 30
	local deck = y + 1
	-- Ballast, with a gap where the bridge deck carries the track.
	for _, piece in { { -Layout.EXTENT, bridgeZ - span / 2 }, { bridgeZ + span / 2, Layout.EXTENT } } do
		local z0, z1 = piece[1], piece[2]
		part(model, {
			Name = "Ballast",
			Size = Vector3.new(12, 1.4, z1 - z0),
			CFrame = CFrame.new(x, y + 0.5, (z0 + z1) / 2),
			Color = Color3.fromRGB(120, 112, 105),
			Material = Enum.Material.Pebble,
		})
	end
	for _, side in { -1, 1 } do
		part(model, {
			Name = "Rail",
			Size = Vector3.new(0.5, 0.6, length),
			CFrame = CFrame.new(x + side * 2.5, deck + 0.5, 0),
			Color = Color3.fromRGB(95, 85, 80),
			Material = Enum.Material.Metal,
		})
	end
	-- Sleepers only near the play area, where players can see them up close.
	for z = -560, 900, 6 do
		if math.abs(z - bridgeZ) > span / 2 then
			ghost(part(model, {
				Name = "Sleeper",
				Size = Vector3.new(8, 0.3, 1.4),
				CFrame = CFrame.new(x, deck + 0.05, z),
				Color = Color3.fromRGB(90, 65, 45),
				Material = Enum.Material.Wood,
			}))
		end
	end
	-- The bridge: a deck on three stone arches over the river.
	part(model, {
		Name = "BridgeDeck",
		Size = Vector3.new(14, 2, span),
		CFrame = CFrame.new(x, deck - 0.8, bridgeZ),
		Color = STONE,
		Material = Enum.Material.Cobblestone,
	})
	for _, side in { -1, 1 } do
		part(model, {
			Name = "BridgeWall",
			Size = Vector3.new(1, 2.5, span),
			CFrame = CFrame.new(x + side * 6.5, deck + 1.2, bridgeZ),
			Color = STONE,
			Material = Enum.Material.Cobblestone,
		})
	end
	for i = -1, 1 do
		part(model, {
			Name = "BridgePier",
			Size = Vector3.new(14, 12, 5),
			CFrame = CFrame.new(x, deck - 7.5, bridgeZ + i * span / 3.2),
			Color = STONE,
			Material = Enum.Material.Cobblestone,
		})
	end
	model.Parent = parent
end

local WALLS = {
	Color3.fromRGB(245, 238, 220),
	Color3.fromRGB(250, 250, 245),
	Color3.fromRGB(245, 225, 170),
	Color3.fromRGB(240, 205, 190),
}
local ROOFS = {
	Color3.fromRGB(190, 85, 55),
	Color3.fromRGB(160, 70, 50),
	Color3.fromRGB(110, 95, 90),
}

local function house(parent: Instance, h: Layout.House)
	local model = Instance.new("Model")
	model.Name = "House"
	local wallH = 12
	local roofH = h.width * 0.45
	local cf = CFrame.new(h.x, Layout.heightAt(h.x, h.z), h.z) * CFrame.Angles(0, h.yaw, 0)
	part(model, {
		Name = "Walls",
		Size = Vector3.new(h.width, wallH, h.depth),
		CFrame = cf * CFrame.new(0, wallH / 2, 0),
		Color = WALLS[h.wall],
		Material = Enum.Material.Plaster,
	})
	-- Gable roof: two wedges back to back, each with its tall side at the ridge, overhanging a bit.
	for _, side in { -1, 1 } do
		ghost(part(model, {
			ClassName = "WedgePart",
			Name = "Roof",
			Size = Vector3.new(h.depth + 2, roofH, h.width / 2 + 1),
			CFrame = cf
				* CFrame.new(side * (h.width / 4 + 0.5), wallH + roofH / 2, 0)
				* CFrame.Angles(0, -side * math.pi / 2, 0),
			Color = ROOFS[h.roof],
			Material = Enum.Material.Slate,
		}))
	end
	ghost(part(model, {
		Name = "Door",
		Size = Vector3.new(4, 7, 0.4),
		CFrame = cf * CFrame.new(0, 3.5, -h.depth / 2 - 0.1),
		Color = Color3.fromRGB(110, 70, 45),
		Material = Enum.Material.Wood,
	}))
	for _, wx in { -h.width / 3, h.width / 3 } do
		ghost(part(model, {
			Name = "Window",
			Size = Vector3.new(3.5, 3.5, 0.4),
			CFrame = cf * CFrame.new(wx, 7, -h.depth / 2 - 0.1),
			Color = Color3.fromRGB(70, 95, 130),
			Material = Enum.Material.Glass,
			Reflectance = 0.2,
		}))
	end
	model.Parent = parent
end

local LEAVES = {
	spruce = Color3.fromRGB(45, 95, 60),
	leafy = Color3.fromRGB(95, 155, 70),
	willow = Color3.fromRGB(140, 175, 95),
}

local function tree(parent: Instance, t: Layout.Tree)
	local s = t.scale
	local y = Layout.heightAt(t.x, t.z) - 1
	local at = Vector3.new(t.x, y, t.z)
	local trunkH = if t.kind == "spruce" then 6 * s else 8 * s
	part(parent, {
		Name = "Trunk",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(trunkH, 2 * s, 2 * s),
		CFrame = CFrame.new(at + Vector3.new(0, trunkH / 2, 0)) * CFrame.Angles(0, 0, math.pi / 2),
		Color = Color3.fromRGB(105, 75, 50),
		Material = Enum.Material.Wood,
	})
	local leaves = LEAVES[t.kind]
	if t.kind == "spruce" then
		-- Three tiers getting smaller towards the top.
		for i, d in { 14, 10.5, 6.5 } do
			ghost(part(parent, {
				Name = "Needles",
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(7 * s, d * s, d * s),
				CFrame = CFrame.new(at + Vector3.new(0, trunkH + (i - 0.5) * 6 * s, 0))
					* CFrame.Angles(0, 0, math.pi / 2),
				Color = leaves,
				Material = Enum.Material.Grass,
			}))
		end
	else
		local size = if t.kind == "willow" then 14 else 12
		ghost(part(parent, {
			Name = "Crown",
			Shape = Enum.PartType.Ball,
			Size = Vector3.one * size * s,
			CFrame = CFrame.new(at + Vector3.new(0, trunkH + size * s * 0.3, 0)),
			Color = leaves,
			Material = Enum.Material.Grass,
		}))
		ghost(part(parent, {
			Name = "Crown",
			Shape = Enum.PartType.Ball,
			Size = Vector3.one * size * s * 0.7,
			CFrame = CFrame.new(at + Vector3.new(size * s * 0.3, trunkH + size * s * 0.55, size * s * 0.1)),
			Color = leaves:Lerp(Color3.new(1, 1, 0.8), 0.12),
			Material = Enum.Material.Grass,
		}))
	end
end

-- White Czech village sign with a black border, at the edge of the play area towards the village.
local function sign(parent: Instance)
	local post = CFrame.lookAt(Vector3.new(-170, 0, -215), Vector3.zero)
	for _, side in { -1, 1 } do
		part(parent, {
			Name = "SignPost",
			Size = Vector3.new(0.5, 9, 0.5),
			CFrame = post * CFrame.new(side * 6, 4.5, 0),
			Color = Color3.fromRGB(150, 150, 150),
			Material = Enum.Material.Metal,
		})
	end
	local board = part(parent, {
		Name = "Cercany",
		Size = Vector3.new(14, 4.5, 0.3),
		CFrame = post * CFrame.new(0, 7.5, 0),
		Color = Color3.new(1, 1, 1),
	})
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.CanvasSize = Vector2.new(560, 180)
		gui.LightInfluence = 0.6
		local frame = Instance.new("Frame")
		frame.Size = UDim2.fromScale(1, 1)
		frame.BackgroundColor3 = Color3.new(1, 1, 1)
		local stroke = Instance.new("UIStroke")
		stroke.Thickness = 10
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.Parent = frame
		local text = Instance.new("TextLabel")
		text.BackgroundTransparency = 1
		text.Size = UDim2.fromScale(0.9, 0.8)
		text.Position = UDim2.fromScale(0.05, 0.1)
		text.Font = Enum.Font.GothamBold
		text.TextScaled = true
		text.TextColor3 = Color3.new(0, 0, 0)
		text.Text = "Čerčany"
		text.Parent = frame
		frame.Parent = gui
		gui.Parent = board
	end
end

-- Soft afternoon light and haze, so the far hills fade into the sky.
local function sky()
	if Lighting:FindFirstChildOfClass("Atmosphere") then
		return
	end
	Lighting.ClockTime = 15
	Lighting.GeographicLatitude = 50
	local air = Instance.new("Atmosphere")
	air.Density = 0.32
	air.Offset = 0.2
	air.Color = Color3.fromRGB(200, 215, 230)
	air.Decay = Color3.fromRGB(120, 140, 160)
	air.Glare = 0.2
	air.Haze = 1.2
	air.Parent = Lighting
	local terrain = Workspace.Terrain
	if not terrain:FindFirstChildOfClass("Clouds") then
		local clouds = Instance.new("Clouds")
		clouds.Cover = 0.55
		clouds.Density = 0.6
		clouds.Parent = terrain
	end
end

function Scenery.ensure()
	if Workspace:FindFirstChild("Scenery") then
		return
	end
	local model = Instance.new("Model")
	model.Name = "Scenery"
	-- A backdrop must not pop in and out with streaming.
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	local terrain = Workspace.Terrain
	-- The Studio template's Baseplate is 2048 studs wide and would cover the river; keep only the
	-- middle under the play area, the terrain takes over around it.
	local baseplate = Workspace:FindFirstChild("Baseplate")
	if baseplate and baseplate:IsA("BasePart") and baseplate.Size.X > 600 then
		local top = baseplate.Position.Y + baseplate.Size.Y / 2
		if math.abs(top) < 1 then
			baseplate.Size = Vector3.new(512, baseplate.Size.Y, 512)
			baseplate.Position = Vector3.new(0, baseplate.Position.Y, 0)
		end
	end
	ground(terrain)
	hills(terrain)
	river(terrain)
	tunnels(terrain, model)
	railway(model)
	local houses = Layout.houses(7)
	local village = Instance.new("Folder")
	village.Name = "Village"
	for _, h in houses do
		house(village, h)
	end
	village.Parent = model
	local forest = Instance.new("Folder")
	forest.Name = "Trees"
	for _, t in Layout.trees(11, houses) do
		tree(forest, t)
	end
	forest.Parent = model
	sign(model)
	model.Parent = Workspace
	sky()
end

return Scenery

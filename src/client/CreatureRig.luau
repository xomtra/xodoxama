--!strict
-- Arms and legs of the roaming creatures (MD 2026-12-19: "aby postavy máchaly rukama a hýbaly nohama").
-- The generated meshes carry a small skeleton (art/creatures/export.py): a body bone plus upper and
-- lower arm and leg bones on each side, and skin weights per vertex. Shared.Logic.Gait says how far
-- each limb swings; this module turns that into a pose and shows it in one of two ways:
--   "bones": the EditableMesh gets real skinning data and Bone instances drive it (cheap, done by the
--            engine). Bone instances find the mesh's bones by name.
--   "cpu":   fallback if the skinning API is missing or refuses: vertices are moved by script,
--            a few times a second and only for creatures near the camera.
-- If neither works the creature just stays still, as before.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Gait = require(Shared.Logic.Gait)
local MeshTypes = require(Shared.Visuals.Creatures.MeshTypes)

local CreatureRig = {}

local CPU_UPDATES_PER_SECOND = 20
local CPU_MAX_DISTANCE = 120 -- studs from the camera; farther creatures keep their last pose
local BONE_MAX_DISTANCE = 300

export type Skin = { first: { number }, second: { number }, weight: { number } }

export type Prepared = {
	data: MeshTypes.MeshData,
	editable: EditableMesh,
	vertexIds: { number },
	base: { Vector3 },
	skin: Skin,
	skinned: boolean,
}

export type Rig = {
	mode: string, -- "bones", "cpu" or "still"
	-- Mesh-space transform of each bone in the current pose (1-based like data.bones).
	poses: { CFrame },
	step: (dt: number, moved: number, walkSpeed: number, cameraDistance: number) -> (),
}

local function numbers(text: string): { number }
	local out = {}
	for token in string.gmatch(text, "%S+") do
		table.insert(out, tonumber(token) :: number)
	end
	return out
end

function CreatureRig.readSkin(data: MeshTypes.MeshData): Skin
	local raw = numbers(data.skin)
	local skin: Skin = { first = {}, second = {}, weight = {} }
	for i = 1, #raw, 3 do
		table.insert(skin.first, raw[i] + 1)
		table.insert(skin.second, raw[i + 1] + 1)
		table.insert(skin.weight, raw[i + 2] / 100)
	end
	return skin
end

-- Call after the vertices are added and before the MeshPart is made from the EditableMesh.
-- Tries to put the skeleton into the mesh itself; never throws.
function CreatureRig.prepare(
	data: MeshTypes.MeshData,
	editable: EditableMesh,
	vertexIds: { number },
	base: { Vector3 }
): Prepared
	local skin = CreatureRig.readSkin(data)
	local skinned = pcall(function()
		local boneIds = {}
		for i, bone in data.bones do
			boneIds[i] = editable:AddBone({ Name = bone.name, CFrame = CFrame.new(bone.pivot) })
		end
		for i, id in vertexIds do
			local a, b, w = skin.first[i], skin.second[i], skin.weight[i]
			if a == b or w >= 0.999 then
				editable:SetVertexBones(id, { boneIds[a] })
				editable:SetVertexBoneWeights(id, { 1 })
			else
				editable:SetVertexBones(id, { boneIds[a], boneIds[b] })
				editable:SetVertexBoneWeights(id, { w, 1 - w })
			end
		end
	end)
	return {
		data = data,
		editable = editable,
		vertexIds = vertexIds,
		base = base,
		skin = skin,
		skinned = skinned,
	}
end

-- Swing about a joint: forward around the side (X) axis, then outward around the front (Z) axis,
-- then (a tail) side to side around the up (Y) axis.
local function around(bone: MeshTypes.Bone, joint: Gait.Joint): CFrame
	local outward = if bone.pivot.X > 0 then 1 else -1
	return CFrame.new(bone.pivot)
		* CFrame.fromAxisAngle(Vector3.xAxis, joint.swing)
		* CFrame.fromAxisAngle(Vector3.zAxis, joint.flail * outward)
		* CFrame.fromAxisAngle(Vector3.yAxis, joint.wag or 0)
		* CFrame.new(-bone.pivot)
end

-- Mesh-space transform of every bone for a gait pose. A forearm or shin follows its upper limb.
function CreatureRig.solve(bones: { MeshTypes.Bone }, pose: Gait.Pose): { CFrame }
	local own: { [string]: CFrame } = {}
	for _, bone in bones do
		local joint = pose[bone.name]
		own[bone.name] = if joint then around(bone, joint) else CFrame.identity
	end
	local out = {}
	for i, bone in bones do
		local name = bone.name
		if string.sub(name, 1, 5) == "lower" then
			out[i] = (own["upper" .. string.sub(name, 6)] or CFrame.identity) * own[name]
		else
			out[i] = own[name]
		end
	end
	return out
end

-- Call once the MeshPart exists. Picks how to show the motion and returns the rig to step each frame.
-- gait: "walk" (default) or "fly" (Config/Creatures).
function CreatureRig.attach(prepared: Prepared, part: MeshPart, gait: string?): Rig
	local data = prepared.data
	local bones = data.bones
	local mode = "still"
	local boneInstances: { Bone } = {}

	if #bones > 0 and prepared.skinned then
		local readable, hasSkin = pcall(function()
			return part.HasSkinnedMesh
		end)
		if not readable or hasSkin then
			local ok = pcall(function()
				for i, bone in bones do
					local b = Instance.new("Bone")
					b.Name = bone.name
					b.CFrame = CFrame.new(bone.pivot)
					b.Parent = part
					boneInstances[i] = b
				end
			end)
			if ok then
				mode = "bones"
			else
				for _, b in boneInstances do
					b:Destroy()
				end
				table.clear(boneInstances)
			end
		end
	end
	if mode == "still" and #bones > 0 and #prepared.base == #prepared.vertexIds then
		mode = "cpu"
	end

	local phase, walk, clock, sinceCpu, beat = 0, 0, 0, math.huge, 0
	local rig: Rig = {
		mode = mode,
		poses = table.create(#bones, CFrame.identity),
		step = function() end,
	}

	local function moveVertices(poses: { CFrame })
		local skin, base, ids, editable = prepared.skin, prepared.base, prepared.vertexIds, prepared.editable
		for i, id in ids do
			local p = base[i]
			local w = skin.weight[i]
			local moved = poses[skin.first[i]] * p
			if w < 0.999 then
				moved = moved * w + (poses[skin.second[i]] * p) * (1 - w)
			end
			editable:SetPosition(id, moved)
		end
	end

	rig.step = function(dt: number, moved: number, walkSpeed: number, cameraDistance: number)
		if rig.mode == "still" then
			return
		end
		clock += dt
		local speed = if dt > 0 then moved / dt else 0
		-- Ease in and out of walking so starting and stopping don't snap.
		-- A flyer's speed comes in uneven network steps, so it eases more slowly.
		local ease = if gait == "fly" then 1.5 else 6
		walk += (Gait.walkAmount(speed, walkSpeed) - walk) * math.min(1, dt * ease)
		phase = Gait.advance(phase, moved, data.size.Y)
		local pose
		if gait == "fly" then
			beat = Gait.flyBeat(beat, dt, walk)
			pose = Gait.fly(beat, clock, walk)
		else
			pose = Gait.pose(phase, walk, clock)
		end
		local poses = CreatureRig.solve(bones, pose)
		rig.poses = poses
		if rig.mode == "bones" then
			if cameraDistance > BONE_MAX_DISTANCE then
				return
			end
			for i, b in boneInstances do
				local pivot = CFrame.new(bones[i].pivot)
				b.Transform = pivot:Inverse() * poses[i] * pivot
			end
		else
			sinceCpu += dt
			if cameraDistance > CPU_MAX_DISTANCE or sinceCpu < 1 / CPU_UPDATES_PER_SECOND then
				return
			end
			sinceCpu = 0
			local ok, err = pcall(moveVertices, poses)
			if not ok then
				warn("Creature limbs stopped moving:", err)
				rig.mode = "still"
			end
		end
	end
	return rig
end

return CreatureRig

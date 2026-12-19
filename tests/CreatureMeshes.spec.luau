-- Sanity checks for the generated creature meshes (src/shared/Visuals/Creatures/*Mesh.luau).
-- They are read as text, because the modules use Roblox types that Lune doesn't have.
local fs = require("@lune/fs")
local T = require("./TestKit")

local DIR = "src/shared/Visuals/Creatures"
local MAX_TRIANGLES = 20000 -- EditableMesh limit per mesh

local function field(text: string, name: string): { number }
	local raw = string.match(text, `\n\t{name} = "([^"]*)"`)
	assert(raw, `missing {name}`)
	local out = {}
	for token in string.gmatch(raw, "%S+") do
		table.insert(out, tonumber(token) :: number)
	end
	return out
end

T.describe("Creature meshes", function()
	for _, name in { "StinozroutMesh", "HromotlukMesh", "HejkalMesh", "MuraMesh", "PesMesh", "KockaMesh" } do
		local text = fs.readFile(`{DIR}/{name}.luau`)
		local verts = field(text, "verts")
		local colors = field(text, "colors")
		local tris = field(text, "tris")
		local paletteBlock = string.match(text, "palette = {(.-)\n\t}") :: string
		local _, paletteSize = string.gsub(paletteBlock, "Color3%.fromRGB", "")
		local vertexCount = #verts // 3

		T.it(`{name} has whole vertices and triangles`, function()
			T.expect(#verts % 3).toBe(0)
			T.expect(#tris % 3).toBe(0)
			T.expect(#tris // 3 <= MAX_TRIANGLES).toBe(true)
		end)
		T.it(`{name} gives every vertex a palette colour`, function()
			T.expect(#colors).toBe(vertexCount)
			local ok = true
			for _, c in colors do
				ok = ok and c >= 0 and c < paletteSize
			end
			T.expect(ok).toBe(true)
		end)
		local skin = field(text, "skin")
		local _, boneCount = string.gsub(string.match(text, "bones = {(.-)\n\t}") :: string, "pivot =", "")
		T.it(`{name} has arm (or wing) and leg bones`, function()
			-- Můra flies: strands beat like wings instead of arms (art/creatures/mura.py).
			local upper = if name == "MuraMesh"
				then { "body", "wingL", "wingR", "maneL", "maneR" }
				else { "body", "upperArmL", "lowerArmL", "upperArmR", "lowerArmR" }
			for _, bone in upper do
				T.expect(string.find(text, `name = "{bone}"`, 1, true) ~= nil).toBe(true)
			end
			for _, bone in { "upperLegL", "lowerLegL", "upperLegR", "lowerLegR" } do
				T.expect(string.find(text, `name = "{bone}"`, 1, true) ~= nil).toBe(true)
			end
		end)
		if name == "PesMesh" or name == "KockaMesh" then
			T.it(`{name} has a tail that wags`, function()
				T.expect(string.find(text, `name = "tail"`, 1, true) ~= nil).toBe(true)
			end)
		end
		T.it(`{name} skins every vertex to existing bones`, function()
			T.expect(#skin).toBe(vertexCount * 3)
			local ok = true
			for i = 1, #skin, 3 do
				ok = ok
					and skin[i] >= 0
					and skin[i] < boneCount
					and skin[i + 1] >= 0
					and skin[i + 1] < boneCount
				ok = ok and skin[i + 2] >= 50 and skin[i + 2] <= 100
			end
			T.expect(ok).toBe(true)
		end)
		T.it(`{name} triangles point at existing vertices`, function()
			local ok = true
			for _, i in tris do
				ok = ok and i >= 0 and i < vertexCount
			end
			T.expect(ok).toBe(true)
		end)
	end
end)

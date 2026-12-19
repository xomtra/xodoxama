--!strict
-- All generated creature meshes by module name (Config/Creatures `mesh` field).
local MeshTypes = require(script.Parent.MeshTypes)

local Meshes: { [string]: MeshTypes.MeshData } = {
	StinozroutMesh = require(script.Parent.StinozroutMesh),
	HromotlukMesh = require(script.Parent.HromotlukMesh),
	HejkalMesh = require(script.Parent.HejkalMesh),
	MuraMesh = require(script.Parent.MuraMesh),
	PesMesh = require(script.Parent.PesMesh),
	KockaMesh = require(script.Parent.KockaMesh),
}

return Meshes

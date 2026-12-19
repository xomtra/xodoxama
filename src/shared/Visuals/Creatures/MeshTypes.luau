--!strict
-- Shape of the generated creature mesh modules (see art/creatures/tolua.py).
-- bone: 0-based index into bones; the glowing part moves with that bone.
export type Glow = { offset: Vector3, size: Vector3, color: Color3, bone: number }

-- A joint the body part below it swings around ("upperArmL", "lowerLegR", ... and "body").
export type Bone = { name: string, pivot: Vector3 }

export type MeshData = {
	size: Vector3,
	palette: { Color3 },
	glows: { Glow },
	bones: { Bone },
	verts: string,
	colors: string,
	tris: string,
	skin: string,
}

return {}

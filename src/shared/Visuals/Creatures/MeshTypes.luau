--!strict
-- Shape of the generated creature mesh modules (see art/creatures/tolua.py).
export type Glow = { offset: Vector3, size: Vector3, color: Color3 }

export type MeshData = {
	size: Vector3,
	palette: { Color3 },
	glows: { Glow },
	verts: string,
	colors: string,
	tris: string,
}

return {}

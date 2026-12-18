# Art pipeline (short version)

- Low-poly models in Blender, max 20,000 triangles per mesh (Roblox limit), scale 1 unit = 1 stud,
  transforms applied. Textures 256-1024 px (256 for ~5 stud objects, 1024 max).
- Export FBX (or glTF) and import with the Studio 3D Importer, or upload with the Roblox Blender plugin.
- Source files (`.blend`, `.fbx`, `.png`, audio) live in `assets/source/` in Git LFS; lock before editing
  (`git lfs lock <file>`).
- Built models and level pieces are `.rbxm` files; use rbx-merge for readable diffs.
- Creator Store assets: meshes, images and sounds only. Never insert models that contain scripts.
- Every uploaded asset goes through Roblox moderation; uploading to the production account is a
  release step done by the owner.

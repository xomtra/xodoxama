### Added
- The roaming creatures (Stínožrout, Hromotluk, Hejkal) now walk: legs step with the knees bending,
  arms swing and fling outward, and arms sway a little even when standing. Faster walking (Hejkal
  chasing a player) gives bigger steps.
- How it works: the Blender export now writes a small skeleton (shoulders, elbows, hips, knees) and
  skin weights with each mesh. The client tries real EditableMesh skinning driven by Bone instances;
  if that API isn't available it moves the vertices by script for creatures near the camera. The
  status line at the bottom says which one runs (`limbs: bones`, `cpu` or `still`).

### Added
- Three smooth, rendered-style creatures roam the map: Stínožrout (hunched, one huge clawed arm,
  three glowing eyes), Hromotluk (huge dark brute with iron spikes) and Hejkal (bark-skinned forest
  spirit with a long moss beard). Our own designs, modelled in Blender (`art/creatures/`). For now
  they only wander around; what they do comes later.
- The meshes are generated into Luau data and built on each client with EditableMesh, so no asset
  upload is needed. Requires *Allow Mesh / Image APIs* in Game Settings > Security.

### Removed
- Šumák and Bručilka no longer appear in the game, and the hearts counter is hidden. Their code
  stays for later.

### Notes for release
- The creatures are meant to be spooky but stay stylised (Moderate 9+): no jumpscares, no gore.
  Review them against the Content Ratings Questionnaire before the first public release.

### Added (later the same day)
- Hejkal eats players: he walks up to a player nearby (slower than a running player), opens his
  mouth wide, a toilet flushes (Pro Sound Effects, licensed on Roblox) and the player pops back at
  their base. Nothing is lost. 12 s cooldown per player, never in bases or arena pits.
- While we test, a creature that falls back to a blob shows the reason in red under it.

### Added
- First playable version for local tests in Studio: map built from parts when the place has none
  (6 bases, 2 arena pits), 3 original monsters and 2 eggs drawn from primitive parts, egg shop with
  odds, hatch reveal, arena panel with training (computer copy of your monster), duel 1v1 and squad 3v3,
  battle HUD with the Roar button (key R), notices in Czech, letting a monster go to free a slot.
- Authorization matrix for RemoteEvents (`docs/remotes.md`) with negative validator tests.

### Changed
- Roster trimmed to 3 monsters (Pebblo, Sparkfin, Embertail) and 2 eggs for the first test with kids.
- Studio without API access plays with a temporary profile that is not saved.
- Eggs still hatching when a player leaves are refunded.

## What and why

## ADR
<!-- ADR number(s) this PR implements, or "none" -->

## Review level (MOST 14.3)
<!-- e.g. "implements accepted decision · AI review + owner merge" -->

## Definition of done
- [ ] `stylua --check`, `selene`, `luau-lsp analyze`, tests and build are green
- [ ] Every new RemoteEvent has a validator, a rate limit and a row in the authorization matrix
- [ ] Profile schema change: new migration + `schemaVersion` bump + upgrade note
- [ ] Changelog fragment in `changelog.d/`
- [ ] Does this change any answer in the Roblox Content Ratings Questionnaire? If yes, describe it here
- [ ] No Robux purchase of random items, no paid trading, no wagering on fights, no pushy shop text (ADR-001)
- [ ] No internal data (names, emails, real player data) in code, docs or screenshots

## Label
<!-- hodnota | analyza | gate-beta | security | infra | docs -->

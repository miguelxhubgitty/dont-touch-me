# Don't Touch Me — Gameplay Roadmap

Use [CURRENT_STATE.md](CURRENT_STATE.md) for implemented behavior, the review queue and public release status. Follow [BRANCH_WORKFLOW.md](BRANCH_WORKFLOW.md) for design approval, topic branches and integration.

## Decision status and reconsideration

- **Approved:** has an explicit owner-approved design and may be implemented only under the normal branch/PR rules.
- **Deferred:** idea retained for later, **not** approved for development and **not** a rejection. Revisit only when the owner asks or a material new requirement changes the priority.
- **Rejected:** the owner explicitly declined the proposal. Record the decision, date, owner's wording where available, and reason; do not suggest it again without a material new reason or explicit owner request. Never infer rejection from silence or deferral.
- Ideas from agents belong in plans or the roadmap for consideration, not directly in the implementation queue.

## Animation milestone

1. **[Stretch](plans/stretch-idle.md)** — An occasional 1.8-second upward stretch, squint, hold and return.
2. **[Humming](plans/humming-idle.md)** — Three 0.9-second bobs with subtle sway and relaxed eyes.
3. **[Recoil](plans/recoil-reaction.md)** — A 0.9-second startled reaction in the lowest annoyance tier.
4. **[Puffer-huff](plans/puffer-huff-reaction.md)** — A 1.35-second defensive inflation in the second tier, with a touchable body and attached visual-only spikes.

The development game supports each animation in both renderers. The idles use the shared inactivity scheduler and preserve the 18-second sleep threshold. The architecture review is the next milestone and requires its own scope.

## Annoyance

[Stage 1](plans/annoyance-stage-1.md) covers poke gains, rejected-touch reductions, and the gameplay streak. [Stage 2](plans/idle-stage-2.md) covers inactivity stages, new idle clips, and exact integration of time-based annoyance decay.

The [relationship milestone](plans/relationship.md) adds shared mouse, touch and keyboard approach controls, lasting comfort based on specific experiences, and optional affectionate contact. The source-run slice is for review. M4 and further gameplay are paused.

## Deferred ideas

- Recognizable-song interpretations. Stretch and Humming already have their original cues.
- Further sound polish, ambience and music. The audio buses and volume controls already exist, but future sound content needs separate review. See [PR #20](https://github.com/miguelxhubgitty/dont-touch-me/pull/20) for its independent candidate work.
- Broader emotional continuity, additional gestures and final aura treatment remain separate design work.
- Interaction statistics, clothing, furniture and customization. Optional cosmetic monetization would require separate owner authorization and store review.

Early plans are preserved in Git and in the [internal journal](docs/INTERNAL_DEVELOPER_JOURNAL.md). This roadmap applies to development. The frozen v0.1.0-alpha stays audio-free.

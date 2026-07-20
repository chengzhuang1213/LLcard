# Card Game UI Design QA

- Source visual truth: `C:\Users\cheng\AppData\Local\Temp\codex-clipboard-e30fa389-6f2b-4a8f-8217-8736cdac37c9.png`
- Latest layout adjustment reference: `C:\Users\cheng\AppData\Local\Temp\codex-clipboard-743e49fe-f42e-46d5-bcad-5cb920d59614.png`
- Hand-card component reference: `C:\Users\cheng\AppData\Local\Temp\codex-clipboard-826e41a9-c077-4bc9-9264-71327a4f7604.png`
- Board-minion component reference: `C:\Users\cheng\AppData\Local\Temp\codex-clipboard-044f18b9-f083-453d-b8d4-58f08872e0c6.png`
- Implementation screenshot: `C:\Users\cheng\Desktop\Workplace\Cardgame\design-qa-battle.png`
- Correct deck-builder reference: `C:\Users\cheng\AppData\Local\Temp\codex-clipboard-eff4cdae-fd81-4902-adea-fcd3a40500a3.png`
- Latest battle-layout annotation: `C:\Users\cheng\AppData\Local\Temp\codex-clipboard-fb99415c-79ae-4141-bdfe-7a021f65e860.png`
- Resource-panel annotation: `C:\Users\cheng\AppData\Local\Temp\codex-clipboard-20504582-712c-4e43-adc0-d8bee579ca74.png`
- Deck-builder implementation screenshot: `C:\Users\cheng\Desktop\Workplace\Cardgame\design-qa-deck-builder.png`
- Latest side-by-side comparison: `C:\Users\cheng\Desktop\Workplace\Cardgame\design-qa-comparison.png`
- Viewport: 1280×720, 16:9 desktop
- State: 南小鸟对绚濑绘里，玩家回合，双方各有3个随从，玩家拥有手牌、费用、水晶与星尘

## Full-view comparison evidence

The implementation preserves the reference's major composition: enemy hand at the top, enemy hero at upper left, opposing board in the cool-blue upper field, player board in the warm-gray lower field, player hero at lower left, player hand along the bottom, deck backs on the left, and turn/skill/resource controls on the right. The generated battlefield background provides the same cool/warm split and restrained ornamental framing without embedding fake controls or text.

## Focused-region comparison evidence

- Right control rail: checked for turn-state prominence, hero-power copy, end-turn action, resource summary, clipping, and wrapping.
- Bottom hand: checked maximum-width pressure, overlap with the right rail, disabled-card contrast, class-frame visibility, and bottom-edge treatment.
- Central boards: checked three-card spacing, enemy/player separation, readable attack/health, and class-color differentiation.
- Left hero areas: checked portrait prominence, health hierarchy, resource grouping, deck-back placement, and battle-log separation.

## Required fidelity surfaces

- Fonts and typography: Chinese system font remains consistent with the existing project. Hero names, health and turn state have stronger hierarchy; small card text is intentionally compact to fit the MVP's text-heavy cards.
- Spacing and layout rhythm: the 16:9 screen uses fixed proportional regions matching the reference. Persistent actions remain on screen at 1280×720 and an eight-card hand stays clear of the right rail.
- Colors and visual tokens: upper navy, lower dusty gray-rose, charcoal panels, muted gold borders, sky-blue Eli frames and gray Kotori frames match the selected direction.
- Image quality and asset fidelity: hero portraits and card backs remain real raster assets. Per the current deck-builder requirement, card illustrations deliberately use a black panel with white placeholder copy; the earlier generated class-frame assets have been removed.
- Copy and content: all displayed values come from the live session. Hero skill, turn state, health, mana, crystals, stardust, pending stardust, deck count and battle log remain functional.

## Comparison history

### Iteration 1

- Finding: right-rail hero-power copy and resource text clipped beyond the viewport.
- Finding: an eight-card hand could intrude into the right control rail.
- Finding: the captured state did not show both boards, preventing a like-for-like comparison.
- Fix: narrowed and wrapped the right rail, reduced hand-card width and overlap, and created a representative three-versus-three capture state.

### Iteration 2

- Post-fix evidence: right-side controls and the full hand fit inside 1280×720; both board rows are visible.
- Finding: disabled hand-card text used Godot's low-contrast default disabled color.
- Fix: added a high-contrast disabled font color and enabled smart wrapping for card copy.

### Iteration 3

- Post-fix evidence: final screenshot and side-by-side comparison show no clipped persistent controls, no hand/right-rail collision, and readable disabled hand text.
- No actionable P0, P1 or P2 layout issues remain for the current MVP asset set.

### Iteration 4

- Requested adjustment: move both remaining-deck displays from the left edge to the right side and loosen the player hand spacing.
- Fix: placed the enemy and player deck piles immediately left of the right control rail in their respective halves; changed player-hand separation from -12 to +6 pixels and reduced card width from 98 to 92 pixels so eight cards still fit.
- Post-fix evidence: the latest side-by-side comparison shows both deck piles on the right, clear separation between hand cards, no collision with the right control rail, and preserved deck-to-hand animation anchors.

### Iteration 5

- Requested adjustment: standardize cards as a framed upper-art/lower-text template with mana at upper left and spell-crystal cost at upper right; simplify summoned minions to an art-first battlefield token with cost, attack and health.
- Fix: introduced one reusable 2:3 card component for deck building, mulligan and battle hand states; introduced a separate compact board-minion component with blue cost, gold attack and red health badges.
- Post-fix evidence: the combined component-reference comparison shows a readable light rules panel, distinct left/right resource badges, consistent card proportions and substantially lower board-state text density.
- Accepted current-content constraint: individual card illustrations have not been produced yet, so all card-art areas deliberately display the same black placeholder rather than reusing hero portraits.

### Iteration 6

- Corrected input: discarded the previously supplied deck-builder concept and used `codex-clipboard-eff4cdae-fd81-4902-adea-fcd3a40500a3.png` as the sole builder reference.
- Fix: rebuilt the builder around a left filter rail, top source tabs, cost-grouped four-column card pool, right detail pane, bottom ten-card selection strip and confirmation action.
- Fix: removed the earlier ornate per-class card-frame assets and standardized collection, hand and board cards on simple borders with black/white illustration placeholders.
- QA finding: the first 1280×720 capture clipped the selected-card strip and confirmation action along the bottom edge.
- Fix: reduced card dimensions, raised the bottom action region and shortened the central pool/detail panes.
- Post-fix evidence: the latest builder capture and side-by-side comparison show the full ten-slot strip, complete filter controls, an unobstructed detail pane and a visible confirmation action with no persistent-control clipping.

### Iteration 7

- Requested adjustment: make minion attack and health immediately recognizable instead of embedding them in the rules text.
- Fix: removed the repeated `攻击 / 生命` line from minion rules panels and added independent gold attack and red health badges at the lower-left and lower-right card corners. Spell cards retain empty lower corners.
- Fix: increased battlefield-minion badge size from 19 to 22 pixels and expanded both badge regions so combat values remain dominant at board scale.
- Post-fix evidence: the focused component comparison shows all four builder minions exposing distinct bottom-corner values, while spell cards omit them; the battle capture shows the same mapping at a larger, legible scale with no overlap between neighboring minions.
- No actionable P0, P1 or P2 component-layout issues remain.

### Iteration 8

- Requested adjustment: raise the player deck pile into a vertical mirror of the enemy pile, move the player hero skill beside the portrait, and expose the enemy skill in the same location.
- Fix: moved the player deck anchors from `0.79–0.975` to `0.53–0.71`, exactly mirroring the enemy deck's `0.29–0.47` interval around the horizontal midpoint.
- Fix: embedded a shared skill button in the information column to the right of both hero portraits. The player copy retains its targeting action and availability rules; the enemy copy is readable but non-interactive.
- QA finding: the first capture showed the player hero panel extending beyond the bottom viewport after adding the skill copy.
- Fix: reduced portrait dimensions, tightened heading/health typography, shortened the skill control and collapsed resources from three lines to two.
- Post-fix evidence: the final side-by-side comparison shows vertically mirrored deck piles, matching skill placement for both heroes, complete hero-panel borders and no clipped resource text or persistent controls.
- No actionable P0, P1 or P2 battle-layout issues remain.

### Iteration 9

- Requested adjustment: remove the duplicated fee/crystal/stardust block from the player hero panel and give the opponent the same right-side resource treatment.
- Fix: removed resource labels from the shared hero-panel component, so both portraits now contain only identity, health and skill information.
- Fix: added a blue-bordered opponent resource panel at the top of the right control rail, matching the existing player resource panel's fields and reading order.
- Post-fix evidence: the final comparison shows no duplicated resource values in either hero panel; opponent and player resources are both fully visible on the right without displacing the turn or end-turn controls.
- No actionable P0, P1 or P2 information-layout issues remain.

## Follow-up polish

- P3: replace the deliberate black card placeholders with individual illustrations when the card-art production pass begins.
- P3: add dedicated circular hero portrait masks and ornamental health badges in a later UI-asset pass.
- P3: add hover lift and a stronger playable-card glow after the base interaction animation set is finalized.

## Functional update after the captured QA

- The deck rule now requires 20 cards with at most two copies of the same card.
- The builder now shows 20 selected-card slots, adds copies from the card pool, displays the selected copy count, and removes a copy when its selected slot is clicked.
- The filter rail includes a one-click action that loads the selected hero's fixed 20-card recommended deck.
- The existing deck-builder screenshots document the earlier ten-card layout and are not post-change visual evidence for the 20-card builder.
- The right-side player resource panel is resource-only. Battle actions, errors and targeting instructions are displayed in the center prompt and the left battle log instead of being inserted above the resource values.

## Verification

### Code-based battle usability pass

- Moved the contextual action prompt into the actual gap between the two rendered minion rows so it no longer overlaps player units.
- Increased battle-hand cards to `96×150`, raised title and rules-text minimum sizes, and widened the hand area to keep all eight cards inside the center lane.
- Added a visible reason badge to every unplayable hand card instead of relying only on dimming and a mouse tooltip.
- Replaced the centered right-side stack with fixed control slots, preventing resource, turn and confirmation controls from shifting when contextual buttons appear.
- Added accessible names and descriptions to cards, minions, heroes, hero powers and placement slots; added high-contrast keyboard focus styles and logical focus restoration after the battle tree is rebuilt.

### Battle test tooling

- Added a battle-test entry on the role-selection screen. It configures both heroes, both hands, both boards and current minion health, both resource sets, the active side and whether AI is paused.
- Paused AI turns expose a single-step action so class sequencing can be inspected without waiting through a full automatic turn.
- The battle capture script now fails fast when incorrectly launched with the dummy headless renderer instead of hanging. A graphical scripted run creates normal, targeting, full-hand, full-board, paused-AI and test-configuration captures under `test-output/battle-captures/`.
- The full-hand capture found and verified a lane overflow. Eight cards now scale to the center lane while smaller hands keep the larger standard card size.
- Added deterministic nine-game recommended-deck smoke coverage plus a separate nine-game human playtest worksheet in `docs/MANUAL_PLAYTEST.md`.

- Godot graphical capture completed at 1280×720 with the OpenGL compatibility renderer.
- Automated gameplay checks cover card play, targets, hero powers, turn changes, resources and draw events.
- Final logic test: passed.
- Final main-scene headless load: passed.
- Godot logs checked for script errors after the final pass.

final result: passed

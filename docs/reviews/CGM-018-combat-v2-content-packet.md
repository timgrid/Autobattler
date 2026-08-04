# Content Packet — CGM-018 Combat v2

Feature: Handcrafted Combat v2 scenarios and arenas.

Generated or authored content: authored scenario factory and six logical 14×8 arena templates; no generated binary or visual assets.

Source and ownership: repository-native combat data under `scripts/data/`, owned by the Combat v2 packet.

Scenario mapping: theft/alley/contain; brawl/tavern/contain; robbery/market/contain; kidnapping/courtyard/protect; smuggling/warehouse/secure; murder or conspiracy/gang-hideout/neutralize.

Semantic requirements: every arena has objective cells, six deployment cells per side, exits, in-bounds blockers, and no blocked overlap with cover/difficult/objective/civilian cells.

Do not change: generated city layout, road morphology, canonical layout resource, or city-to-arena procedural mapping.

Acceptance criteria: all crime types resolve to content, all four objectives appear, all six arena validators return no errors, and smoke replays remain in bounds.

Verification required: combat simulation and balance smoke, manual readability review.

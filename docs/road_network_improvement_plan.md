# Road Network Improvement Plan

## Context

Current city roads already form a connected graph, but their morphology is still mostly `compose paths -> merge into graph`, not a strongly hierarchical street fabric.

Visible symptoms on the runtime map:

- too many diagonal shortcuts inside districts
- too many tiny triangles and redundant loops
- weak distinction between arterial, local streets, and alleys
- district road patterns feel too similar to each other
- focal spaces compete with internal road clutter instead of structuring it

This note captures the next intended road-quality pass.

## Main Diagnosis

The main weakness is not that roads fail to branch from other roads. The main weakness is over-connectedness with weak hierarchy.

The result is a mesh-like street pattern where many links exist only to preserve graph connectivity, but not to create a believable district street grammar.

## Improvement Priorities

### 1. Tighten road hierarchy

For each core district:

- keep `1-2` main `local_spine` streets
- generate secondary streets only from spine or district boundary approach nodes
- stop letting alleys act like equal-rank connectors

Target result:

- `arterial -> local spine -> side streets -> alleys`

instead of

- `many peer links between arbitrary waypoints`

### 2. Reduce redundant connectivity

Add veto rules so a new road is rejected when it:

- creates a tiny triangle
- creates a tiny cycle
- duplicates an existing path with almost the same endpoints and similar length
- acts like a short diagonal chord through an already connected block

This is especially important for:

- `RESIDENTIAL`
- `COMMERCIAL`
- `PORT`

### 3. Add district-specific street grammar

Different district types should stop using almost the same internal logic.

Suggested first pass:

- `PORT`
  - one waterfront spine
  - a few short pier/warehouse connectors
  - fewer inland diagonals
- `COMMERCIAL`
  - radial approaches toward the focal square
  - fewer cross-links inside the square zone
- `RESIDENTIAL`
  - one main passage
  - a few quieter side streets
  - limited alley density
- `SLUMS`
  - more local irregularity is acceptable
  - but chaos should remain local, not turn into a global web

### 4. Make focal spaces suppress clutter

Roads around focal spaces should reinforce the square, bridge node, or gate focus.

Add a near-focal suppression rule:

- reduce random cross-links inside the focal radius
- reduce alley insertion close to focal centers
- prefer clean approaches into the focal space over lateral clutter

### 5. Add graph cleanup post-pass

After road graph construction, run a dedicated cleanup pass for:

- tiny cycles
- very short crossing-role fragments
- redundant diagonals
- almost-collinear minor segments
- excessive minor-node degree

This is a graph-quality pass, not only a polyline-quality pass.

## Recommended Execution Order

### Step 1

Reduce `local_alley` web generation.

This is the highest-signal first cut because it removes the largest amount of visual noise without changing the whole architecture.

### Step 2

Introduce district-specific internal road templates for:

- `PORT`
- `COMMERCIAL`
- `RESIDENTIAL`

### Step 3

Add cleanup logic for:

- tiny cycles
- redundant diagonals
- duplicate crossing-role links

## Non-Goals

Not required for the next pass:

- fully recursive road-growth simulation
- tracker-based village-style road generation
- replacing the whole city generator with a new road-growth paradigm

The next pass should improve street readability and hierarchy inside the existing city-layout architecture.

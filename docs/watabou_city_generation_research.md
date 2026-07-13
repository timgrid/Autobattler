# Watabou City Generation Research

## Scope
This note was requested as a review of the following Watabou Patreon materials:

- `https://www.patreon.com/posts/35854256?collection=244214`
- `https://www.patreon.com/posts/36199609?collection=244214`
- `https://www.patreon.com/posts/37407181?collection=244214`
- `https://www.patreon.com/posts/38498864?collection=244214`
- `https://www.patreon.com/posts/42144467?collection=244214`
- `https://www.patreon.com/posts/42521165?collection=244214`
- `https://www.patreon.com/posts/44111493?collection=244214`
- `https://www.patreon.com/posts/50688261?collection=244214`
- `https://www.patreon.com/posts/56941736?collection=244214`
- `https://www.patreon.com/posts/57968729?collection=244214`
- `https://www.patreon.com/posts/66544756?collection=244214`
- `https://www.patreon.com/posts/71653886?collection=244214`
- `https://www.patreon.com/posts/84106820?collection=244214`

## Access Limitation
As of June 11, 2026, these Patreon post URLs were blocked behind Patreon/Cloudflare bot verification when accessed from the current environment. That means:

- most post-by-post text was not recoverable here
- no claim below should be read as a verbatim summary of the still-blocked Patreon posts
- the synthesis below is grounded in Watabou's accessible official materials, open-source city generator code, and one recovered Patreon post supplied later as raw text

At the time of writing, only one Patreon post body was available in full from outside the blocked environment:

- `village-35854256`
- `village-1-1-0-36199609`
- `mfcg-vg-and-have-37407181`
- `village-1-2-0-38498864`
- `tree/woods update post` (text recovered, exact Patreon URL not yet linked in this document)
- `trees + customizable palettes + islands update post` (text recovered, exact Patreon URL not yet linked in this document)
- `style settings / tree styles / SVG export update post` (text recovered, exact Patreon URL not yet linked in this document)
- `procgen mansion integration / wilderness / optimization update post` (text recovered, exact Patreon URL not yet linked in this document)
- `perilous shores + village generator integration update post` (text recovered, exact Patreon URL not yet linked in this document)
- `improved fields / improved roads / persistent options update post` (text recovered, exact Patreon URL not yet linked in this document)
- `visual grammar / tags / non-square future update post` (text recovered, exact Patreon URL not yet linked in this document)
- `village square / orchards / civic anchor update post` (text recovered, exact Patreon URL not yet linked in this document)
- `non-square maps / isolated villages / dead-end roads update post` (text recovered, exact Patreon URL not yet linked in this document)
- `ponds / grove / improved fields and woods update post` (text recovered, exact Patreon URL not yet linked in this document)
- `village generator 1.5.2: improved rivers and bridges` (text recovered, exact Patreon URL not yet linked in this document)
- `plans for the village generator` (text recovered, exact Patreon URL not yet linked in this document)
- `confluence / estuary / district / ruins update post` (text recovered, exact Patreon URL not yet linked in this document)
- `spotlight / improved roads / thicket update post` (text recovered, exact Patreon URL not yet linked in this document)
- `palisades update post` (text recovered, exact Patreon URL not yet linked in this document)
- `palisades JSON / viewer follow-up update post` (text recovered, exact Patreon URL not yet linked in this document)
- `ground shading / tree-group shading update post` (text recovered, exact Patreon URL not yet linked in this document)
- `cotton tree shadows / hide roads / forest export fix post` (text recovered, exact Patreon URL not yet linked in this document)

If exact extraction is required for the remaining posts, the missing step is to export or paste those post bodies from an authenticated browser session.

## Primary Sources Actually Used
- Recovered Patreon post text supplied directly:
  - `https://www.patreon.com/posts/35854256?collection=244214`
- Medieval Fantasy City Generator page:
  `https://watabou.itch.io/medieval-fantasy-city-generator`
- Village Generator page:
  `https://watabou.itch.io/village-generator`
- Procgen Arcana hub:
  `https://watabou.github.io/`
- Watabou itch profile:
  `https://watabou.itch.io/`
- TownGeneratorOS repository:
  `https://github.com/watabou/TownGeneratorOS`
- TownGeneratorOS README:
  `https://raw.githubusercontent.com/watabou/TownGeneratorOS/master/README.md`
- Key TownGeneratorOS source files:
  - `Source/com/watabou/towngenerator/building/Model.hx`
  - `Source/com/watabou/towngenerator/wards/Ward.hx`
  - `Source/com/watabou/towngenerator/mapping/CityMap.hx`
- Local palette JSON samples supplied alongside the research:
  - `D:\Programms\Max\JSON\night.json`
  - `D:\Programms\Max\JSON\calligraphy_ink.json`
  - `D:\Programms\Max\JSON\minimalist_night.json`

## Confirmed Patreon Notes: Village Generator
The recovered `village-35854256` post is important because it explicitly describes a second Watabou pipeline for villages and small towns, and this pipeline is not just a scaled-down version of MFCG.

### What Watabou says directly
- Village Generator exists because the small-town button in MFCG does not produce convincing results.
- The algorithm is "completely different" from the one used in MFCG.
- The generation starts from a height map.
- A gradient vector field is derived from that height map.
- A set of "trackers" is run through that field to draw roads.
- A separate density map controls where roads branch more and where more buildings are placed.
- Water bodies were planned as a major next feature, with the explicit goal of making lakes and rivers more interesting and more diverse than in MFCG.
- A later goal was to move toward a town analogue of One Page Dungeon Generator, with POI/note generation for taverns, shops, and notable houses.

### Why this matters
This is the clearest primary-source statement we now have about Watabou using field-guided growth instead of polygon-first ward assembly for small settlements.

In other words:
- MFCG-style town generation was not good enough for village morphology
- Watabou switched to terrain-informed flow fields and tracker growth
- road branching and building concentration were separated into different control layers
- abstraction was acceptable early, as long as the settlement silhouette and circulation improved

### Practical interpretation
For small settlements, Watabou appears to prefer:

1. terrain or pseudo-terrain as a hidden organizer
2. roads grown by directional flow rather than imposed by district partitioning
3. a density field that controls branching intensity and building clustering
4. later semantic enrichment via POIs, not necessarily full district semantics first

That is a materially different design philosophy from the ward-first city pipeline visible in `TownGeneratorOS`.

## Confirmed Patreon Notes: Village Generator 1.1.0
The recovered `village-1-1-0-36199609` post shows what Watabou prioritized immediately after the first release.

### What Watabou says directly
- The main feature of the update is waterbodies.
- Waterbodies currently have two types: `coast` and `river`.
- Rivers were harder to get right than expected and were still acknowledged as imperfect.
- PNG export was added.
- JSON export similar to MFCG was explicitly planned next.
- The reason for JSON export was not just data interchange, but also the ability to inspect generated villages in City Viewer with hills and ravines that Village Generator itself does not render.
- Both visual modes, `minimalistic` and `hand-drawn`, were improved.
- "Large buildings" are actually special locations, not necessarily literal buildings:
  monuments, natural features, graveyards, and similar POI-like markers.
- Other improvements included:
  - no empty roads
  - improved village names
  - "large buildings" placed along streets
- The next intended feature after stabilization was explicit points of interest.

### Why this matters
This post clarifies that Village Generator was not only about road morphology. It was also evolving toward:

1. stronger site interaction through water
2. a richer interchange format for downstream rendering/viewing
3. semantic markers that are broader than "building footprints"
4. POI-first enrichment after the structural layout is stable

### Practical interpretation
The important design signal here is that Watabou treats water as a first-order layout shaper, not a late decoration pass.

The second important signal is that special locations are represented early as a coarse category, even before a full POI system is complete. That is useful for us because it suggests a staged semantic pipeline:

1. road skeleton
2. environmental shapers such as coast or river
3. basic building and clustering pass
4. coarse special-location markers
5. later, more explicit POI semantics

## Confirmed Patreon Notes: MFCG / Village Generator / City Viewer Update
The recovered `mfcg-vg-and-have-37407181` post is important because it bridges the generators and the viewer, and because it describes a concrete algorithmic cross-pollination from Village Generator back into city outskirts.

### What Watabou says directly
- All three tools were updated together mainly because of JSON-format changes.
- In the city generator, outskirts buildings now use a new placement algorithm similar to the one in Village Generator.
- The tradeoff is explicit:
  - con: buildings become more sparse
  - pro: they become proper rectangles
- Watabou notes that this tradeoff is probably acceptable for semi-rural areas.
- Roads can now use a separate color from the background.
- District names became editable directly in the legend.
- City Viewer gained support for additional MFCG features such as:
  - piers
  - small bridges
  - monuments
  - water gates
- Some layout/visual fixes were made to roads, squares, and coastal castles.
- Square towers were added as an option, tied to environmental presets.
- Village Generator received basic JSON export for 3D viewing.
- Two limitations of Village Generator JSON are called out explicitly:
  - nothing exists beyond the generated map borders, so roads and water end abruptly in 3D
  - height maps are not exported yet, and City Viewer does not yet support them
- Height-map support in the viewer is expected to improve final image quality significantly.
- Watabou explicitly says he is moving away from strict GeoJSON because it felt too rigid and awkward.

### Why this matters
This post gives three high-value signals.

1. Village and city generation are not isolated experiments; Watabou reuses successful peripheral logic across tools.
2. Export/viewer format is part of the design loop, not a side concern.
3. Edge incompleteness outside the generated bounds is a known weakness, not an accidental artifact.

### Practical interpretation
For our work, the most important point is the outskirts-building placement change. Watabou effectively says:

- central urban tissue can use one grammar
- semi-rural edge tissue should use a looser grammar
- that grammar may legitimately come from the village generator rather than the city generator

That aligns very strongly with our recent periphery work and suggests that a future `outer_building_grammar` layer would be more faithful than treating all districts with one frontage logic.

## Confirmed Patreon Notes: Village Generator 1.2.0
The recovered `village-1-2-0-38498864` post is important because it shows Village Generator becoming a more explicit product rather than just an algorithm experiment. It adds parameterization, a stronger visual layer, and a clearer statement of what still does not work well.

### What Watabou says directly
- A new default visual style was added, intended to resemble typical TTRPG local maps.
- Relief visualization was added using something like hachures or elevation strokes.
- Relief strokes differ by visual style and are disabled in minimalist mode.
- A context menu now exposes features that previously relied more on hotkeys.
- Explicit generation parameters were added:
  - map size
  - population density
  - water mode
- Map size affects the average settlement size spawned on the map.
- Population density affects both:
  - the number of secondary roads
  - the number of buildings per unit length along those roads
- Water was made into an explicit parameter family, with room for future options.
- Port areas were added when a layout allows it:
  - piers are placed inside the village border
  - piers are connected to the rest of the village
  - buildings are placed along the shore
- Village renaming became directly interactive.
- Map rotation was added.
- POIs were still postponed because Watabou had not found a good way to place descriptions without overloading the map.
- Trees became a likely next experiment despite earlier reluctance to add rural detail.
- Watabou explicitly says the current water results are still unsatisfying:
  - coasts are mostly OK
  - many rivers are boring or weird
  - he wants better options such as islands and river mouths

### Why this matters
This post sharpens several earlier conclusions.

1. Population density is not cosmetic. It is a structural control over both circulation branching and frontage intensity.
2. Port areas are not just shoreline decoration. They are a connected sub-layout with their own attachments and shore buildings.
3. Relief is part of the cartographic reading layer even when the generator itself remains fairly abstract.
4. Watabou is willing to expose higher-level generation knobs once the underlying morphology is stable enough.
5. Rivers remained a known weak spot even after water support shipped, which is useful because it confirms how hard they are algorithmically.

### Practical interpretation
For our work, the strongest signals are:

- settlement parameters should ideally map to actual morphology levers, not only cosmetic variation
- `population_density` is a useful precedent for jointly steering road branching and frontage packing
- `port_area` deserves to be treated as a distinct periphery and shoreline grammar, not just a tag
- terrain/relief overlays can meaningfully improve readability without requiring full simulation
- POI systems need a display strategy, not only generation logic, or they will overload already dense maps

## Confirmed Patreon Notes: Trees / Woods Update
The recovered trees-update post is important because it exposes a real cartographic tension in Village Generator: once environmental context becomes richer, the map scale itself becomes a design problem.

### What Watabou says directly
- One planned Village Generator update feature is trees.
- Watabou distinguishes two broad ways of drawing woods:
  - as individual trees
  - as homogeneous wooded areas with texture cues
- He tried both approaches and did not find a perfect or even universally acceptable look.
- In one direction the wooded areas looked too much like moss.
- In the other direction individual trees created too much visual noise.
- Watabou's diagnosis is explicit:
  the village maps exist at an awkward middle scale where neither approach cleanly fits.
- Trees are drawn differently in different visual styles.
- Woods are slow both to generate and to draw.
- If optimization fails, Watabou is willing to leave them disabled by default.
- Adding trees creates a second-order content problem:
  once woods are present, the viewer starts expecting the rest of rural fabric too, especially:
  - farm fields
  - crofts
  - hedges
  - wells

### Why this matters
This post gives three strong signals.

1. Cartographic scale can invalidate otherwise good rendering ideas.
2. Environmental detail has performance cost in both generation and drawing.
3. Adding one layer of rural context raises expectations for adjacent layers, so environmental richness tends to cascade.

### Practical interpretation
For our project, the key lesson is that context detail should not be treated as a free visual upgrade.

Once we add forests, groves, fields, or hedges around settlements, we inherit three obligations:

1. decide the target map scale and drawing grammar clearly
2. budget for generation and render cost
3. decide how much surrounding rural fabric must exist before the result stops feeling selectively incomplete

## Confirmed Patreon Notes: Trees, Customizable Palettes, Islands
This recovered update is important because it shows Village Generator growing in three directions at once: optional environmental detail, style-level customization, and broader water topology.

### What Watabou says directly
- Trees shipped, but are still disabled by default because generation is still not fast enough.
- A `Show trees` submenu was added instead of enabling woods universally.
- Customizable palettes were added.
- In Village Generator, palettes are JSON files rather than SVG files.
- Watabou explicitly notes that different styles require different palettes.
- Loading a palette made for a different style will have limited effect.
- A new water configuration type was added: `island`.
- Generated islands are acknowledged as not very realistic, but aesthetically pleasing.
- A new visual style was added: `Calligraphy`.
- Land edges were redrawn and street generation was optimized.
- Early POIs already existed internally, but were not exposed yet; their names could be seen in the browser console.

### Local JSON evidence
The palette JSON files supplied in `D:\Programms\Max\JSON\` reinforce Watabou's statement that palettes are style-specific rather than universal.

Examples:
- [night.json](D:/Programms/Max/JSON/night.json:1) uses terrain and water-family keys such as `ground`, `hachureLight`, `waterShallow`, `waterDeep`, `forestDark`, `forestLight`.
- [calligraphy_ink.json](D:/Programms/Max/JSON/calligraphy_ink.json:1) uses a very different schema centered on `white`, `light`, `dark`, `black`, and stroke weights such as `strokeUltra`, `strokeThin`, `strokeNormal`, `strokeThick`.
- [minimalist_night.json](D:/Programms/Max/JSON/minimalist_night.json:1) uses a reduced key set such as `paper`, `ink`, `water`, `forest`, `road`, and `forestAlpha`.

This strongly suggests that "palette" in VG is not just a list of colors. It is partly a rendering contract for a specific style family.

### Why this matters
This post strengthens four broader conclusions.

1. Optional detail layers can be shipped behind toggles when performance is not yet good enough.
2. Style systems often need style-specific data contracts rather than one global theme schema.
3. Water topology is still expanding beyond `coast` and `river`; `island` is not just a visual novelty but a new settlement condition.
4. Internal semantic generation can precede public UI exposure.

### Practical interpretation
For our project, the main lessons are:

- if a layer is expensive, it is acceptable to keep it opt-in until the cost is under control
- if we support multiple map styles, we should not assume one universal palette schema will fit them all
- `island`, `shoreline`, and other site archetypes should be treated as separate generative situations, not only parameter flags
- POIs can exist internally before we finalize player-facing visualization and interaction

## Confirmed Patreon Notes: Style Settings, Forest Styles, SVG Export
This recovered update is important because it shows Watabou consolidating the Village Generator product surface, not just extending features. He removes underused styles, restructures styling UX, and adds vector export with explicit limitations.

### What Watabou says directly
- The old `Calligraphy`, `Scribble`, and `Minimalist` styles were removed.
- The removal was intentional to make further progress easier.
- User feedback suggested those styles were mostly not needed, though printer-friendliness still mattered.
- Forests now have three selectable styles:
  - `Simple`
  - `Cotton`
  - `Blobs`
- `Blobs` became the new default tree style.
- The new forest styles still have many internal parameters and are expected to keep evolving.
- The old `Palette` dialog was replaced in practice by a more comfortable `Style settings` dialog.
- The new dialog includes four preset styles:
  - `Default`
  - `Night`
  - `Outlines`
  - `Minimal`
- Custom styles can now be authored without manually editing JSON.
- Style values are saved and restored automatically on startup.
- SVG export was added.
- SVG export is acknowledged as incomplete relative to on-screen rendering:
  - no title
  - no lights
  - only the default tree style is supported

### Why this matters
This post gives several strong product and architecture signals.

1. Watabou is willing to delete features when they block cleaner forward motion.
2. Styling is being reframed from raw palette editing toward higher-level style presets and settings.
3. Export parity is not all-or-nothing; useful export can ship before full fidelity exists.
4. Tree rendering remains an evolving subsystem with multiple grammars rather than a settled asset choice.

### Practical interpretation
For our work, the important lessons are:

- not every experimental visual mode should survive into the long-term surface area
- style customization works better when expressed as user-facing presets and settings, not only raw schema editing
- SVG or other export targets can be accepted as partial views of the generator as long as their limitations are explicit
- environmental layers like forests may need multiple rendering grammars before one becomes stable enough to canonize

## Confirmed Patreon Notes: Procgen Mansion Integration, Wilderness, Optimization
This recovered update is important because it shows Watabou connecting generators together and using mode switches to repurpose one generator for adjacent use cases instead of always building a new dedicated tool.

### What Watabou says directly
- Any building on a Village Generator map can be opened in Procgen Mansion through the context menu.
- At the time of the post, Village Generator buildings were still rectangular on the map.
- Watabou explicitly says that rectangular ground plans produce boring floor plans in Procgen Mansion.
- As an interim step, he allows more intricate ground plans in Procgen Mansion while still correlating dimensions with the map building size.
- He plans to add similar integration later for city and neighbourhood generators.
- For city and neighbourhood generators, he intends to reproduce buildings in stricter accordance with their map shape.
- He notes that in theory street-facing entrances could also be preserved, but he is not sure it is worth the effort.
- The new `Wilderness` option works by hiding buildings, secondary roads, and piers.
- Fields are not hidden automatically because the mode may also be useful for distant village outskirts rather than pure wilderness.
- Watabou explicitly says the feature was cheap to implement and could be removed later if it proves unhelpful.
- During debugging he ran the generator many times and discovered that some cases were taking up to a couple of seconds.
- He optimized the generator so that generation became much faster.
- He also says clearly that drawing is still the slower part.

### Why this matters
This post gives several strong engineering signals.

1. Cross-generator interoperability matters, but exact geometric fidelity can be staged.
2. A new use case does not always need a new generator; sometimes a visibility/filter mode is enough.
3. Debugging and repeated generation are valuable performance probes because they surface pathological cases.
4. Generation cost and drawing cost should be treated as separate optimization targets.

### Practical interpretation
For our project, the most useful lessons are:

- if we ever bridge city/village maps to building-scale content, a good first step is size and frontage plausibility, not perfect polygon fidelity
- "wilderness" or "outskirts only" views can be implemented as layer suppression modes before building separate generators
- we should profile generation and rendering separately because a fast layout pass can still feel slow if the map draw step dominates
- some low-cost feature experiments are worth shipping as reversible options instead of waiting for perfect justification

## Confirmed Patreon Notes: Perilous Shores and Village Generator Integration
This recovered update is important because it turns cross-tool linkage from a local convenience feature into a state-transfer workflow. The key enabler is not the clickable integration itself, but permalink-based persistence.

### What Watabou says directly
- Perilous Shores can open a village directly in Village Generator by clicking a settlement.
- The Perilous Shores side of the integration was easy.
- The Village Generator side took much longer because permalinks had to be implemented.
- Permalinks were valuable not only for integration but also because they enabled saving and restoring villages.
- Village Generator now has two distribution variants, with different permalink UX on itch.io versus the standalone web version.
- SVG export adopted a new method.
- The new SVG method reduced the code by almost 1K lines.
- The new SVG method also improved export coverage:
  - `simple` trees export
  - `cotton` trees export
  - lights export
  - title export
- The displayed village population number can now be edited manually.
- In Perilous Shores, settlements and dangers no longer spawn on map edges.
- Perilous Shores now generates fewer settlements and dangers on average.
- Perilous Shores gained some additional style controls, including shallow-water bands, clutter scale, and forced tree appearance.

### Why this matters
This post gives several strong system-design signals.

1. Cross-generator integration often depends on stable shareable state representations, not just UI hooks.
2. Persistence and interoperability can justify infrastructure work that a single feature would not.
3. Export pipelines benefit from internal simplification, not only from adding more feature cases.
4. Edge placement rules matter for legend-to-map trust and content readability.
5. Some displayed data is product-facing fiction rather than a hard simulation output, and Watabou treats that as acceptable.

### Practical interpretation
For our project, the important lessons are:

- if we want cross-tool or cross-scene interoperability, canonical shareable layout state is probably the prerequisite
- export improvements should be pursued partly by simplifying the export architecture, not only by patching missing cases
- content should avoid spawning near edges when that harms legibility or makes legend references ambiguous
- some user-facing numeric values can be editable presentation metadata rather than rigid derived truth

## Confirmed Patreon Notes: Improved Fields, Improved Roads, Persistent Options
This recovered update is important because it is one of the clearest descriptions of Watabou refining settlement morphology through local interaction rules rather than broad algorithm replacement. It gives explicit logic for how fields, trails, houses, and road patterns are allowed to coexist.

### What Watabou says directly
- Fields were heavily reworked because they were too often overlapped by buildings and trails.
- No more than one house is allowed inside any given field.
- If more than one house would occupy a field, the field is discarded rather than the houses.
- Fields in denser central areas are now smaller than fields near the edges.
- More precisely, field size now varies with local population density.
- This smaller-field rule serves several goals:
  - filtering invalid fields without leaving giant holes
  - making central fields read more like crofts
  - introducing non-random size variation
- If a trail intersects a field, the trail is truncated at the intersection.
- If a trail used to end in a house, the house is moved to the new trail endpoint and aligned to the field edge.
- Generation was tuned to produce fewer badly shaped fields.
- Triangular, sector-like, or insufficiently compact fields are discarded.
- Fields still align mostly to the main road and water edges, but farther from the center they begin to align in circles around the center.
- A river-side field-spawn bug was fixed by correcting the earth-bounds calculation.
- Roads were made more diverse with:
  - fewer crossroads
  - more T-junctions
  - newly introduced right-angle turns
- Road diversity is especially visible when roads wiggle less.
- Villages became more compact and less regular.
- "Lonely houses" had become too numerous.
- To reduce them, Watabou:
  - decreased the number of outgoing trails
  - increased average trail length so they more often leave the map entirely instead of terminating in isolated houses
- Additional style/rendering tweaks included:
  - `Planks` as a style parameter for piers and bridges
  - shadow parameters for color, length, and angle
  - more even hachures
  - furrows drawn as dashed lines
  - smoother water details
  - more diverse island shapes
- Most generator options became persistent.
- POIs still existed internally, but display remained unsolved.

### Why this matters
This post gives several very strong design signals.

1. Watabou resolves many morphology problems with local veto and repair rules, not only by redesigning the whole generator.
2. Agricultural tissue is density-sensitive and should not be treated as uniform background fill.
3. Trails, fields, and houses need explicit conflict-resolution logic.
4. More realistic-feeling village roads can come from topological bias shifts such as fewer crossroads and more T-junctions.
5. Edge artifacts such as too many lonely houses can be controlled indirectly by changing trail frequency and trail continuation.

### Practical interpretation
For our work, the most important lessons are:

- outer rural fabric should have explicit conflict rules against roads, buildings, and pockets
- density-dependent field or fringe parcel size is a powerful way to avoid uniform procedural texture
- bad-shaped generated parcels should often be discarded rather than forced to survive
- road character can be improved by topological biasing, not only by curve/noise changes
- isolated peripheral pockets can be reduced either by pruning them directly or by making their feeder routes continue beyond the playable map

## Confirmed Patreon Notes: Visual Grammar, Tags, and Non-Square Future
This recovered update is important because it shows Watabou refactoring visual grammar and generator controls together. A large part of the work is still "visual", but it changes how styles are authored and how generation intent is expressed.

### What Watabou says directly
- Tree rendering was revised again:
  - `Simple` trees were altered instead of removed
  - `Cotton` trees were made fluffier and more irregular
  - a new `Improved` tree method was added
- In the `Improved` method, tree groups are layered:
  - outer trees are drawn normally
  - mid-interior trees are muted
  - deep interior becomes a solid blob
- `Light forest` and `Dark forest` were replaced by a single multi-colour `Foliage` parameter.
- Trees were made smaller relative to houses.
- Tree shadows now vary in length.
- Roof rendering changed:
  - only one roof colour is now required
  - unlit roof colour is derived from the roof colour and shadow colour
  - more than one roof colour can be specified
  - a separate roof-hatching colour exists
  - roofs now fake perspective through a `Slope` parameter
- Relief visualization expanded:
  - hachures remain
  - `Grass` was added
  - `Contours` was added
- All three relief methods are based on shapes drawn along isolines.
- Isolines are now built more evenly to avoid overlap.
- `Ground`, `Light hachures`, and `Dark hachures` were merged into a multi-colour `Ground` parameter.
- The map parameters dialog was replaced with a `Tags` dialog.
- Example tags include:
  - `island`
  - `farmland`
  - `uncultivated`
  - `organic`
- `farmland` increases field spawning.
- `uncultivated` prevents fields from spawning rather than merely hiding them.
- `organic` forces roads to follow relief more closely.
- Map rotation was removed.
- Watabou explicitly says rotation had to go in order to support non-square maps in future updates.
- Field colours can now be multi-colour as well.
- Two new preset styles were added: `Hot` and `Cold`.
- The default map size changed from former `small` to `medium`.

### Why this matters
This post gives several strong design signals.

1. Visual systems are increasingly built around multi-colour families and derived values rather than many isolated single-color knobs.
2. Generator controls are moving from raw parameter toggles toward semantic tags.
3. Some "display-only" choices such as rotation can legitimately be removed when they block deeper geometric capabilities.
4. Environmental rendering is becoming layered and hierarchical, not just stamp-based.

### Practical interpretation
For our project, the strongest lessons are:

- style systems become easier to evolve when they use grouped colour families and derived shading rules
- semantic tags can express generation intent better than narrow checkbox-style parameter grids
- hiding a feature and forbidding its generation are different operations and should remain distinct
- occasionally a pleasant UI feature should be removed if it blocks more important structural capabilities later

## Confirmed Patreon Notes: Village Square, Orchards, Civic Anchor
This recovered update is important because it introduces an explicit civic-space anchor into village morphology and adds a more nuanced rural-parcel transformation rule.

### What Watabou says directly
- A new `village square` feature was added.
- The square is generated by:
  - finding a place with high population density, often on the highway
  - creating a reasonably sized circle there
  - distorting that circle slightly
- If the square does not overlap water, a centerpiece is added.
- The centerpiece can be a large tree or a well.
- The intended reading is an empty roundish place with roads or trails radiating from it and houses around it.
- Roughly half of generated villages include a square.
- A `no square` tag was added to suppress the feature.
- Fields overlapped by one or more houses are now turned into `orchards`.
- Orchards usually use rows of smaller trees.
- Irregular orchard plots use more chaotic tree placement.
- Orchards are explicitly intended to read as more civilized than woods.
- A `no orchards` tag can suppress orchard generation.
- Orchards can also be hidden separately without changing the rest of the map.
- Road line thickness is now separately configurable for highways, secondary roads, and trails.
- Road and field outlining now support `none`, `hard`, and `soft`.
- Water can now be rendered with band counts to create gradient-like treatment.
- All tree methods except `Improved` were removed.
- `Improved` trees became faster but were still not considered fast enough.
- Context menu and style dialog were reorganized.

### Why this matters
This post gives several strong morphology and UX signals.

1. Watabou is willing to add explicit civic anchors even in small settlements when they help readability.
2. A generated overlap does not always mean discard; sometimes it means transform one land-use type into another.
3. Tags continue to serve as coarse intent controls over meaningful morphology choices.
4. Visual controls are becoming more granular where they support map hierarchy rather than just decoration.

### Practical interpretation
For our project, the strongest lessons are:

- small settlements can benefit from one readable civic-space anchor even when they are otherwise loose and organic
- conflicts between houses and rural parcels can resolve via semantic conversion, not only veto or deletion
- orchards are a useful intermediate tissue between wilderness, fields, and domestic space
- not every overlap should be treated as an error; some should produce a new, more plausible category

## Confirmed Patreon Notes: Non-Square Maps, Isolated Villages, Dead-End Roads
This recovered update is important because it expands Village Generator's site and road archetypes in a genuinely structural way. It also confirms again that Watabou will remove or replace older defaults when a stronger morphology family appears.

### What Watabou says directly
- Non-square maps were added after substantial implementation and debugging work.
- Village maps can now be generated in portrait and landscape orientations.
- Width and height can be entered explicitly.
- The old `small`, `medium`, and `large` tags were replaced by a size drop-down list.
- Two new settlement-road tags were added:
  - `isolated`
  - `dead end`
- `isolated` villages have no highway at all.
- `dead end` villages do include a highway, but it terminates at a village square near the center.
- Watabou says `dead end` makes particular sense for coastal villages.
- He explicitly says he likes isolated villages enough that they might become the new default, replacing the old road configuration.
- Crossroads for two intersecting major roads were considered but postponed because they were harder than expected.
- New visual controls were also added:
  - tree shape with `Cotton` and `Spiky`
  - roof type with `Gable` and `Hip`
- Bridges were given slightly more detailed drawing.

### Why this matters
This post gives several strong design signals.

1. Map aspect ratio is a structural generation parameter, not only a viewport choice.
2. Road-network archetypes can define whole settlement families.
3. Watabou is willing to promote a new morphology pattern into the default if it produces better settlements.
4. Some seemingly obvious layout archetypes, such as true crossroads villages, remain hard enough to postpone.

### Practical interpretation
For our project, the strongest lessons are:

- layout bounds and aspect ratio should be treated as real generation inputs where settlement scale or site shape matters
- `isolated`, `through-road`, and `dead-end` are meaningful morphology classes, not just minor tags
- road termination at a focal space is a strong pattern, especially for coastal or edge-constrained settlements
- not every desired archetype is cheap; crossroads or multiple-major-road logic may need dedicated design rather than incremental tweaking

## Confirmed Patreon Notes: Ponds, Grove, Improved Fields and Woods
This recovered update is important because it extends Village Generator with another kind of local anchor, strengthens the radial reading of farmland, and introduces a deliberate inversion of normal tree-placement behavior.

### What Watabou says directly
- A new `pond` tag was added.
- Ponds are small central water features.
- Usually there is one round pond, but sometimes there are two or three, and sometimes they are more irregular.
- Larger off-centre ponds can read like the edge of a lake or fjord.
- Piers are never created on ponds.
- Watabou says ponds look best when closely surrounded by trees.
- Farm-field generation was cleaned up and improved.
- Fields are now grouped together more strongly than before.
- In small villages, fields are often concentrated on one side.
- Fields more often read as sectors centered on the village.
- Watabou explicitly says this is probably not very realistic, but it looks nice and may be toned down later.
- Some fields now have curvilinear edges.
- Furrows are still straight because curved furrows are too difficult.
- The old `Spiky` trees were replaced by `Conifer` and `Palm`.
- The new `grove` tag reverses normal tree-placement behavior:
  trees are pushed close to buildings while map edges stay emptier.
- Woods edges were made much more chaotic using domain warping on the noise field.
- A new `highway` tag was added.
- One of `highway`, `dead end`, or `isolated` is now always selected.
- Isolated villages were made more common.
- A new `Flat` roof type was added.
- Large flat-roof buildings get a dome instead of a tower.
- The `Hot` preset was replaced by `Sand`.
- Island villages are now correctly exported as JSON.

### Why this matters
This post gives several strong design signals.

1. Small central water features can function as focal-space alternatives to squares.
2. Farmland arrangement is being shaped toward stronger composition, even when strict realism is relaxed.
3. Environmental generators can meaningfully invert their own default behavior to create a new settlement feel.
4. Road-archetype tags have matured into a mutually exclusive, always-on classification layer.
5. Noise warping is being used to break up overly smooth natural boundaries.

### Practical interpretation
For our project, the strongest lessons are:

- focal anchors do not have to be civic plazas; ponds and similar small environmental centers can also organize settlement reading
- field layouts can be compositionally biased toward sector or side-cluster arrangements when that produces clearer silhouettes
- a tag like `grove` shows that inverting a placement rule can create a whole new morphology family
- some tag groups should be treated as explicit mutually exclusive choice sets, not just additive checkboxes
- natural-edge quality often needs an extra noise-warping or breakup pass to avoid over-clean boundaries

## Confirmed Patreon Notes: Village Generator 1.5.2, Improved Rivers and Bridges
This recovered update is important because it shows Watabou replacing an unsatisfactory subsystem wholesale instead of continuing to patch around it. It also clarifies how strongly rivers and bridges define settlement interaction with water.

### What Watabou says directly
- Watabou rewrote the river-related logic from scratch rather than refactoring the old implementation.
- Older rivers looked like slightly bent stripes.
- The new rivers meander more convincingly and usually turn more than once per map.
- Rivers are now narrower on average.
- If the desired effect is a very wide water body, Watabou suggests using the coast template instead.
- Narrower rivers often cannot host piers.
- Watabou explicitly says that this is acceptable because riverside villages without piers can still feel right if bridges are present.
- Rivers now follow relief, or more precisely relief is made to follow rivers.
- This prevents contour lines from running into water in implausible ways.
- Secondary roads can now cross rivers, creating secondary bridges.
- Secondary bridges are visually simpler and narrower than major bridges.
- Multiple bridges on one map are now possible.
- A highway can cross a river more than once, creating multiple large bridges.
- Bridge angles are now forced to be as close to right angles as possible.
- Bridges now cast shadows on the water.
- Rectangular village squares can now appear sometimes, though round squares remain more common.
- A random style preset option was added, though Watabou says random styles usually do not look very good.

### Why this matters
This post gives several strong design signals.

1. Some subsystems become so messy that replacement is better than incremental repair.
2. Rivers are not just another water shape; they are circulation-defining structures.
3. Hydrology and relief need to agree topologically, even if one is really derived from the other.
4. Bridge hierarchy matters: major and secondary crossings should not look or behave the same.
5. The absence of piers can be correct if another interaction channel, such as bridges, is strong enough.

### Practical interpretation
For our project, the strongest lessons are:

- if river morphology becomes too compromised, a rewrite of the river pass can be more rational than endless patching
- water interaction should be expressed through multiple crossing types, not just one generic bridge
- relief and water should be generated as a coherent pair so contour/shore contradictions do not leak into the final map
- coastal logic and river logic should remain distinct archetypes instead of being collapsed into one wide-water setting
- a map can feel connected to water through crossings alone even without docks or piers

## Confirmed Patreon Notes: Plans for the Village Generator
This recovered planning post is important because it makes Watabou's near-term design priorities explicit. Unlike retrospective changelogs, it shows which unsolved morphology problems he himself considered worth pursuing next.

### What Watabou says directly
- He wanted to expand water beyond the four existing archetypes:
  - `coast`
  - `river`
  - `island`
  - `pond`
- He specifically calls out possible future land-water configurations:
  - river island
  - bayou
  - river mouth
  - confluence
  - settlements standing almost completely in water, Esgaroth-style
- He wanted to add `cliffs`.
- He explicitly notes that villages usually sit on relatively even ground, but that this can make maps look visually empty.
- He describes the intended cliffs as not "real" cliffs, but essentially fancy contour lines.
- He also says that to implement cliffs properly, all map objects would need to interact with them:
  - roads should go around them
  - houses should not overlap them
  - by implication, other generated objects would need similar compatibility rules
- He wanted to add `palisades`.
- He says palisades are not theoretically hard, but raise many morphology questions:
  - generate the village first and then wrap it, or generate around the wall
  - how many roads should pierce the wall
  - what gates should look like at village scale
- He intended to implement one of these three directions next, not all at once.

### Why this matters
This post gives strong signals about Watabou's own perceived frontier.

1. After stabilizing the core village generator, he saw the next big gains in richer water archetypes, relief barriers, and low-scale fortification.
2. He treated cliffs as a cross-cutting interaction problem, not just a visual overlay.
3. He recognized palisades as a morphology-order question, not merely an object-placement problem.
4. He still preferred focused iteration: one substantial direction at a time.

### Practical interpretation
For our project, the strongest lessons are:

- once the base settlement grammar is solid, the next leverage often comes from new site archetypes rather than endless tuning of the same archetypes
- cliffs, scarps, and similar relief barriers should be treated as constraint carriers that affect roads, parcels, and buildings
- defensive enclosures at small scale require deciding whether they are emergent wrappers or primary shapers
- it is often better to deepen one morphology family per iteration than to broaden three at once

## Confirmed Patreon Notes: Confluence, Estuary, District, Ruins
This recovered update is important because it partially fulfills the earlier planning post: Watabou extends the water-archetype family, improves shoreline morphology, and introduces a way to generate settlements that read as fragments of something larger.

### What Watabou says directly
- Coasts were reworked to use coves and rarer headlands instead of unrealistically straight shores.
- Straight shores can still appear as degenerate cases.
- A new `confluence` tag was added for villages at river junctions.
- A new `estuary` tag was added for villages where a river enters a much larger water body.
- Watabou says an estuary is mechanically a combination of a regular river and a bay.
- Bridges near confluences still tend to cross at imperfect angles and this remained an acknowledged problem.
- Tree bands now have a slight vertical offset to improve perceived three-dimensionality.
- Palm trees were revised to look more like palms.
- Conifer shadows were redesigned around a jagged-triangle logic instead of duplicating the outer silhouette.
- A new village-square centerpiece type was added: a tower.
- Village squares now align with highways or dead-end roads to avoid oblique highway entry into the square.
- Piers are now drawn as tiny planks like bridges.
- Field furrows are now slightly curvilinear for a more organic overall look.
- PNG title outlining was fixed.
- Road branching bugs around bridges and docks were reduced.
- More buildings are now spawned on river and pond banks.
- A new roof style `ruin` was added.
- The new `district` tag makes a village look like a district or fragment of a larger settlement.
- Watabou says `district` mainly affects building density and crossroads.
- He suggests combining `district` with tags such as `uncultivated` and `dense`.
- He planned to take a break from VG afterward and return later to cliffs and palisades.

### Why this matters
This post gives several strong design signals.

1. Planned archetype expansion translated directly into new water families like `confluence` and `estuary`.
2. Partial-settlement generation is treated as a legitimate morphology mode, not just a cropping artifact.
3. Alignment rules between civic anchors and major roads matter enough to warrant dedicated cleanup.
4. Waterside settlements gain identity not only from water shape, but from extra bank population and crossing complexity.
5. Ruins are implemented as a roof/wall rendering grammar rather than a separate generator.

### Practical interpretation
For our project, the strongest lessons are:

- `confluence` and `estuary` are worth treating as separate site archetypes if we deepen water logic
- a `district` or `partial_settlement` mode can be a useful way to represent edge fragments without generating a whole new city
- anchor-road alignment needs explicit cleanup rules when major connectors meet focal spaces
- ruin states can be represented as an alternate building grammar layered onto existing layouts
- shoreline quality often improves from deliberate shape motifs like coves and headlands rather than generic irregularity

## Confirmed Patreon Notes: Spotlight, Improved Roads, Thicket
This recovered update is important because it shows Watabou using rendering and local road refinements together to improve map composition. It is a good example of how presentation and morphology support each other rather than living in separate phases.

### What Watabou says directly
- A new `Spotlight` feature was added.
- Spotlight applies a soft radial gradient that brightens the focus area and darkens the periphery.
- By default the spotlight is placed at the point of maximum population density.
- It can also be centered on the map or shifted toward a map edge according to the shadow angle.
- The spotlight uses the `shadow color` parameter for darkening and its complementary color for highlighting.
- Lightening and darkening intensities are independently adjustable.
- Spotlight size is configurable.
- Watabou says the main purpose of spotlight is to fight the monotony of empty spaces on a map.
- He also says some kind of ground clutter would help even more.
- Roads now merge into each other instead of merely bumping together.
- These merges can be disabled because Watabou considers them partly a style choice.
- Some larger buildings now connect to adjacent roads via explicit `driveways`.
- Watabou says connecting every building looked wrong, too suburban.
- Driveways can be disabled separately.
- Roads now resist going uphill and downhill, preferring isolines depending on slope steepness.
- Watabou was not fully sure yet whether the new road networks were actually better.
- A new color parameter `Thicket` was added for the inner parts of tree groups.
- Gable-roof hatching was changed to a more rustic look.
- Flat roofs received inner shadows and more detailed ground shadows.
- Trees were made much faster to draw.
- Watabou says he intended to implement palisades next, but got distracted by smaller details.

### Why this matters
This post gives several strong design signals.

1. Rendering can be used intentionally to improve composition where generator content is sparse.
2. Population-density focus is important enough to drive not only morphology but also visual emphasis.
3. Road plausibility is improved through many small local behaviors rather than one large rewrite.
4. Not every plausible detail should apply universally; selective driveways were judged better than blanket application.
5. Performance work on heavy environmental layers remains an ongoing requirement.

### Practical interpretation
For our project, the strongest lessons are:

- visual emphasis layers can be legitimate tools for improving readability when open space would otherwise feel dead
- the densest or busiest area of a settlement can drive not only generation, but also map focus and composition
- local circulation refinements such as merges, driveway connectors, and slope aversion can matter a lot in aggregate
- details that are too universal can shift style accidentally, so optional or selective application is important
- ground-clutter absence is still felt even when lighting or gradients help cover empty areas

## Confirmed Patreon Notes: Palisades
This recovered update is important because it turns one of Watabou's explicitly planned frontiers into a real morphology layer. It also confirms that enclosure logic is not just a decorative ring, but a system that interacts with density, woods, and fields.

### What Watabou says directly
- The only new feature of the update is `palisades`.
- A village surrounded by a palisade is requested via a dedicated tag.
- The enclosure shape depends on the population-density map.
- Sparse villages tend to get smaller enclosures.
- Dense villages tend to get larger-radius palisades.
- The palisade cuts through woods, sometimes leaving some trees inside.
- Watabou says this is not fully sensible, but looks more interesting.
- The same cutting behavior is applied to fields.
- As a result, small fields or orchards often remain inside the enclosure.
- Watabou explicitly says field handling inside palisades is more complex and more glitchy.
- Overlapping fields inside the palisade are still common and intended to be fixed later.
- The palisade tag is not meant to be used with water features.
- But those combinations are still allowed, and can resemble small coastal cities.
- Watabou did not try to polish those mixed cases yet.
- He expected the next update to focus on improvement and bug-fixing for palisades.

### Why this matters
This post gives several strong design signals.

1. Enclosure radius is tied to density logic rather than chosen independently.
2. Walls and fences are treated as cutting constraints that can override existing environmental tissue.
3. Hybrid states inside enclosures are acceptable, including trees, fields, and orchards.
4. Mixed archetype combinations can exist in an unpolished state before they are formally supported.
5. Enclosure work immediately creates new overlap and repair problems, confirming that it is a structural feature, not a cosmetic one.

### Practical interpretation
For our project, the strongest lessons are:

- if we add palisades or light fortifications, they should probably derive from the same density or settlement-pressure signals that drive the rest of morphology
- enclosure should be modeled as a cut-through operator with explicit repair logic for what survives inside and outside
- woods, fields, gardens, and orchards inside enclosures can be good outcomes rather than errors
- water-plus-enclosure combinations should likely be treated as a later supported archetype rather than assumed to work automatically
- enclosures are exactly the kind of feature that need a follow-up bug-fix iteration after the first implementation

## Confirmed Patreon Notes: Palisades JSON and Viewer Follow-Up
This recovered follow-up update is important because it shows the next stage after first implementation: bringing a new morphology layer into export and viewer pipelines, then dealing with second-order consequences in density and road behavior.

### What Watabou says directly
- The original palisade update was missing JSON export and City Viewer support.
- Adding palisade data to JSON was easy because it is just another list of polylines.
- Visualizing palisades in City Viewer was harder because of the 3D step and the viewer's minimalist style.
- In City Viewer, palisades ended up looking more like smooth, low walls than rows of stakes.
- There are no real gates in the viewer version.
- Gates are represented by ordinary houses where roads cross the wall, consistent with Village Generator's own map treatment.
- Watabou expected to improve both walls and gates later.
- A bug that made roads unreasonably curvy was fixed.
- Population density maps are now generated very differently.
- As a result, villages tend to be more densely built.
- Watabou was not yet sure whether the extra density was desirable.
- House drawing was improved across multiple roof/state families:
  - gable roofs
  - hip roofs
  - flat roofs
  - ruins

### Why this matters
This post gives several strong design signals.

1. New structural features are incomplete until export and downstream viewers can represent them.
2. Some geometry can serialize cleanly while remaining visually hard to express in another medium.
3. Population-density maps are a core hidden driver of settlement form; changing them materially shifts the whole village.
4. Road bugs and density-field changes can strongly affect perceived regularity and compactness.
5. Rendering grammar for different building states benefits from deliberate balancing rather than assuming one style will automatically carry the others.

### Practical interpretation
For our project, the strongest lessons are:

- whenever we add a major morphology layer, we should check runtime, export, and secondary viewers together
- polyline-level serialization is often easy; faithful downstream rendering is the harder half
- hidden density fields deserve explicit design attention because they change compactness, enclosure scale, and circulation indirectly
- fixing one circulation bug can expose the influence of the deeper density field immediately
- alternative building conditions like ruins should be held to a comparable visual standard, not left as obvious second-class render modes

## Confirmed Patreon Notes: Ground Shading and Tree-Group Shading
This recovered update is important because it shows Watabou adding another presentation layer that is terrain-aware and object-aware at the same time. It also clarifies how different render layers can intentionally overlap in function.

### What Watabou says directly
- Ground is now drawn with slope-based shading.
- Sun-facing slopes are highlighted and opposite slopes are darkened.
- Watabou explicitly says this functionally duplicates hachures in some sense.
- Unlike hachures, the shading also affects roads and fields.
- The effect strength depends on shadow color.
- In extreme cases, the ground can look overly plastic.
- The feature can be disabled separately.
- Groups of trees are now drawn shaded too.
- Individual trees are not shaded this way; only tree groups are.
- Tree-group shading strength depends on shadow color and shadow length.
- Tree-group shading can also be disabled separately.
- Watabou says he personally finds tree-group shading more universally useful.

### Why this matters
This post gives several strong design signals.

1. Watabou is comfortable with partially redundant render layers if they improve the final reading.
2. Terrain-aware shading becomes more valuable when it applies consistently across roads, fields, and land.
3. Tree masses and individual trees can require different rendering treatment.
4. Rendering layers are expected to remain toggleable because their value depends on style and use case.

### Practical interpretation
For our project, the strongest lessons are:

- it is acceptable for multiple visual layers to convey some of the same terrain information if they do so at different scales or over different map elements
- whole-surface shading can unify roads, fields, and ground better than line-only relief methods
- masses of vegetation may need a different shading language than single trees or single landmarks
- strong presentation layers should usually remain optional because some styles benefit from them more than others

## Confirmed Patreon Notes: Crossroads, Numbered Houses, Dwellings Handoff
This recovered update is important because it revisits a previously postponed morphology archetype and introduces a lightweight annotation layer over generated settlements.

### What Watabou says directly
- A new `crossroads` tag was added.
- It can generate villages at either a full highway crossroads or a T-junction.
- Watabou says this was much harder than expected.
- Even after substantial work, the feature remained glitchy:
  - highway branches can loop back into the original road
  - highway branches can be cut off by secondary roads
- He expected to continue fixing it in the next update.
- House numbering started as a debug feature and then became user-facing.
- Users can mark or unmark individual houses.
- Users can also mark or unmark all houses.
- When all houses are numbered, the ordering is "interesting" but not necessarily convenient.
- Palisade gates can be marked, but central square towers cannot.
- Permalinks do not store house-numbering state.
- Buildings can now be opened in `Dwellings` by double-clicking them.
- As with numbering, this works for gates but not for towers.
- Street lights were made brighter but less obscuring.

### Why this matters
This post gives several strong design signals.

1. Crossroads are a real step up in complexity from other road archetypes and deserve to be treated as such.
2. Annotation layers can begin as debug affordances and evolve into user-facing tools.
3. Not every state associated with a generated map belongs in the core permalink or canonical state.
4. Object categories that look similar on the map may still need different interaction affordances.
5. Cross-tool handoff continues to expand at the building level.

### Practical interpretation
For our project, the strongest lessons are:

- `crossroads` should be treated as its own settlement family with expected cleanup and repair work, not as an easy extension of `through_road`
- lightweight marker or annotation layers can be useful even before a full POI system exists
- we should decide deliberately which user annotations are part of persisted canonical state and which are ephemeral UI state
- gate-like map objects and landmark/tower-like objects may need distinct interaction contracts
- building-level handoff into downstream tools can coexist with a mostly map-scale generator

## Confirmed Patreon Notes: Cotton Tree Shadows, Hide Roads, Forest Export Fix
This recovered update is small, but it still reinforces a few recurring Watabou patterns: visual subsystems keep evolving in tiny passes, layer visibility is treated as a legitimate content mode switch, and export robustness for heavy environmental layers remains a practical concern.

### What Watabou says directly
- Shadows of `cotton` trees were improved.
- Palm-tree shadows were also improved slightly, but mainly for longer shadow lengths.
- It became possible to hide all roads on a map without hiding houses.
- Watabou explicitly suggests this can help depict:
  - a less permanent settlement such as a camp
  - a small wilderness area
- In the other generator mentioned in the same post, a forest-export bug was fixed.
- Watabou is explicit that the fix is assumption-based and not fully verified.
- Maps with forests enabled now export at lower resolution than maps without forests.
- He advises using SVG export if raster resolution is too low or the fix does not work reliably.

### Why this matters
This post gives a few useful signals.

1. Layer suppression is not just cosmetic; it can redefine the perceived settlement type.
2. Small rendering tweaks keep mattering deep into generator maturity.
3. Forests remain one of the heaviest and most fragile content layers in downstream export.
4. Watabou is comfortable shipping a pragmatic export fix while still openly stating its limits.

### Practical interpretation
For our project, the useful lessons are:

- being able to hide roads independently of buildings is a strong mode switch for camps, ruins, fragments, or wilderness-edge scenes
- heavy vegetation layers should be treated as export-sensitive content, not only as on-screen decoration
- some fixes are good enough to ship before they are perfectly understood, as long as the failure mode and fallback are clearly stated

## High-Level Thesis
Watabou's city generation approach is not "historical simulation first". It is "readable, evocative fantasy cartography first", backed by enough structure to make layouts feel coherent. The official generator page says this directly: the method is "rather arbitrary" and the goal is a nice-looking map, not an accurate urban model.

That design choice is important. It explains why the generator is strong at:

- silhouette and map legibility
- recognizable district archetypes
- plausible circulation toward gates, center, walls, and plaza
- strong stylistic output

And weaker at:

- economic simulation
- historical demographic realism
- infrastructural causality
- fully explained morphology from first principles

## Reconstructed Generation Pipeline
Based on `TownGeneratorOS`, the older open-source city generator can be reconstructed approximately like this.

### 1. Seeded radial point field
`Model.buildPatches()` creates a point set arranged in a spiral-like radial distribution. The center point is privileged, while outer points expand away from it with noise.

Practical effect:
- the city already has an inside-out structure before district semantics appear
- the morphology is predisposed toward a strong core and looser outskirts

### 2. Voronoi partitioning
The generator builds a Voronoi diagram from those points and turns regions into `Patch` polygons.

Practical effect:
- wards begin as irregular polygon cells
- the city gets natural asymmetry without losing overall coherence

### 3. Relaxed central wards
The central cells are relaxed several times.

Practical effect:
- the center becomes cleaner and more legible
- core wards are less noisy than outer ones
- map readability improves where the eye naturally focuses

### 4. Optional civic anchors
The model randomly decides whether it wants:

- a plaza
- a citadel
- walls

These are not decorative afterthoughts. They alter downstream circulation and hierarchy.

Practical effect:
- not every city shares the same civic spine
- some runs skew toward fortified morphology
- some runs skew toward an open-core morphology

### 5. Inner city vs outskirts split
Only a subset of patches is considered the actual city. Others become edge or outer territory.

Practical effect:
- the generator has a meaningful urban boundary
- outskirts are not just "last wards"; they are structurally different space

### 6. Curtain walls and gates
If walls are enabled, a `CurtainWall` is built around the selected inner patches, towers are placed, and gates become explicit entrance points.

Practical effect:
- city form gets external articulation
- gates become hard anchors for street logic
- perimeter geometry matters to composition

### 7. Streets from gates to center
`Model.buildStreets()` builds paths from gates toward the plaza or center. It also extends roads outward from border gates.

Practical effect:
- circulation is radial and gate-aware
- the map reads as a city with approaches, not a texture of disconnected blocks
- outer roads matter as compositional spokes

### 8. Junction cleanup and topology optimization
The model contains cleanup passes such as `optimizeJunctions()` and later road deduplication/smoothing-like consolidation.

Practical effect:
- less accidental micro-noise
- fewer ugly corner artifacts
- stronger "drawn map" quality

### 9. Wards are typed after geometry exists
The codebase exposes many ward classes:

- `CraftsmenWard`
- `MerchantWard`
- `Slum`
- `Market`
- `MilitaryWard`
- `AdministrationWard`
- `PatriciateWard`
- `Cathedral`
- `Castle`
- `Farm`
- `GateWard`
- `Park`

This matters because Watabou is not generating a blank city texture. He is assigning role-bearing urban fragments.

Practical effect:
- morphology is semantic
- different parts of the city subdivide differently
- "city character" emerges from ward behavior, not only from color

### 10. Ward-specific subdivision rules
`Ward.hx` shows that different spaces are inset from streets/walls differently and then recursively subdivided into buildings or blocks.

Important signals from the code:
- street widths differ between main street, regular street, and alley
- wall-adjacent or arterial-adjacent building setbacks are handled explicitly
- recursive splitting is used to create finer building grain
- ortho-building logic exists for more rectilinear fragments
- outskirts are filtered probabilistically by density and edge exposure

Practical effect:
- different districts feel denser, looser, straighter, or messier
- outskirts can visibly thin out
- block texture reflects district identity

### 11. Outskirts are deliberately lossy
`Ward.filterOutskirts()` is especially important. It reduces built intensity near less-supported edges and uses road adjacency, neighboring city patches, and probabilistic density to decide what survives.

This is one of the clearest technical clues for Watabou's edge quality:

- the city should not end with a hard procedural cut
- fringe should feel degraded, incomplete, or thinning
- outer morphology should visually "decay" rather than merely stop

### 12. Rendering is a separate aesthetic layer
`CityMap.hx` shows that roads, wards, walls, gates, and special structures are rendered with a clear cartographic hierarchy.

Practical effect:
- generation and drawing are separated
- a lot of Watabou's perceived magic is presentation, not only topology
- silhouettes, line weights, fills, and style presets are first-class

## What This Suggests About Watabou's Real Design Principles
Combining the public code with the recovered Village Generator post, the evidence suggests the following principles.

### Principle 1: Aesthetic plausibility beats strict realism
The target is a city that "looks right" for fantasy use, not a city derived from a simulation model of labor, trade, and chronology.

### Principle 2: The center must read cleanly
Central areas are more curated. Noise is pushed outward.

### Principle 3: Access points should drive form
Gates, roads, plaza, and citadel are not accessories. They shape the whole city.

### Principle 4: District identity must affect geometry
A slum is not just a label on a polygon. It should subdivide and texture differently from a park, market, or farm.

### Principle 5: Outskirts need thinning, bleed, and incompleteness
This is directly relevant to our own work. Watabou's generator does not treat the periphery as a neat last ring. It treats it as a transition zone.

### Principle 6: Rendering is part of generation
The visual hierarchy is integral. If the layout is good but the map language is weak, the result still feels bad.

### Principle 7: Settlement scale can require a different algorithm family
This is the strongest new takeaway from the recovered Patreon post. Watabou did not merely tune MFCG downward for villages. He changed the underlying method.

That implies:
- large cities may benefit from ward/polygon decomposition
- villages and small towns may benefit more from flow-field roads plus density-driven clustering
- "one generator for every settlement scale" is likely the wrong target if morphology quality matters

### Principle 8: Water and terrain-adjacent constraints should enter early
The Village Generator update makes it clear that coastlines and rivers are difficult because they are not superficial overlays. They reshape circulation, clustering, and composition.

### Principle 9: Viewer/export constraints feed back into generator design
The JSON discussion is not just tooling trivia. Watabou cares about what downstream viewers can or cannot express, including border continuation, hills, ravines, and special structures.

### Principle 10: Outskirts deserve a different building grammar
This is now directly confirmed by Patreon text, not only inferred from open-source code. Watabou imported a village-like placement logic into city outskirts because sparse semi-rural edges need a different footprint language than the core.

### Principle 11: Generator parameters should correspond to real morphology controls
The `Village Generator 1.2.0` post makes this explicit. `Population density` changes road branching and building packing, and `water` changes structural site conditions. These are meaningful generative controls, not fake sliders.

### Principle 12: POI generation and POI presentation are separate problems
Watabou postponed POIs partly because he did not yet have a good display strategy. That is a useful warning for us: generating semantic content is easier than presenting it legibly on a crowded map.

### Principle 13: Mid-scale maps are uniquely awkward
The trees post makes this unusually explicit. Some visual solutions that work on battle maps and some that work on regional maps both fail in the middle scale where villages often live.

### Principle 14: Environmental richness is contagious
Once you add woods, the absence of fields, crofts, hedges, and similar rural features becomes much more noticeable. This means contextual detail expands the scope of what the map is expected to explain.

### Principle 15: Optional detail layers should be performance-aware
Watabou is willing to disable woods by default if they are too slow. That is a pragmatic reminder that optional richness should not be allowed to destabilize the base generator.

### Principle 16: Style systems may need different rendering contracts
The palette update and the local JSON samples both point to this. A "palette" is not always a single interchangeable bag of colors; different visual styles may require different keys, stroke assumptions, and shading controls.

### Principle 17: New site archetypes should be introduced incrementally
`Island` appears as a new water configuration even while rivers are still imperfect and POIs are still internal. Watabou expands the generator's site vocabulary step by step rather than waiting for total completeness.

### Principle 18: Internal semantic layers can mature before public exposure
The POIs existed in the browser console before they existed in the user-facing map. That is a useful staging model for feature rollout.

### Principle 19: Prune visual modes aggressively when they impede product clarity
This update makes that explicit. Watabou removed several styles not because they were impossible, but because they were not pulling their weight and were slowing cleaner progress.

### Principle 20: Prefer style presets over raw style editing for most users
The move from palette-centric editing toward style presets and a style-settings dialog indicates that most users want guided configuration, not direct manipulation of low-level style contracts.

### Principle 21: Export features can ship with declared fidelity gaps
SVG export arrived before perfect parity. Missing title, lights, and non-default tree styles were acceptable as an intermediate state because the feature was still useful.

### Principle 22: Cross-generator integration can start with coarse semantic fidelity
The Procgen Mansion integration does not preserve every shape detail or entrance rule from the start. Watabou accepts an intermediate bridge where size correlation matters more than exact reconstruction.

### Principle 23: Some adjacent use cases are better served by mode switches than new generators
`Wilderness` is the clearest example. It reuses the existing village pipeline and hides specific layers instead of spinning up a wholly separate wilderness generator.

### Principle 24: Rendering performance is a first-class bottleneck distinct from generation performance
Watabou says this directly. After optimization, layout generation became fast enough, but drawing remained the slower side.

### Principle 25: Interoperability often requires durable shareable state
The Perilous Shores integration only became practical once Village Generator had permalinks. The important architectural move was not the click action itself, but a stable way to serialize and restore generated state.

### Principle 26: Presentation metadata can be user-editable even when generation is not
Watabou lets users edit the displayed population number without turning population into a directly constrained generator input. This separates authored presentation from procedural causality.

### Principle 27: Edge safety rules improve trust in generated maps
Preventing settlements and dangers from spawning on map edges is a small change, but it directly improves the reliability of legend references and the user's confidence that listed content is findable.

### Principle 28: Local interaction rules are a major source of morphology quality
The fields update makes this explicit. Field-house overlap, trail-field collision, and parcel compactness are all handled by concrete local rules and discard criteria.

### Principle 29: Rural parcel size should respond to settlement density
Watabou ties field size to population density rather than leaving it random or globally constant. This gives both visual hierarchy and better conflict handling.

### Principle 30: Road feel can be tuned topologically
Fewer crossroads, more T-junctions, and selective right-angle turns changed the village feel materially without requiring a whole new road-growth paradigm.

### Principle 31: Edge anomalies can be reduced by extending routes beyond the visible map
Longer trails that more often continue off-map reduce the number of awkward isolated houses. This is a useful trick for making the visible fragment feel like part of a larger world.

### Principle 32: Style parameters work better as families than as many isolated scalars
The move toward multi-colour `Foliage`, multi-colour `Ground`, multiple roof colours, and derived roof shading all point in the same direction: styles become more expressive and more manageable when related values are grouped together.

### Principle 33: Semantic tags can be a better control surface than low-level parameter forms
`Island`, `farmland`, `uncultivated`, and `organic` are concise intent labels that map to meaningful generation behavior. This is a stronger UX pattern than exposing only raw structural toggles.

### Principle 34: Feature removal can be in service of deeper geometry
Rotation was removed not because it was useless, but because it blocked future support for non-square maps. Watabou is willing to trade away a nice interaction when it conflicts with a more important geometric direction.

### Principle 35: Even villages benefit from explicit civic anchors
The village square update shows that a small settlement can be made more legible by intentionally creating one high-density focal space with radiating connections and a simple centerpiece.

### Principle 36: Overlap can be converted into a new land-use type
Turning house-overlapped fields into orchards is a very strong example. Watabou does not always resolve conflicts by deletion. Sometimes he upgrades the conflicting space into a more plausible hybrid tissue.

### Principle 37: Small tags can meaningfully gate major morphology features
`No square` and `no orchards` are simple toggles, but they control major differences in spatial character. This supports the broader case for tag-based intent control.

### Principle 38: Aspect ratio is part of generation, not just presentation
Non-square maps required meaningful generator work. That implies settlement structure, road continuation, and site composition all depend on the actual bounds shape.

### Principle 39: Road-entry topology defines settlement archetype
`Isolated` and `dead end` are not cosmetic options. They change how the whole settlement relates to the wider world and where circulation energy concentrates.

### Principle 40: Better morphology can justify replacing older defaults
Watabou openly considers making isolated villages the new default. This is a useful reminder that defaults are design hypotheses, not sacred configuration.

### Principle 41: Environmental anchors can substitute for civic anchors
The `pond` feature shows that a readable center can be built around a water feature, not only a square or green.

### Principle 42: Some control tags should be mutually exclusive families
`Highway`, `dead end`, and `isolated` now behave like a required archetype choice rather than independent toggles. This is a cleaner control pattern when options represent competing structural families.

### Principle 43: Rule inversion is a valid source of new morphology
`Grove` does not add a new content type so much as invert an existing placement bias. That simple inversion yields a distinctly different settlement feel.

### Principle 44: Natural boundaries benefit from secondary breakup passes
The domain-warped woods edges show that a base noise field is often too clean. A second deformation layer can produce much more convincing organic edges.

### Principle 45: Coherent hydrology may require subsystem replacement, not local patching
Watabou explicitly chose a rewrite for rivers. That is a useful warning sign: once a generator subsystem has become an internal mess, trying to preserve it can cost more than rebuilding it around clearer assumptions.

### Principle 46: River and coast are different settlement conditions
Watabou distinguishes them directly by expected width and by the plausibility of piers. This supports treating them as separate morphology families, not one parameterized water band.

### Principle 47: Bridge hierarchy is part of settlement morphology
Major bridges and secondary bridges differ in cause, shape, and visual weight. Crossing types should reflect road hierarchy.

### Principle 48: Terrain-water consistency is non-negotiable for believable maps
Whether we say the river follows relief or relief follows the river, the important part is that contour logic and water logic must agree in the final composition.

### Principle 49: New morphology gains often come from expanding archetype families, not only polishing existing ones
The planning post shows Watabou looking next at river mouths, confluences, bayous, cliffs, and palisades. That is a move toward richer settlement situations, not just finer polish on the current cases.

### Principle 50: Relief barriers are only useful if every other subsystem respects them
Watabou's cliff note is explicit: roads, houses, and other objects must interact with cliffs. A barrier that only renders visually is not enough.

### Principle 51: Enclosures are generation-order problems
The palisade section makes this clear. A wall is not just another prop; it changes whether the settlement is generated first and enclosed later or structured around enclosure from the start.

### Principle 52: Focused morphology iterations beat parallel ambition
Watabou planned to implement one of the three next directions, not all of them. That is a pragmatic reminder to deepen one frontier at a time.

### Principle 53: Partial settlements are a valid output class
The `district` tag shows that a generated map does not always need to represent a whole settlement. It can deliberately read as a denser fragment of a larger urban fabric.

### Principle 54: Anchor-road alignment deserves explicit cleanup logic
Watabou added a rule so highways and dead-end roads align correctly when they enter a village square. That is another example of local correction materially improving readability.

### Principle 55: Alternate condition states can be rendered as grammar variants
`Ruin` is not a new settlement generator. It is a different building depiction grammar applied to the same underlying kind of map.

### Principle 56: Shoreline archetypes benefit from recognizable motifs
Coves, headlands, estuaries, and confluences are easier to read than generic random coast noise. Named hydrology motifs improve composition.

### Principle 57: Presentation layers can compensate for morphological sparseness
The spotlight feature is explicitly meant to make empty areas feel less flat. This is another reminder that a readable procedural map is partly a compositional image problem.

### Principle 58: Density focus can drive both generation and rendering
Using the maximum population-density point as the default spotlight center shows that one structural signal can inform multiple downstream layers.

### Principle 59: Circulation realism benefits from selective local embellishments
Road merges, selective driveways, and slope reluctance are all small local rules. Together they change how the village network feels without replacing the whole generator.

### Principle 60: Optional detail should be style-sensitive, not blindly global
Watabou rejected driveways everywhere because it looked too suburban. This is a useful warning that a plausible micro-detail can still push the whole map into the wrong genre.

### Principle 61: Enclosures should be driven by the same pressure signals as settlement form
The palisade radius depends on the population-density map. This implies that enclosure is not an afterthought; it is another expression of the same settlement-pressure field.

### Principle 62: Enclosures are boolean cuts plus repair logic
The palisade update makes this concrete. Once the enclosure is placed, woods and fields must be cut, retained, transformed, or repaired. The hard part begins after drawing the loop.

### Principle 63: First-pass support for mixed archetypes can be intentionally rough
Watabou allows water-plus-palisade combinations even though they are not polished. This shows a willingness to let interesting edge cases exist before they become first-class supported templates.

### Principle 64: A structural feature is not complete until it survives the whole pipeline
The palisade follow-up makes this concrete. Generator support alone was not enough; JSON and City Viewer had to understand the new layer too.

### Principle 65: Density fields are one of the most leverage-heavy hidden parameters
Watabou changed density-map generation and immediately altered how densely villages build up. This confirms that density fields are not secondary tuning; they are central morphology controls.

### Principle 66: Cross-surface representation can legitimately diverge while remaining semantically consistent
In City Viewer, palisades became low smooth walls rather than wooden stakes. The exact look changed, but the enclosing semantic role remained.

### Principle 67: Useful render layers may overlap in purpose without being redundant in practice
Watabou says shading partly duplicates hachures, yet keeps both because they act differently across the image. This is a strong reminder that "information overlap" is not automatically waste if the compositional result improves.

### Principle 68: Surface-wide shading can unify heterogeneous map elements
Because shaded ground affects roads and fields as well as terrain, it can bind the whole image together more strongly than relief marks alone.

### Principle 69: Group-scale rendering can differ from instance-scale rendering
Tree groups receive special shading while individual trees do not. That is a useful distinction whenever clustered masses need to read differently from isolated objects.

### Principle 70: Some topology archetypes stay hard even after they become available
The `crossroads` feature is explicitly still glitchy. This is a reminder that supporting an archetype at all and supporting it robustly are separate milestones.

### Principle 71: Debug overlays can mature into useful authoring layers
House numbering began as debug output and then became a user-facing selective marking tool. That is a good pattern for evolving auxiliary map layers.

### Principle 72: Persisted generator state and interaction state are not the same thing
Permalinks do not store numbered-house state. Watabou is implicitly distinguishing core generated content from transient or editorial overlays.

### Principle 73: Layer suppression can create new use cases without new generation logic
Hiding roads while keeping houses is a simple switch, but it changes the reading of the map toward camps, wilderness edges, or less permanent occupation.

### Principle 74: Export fixes for heavy layers can be provisional and still worth shipping
The forest-export fix is openly described as assumption-based and possibly imperfect. This is a pragmatic reminder that pipeline reliability can improve incrementally without pretending the problem is fully solved.

## Implications For Our Godot City Work
This maps cleanly onto the direction we have already been taking.

### What we are aligned with
- We already moved toward explicit periphery pockets instead of a generic shell.
- We already treat outer morphology as a real design layer.
- We already use landmark anchors near approaches.
- We already differentiate periphery visually in `CityMap`.

### What we still can push further
- stronger periphery decay rules instead of static outer polygons
- more ward-specific edge behavior, especially for slums, farms, docks, and gate corridors
- more asymmetry in how roads feed outer pockets
- clearer transition logic between core, secondary, and fringe tissue
- more "edge semantics" such as spill, enclosure, frontage loss, or broken grid behavior
- a possible future split between city-scale generation and village-scale generation instead of forcing one morphology stack to handle both equally well
- earlier environmental shaping for coasts, rivers, and terrain cues instead of treating them mainly as visual context
- a dedicated outer-building placement grammar that can become sparser and more rectangular in semi-rural fringe
- better canonical/export support for data that our runtime map may not render directly today but could need later
- parameter surfaces whose knobs correspond to actual branching, packing, shoreline, or periphery behavior
- a POI presentation strategy before a POI-content explosion
- a deliberate stance on map scale before adding heavier environmental context around settlements
- optional environmental detail layers that can be disabled without harming the base morphology
- style-aware rendering data instead of one forced palette contract for every map mode
- a staged rollout model where internal semantics can exist before UI exposure
- willingness to retire weak visual modes instead of accumulating permanent style baggage
- export targets defined with explicit supported/unsupported feature sets
- cross-generator handoff points defined by clear fidelity goals
- cheap reversible feature modes before committing to whole new generator families
- shareable persistent layout state if we ever want robust links between generators, tools, or viewers
- explicit edge-placement rules for generated content that must remain legible and locatable
- local conflict-resolution and discard rules for overlaps between outer fabric, roads, and pockets
- density-sensitive parcel sizing where fringe and rural structures are involved
- grouped style families and semantic control tags instead of only isolated per-parameter toggles
- willingness to sacrifice local convenience features for more important geometry capabilities
- explicit civic anchors and hybrid land-use conversion rules where small settlements need stronger reading
- settlement archetypes driven by road-entry topology and bound shape, not only district texture
- alternative focal anchors, mutually exclusive archetype groups, and organic-boundary breakup where needed
- distinct hydrology archetypes and bridge hierarchies where water materially shapes circulation
- barrier features and enclosure logic treated as structural constraints rather than late overlays
- partial-settlement modes, condition grammars, and explicit hydrology motifs as first-class content families
- compositional emphasis layers and selective local-circulation embellishments where readability needs help
- density-driven enclosure logic with explicit post-cut repair of interior and exterior tissue
- whole-pipeline support for new layers and deliberate stewardship of hidden density fields
- layered terrain-aware rendering that can overlap with relief marks while serving different compositional roles

### New implication from the recovered Village Generator post
If we ever want hamlets, villages, or roadside settlements in this project, we should probably not derive them by shrinking the current city generator.

The more Watabou-like move would be:

1. generate a hidden terrain or pseudo-terrain scalar field
2. derive a directional field from it
3. grow main and secondary roads with tracker agents
4. use a separate density field to decide where clustering and branching intensify
5. layer POIs after the settlement skeleton is readable
6. keep environmental features like coast or river as upstream constraints, not downstream decals

### New implication from the recovered Village Generator 1.2.0 post
If we expose user-facing generator parameters in our own tools, they should behave more like Watabou's `population density` setting:

- one knob should steer a small cluster of coherent morphology outcomes
- it should not merely recolor or relabel the same layout

For example, an eventual `fringe pressure` or `outer density` control in our project should probably affect:

1. how many side roads reach the outer shell
2. how tightly frontage fills those roads
3. how often isolated pockets survive
4. how visible shore or gate-adjacent subclusters become

### New implication from the recovered trees post
If we add forests, farmlands, or rural clutter around our generated settlements, we should do it as a staged system rather than a single "add environment" pass.

A safer order would be:

1. establish the settlement silhouette and access logic
2. add only the largest environmental masses first
3. verify that the map scale still reads cleanly
4. add secondary rural cues only if the composition still has headroom

### New implication from the recovered palettes/islands post
If we ever expose customizable map themes in our own tools, we should treat them as renderer-specific presets, not a single flat color table.

A safer structure would be:

1. define a base contract shared by all styles
2. allow style-specific extension keys for stroke, texture, shadow, or accent behavior
3. validate presets against the selected renderer/style

### New implication from the recovered style-settings post
If we ever expose map-style customization in our own tools, the UX should probably be layered:

1. a few strong presets for normal users
2. a style-settings surface for guided tuning
3. only then raw schema-level editing for advanced cases

That is a better long-term product shape than exposing only low-level palette data and expecting users to reason about rendering contracts directly.

### New implication from the recovered integration/wilderness post
If we ever connect our city layouts to building-scale or encounter-scale generators, we should define the fidelity ladder up front.

For example:

1. preserve approximate building size and district context
2. preserve frontage orientation where it matters
3. preserve full footprint shape only when the downstream system genuinely benefits from it

That is a better progression than demanding exact reconstruction at the first integration step.

### New implication from the recovered Perilous Shores integration post
If we want a broader procedural toolchain in this project, we should treat `shareable generated state` as infrastructure.

That can mean:

1. stable seeds plus parameter snapshots
2. exportable canonical layout resources
3. URLs, save blobs, or other transportable references between tools

Without that layer, cross-generator integration remains a demo feature instead of a usable workflow.

### New implication from the recovered fields/roads post
If we expand rural or semi-rural morphology around our cities, we should not rely only on one big generation pass. We should introduce small local legality and repair rules.

Examples:

1. discard or reshape parcels that are too thin, too triangular, or conflict with key frontage
2. truncate minor trails when they invade preserved rural patches
3. vary parcel scale by local density or district pressure
4. reduce awkward isolated edge artifacts by letting some feeder paths imply continuation beyond the map bounds

### New implication from the recovered visual-grammar/tags post
If we later expose generation controls for our own maps, a tag-like intent layer may be more durable than a large matrix of low-level checkboxes.

For example, tags like:

1. `river_market`
2. `fortified`
3. `garden_fringe`
4. `uncultivated_edge`
5. `organic_approaches`

would likely age better than a long flat form of unrelated technical flags.

### New implication from the recovered village-square/orchards post
If we later introduce smaller settlements, hamlets, or outer-rural appendages around our cities, we should consider at least one explicit focal-space rule.

That does not require a full "town square" simulation. A useful first step could be:

1. detect a local density focus
2. carve a simple open space there
3. let roads and frontage acknowledge it
4. attach a small landmark or civic marker when the site allows

Also, when houses invade rural plots, a good result may be to convert those plots into:

1. orchards
2. gardens
3. enclosed crofts

rather than simply deleting one side of the conflict.

### New implication from the recovered non-square/isolated-villages post
If we ever build a smaller-settlement generator or edge-settlement mode, we should probably choose road archetype deliberately rather than always assuming a through-road settlement.

Useful archetypes would include:

1. `through_road`
2. `dead_end`
3. `isolated`
4. later, maybe `crossroads`

And for map bounds, we should assume early that portrait, landscape, and irregular framing can all change the best settlement composition.

### New implication from the recovered ponds/grove post
If we later add settlement-side environmental context, we should think in terms of anchor families and bias inversions.

Examples:

1. `square_center`
2. `pond_center`
3. `grove_core`
4. `open_field_edge`

These can each reuse much of the same generator while still changing the perceived identity of the settlement.

### New implication from the recovered rivers/bridges post
If we ever deepen our own water logic, we should split it explicitly into separate morphology families rather than one generic `has_water` condition.

At minimum:

1. `coast`
2. `river_crossing`
3. `river_bank`
4. `island`
5. `pond_center`

And for crossings, we should allow:

1. major bridge aligned to arterial roads
2. minor bridge aligned to secondary connectors
3. cases with no piers but still strong river interaction

### New implication from the recovered plans post
If we turn this research into an implementation roadmap, the highest-value next families after our current periphery work are probably:

1. richer water archetypes
2. relief barriers that actively constrain settlement layout
3. low-scale enclosure logic

In other words, the next gains likely come from new structural contexts, not from endlessly retuning the same default inland settlement.

### New implication from the recovered confluence/estuary/district post
If we later expand beyond whole-city maps, a `district fragment` mode could be valuable for our project too.

That would let us generate:

1. edge quarters
2. riverfront fragments
3. ruined outskirts
4. dense subdistrict inserts

without demanding that every generated artifact represent a full settlement.

### New implication from the recovered spotlight/roads post
If we later improve our own city-map presentation, it is reasonable to use compositional rendering layers that respond to morphology rather than pretending the layout alone must do all the work.

For example:

1. highlight the busiest civic or market area
2. darken or mute unimportant outer empty space
3. add selective connector cues only where buildings are meant to read as anchored to a road

That is especially useful before we have richer ground clutter or full environmental detail.

### New implication from the recovered palisades post
If we later add light enclosures or fortified fringes, the main work will not be drawing the ring. The main work will be resolving what that ring does to everything it intersects.

We would need rules for at least:

1. roads and gates
2. fields and orchards
3. woods and clearings
4. landmarks near the wall
5. mixed water-edge cases

### New implication from the recovered palisade JSON follow-up
If we add a new layout layer in Autobattler, we should audit it across all representations immediately:

1. generator/runtime data
2. canonical saved resource
3. map rendering
4. any secondary viewers or debug tools

Otherwise the feature exists only partially and its design quality will be misread.

### New implication from the recovered shading post
If we later improve our own map readability, we do not need to force one single relief language to do all the work.

A practical stack could be:

1. line-based relief cues for structure
2. broad shading for terrain mass and empty-space composition
3. separate shading rules for large vegetation masses

That layering is closer to Watabou's direction than trying to make one visual channel carry every terrain signal.

## Practical Takeaways
If the goal is "more Watabou-like city generation", the best bets are:

1. Keep the generator morphology-first, not simulation-first.
2. Use approach roads and access anchors to shape edge districts.
3. Make periphery a transition condition, not just another district band.
4. Give every district family its own subdivision logic or at least its own frontage/building behavior.
5. Preserve a clean visual hierarchy:
   core readable first, fringe legible second, texture third.
6. Treat presentation as part of the system, not a polish pass.
7. Do not assume the same generator architecture should serve both dense cities and tiny settlements.
8. For village-scale content, consider a flow-field and tracker-based generator rather than a reduced ward generator.
9. Treat water, map bounds, and export format as structural concerns because they directly affect morphology and downstream readability.
10. Consider a separate outskirts footprint grammar even inside a city-scale generator.
11. Prefer parameters that control real morphology dimensions such as branching, packing, or shoreline occupation.
12. Do not start POI generation until the map has a legible annotation strategy.
13. Treat forests and similar context layers as scale-sensitive systems, not cosmetic overlays.
14. Add optional environmental richness only when performance and adjacent-content expectations are understood.
15. Use style-specific rendering contracts when visual modes genuinely differ in line logic or shading needs.
16. Introduce new site archetypes such as islands as distinct morphology cases, not recolored variants.
17. It is acceptable to keep semantic layers internal until their player-facing presentation is ready.
18. Remove underused visual modes when they complicate the product more than they help it.
19. Offer guided style presets before exposing raw theme contracts.
20. Treat export parity as incremental and document feature gaps clearly.
21. Reuse generators through visibility/mode switches before creating separate sibling tools for nearby use cases.
22. Measure generation and rendering separately; the user only experiences total latency.
23. Define integration fidelity levels explicitly when bridging map-scale and building-scale generators.
24. Invest in stable, shareable generated-state formats before building ambitious cross-tool workflows.
25. Keep generated content away from edges when edge placement undermines readability or legend trust.
26. Allow presentation-layer metadata to be editable when strict simulation control is unnecessary.
27. Improve morphology with local legality, discard, and repair rules instead of expecting one global pass to solve everything.
28. Make rural parcel scale respond to density and settlement proximity.
29. Bias road topology deliberately when you want a different settlement feel.
30. Use off-map continuation to soften visible edge artifacts.
31. Prefer grouped style families and derived values over sprawling lists of isolated color knobs.
32. Use semantic tags when exposing generator intent to users or tools.
33. Remove interaction features when they materially block more important geometry or layout evolution.
34. Add explicit focal spaces when a settlement needs a readable center, even at village scale.
35. Treat some conflicts as opportunities for land-use conversion rather than pure rejection.
36. Use tags to gate large morphology shifts such as squares, orchards, or cultivatedness.
37. Treat aspect ratio and bounds shape as true generator inputs when settlement framing matters.
38. Define settlement families by road-entry topology, not only by decorative or density variation.
39. Be willing to replace default generator assumptions when a new morphology family proves stronger.
40. Use environmental anchors such as ponds when a settlement needs a center but a civic square is not the right fit.
41. Model some generator controls as mutually exclusive archetype families rather than independent toggles.
42. Look for morphology gains by inverting existing placement biases, not only by adding new systems.
43. Add breakup/warping passes to natural edges when primary noise fields read too synthetic.
44. Treat rivers, coasts, islands, and ponds as separate water archetypes with different structural expectations.
45. Preserve consistency between relief and hydrology even if one must be derived from the other.
46. Differentiate bridge types by road hierarchy and settlement role.
47. Rewrite deeply compromised subsystems when patching no longer yields coherent structure.
48. Expand settlement quality by adding new structural archetypes, not only by polishing existing ones.
49. Treat cliffs and similar relief barriers as first-class constraints for every subsystem they touch.
50. Decide explicitly whether walls/palisades wrap an existing settlement or shape it from the beginning.
51. Advance one major morphology frontier at a time when the design space is still uncertain.
52. Support partial-settlement or district-fragment outputs when they serve the use case better than whole settlements.
53. Add cleanup rules where major roads meet civic anchors or water crossings.
54. Represent ruin or degraded states as alternate rendering/grammar layers where possible.
55. Prefer named shoreline and hydrology motifs over undifferentiated random irregularity.
56. Use morphology-aware presentation layers when empty space weakens map composition.
57. Let important structural signals such as density peaks influence both layout and rendering focus.
58. Improve circulation feel through many small local rules before reaching for full rewrites.
59. Apply micro-details selectively so they do not accidentally shift the map into the wrong genre.
60. Drive enclosure size and placement from the same settlement-pressure fields that shape the rest of the layout.
61. Treat walls, palisades, and fences as cut-and-repair systems, not just rings to render.
62. Expect mixed archetypes like water-plus-enclosure to require a second pass before they feel fully supported.
63. Consider a feature incomplete until export, save, and viewer layers can all represent it coherently.
64. Treat population-density fields as first-class morphology controls and monitor their downstream effects carefully.
65. Allow cross-surface visual divergence when semantics remain stable and the target medium demands simplification.
66. Allow partially overlapping render layers when they improve composition across different map elements.
67. Use broad shading when relief information should also bind roads, fields, and open ground together.
68. Differentiate rendering treatment for grouped masses versus isolated instances.
69. Treat crossroads and similar multi-arterial archetypes as high-complexity families that need dedicated repair logic.
70. Let useful debug overlays graduate into optional authoring or interaction layers when they prove valuable.
71. Keep annotation state separate from canonical generator state unless persistence is intentionally required.
72. Use layer suppression as a fast way to unlock adjacent scene types before building separate generators.
73. Treat vegetation-heavy export paths as fragile and provide clear fallbacks such as SVG when raster output degrades.

## Likely Missing From This Reconstruction
Because most Patreon posts were still blocked, this document still probably misses:

- Watabou's own chronological explanation of feature evolution
- exact rationale for later generator changes
- abandoned experiments
- post-specific commentary on why one morphology pass replaced another
- details from newer proprietary or closed iterations that are not present in `TownGeneratorOS`
- confirmation of whether later Patreon posts extended the Village Generator field-and-tracker approach into larger settlements or kept it separate
- the later evolution of relief, trees, islands, river mouths, and POI annotation once Watabou moved beyond these mid-stage Village Generator updates
- which exact tree-rendering compromise or rural-detail boundary Watabou eventually accepted in later Village Generator builds
- whether later VG palette/style evolution converged toward a shared contract or continued using style-specific schemas
- whether later SVG/export support reached closer parity with on-screen trees, lights, titles, and other style-specific details
- how far Watabou eventually pushed building-shape fidelity and street-facing entrance preservation in cross-generator integrations
- how far Watabou later standardized permalink/state-transfer patterns across the wider Procgen Arcana toolset
- whether later Village Generator POI presentation finally found a solution that fit already crowded maps without repeating the usual legend pattern
- how far Watabou later pushed the tag-based control model and whether it replaced most older parameter surfaces across generators
- whether Watabou later expanded village-square logic into additional square shapes, village greens, or other civic-space archetypes
- whether later Village Generator updates ever solved the `crossroads village` problem and how Watabou approached multiple-major-road morphology
- whether Watabou later expanded pond/grove logic into a broader family of alternative central anchors and environmental settlement archetypes
- whether later Village Generator updates extended the rewritten river logic into additional hydrology archetypes such as estuaries, braided channels, or more deliberate multi-bridge layouts
- which of Watabou's planned directions he tackled first after this post, and whether cliffs or palisades forced deeper architectural changes than the water expansions
- whether later Village Generator updates deepened `district` into a richer fragment-mode family or kept it as a mostly density/crossroads modifier
- whether Watabou later combined spotlight-like compositional layers with richer clutter or environmental detailing, or treated them as separate answers to sparse-map problems
- how far Watabou later pushed palisade repair rules for fields, orchards, gates, and mixed water-edge enclosures
- whether later Village Generator and City Viewer updates converged on a richer shared representation for palisades and gates or continued to diverge stylistically
- whether Watabou later settled on a stable balance between hachures, contours, broad shading, and vegetation shading, or kept these as heavily style-dependent combinations
- whether Watabou later stabilized the `crossroads` archetype and how much specialized cleanup it ultimately required compared with other road-entry families
- whether Watabou later found a more robust export strategy for forest-heavy maps or continued relying on SVG as the safer fallback

## Recommended Next Step
If you want a stronger second-pass document, the most effective route is:

1. continue pasting the blocked Patreon post bodies into a local file
2. mark each one as either `confirmed Patreon text` or `public-source reconstruction`
3. run a second synthesis that compares:
   - explicit Patreon commentary
   - official public generator pages
   - `TownGeneratorOS`
   - our current Godot implementation

That would let us produce a much sharper "Watabou ideas -> concrete implementation backlog" document.

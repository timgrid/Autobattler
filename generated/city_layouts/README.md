# City Layout Resources

This directory stores accepted procedural city layout resources.

`default_city_layout.tres` is the canonical runtime target for editor-generated layouts.
If the file does not exist, the game falls back to generating a deterministic in-memory layout from the default seed.

When generator morphology changes in an accepted way, regenerate and resave this resource so runtime uses the new periphery silhouette and landmark placement instead of stale canonical content.

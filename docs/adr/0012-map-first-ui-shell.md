# ADR 0012: Map-first UI shell

## Status

Accepted.

## Decision

The city map is the primary gameplay surface. Urgent events occupy a collapsible left rail, details appear only for the selected entity in a contextual drawer, and management is a separate full-screen mode.

The shell keeps only transient selection, modal, journal, and presentation flow state. Campaign managers remain the source of truth and save schema 1.1 is unchanged.

## Consequences

- Map selection is ID-based and re-resolves state from managers.
- Save/load clears transient UI state and returns to paused map planning.
- Legacy permanent management and roster surfaces are hidden behind the new shell.

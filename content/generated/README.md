# Generated Content Staging

This directory is the offline staging area for LLM-generated content.

Rules:
- Do not treat files here as canonical runtime data by default.
- Every generated content batch must have a matching `content_packet`.
- Normalize generated content into game-facing data structures before wiring it into gameplay.
- Review generated content for lore fit, duplicate entries, balance impact, and save/load safety.
- Keep source prompts, assumptions, and normalization notes close to the generated artifact when practical.

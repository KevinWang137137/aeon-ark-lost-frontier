# AEON ARK 1.1.0pre1 — BMC5-inspired Vanilla+ redesign

## Project boundary

This is an upgrade of the existing **AEON ARK: The Lost Frontier** project, not a replacement project.

- Keep the existing AEON ARK launcher exactly as it is.
- Do not edit, replace, rename, redesign, or remove anything under `launcher/` or `launcher_app/`.
- Keep the existing project identity, repository, PCL ZIP import workflow, and Fabric loader.
- Use Better MC 5 as design inspiration only. Do not copy its branding, packaged files, or proprietary presentation.
- The old forced-island concept is retired. New worlds use normal Overworld survival.

## Current technical baseline

- Minecraft Java: 26.3 (existing branch baseline; compatibility must be rechecked before release)
- Loader: Fabric
- Java: 25 x64 (existing technical record; recheck against the selected game build)
- Build branch: `release/1.1.0pre1`
- PCL: preserve the existing ZIP drag-and-drop import format
- Existing authored quest data: 72 quests in 8 categories; these are existing authored data, not yet proof of in-game functionality
- Third-party mod JARs: not stored in this repository; build script resolves files from Modrinth

## Design target

Create a rich Vanilla+ survival and exploration experience: it should feel like Minecraft first, but offer substantially more reasons to explore, collect, build, and progress.

### Content pillars

1. Expanded Overworld, Nether, and End exploration with coherent biome distribution.
2. A broad range of naturally integrated structures, ruins, dungeons, and points of interest.
3. New creatures and ambient wildlife, with limited high-intensity boss encounters.
4. New items, tools, equipment, building blocks, decorative blocks, and food.
5. Useful quality-of-life and performance improvements.
6. Optional magic and light machinery as side paths, not mandatory expert progression.
7. A Chinese quest book with independent system/mod chapters that eventually converge into AEON ARK milestones.
8. Original AEON ARK content implemented as Fabric mods only where existing mods do not already provide the feature.

### Gameplay constraints

- Standard survival start; no forced island, raft, or skyblock start.
- Keep recipes understandable; avoid expert-style recipe chains.
- Avoid mandatory long tutorials and excessive automation requirements.
- Exploration, building, collecting, and discovery should be as important as combat.
- Keep bosses rare and avoid making boss progression the central loop.
- Avoid duplicate mods that add substantially the same content.
- Prefer stable releases; use beta/alpha files only when there is a clear reason and they pass testing.

## Work sequence

### Phase 1 — audit and curate the mod list
- Recheck every candidate against Minecraft 26.3 and Fabric.
- Classify candidates by world generation, structures, creatures, items, building, food, magic, machinery, quests, QoL, and performance.
- Check required dependencies, client/server environment, overlapping features, known incompatibilities, and release status.
- Replace the provisional list in `modpack_sources.json` only after the audit.
- Do not inflate the mod count to meet an arbitrary number; report the actual resolved JAR count.

### Phase 2 — build and technical validation
- Update the build pipeline only as needed for the curated list.
- Preserve the PCL-compatible ZIP layout.
- Resolve dependencies and verify downloaded hashes.
- Build a clean test instance and check that the launcher/import path remains unchanged.
- Test startup, main menu, world creation, world generation, and basic survival.

### Phase 3 — quests and progression
- Audit all existing quest objectives against the final installed mods and actual registry IDs.
- Add clear, useful quest lines for each major system.
- Connect the independent lines into shared AEON ARK milestones.
- Add optional discoveries and multiple completion routes where technically practical.
- Never count planned quests as implemented quests.

### Phase 4 — original AEON ARK content
- Develop focused Fabric modules only for unique features not covered by the curated mod list.
- Start with a minimal shared core only when the first original feature requires it.
- Add original world features, creatures, relics, and structures incrementally.
- Compile and test each module against the selected Minecraft/Fabric toolchain before including it.

### Phase 5 — release acceptance
- Verify clean PCL import and launch.
- Verify quest book and major quest paths in-game.
- Check world generation, structure frequency, mob behavior, recipes, performance, and memory use.
- Publish only after the build and gameplay checks pass.

## Launcher freeze / acceptance rule

The existing launcher is out of scope for this redesign. No change to launcher source, assets, layout, controls, branding, or startup behavior is authorized by this plan. Any future launcher change requires a separate explicit request.

## Verification status

This document records the approved design and work sequence. It does not claim that the revised mod list, a complete pack ZIP, custom mod JARs, PCL import, or in-game behavior have already been built or tested.

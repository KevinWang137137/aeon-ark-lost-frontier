# Aeon Ark: The Lost Frontier

**方舟纪元：失落的世界** — a Minecraft Java adventure and exploration modpack.

Questions or bug reports: kw966686@gmail.com

**v1.0.2 maintenance release**

- Minecraft Java **26.3**
- Fabric Loader **0.20.1**
- Java **25 x64**
- PCL import format: **MMC instance ZIP**
- Minimum pack size: **150 actual mod JAR files**
- Authored quests: **72 across 8 categories**

## Download

[Download AeonArk-26.3-Fabric-v1.0.2.zip](https://github.com/KevinWang137137/aeon-ark-lost-frontier/releases/download/v1.0.2/AeonArk-26.3-Fabric-v1.0.2.zip)

[Download AeonArk-26.3-Fabric-v1.0.2.mrpack](https://github.com/KevinWang137137/aeon-ark-lost-frontier/releases/download/v1.0.2/AeonArk-26.3-Fabric-v1.0.2.mrpack)

[Open the v1.0.2 release page](https://github.com/KevinWang137137/aeon-ark-lost-frontier/releases/tag/v1.0.2)

The PCL ZIP is a complete client instance. Release automation verifies the actual JAR count and downloaded Modrinth hashes before publication.

## Install with PCL

1. Download the ZIP from the release page.
2. Drag the ZIP into PCL and import it as a **new, separate instance**.
3. Keep the internet connection available on first install so PCL can install Minecraft, Fabric and runtime libraries.
4. Select Java 25 x64. Start with 5 GB allocated memory; this is a starting point, not a verified performance guarantee.
5. Create a new world for testing. Do not point the instance at an existing save.

## v1.0.2 compatibility fix

- Excludes **Krypton** from Modrinth auto-discovery. The supplied crash report showed Krypton's login encryption Mixin Redirect colliding with e4mc's redirect of the same method, causing a critical injection failure during startup.
- Keeps **e4mc** in the pack; this fix targets the conflicting Krypton mod.
- Keeps Sodium pinned to mc26.3-0.9.4-beta.2-fabric (Modrinth version ID B2hHu7Uv).
- Continues to exclude Iris because Iris 1.11.7 conflicts with Sodium 0.9.4-beta.2.

## What is in the pack

- Special isolated-island survival start, standard Survival difficulty.
- Chinese chapter quest book with 72 authored quests in 8 categories.
- Exploration, structures, creatures, food, industrial systems and magic.
- AEON ARK title-logo resource pack, configured to be enabled by default for fresh instances.

## Verification boundary

GitHub Actions must pass the build, minimum actual JAR count, hash verification, PCL ZIP checks and MRPACK checks before release assets are considered ready. Automated checks do not replace a real desktop launch. Island spawn, in-game quest tracking, mod interaction/stability and 5 GB memory performance still require testing on a real client.

## License

Original Aeon Ark content (original quest text, project-authored configs, scripts, documentation, artwork and logos) is **All Rights Reserved**. Personal gameplay use of the compiled modpack is permitted; redistribution or derivative use of original project materials requires prior written permission. This does not change the separate licenses and distribution terms of Minecraft, Fabric, or any third-party mods and assets. See LICENSE.

## Development

Run python scripts/validate_quests.py to validate the authored quest data.

On Windows, Build_PCL整合包.bat builds the PCL instance ZIP. The build fails if it cannot resolve and verify at least 150 actual mod JARs for Minecraft 26.3 + Fabric.

The long-term quest target remains 360+ quests. See CHANGELOG.md and docs/ for project history and technical notes.
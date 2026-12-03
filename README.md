# Aeon Ark: The Lost Frontier

**方舟纪元：失落的世界** — an original Minecraft Java Vanilla+ survival and exploration modpack.

> Development branch: **1.1.0pre1** · Minecraft **26.3** · Fabric · Java 25  
> **Status: build configuration in progress; no completed PCL ZIP or successful client launch is claimed.**

## Project direction

AEON ARK takes Better MC 5 (BMC5) as a design reference, not as content to copy. The goal is a richer, recognizably vanilla Minecraft survival experience with expanded exploration, creatures, structures, food, building materials, useful utilities, and a quest book that guides without forcing long tutorials.

- Normal Overworld survival start; no mandatory island, raft, or skyblock start.
- Fabric only; the original AEON ARK launcher and its behavior are preserved.
- Independent mod-focused quest lines converge into AEON ARK milestones.
- Exploration, collection, farming, building, and optional systems are central.
- Keep boss density low and avoid Expert-style recipe complexity.
- Select optional world-generation mods only after combination testing.

## Current target

| Component | Target |
|---|---|
| Minecraft Java | 26.3 |
| Mod loader | Fabric Loader 0.20.1 (subject to final compatibility verification) |
| Java | 25 x64 |
| Import format | One PCL-compatible MMC ZIP |
| Quest content | 72 authored quests in 8 categories (static validation is not in-game validation) |
| Mod count | Report actual resolved JARs; no arbitrary 150-JAR threshold |

## Build on Windows

1. Install a compatible Java 25 x64 runtime.
2. Extract or clone this repository on a Windows machine with internet access.
3. Run `Build_PCL整合包.bat`.
4. The PowerShell builder resolves Minecraft 26.3 Fabric files from Modrinth, recursively resolves required dependencies, downloads files, and validates the supplied SHA-1/SHA-512 hashes.
5. The output ZIP is written to `release/`. Import that ZIP into PCL as a local instance.

A required project or dependency that cannot be resolved stops the build. Optional projects that cannot be resolved are skipped with a warning. Read the resolution report and warnings before treating the result as complete.

## Verification boundary

**Implemented in the repository:** mod source manifest, PCL ZIP builder, quest bundle expansion, quest static validator, 72 quest definitions, and project documentation.

**Not claimed as completed:** an actual downloaded mod set, a finished PCL ZIP, a successful PCL import, client launch, world-generation compatibility, in-game quest triggering, save/reload stability, or performance testing. These require executing the build and game on a Windows environment.

See [the first-round mod audit](docs/模组筛选记录_第一轮.md), [the redesign specification](docs/BMC5_VANILLA_PLUS_REDESIGN.md), and [the development roadmap](docs/下一步开发路线.md).

---

# 中文说明

《方舟纪元：失落的世界》1.1.0pre1 正在转向 BMC5 风格的原版增强生存与探索整合包。BMC5 仅作为设计参考，不复制其整合包文件或品牌内容。

本分支采用 Minecraft Java 26.3 + Fabric，保留原 AEON ARK 启动器和 PCL 单 ZIP 导入形式。开局为普通主世界生存，不再强制特殊小岛、木筏或空岛。重点是丰富群系、结构、生物、食物、建筑材料和探索内容，同时保留清晰任务线、低 Boss 密度和直观配方。

Windows 联网环境下运行 `Build_PCL整合包.bat`，脚本会下载并校验模组及必需依赖，生成 PCL 可导入 ZIP。**当前仓库只包含构建配置和源文件；尚未声称已生成可玩的整合包，也未完成 PCL 导入、客户端启动或游戏内验收。**

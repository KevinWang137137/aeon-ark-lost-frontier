# Changelog

## 1.0.1 — 2026-11-29

- Corrected the Sodium compatibility fix after testing exposed additional hard requirements from More Culling, Reese's Sodium Options and Sodium Extra.
- Pinned Sodium to the official Modrinth Fabric 26.3 build `mc26.3-0.9.4-beta.2-fabric` (version ID `B2hHu7Uv`), which satisfies the three add-ons' declared minimum/exact requirements.
- Excluded Iris from the pack for this release: Iris 1.11.7 conflicts with Sodium 0.9.4-beta.2, and no formally compatible public release has been verified. Shader support is temporarily unavailable until a compatible Iris build can be validated.
- Added an explicit project exclusion list to the auto-discovery builder so Iris cannot be silently re-added to the 150+ mod selection.
- Added workflow concurrency cancellation to reduce overlapping release builds.
- Both PCL MMC ZIP and Modrinth MRPACK must pass the actual JAR count, file hash, ZIP layout and MRPACK index checks before publication.
- Desktop launch, shader support, island spawn, quest tracking and 5 GB memory performance still require real-client verification.

## 1.0.0 — 2026-11-25

- First stable GitHub Release for Minecraft Java 26.3 + Fabric.
- Build discovers compatible Modrinth projects and enforces at least 150 actual `.jar` files in the PCL ZIP.
- Downloaded mod files are verified against Modrinth SHA-512 or SHA-1 hashes.
- Added the AEON ARK title-logo resource pack and enabled it by default for fresh instances.
- CI validates the MMC ZIP layout, actual JAR count, logo texture path and default resource-pack setting.
- Published PCL-importable client ZIP: `AeonArk-26.3-Fabric-v1.0.0.zip`.
- Remaining acceptance: live main-menu visual check, PCL import on the target PC, island spawn, in-game quest tracking and memory/stability testing.

# 更新日志

## 0.2.0-alpha.3
- 新增 JustQuests 离线静态校验脚本；首次运行可从压缩任务源展开 72 条任务。
- 为本地完整文件 ZIP 增加构建后检查，确认 mods/ 下有真实 JAR。
- 纠正 Biomes O' Plenty Modrinth 条目的类型，移除错误的必装 JAR 依赖。
- 加入 Terralith 2.6.5+26.3 与 Dungeons & Taverns 候选数据包，并放入 optional_data，不默认改动出生岛。
- 明确 Global Packs 使用实例内 global_packs/required_data/；enable_system_global_packs=false 是预期设置。
- 本版尚未完成 Windows 构建、PCL 导入、客户端启动和性能验收。

## 0.2.0-alpha.2
- 建立 72 条原创 JustQuests 任务数据，分成 8 个任务分类。
- 加入 Modrinth 版本解析、SHA 校验和 PCL 本地构建脚本。

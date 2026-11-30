# 方舟纪元：失落的世界 — Aeon Ark: The Lost Frontier

**正式发行版本：1.0.2**

- Minecraft Java：**26.3**
- Fabric Loader：**0.20.1**
- Java：**25 x64**
- PCL 导入格式：**MMC 实例 ZIP**
- 最低实际打包模组：**150 个 JAR**
- 原创任务：**72 条，分为 8 个分类**

## 下载

[下载完整 PCL 整合包 ZIP](https://github.com/KevinWang137137/aeon-ark-lost-frontier/releases/download/v1.0.2/AeonArk-26.3-Fabric-v1.0.2.zip)

[下载 Modrinth MRPACK](https://github.com/KevinWang137137/aeon-ark-lost-frontier/releases/download/v1.0.2/AeonArk-26.3-Fabric-v1.0.2.mrpack)

[打开 GitHub v1.0.2 正式发行页面](https://github.com/KevinWang137137/aeon-ark-lost-frontier/releases/tag/v1.0.2)

PCL ZIP 是完整客户端实例包。发布工作流会检查 ZIP 内实际 JAR 数量、Modrinth 文件哈希和两种发布格式。

## PCL 安装步骤

1. 下载上方完整 ZIP。
2. 将 ZIP 直接拖入 PCL，导入为一个**全新的独立实例**。
3. 首次安装时保持联网，让 PCL 下载 Minecraft、Fabric 和运行库。
4. 选择 Java 25 x64。建议先分配 5GB 内存；这只是起始建议，不代表已经完成性能保证。
5. 创建新世界测试。不要将该实例指向已有存档。

## 1.0.2 修复内容

- **排除 Krypton。** 你提供的崩溃报告显示，Krypton 的登录加密 Mixin Redirect 与 e4mc 对同一方法的 Redirect 冲突，导致初始化阶段出现 Critical injection failure。
- **保留 e4mc。** 本次针对性移除的是冲突的 Krypton，不是 e4mc。
- Sodium 继续固定为 mc26.3-0.9.4-beta.2-fabric（Modrinth 版本 ID：B2hHu7Uv）。
- 继续排除 Iris：Iris 1.11.7 与 Sodium 0.9.4-beta.2 冲突。

## 整合包内容

- 特殊孤岛生存开局，标准生存难度。
- 72 条原创中文章节任务，分为 8 个分类。
- 探索、建筑结构、生物、食物、工业系统和魔法内容。
- AEON ARK 标题 Logo 资源包，配置为新实例默认启用。

## 验收边界

GitHub Actions 必须通过构建、至少 150 个实际 JAR、下载哈希、PCL ZIP 结构和 MRPACK 检查，发布资产才算准备完成。自动化检查不能代替真实桌面启动；孤岛出生点、游戏内任务追踪、模组交互稳定性和 5GB 内存表现仍需在真实客户端测试。

## 本地开发

运行 python scripts/validate_quests.py 可检查原创任务数据。

Windows 下运行 Build_PCL整合包.bat 可构建 PCL 实例 ZIP。如果无法为 Minecraft 26.3 + Fabric 解析并验证至少 150 个实际模组 JAR，构建会直接失败。

长期任务目标仍为 360+ 条。项目历史和技术记录见 CHANGELOG.md 与 docs/。
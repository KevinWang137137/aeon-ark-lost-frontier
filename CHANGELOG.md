# 更新日志

## 1.1.0pre2（预发布）
- 将目标恢复为至少 300 个实际模组 JAR；按 Minecraft 26.3 + Fabric 过滤 Modrinth 项目，并逐个校验下载哈希。
- 修复版本列表解析，确保每个项目只选择一个兼容版本，不再把候选版本数组当作单一版本传递。
- Sodium 改为必装并固定到已核验的 26.3 Fabric 版本；明确排除 Iris，不安装 Iris 及其相关着色器集成。
- 更新已有模组时优先选取当前兼容版本；新增自动发现项目会在构建日志和解析报告中列出。
- PCL ZIP 与 Modrinth MRPACK 均以实际 JAR 数量达到 300 为发布门槛；未达到则构建失败，不发布。
- 本版仍需进行真实客户端启动、世界生成、模组冲突和内存占用测试；300 个兼容声明不等于已完成游戏内兼容验收。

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

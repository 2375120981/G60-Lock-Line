# G60 锁定线 MDL 1.2.8 原版中心定位

依赖 [MDL3 官方发布页](https://ayakamods.com/mods/mdl3-preview-%E9%BA%A6%E5%BD%93%E5%8A%B33-%E9%A2%84%E8%A7%88%E7%89%88%EF%BC%81.5710/) 提供的 MDL3，按 dev70 和游戏 Build 27243501 开发。请先阅读作者 M!ni$try0fSc!eиce 的说明与免责条款。无需启用 HD2 Data Hub，本包不含加载器或 Hub。

下载 G60-Lock-Line-MDL-v1.2.8.zip，使用模组管理器替换旧版并部署，只启用一个版本。原有配色、准星形状和 80 米显示范围不变。

233 个类型分别配置，185 个使用原版模型参考高度，19 个使用原版网格包围盒中心高度。25 个缺少可靠包围盒，另有 4 个超大模型不使用静态高度，优先使用手雷同步点，再回退到可用原点。只调整世界 Z，横向跟随原点。高度适配不读取用户安装的模型补丁，也不在运行时查询包围盒。

46 个无位置字段的目标继续跳过 position，优先通过实体映射获取原点。39 个有可核实模型的类型还支持按资源和飞行方向估计。构筑者只读取网络位置再叠加原版高度。模型被替换后，实体匹配和原点仍可能变化。无可靠坐标时只保留手雷圈。

日志中 PRESET 表示配置高度，VANILLA_BOX 表示预计算的原版包围盒高度，SYNC、NETWORK_POSITION 和 RESOURCE_ROOT 表示坐标回退。显示位置不代表实际命中点。已完成离线模拟测试，尚未逐一实机验证。

## 开发与验证

[安装包](release/G60-Lock-Line-MDL-v1.2.8.zip) · [定位配置](定位配置-233.csv) · [离线验证记录](verification/1.2.8.json)

从仓库根目录执行以下命令。

```powershell
python -m pip install -r mdl/requirements.txt
python mdl/tools/build_release.py
Get-ChildItem mdl/tests/check_*.py | ForEach-Object { python $_.FullName }
```

构建器逐项核对配置表和 Lua 预设，回读安装包资源并模拟投掷、换锁、同类目标冲突以及目标消失。配置表记录的是网络类型，包含变体和附属炮塔，实际能否锁定由游戏决定。

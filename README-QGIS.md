# QGIS 3.44.16 Windows 开发工作区

本工作区使用 QGIS 官方标签 `final-3_44_16`，对应提交 `5a646c3dd81c90c01833ea00419321b705ddb47a`。源码来自官方 GitHub 标签归档。Windows 编译配方以同版本的 QGIS 安装说明和 OSGeo4W 软件包配方为依据。

## 在新 Windows 电脑上构建

1. 安装 Visual Studio 2022 的「使用 C++ 的桌面开发」工作负载，包含 MSVC v143 x64 和 Windows SDK。本机验证使用 SDK `10.0.26100.0`。
2. 克隆仓库到较短的本地路径，例如 `D:\QGISCODE`。用 Visual Studio 打开仓库根目录的 `QGIS.sln`。
3. 选择 `Release | x64` 或 `RelWithDebInfo | x64`，在解决方案资源管理器右键解决方案，选择「生成解决方案」。

首次生成会自动恢复 PowerShell、CMake、Flex/Bison 和锁定的 OSGeo4W 开发环境（含 Qt 5.15.13、Python、GDAL、PROJ、PDAL），再由 CMake 生成本机原生解决方案并调用 x64 MSBuild。后续生成复用本机依赖和原生工程，修改源码后直接再次选择「生成解决方案」。工具和依赖均恢复到检出目录下。

生成的原生解决方案是 `build/vs2022-x64/qgis.sln`，程序是 `build/vs2022-x64/output/bin/<配置>/qgis.exe`，编译日志在 `logs/`。要在原生解决方案中 F5 调试，先按下面的「重复构建」运行一次 `Install` 阶段准备对应配置的运行目录，然后打开原生解决方案。

Git 中保存 `QGIS.sln`、`.gitignore`、`README-QGIS.md`、`scripts/`、`src/QGIS-3.44.16/` 和 `logs/osgeo4w-packages.csv`。根目录 `.gitignore` 已排除本机依赖、构建目录、运行目录和缓存。

如果要把现成的 Qt5 和其余依赖一起带到另一台电脑，可单独拷贝原工作区 `downloads/QGIS-3.44.16-windows-x64-dependencies.zip`，解压到克隆后的仓库根目录。压缩包内含所需的 `downloads/` 缓存，生成时会校验并从缓存恢复依赖。未拷贝缓存时，首次生成会从官方源下载所缺的软件包，源码始终使用 Git 检出的版本。

## 已搭建的原始工作区

- 源码位于 `src/QGIS-3.44.16`。
- Qt5 开发和运行依赖位于 `deps/OSGeo4W`。软件包版本、下载路径及索引校验值见 `logs/osgeo4w-packages.csv`。
- VS 2022 Community 17.14.46 位于 `tools/VS2022`，使用 MSVC v143 14.44.35207 和 Windows SDK 10.0.26100.0。
- CMake 3.31.10 位于 `tools/cmake-3.31.10`，Flex 2.6.4 和 Bison 3.8.2 位于 `tools/winflexbison`。
- 依赖和源码的下载文件位于 `downloads`。Visual Studio 安装器管理的共享组件和 SDK 位于 Windows 的标准系统目录。
- 生成目录为 `build/vs2022-x64`。安装目录为 `install/Release` 和 `install/RelWithDebInfo`。

## 重复构建

使用 PowerShell 7。从工作区运行以下命令会生成 VS 解决方案，经 x64 MSBuild 编译两个配置，并将两个配置分别安装到工作区。

```powershell
.\scripts\Build-Qgis.ps1
```

可用 `-Phase Configure`、`-Phase Build` 和 `-Phase Install` 分别运行各阶段。可用 `-Configurations RelWithDebInfo` 只构建或安装该配置。每轮构建按时间保存控制台日志和包含编译命令的 MSBuild 文本日志。

## 运行和调试

```powershell
.\scripts\Start-Qgis.ps1 -Configuration RelWithDebInfo
.\scripts\Test-Qgis.ps1 -Configuration RelWithDebInfo
.\scripts\Test-QgisDesktop.ps1 -Configuration RelWithDebInfo
.\scripts\Start-Qgis.ps1 -Configuration RelWithDebInfo -VisualStudio
```

调试时选择 `RelWithDebInfo | x64`，将 QGIS Desktop 可执行目标设为启动项目。调试器环境由 CMake 配置。优化可能使部分局部变量不可见，或使断点移动到附近的可执行行。

已修复此前从解决方案直接启动调试时发生的 PDAL Arrow DLL 入口点错误。通过 `RelWithDebInfo | x64` 的 F5 复测，主窗口正常打开，应答正常，Arrow 读写插件均已加载。通过 Visual Studio 本机 C++ 调试器附加到 `qgis.exe` 的源码断点验证也在两个配置中通过。

## 排错记录

| 现象 | 处理 |
| --- | --- |
| 本机原有 VS 2019 和旧 SDK，缺少 v143 | 经用户授权安装 VS 2022 和 Windows SDK，原工具继续保留 |
| 系统 CMake 3.14.4 低于标签内 `CMakeLists.txt` 要求的 3.22 | 在工作区安装 CMake 3.31.10 并校验发布文件的 SHA-256 |
| HTTPS Git 克隆出现 TLS 握手错误及长时间无进展 | 下载并提取官方标签归档，记录标签和提交，用 GitHub API 上同标签的文件核对根 `CMakeLists.txt` |
| 部分 HTTPS 大文件传输超时 | 切换 PowerShell HTTP 客户端，并核验全部 OSGeo4W 归档的长度和索引哈希 |
| Windows 自带 tar 对部分 bzip2 包的外部解压报 I/O 错误 | 通过随构建恢复的 CMake 解压 OSGeo4W 软件包 |
| 手动解包后缺少 SIP 和 PyQt5 启动器 | 通过 OSGeo4W 的 `textreplace` 运行 Python 包的本地安装后脚本，生成指向本工作区 Python 的启动器 |
| CMake 将 GRASS 路径中的反斜杠当作转义字符 | 构建脚本以正斜杠传递 `GRASS_PREFIX8`，保留 GRASS 8 提供器 |
| PROJ 的 CMake 配置找不到 TIFF 头文件和导入库 | 补装同一 OSGeo4W 索引的 `libtiff-devel` |
| GRASS 8.5 首次启动时访问未设置的 `HOME` | 在工作区初始化 GRASS 配置目录，验证 `grass85.bat --config version` 可运行 |
| MSBuild Binary Logger 序列化任务元数据时使子节点报 `MSB4166` 和 `OutOfMemoryException` | 保存首次构建日志和子节点异常记录，将后续构建日志改为 MSBuild 文本日志 |
| SIP 生成绑定时 qmake 找不到 `win32-msvc` | 保留 OSGeo4W 原始 `qt.conf`，并将工作区 Qt 配置设为相对路径。独立重跑 `core` 和 `3d` 的 SIP 生成命令均成功 |
| Release Desktop 启动器在继承原 PATH 时无法加载 `qgis_app.dll` | 启动和调试环境使用工作区依赖及 Windows 系统目录。用同一构建的 `qgis.exe --version` 验证成功 |
| 首次配置留下空的 `QT_PLUGINS_DIR` 缓存值，导致 Oracle SQL 驱动产生绝对安装路径 | 将 Qt 插件安装位置设为每个配置安装目录下的 `qtplugins`。已检查生成的安装脚本，PyQt 自定义控件需要的绝对路径也在工作区内 |
| 调试启动时弹出 `libpdal_plugin_reader_arrow.dll` 入口点错误 | 已确认 OSGeo4W 的 PDAL 2.10.0-4 Arrow 读取插件引用了当前 Arrow/Parquet 26.0.0 不再导出的旧版 `GetRecordBatchReader` 接口。已用同版本 PDAL 源码和 Arrow 26 开发包重编该插件，替换前备份原 DLL |

官方参考资料见 [3.44.16 发布页](https://github.com/qgis/QGIS/releases/tag/final-3_44_16) 和 [对应源码版本的编译说明](https://github.com/qgis/QGIS/blob/final-3_44_16/INSTALL.md)。

## 已运行的分项检查

- `logs/dependency-runtime-probes.log` 记录了 Qt5、PyQt、Python、GDAL、PROJ、SQLite、SIP、PDAL 和 GRASS 的运行探测。
- `logs/core-application-release.txt` 记录了 Release Core 的应用初始化、资源路径及 GDAL 驱动检查，5 项通过。
- `logs/analysis-processing-release.txt` 记录了 Release Analysis 的处理算法、提供器和 CRS 参数检查，6 项通过。
- `logs/provider-dll-release.txt` 记录了第一批 17 个 Release 提供器 DLL 的 Windows 加载检查，包括 PostGIS、SpatiaLite、Oracle、GRASS、PDAL 和 MDAL。
- `logs/pyqgis-build-release-retry.txt` 记录了 Release 构建目录的 PyQGIS 检查，包括提供器注册、GeoJSON、GeoTIFF、坐标转换、GUI 绑定导入和处理算法注册。
- `logs/msbuild-Release-20261213-020910-full.log` 记录了 Release 解决方案构建的最终汇总，共 0 个错误和 15 个警告。
- `logs/smoke-Release-*.log` 记录了安装目录的 PyQGIS 冒烟测试。`logs/qgis-desktop-Release-20261213-022350.json` 记录了安装后的可见主窗口和已加载的示例要素。
- `logs/vs-release-source-breakpoint-result.txt` 记录了 Visual Studio 命中 Release 源码的实际结果，断点位于 `src/core/qgis.cpp` 第 364 行的 `Qgis::version()`。
- `logs/msbuild-RelWithDebInfo-20261213-022327-full.log` 记录了 RelWithDebInfo 解决方案构建的最终汇总，共 0 个错误和 543 个警告。两套配置的安装结果分别位于 `install/Release/bin/qgis.exe` 和 `install/RelWithDebInfo/bin/qgis.exe`。
- `logs/smoke-RelWithDebInfo-20261213-034128.log` 和 `logs/qgis-desktop-RelWithDebInfo-20261213-080848.json` 分别记录了安装后的 PyQGIS 数据检查，以及 Desktop 主窗口与 GeoJSON 示例要素的验证。
- `logs/vs-RelWithDebInfo-source-breakpoint-result.txt` 记录了 Visual Studio 命中 RelWithDebInfo 源码断点的结果。`logs/vs-RelWithDebInfo-solution-startup-stack.txt` 保留了直接启动调试停留时的调用栈。

## PDAL Arrow 读取插件修复

- 插件源码来自 [PDAL 2.10.0 官方发布包](https://github.com/PDAL/PDAL/releases/tag/2.10.0)。兼容补丁保存在 `scripts/pdal-arrow-reader/arrow26.patch`，开发包使用 OSGeo4W `arrow-cpp-devel 26.0.0-1`。
- `scripts/pdal-arrow-reader/windows-x64/` 保存了经过验证的修复版 DLL 和 PDAL BSD 许可。仓库入口在恢复锁定的 OSGeo4W 软件包后校验并部署这份 DLL。
- `scripts/Build-PdalArrowReader.ps1 -Deploy` 在独立的 VS 解决方案中重编该读取插件，验证 GeoParquet 和 Feather 样例均读出 1,065 个点，再部署到工作区。两套 QGIS 配置共用这一运行时 DLL。
- 原 DLL 备份位于 `downloads/libpdal_plugin_reader_arrow.dll.osgeo4w-2.10.0-4`。重编和测试日志保存在 `logs`。
- `logs/pdal-arrow-f5-result.txt` 记录了修复后的 F5 主窗口和两个实际加载的 Arrow 插件。修复后两个构建配置的 PyQGIS 冒烟测试均再次通过。

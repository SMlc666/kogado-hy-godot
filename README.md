# kogado-hy-godot — Kogado Studio Hy Engine / Symphonic Rain (Godot 4.7)

后续开发迁至 [Urgal 单仓](https://github.com/SMlc666/urgal)。本仓保留历史；Kogado HY 的独立启动入口仍在 Urgal 中。

工画堂（Kogado Studio）Hy 引擎（*Symphonic Rain / 交响乐之雨*）的独立清洁室 **Godot 4.7** 兼容性运行时，基于 **Urgal** 中间层核心契约与零依赖 **C++20 GDExtension** 构建。

## 核心特性
- **零依赖 C++20 原生编解码（`native/`）**：`HyPack v3` 归档、`CRC-16/0x8408`、`Cocotte`（12-bit Schindler Range Coder + 持久化 Inverse MTF + Inverse BWT）、`Mariel LZSS`、`NotCoding`、`TRangeEncode/Decode`、`OKI MSM6258 (ADP1)` 立体声音频解码。
- **SR01 脚本虚拟机（`scripts/sr01_vm.gd`）**：完整支持 `Scene` 表与 130 条操作码、`%r/%v/%s` 插值与 Shift-JIS (CP932) 解码。
- **Stageu 640×480 舞台与 Sreffect 着色器（`shaders/`）**：雨滴叠加（`(intensity*64+64)/5`）、中心水波纹、五环光晕。
- **Musicu 音游子系统（`scripts/musicu_controller.gd`）**：88,200 units/s 采样时钟、4 档判定窗（`<0x6E5` / `<0x1B91` / `<0x3721`）、Groove Gauge `0..59`（初始 `30`，天使灯/过关线 `>=40`）、精确 `+96` 满槽计分公式（`SR01` 理论满分 `69,497`）。
- **原生存档互通（`scripts/hy_save_format.gd`）**：兼容原版 `SRSys.sav` 与 `SR%02d.sav` 二进制格式，并隔离在独立沙盒目录中运行。

## 快速运行与测试

```bash
# 1. 编译原生 C++20 GDExtension
./native/build_linux.sh

# 2. 运行无头实机测试
KOGADO_SR_DIR="/path/to/SymphonicRain/SR" ./tools/run_tests.sh /path/to/Godot_v4.7-stable_linux.x86_64

# 3. 启动游戏
GODOT_BIN=/path/to/Godot_v4.7-stable_linux.x86_64 ./play.sh "/path/to/SymphonicRain/SR"
```

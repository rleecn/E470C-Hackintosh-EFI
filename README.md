## 支持 macOS Big Sur 11 ~ Sequoia 15

## 简介

- Lenovo ThinkPad E470c Hackintosh EFI（OpenCore 1.0.9），包含常用驱动与 ACPI 补丁，修改三码后开箱即用。
- 支持 macOS 11 Big Sur、12 Monterey、13 Ventura、14 Sonoma、15 Sequoia。
- SMBIOS 为 `MacBookPro14,1`（macOS 13 Ventura 原生支持）；macOS 14/15 下该机型不在官方支持列表，配置中已保留 `-no_compat_check` 启动参数。
- 面向硬件：i5-6200U（Skylake-U）+ HD 520 + Conexant CX20753/4 + BCM94352Z + Realtek RTL8111。

### 硬件配置

Lenovo ThinkPad E470c

- Intel Core i5-6200U（Skylake-U）
- 8GB DDR4 / GLOWAY 256G SSD
- BCM94352Z（博通 BCM4352 Wi-Fi + BCM20702 蓝牙；原机非博通网卡无法驱动，需更换网卡）
- 14" 1080P IPS 屏
- 独立显卡：NVIDIA GeForce 920MX（Optimus，macOS 下由 `-wegnoegpu` 禁用）

### SMBIOS MacBookPro14,1

- `MacBookPro14,1` 为 macOS 13 Ventura 原生支持的机型；macOS 14/15 下继续依赖已配置的 `-no_compat_check` 启动参数。
- `PlatformInfo->Generic` 中的 SystemSerialNumber / MLB / SystemUUID / ROM 为示例值，长期使用前建议用 GenSMBIOS 或 `scripts/gen-smbios.sh` 重新生成一套个人三码替换。
- 内置 USB 端口映射（`USBMap.kext`）的 `model` 为 `MacBookPro14,1`；若更换其他 SMBIOS，需重新定制 USB 映射并同步修改该 `model`。
- macOS 11 ~ 15 支持双向隔空投送（Wi-Fi 按下方说明正常工作）。

### 硬件特性与状态

* [x] 集成显卡 HD 520（2048MB 显存；macOS 13+ 仿冒为 Kaby Lake HD 620）
* [x] 有线网（Realtek RTL8111）
* [x] 无线网（BCM94352Z；macOS 11~13 使用 AirportBrcmFixup，macOS 14/15 由 SimpleBCM 驱动）
* [x] 蓝牙（BCM20702，USB 0A5C:6417；BlueToolFixup + BrcmPatchRAM3 + BrcmFirmwareData）
* [x] 电池状态（ECEnabler + SMCBatteryManager）
* [x] 声音（AppleALC layout-id 15，Conexant CX20753/4）
* [x] 触控板（Synaptics，多点触摸手势全开）与小红点
* [x] F1、F2、F3、F5、F6、PrtSc（PrtSc 需在系统设置中把截图快捷键改为 F13）；睡眠后 F(x) 键限制见“已知问题”
* [x] 休眠/唤醒/关机/重启（使用 S4 真休眠，并在 `_WAK` 中通过 `SSDT-EC-WAKE.aml` 重新激活 EC 事件；需在系统内执行下方 `pmset` 命令）
* [x] USB 全部端口（原生 `AppleUSBHostMergeProperties` 端口映射）
* [x] HDMI 显示与 HDMI 音频（`hda-gfx=onboard-1`、`layout-id=15` 与 HDMI 连接器属性；需实机确认）
* [x] 3.5MM 耳机孔播放、内置麦克风；组合口耳麦麦克风见“已知问题”
* [x] HiDPI（未测试，1920x1080 可用 one-key-hidpi 等工具生成）
* [ ] SD 卡读取（O2Micro 1217:8621 读卡器，无官方 macOS 驱动，未启用）

## 使用方法

- 使用 MountEFI（或 OpenCore Configurator / OCAT）挂载 EFI 分区并复制 EFI 文件夹。
- 将 EFI 同步到 U 盘/硬盘的 EFI 分区后，在 OpenCore 菜单执行 Reset NVRAM 使 SMBIOS 生效（当前 `HideAuxiliary=false`，Reset NVRAM 直接显示）。
- 用 ProperTree 或 OCAT 编辑 `EFI/OC/config.plist`，使用 GenSMBIOS 按 `MacBookPro14,1` 生成并替换 `SystemSerialNumber`、`SystemUUID`、`MLB`（建议同时生成 `ROM`）；若更换 SMBIOS 机型，需重新生成三码并同步修改 `USBMap.kext` 的 `model`。
- 也可以直接运行仓库脚本重新生成并写入 `MacBookPro14,1` 三码（自动同步 `USBMap.kext` 的 `model`；需要 `python3`，首次会自动从 OpenCorePkg 发布包提取并缓存 `macserial` 到 `~/.cache/gen-smbios/`）：
  ```bash
  ./scripts/gen-smbios.sh
  ```
  可选 `-m <机型>` 指定其他机型；每次运行都会生成一套新三码，已安装 `macserial` 时可用 `MACSERIAL=/path/to/macserial` 跳过下载。
- 首次启动或更换硬件后可先在 OpenCore 菜单使用 Reset NVRAM 清除旧 NVRAM，再启动 macOS。
- 为避免 ThinkPad E/L 系列 S3 睡眠唤醒后 EC Query 失效导致 F1~F6 音量/亮度键无反应，系统安装完成后请在终端启用真休眠（S4）：
  ```bash
  sudo pmset -a hibernatemode 25
  sudo pmset -a standby 1
  ```
  可用 `pmset -g` 确认 `hibernatemode 25`；EFI 中已配置 `HibernateMode=NVRAM`、`HibernateSkipsPicker=true`、`boot-args` 含 `hbfx-ahbm=55` 并使用 HibernationFixup；同时启用了 `SSDT-EC-WAKE.aml`（配合 `_WAK` 重命名补丁）在唤醒时向 EC 发送 Burst Enable/Disable 以重新激活 EC 事件。
- BIOS 建议：UEFI Only / 关闭 CSM / 关闭 Secure Boot / 开启 VT-x 与 Hyper-Threading（VT-d 保持默认即可，配置已启用 `DisableIoMapper`）。

## 已知问题

- 睡眠唤醒后 F(x) 音量/亮度键失效或变成系统提示音：ThinkPad E/L 系列唤醒后固件 EC 的 `_Qxx` 查询/热键事件不再触发（acidanthera/bugtracker#2522 等）。EFI 已通过 `SSDT-EC-WAKE.aml` 在 `_WAK` 中发送 EC Burst Enable/Disable 重新激活 EC 事件，并保留 S4 真休眠配置；若 S4 唤醒后热键仍不恢复，可临时执行 `sudo pmset -a hibernatemode 3` 改用 S3 睡眠测试（S3 唤醒必经 `_WAK`）。
- SD 卡读取不支持：本机读卡器为 O2Micro 1217:8621，无官方 macOS 驱动。社区有仿冒为 Broadcom 14e4:16bc 并配合旧版 CtlnaSDXC.kext 的方案，但未在 macOS 14/15 验证，默认未启用。
- 组合口耳麦麦克风：原测试不可用（同平台 E470 报告在 layout 15 下可用），可实机测试或通过 `alcid=3/14/21` 对比验证。
- 无线网在 macOS 14/15 依赖第三方 SimpleBCM.kext；如不需要可删除该 kext 及 config 中对应条目，EFI 体积也会相应减小。
- HDMI 显示/音频及 HiDPI 等项尚未在实机完整确认。

## 第三方组件说明

- `SimpleBCM.kext` 来自 [laobamac/SimpleBCM](https://github.com/laobamac/SimpleBCM) v1.2.1（非 Acidanthera 官方组件），其内部包含来自 OpenCore Legacy Patcher 的苹果无线驱动组件，`NOTICE.md` 与 `OCLP-LICENSE.txt` 已随 kext 放在 `Contents/Resources/` 中；请自行评估后再用于公开分发。
- 其余驱动来自 Acidanthera、Mieze、1Revenger1 等开源项目，详见“致谢”。

## 致谢

- daliansky https://blog.daliansky.net/
- JeoJay127 https://github.com/JeoJay127/RapidEFI-Tool
- rsdev69 https://github.com/rsdev69/ThinkPad-E560-Hackintosh
- laobamac https://github.com/laobamac/SimpleBCM
- Acidanthera https://github.com/acidanthera
- Hackintosh Fans

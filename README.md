## 支持 macOS Big Sur 11 ~ Sequoia 15

## 简介

- Lenovo ThinkPad E470c Hackintosh EFI（OpenCore 1.0.9），包含常用驱动与 ACPI 补丁，修改三码后开箱即用。
- 支持 macOS 11 Big Sur、12 Monterey、13 Ventura、14 Sonoma、15 Sequoia。
- macOS 14/15 下 SMBIOS `MacBookPro13,1` 已不在苹果官方支持列表，配置中已保留 `-no_compat_check` 启动参数。
- 本配置面向报告机型：i5-6200U（Skylake-U）+ HD 520 + Conexant CX20753/4 + BCM94352Z + Realtek RTL8111。

### EFI 自测试硬件配置

Lenovo ThinkPad E470c

- Intel Core i5-6200U（Skylake-U）
- 报告实机：8GB DDR4 / GLOWAY 256G SSD；作者原测试机：16GB (8+8) / GLOWAY 512G
- BCM94352Z（博通 BCM4352 Wi-Fi + BCM20702 蓝牙，原机非博通网卡无解，需更换）
- 14" 1080P IPS 屏
- 独立显卡：NVIDIA GeForce 920MX（Optimus，macOS 下由 `-wegnoegpu` 禁用）

### SMBIOS MacBookPro13,1

- 三码请使用 GenSMBIOS 重新生成后再使用，不要沿用仓库中的示例三码。
- 内置 USB 端口映射（`USBMap.kext`）按 `MacBookPro13,1` 生成，更换 SMBIOS 后需重新定制 USB。
- macOS 14/15 支持双向隔空投送（Wi-Fi 需按下文说明正常工作）。

### 硬件使用状态

* [x] 集成显卡 HD 520（2048MB 显存；macOS 13+ 自动仿冒为 Kaby Lake HD 620，见下方说明）
* [x] 有线网（Realtek RTL8111）
* [x] 无线网（原机自带网卡无解，需更换为 BCM94352Z 等受支持的博通网卡；macOS 14/15 由 SimpleBCM 驱动）
* [x] 蓝牙（BCM20702，USB 0A5C:6417；使用 BlueToolFixup + BrcmPatchRAM3 + BrcmFirmwareData）
* [x] 电池状态正常（ECEnabler + SMCBatteryManager）
* [x] 声音正常（AppleALC layout-id 15，Conexant CX20753/4）
* [x] 触控板（Synaptics，多点触摸手势全开）与小红点
* [x] F1、F2、F3、F5、F6、PrtSc（PrtSc 支持需要在系统设置中把截图快捷键改为 F13）；注意：睡眠之后除 PrtSc 外其他 F(x) 键功能失效，属于 ThinkPad E/L 系列固件 EC `_Qxx` 事件问题，见“已知问题”
* [x] 休眠/唤醒/关机/重启（电源 LED、合盖/开盖状态正常；HibernateMode=None，使用 S3 睡眠）
* [x] USB 全部端口（使用原生 `AppleUSBHostMergeProperties` 端口映射，不再依赖已失效的 `XhciPortLimit` 补丁）
* [x] HDMI 显示与 HDMI 音频（已添加 `hda-gfx=onboard-1`、`layout-id=15` 及 HDMI 连接器属性；需实机确认）
* [x] 3.5MM 耳机孔播放正常、内置麦克风正常；组合口耳麦麦克风原测试不可用（同平台 E470 报告在 layout 15 下可用，建议实机测试，也可尝试 `alcid=3/14/21` 对比）
* [x] hidpi（未测试，1920x1080 可用 one-key-hidpi 等工具生成，理论上可用）
* [ ] SD 卡读取（已确认为 O2Micro 1217:8621 读卡器，无官方 macOS 驱动；仓库已移除原先误放的 RealtekCardReader 驱动）

## 使用方法

- 使用 MountEFI（或 OpenCore Configurator / OCAT）挂载 EFI 分区并复制 EFI 文件夹（原仓库内的 Hackintool.app 已移除以减小仓库体积）。
- 用 ProperTree 或 OCAT 编辑 `EFI/OC/config.plist`，使用 GenSMBIOS 生成并替换 `SystemSerialNumber`、`SystemUUID`、`MLB`（建议同时生成 `ROM`）。
- 首次启动或更换硬件后可先在 OpenCore 菜单使用 Reset NVRAM 清除旧 NVRAM，再启动 macOS。
- BIOS 建议：UEFI Only / 关闭 CSM / 关闭 Secure Boot / 开启 VT-x 与 Hyper-Threading（VT-d 保持默认即可，配置已启用 `DisableIoMapper`）。

## 本次修复与版本更新

- OpenCore 升级至 1.0.9：同步更新 `BOOTx64.efi`、`OpenCore.efi`、`OpenRuntime.efi`、`OpenCanopy.efi`、`ResetNvramEntry.efi`。
- 驱动升级：Lilu 1.7.3、VirtualSMC 1.3.9（SMCBatteryManager / SMCProcessor）、WhateverGreen 1.7.2、AppleALC 1.9.9、ECEnabler 1.0.6、FeatureUnlock 1.1.8、HibernationFixup 1.5.4、RealtekRTL8111 3.0.2、AirportBrcmFixup 2.2.1、BrcmPatchRAM 2.7.3（BlueToolFixup / BrcmFirmwareData / BrcmPatchRAM3 / BrcmBluetoothInjector）、VoodooPS2Controller 2.3.7。
- 显卡：macOS 13 起系统移除 Skylake 核显驱动，已按 WhateverGreen 方案将 HD 520 仿冒为 Kaby Lake HD 620（`device-id=0x5916`、`AAPL,ig-platform-id=0x59160000`，并添加 `AAPL,GfxYTile` 与 HDMI 连接器属性）。
- 声卡：改为在 `DeviceProperties` 的 `PciRoot(0x0)/Pci(0x1f,0x3)` 注入 `layout-id=15` 与 `hda-gfx=onboard-1`，同时给核显注入 `hda-gfx=onboard-1`，修复 HDMI 无声音问题（去掉重复的 `alcid=15` 启动参数）；修正 `Misc->Audio->AudioDevice` 为实际的 0x1f,0x3 路径。
- 无线网：macOS 14/15 苹果移除了博通 Wi-Fi 驱动，仓库加入 `SimpleBCM.kext`（[laobamac/SimpleBCM](https://github.com/laobamac/SimpleBCM) 1.2.1，Lilu 插件，无需 OCLP 根补丁），并按官方 fragment 同时保留 AirportBrcmFixup + AirPortBrcmNIC_Injector（BCM94352Z 的 14e4:43b1 需要注入），`MinKernel=23.0.0` 起生效；macOS 13 及更早仍使用原生 AirPortBrcmNIC + AirportBrcmFixup。
- USB：将旧的 `USBMapLegacy.kext`（AppleUSBMergeNub，仅面向旧系统）转换为原生 `USBMap.kext`（AppleUSBHostMergeProperties，适用于 macOS 11+），并将已失效的 `XhciPortLimit` 设为 `false`。
- 清理：移除硬件不匹配的 RealtekCardReader / RealtekCardReaderFriend（本机为 O2Micro 读卡器）、不再需要的 CtlnaAHCIPort（macOS 原生 AppleAHCIPort 已支持 8086:9d03）、SMCSuperIO（笔记本无 SuperIO 芯片）、USBInjectAll（未使用）、BrcmPatchRAM2（仅 10.14 及更早需要）；更新 `FixupAppleEfiImages=true`、补全 OpenCore 1.0.9 新增配置项并通过 `ocvalidate` 校验。
- 清理 OpenCore 示例残留（根目录 `#WARNING`、示例 ACPI/Booter/Kernel/Misc/NVRAM 项），避免误解与误加载。
- 移除仓库中的 `Hackintool.app`（约 41MB）。

## 已知问题

- 睡眠后除 PrtSc 外 F(x) 功能键失效：ThinkPad E/L 系列在 S3/S4 唤醒后固件 EC 的 `_Qxx` 查询事件不再触发（acidanthera/bugtracker#2522 等长期未解决），并非 EFI 配置错误；使用外接支持 macOS 的键盘可规避。
- SD 卡读取不支持：本机读卡器为 O2Micro 1217:8621，无官方 macOS 驱动。社区有仿冒为 Broadcom 14e4:16bc 并配合旧版 CtlnaSDXC.kext 的方案，但未在 macOS 14/15 验证，默认未启用。
- 组合口耳麦麦克风原测试不可用（见上方声卡说明）。
- 无线网在 macOS 14/15 依赖第三方 SimpleBCM.kext；如不需要可删除该 kext 及 config 中对应条目，EFI 体积也会相应减小。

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

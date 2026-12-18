# PlasmaVantage for Plasma 6

Control Lenovo charging modes, switch power profiles and check CPU power limits from the KDE Plasma system tray. This personal fork of [Scias/PlasmaVantage](https://gitlab.com/Scias/plasmavantage) is developed on a **ThinkBook 14 G8+ IPH (21VG)**. The widget shows the controls and sensors it can read on the laptop.

| Performance · 性能 | APM · 增强 | AQM · 安静 |
| :---: | :---: | :---: |
| [![Performance selected, PL1 65 W and PL2 85 W](screenshots/performance.png)](screenshots/performance.png) | [![APM selected, PL1 50 W and PL2 65 W](screenshots/apm.png)](screenshots/apm.png) | [![AQM selected, PL1 20 W and PL2 40 W](screenshots/aqm.png)](screenshots/aqm.png) |

> **中文使用说明**　支持的 ThinkBook 在插电和离电时都可在原有三档之外选择「增强 APM」或「安静 AQM」。这两档下 KDE 仍显示「平衡」。插拔电源后自动退出扩展档，沿用 KDE 的自动切档设置。在小组件里点「平衡」可退出扩展档，点「恢复自动」可回到当前供电状态对应的 KDE 默认档位。

## Install the widget

The widget uses Plasma 6, Bash, `busctl` and Polkit. KDE PowerDevil provides the standard power profiles. You can use the widget without the optional ThinkBook driver.

```bash
git clone https://github.com/hycx233/plasmavantage.git
cd plasmavantage
kpackagetool6 -t Plasma/Applet -i ./package
```

Enable **PlasmaVantage** in System Tray Settings or add it from the widget picker. To update an existing installation, run `kpackagetool6 -t Plasma/Applet -u ./package` from the updated checkout. If Plasma still shows the previous version, sign out and back in.

## What the panel shows

- **Performance and cooling** — switch KDE profiles and check CPU package temperature, fan speed, PL1, PL2 and TCC. Fan speed on the 21VG requires a separate `thinkbook21vg` hwmon sensor.
- **Battery and power** — choose Fast, Standard or Long life when the battery exposes `charge_types`. The adapter rating is the capacity reported by firmware. System power on the 21VG is an estimate from the PSys energy counter, scaled by two for this machine. Neither value measures USB-C input current.
- **Device controls** — the kernel's `ideapad_laptop` driver provides Fn lock, Always On USB and battery conservation on supported laptops. [LenovoLegionLinux](https://github.com/johnfanv2/LenovoLegionLinux) can also expose the Windows key, touchpad, rapid charging, display overdrive and hybrid graphics controls.

## ThinkBook power profiles

The optional driver is restricted to **Lenovo 21VG with BIOS SWCN24WW**. Driver 0.2 adds two firmware presets over KDE Balanced on both AC and battery power. KDE continues to display Balanced while the widget shows the active preset.

| Widget selection | KDE profile | PL1 | PL2 | TCC |
| --- | --- | ---: | ---: | ---: |
| Performance | Performance | 60–65 W | 85 W | 95 °C |
| Boost (APM) | Balanced | 45–50 W | 65 W | 95 °C |
| Balanced | Balanced | 35 W | 50 W | 90 °C |
| Quiet (AQM) | Balanced | 20 W | 40 W | 85 °C |

These readings came from one 21VG connected to a 140 W adapter with adaptive thermal management enabled. PL1 and PL2 are the sustained and short-term package power limits read via MMIO. They can take a few seconds to settle after switching. TCC is the CPU's critical temperature minus the configured thermal offset. The AC test did not measure sustained load power or fan noise.

On battery, the same machine reported PL2 / TCC of **65 W / 95 °C** in APM, **50 W / 90 °C** in Balanced and **30 W / 85 °C** in AQM. During separate three-minute, 16-thread CPU runs at about 26 °C ambient, package power averaged 35 W in APM and 20 W in Balanced over the final minute. AQM was checked at idle only.

Choose **Balanced** in PlasmaVantage to clear an override. Selecting Balanced again in KDE can leave the override active because KDE already reports that profile. **Restore default** selects the profile configured for the current power source. The widget leaves the saved AC, battery and low-battery settings unchanged.

While an override is active, the driver checks every two seconds for a change of power source or another firmware mode and clears the override when detected. Switching to Performance on AC and restoring Balanced on battery were tested on hardware. Both directions of the power source change were tested in simulation. The driver does not enable Geek mode.

## Optional system components

Run the following commands from the repository root. Each helper has a separate Polkit policy for active local sessions. Review the corresponding helper and policy before installing them as root.

### Charging without a password prompt

The [charging helper](package/contents/util/plasmavantage-helper) accepts only `Fast`, `Standard` and `Long_Life`. It finds the first battery charging interface and checks which modes it supports. Other device toggles still request authorization when required.

```bash
sudo install -Dm755 package/contents/util/plasmavantage-helper /usr/lib/plasmavantage/plasmavantage-helper
sudo install -Dm644 package/contents/util/io.github.hycx233.plasmavantage.policy /usr/share/polkit-1/actions/io.github.hycx233.plasmavantage.policy
```

### APM and AQM on the 21VG

Check the model and BIOS first. The expected values are `21VG`, `ThinkBook 14 G8+ IPH` and `SWCN24WW`.

```bash
cat /sys/class/dmi/id/{product_name,product_version,bios_version}
```

Install DKMS, the kernel build tools and headers matching your running kernel. The [driver](driver/thinkbook21vg_profile.c) calls Lenovo's ACPI DYTC method. Loading it leaves the current profile unchanged. The [profile helper](package/contents/util/plasmavantage-profile) accepts only `apm`, `aqm` and `off`.

```bash
sudo install -Dm644 -t /usr/src/thinkbook21vg-profile-0.2 driver/{Kbuild,Makefile,dkms.conf,thinkbook21vg_profile.c}
sudo dkms install thinkbook21vg-profile/0.2 -k "$(uname -r)"
sudo modprobe thinkbook21vg_profile
sudo install -Dm755 package/contents/util/plasmavantage-profile /usr/lib/plasmavantage/plasmavantage-profile
sudo install -Dm644 package/contents/util/io.github.hycx233.plasmavantage.profile.policy /usr/share/polkit-1/actions/io.github.hycx233.plasmavantage.profile.policy
cat /sys/kernel/thinkbook21vg_profile/mode
```

On Arch Linux, the DKMS hooks rebuild the module when the kernel and matching headers are upgraded. Custom kernels without installed headers require a separate matching build. After a BIOS update, the driver will refuse to load until the new firmware has been checked and added to the supported versions. The standard KDE and charging controls remain available without it.

## Credits and license

This is an independent project, unaffiliated with Lenovo and provided without warranty. The widget is licensed under [MPL 2.0](LICENSE.md). The optional kernel driver is licensed under [GPL-2.0-only](driver/COPYING). Some icons are derived from [SVG Repo](https://www.svgrepo.com).

The upstream translations include French, Italian (ThePirate42), Dutch (Heimen Stoffels), Ukrainian (cappelikan), Russian (ThisUsernameHasBeenTaken), Greek (Apostolos Katranitsas), Chinese (Biaogo), Spanish (Javier López) and Polish (Damian Kawałek). The new controls have English and Simplified Chinese labels. See the [translation template](package/translate/template.pot) to add another language.

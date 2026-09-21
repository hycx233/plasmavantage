<div align="center">![plasmoid](screenshots/v0.1.png)</div>

# PlasmaVantage for Plasma 6

This plasmoid allows you to easily control features of your Lenovo Legion, Ideapad, or ThinkBook laptop such as battery charging modes, conservation mode, hybrid graphics and more that are exposed by the [LenovoLegionLinux](https://github.com/johnfanv2/LenovoLegionLinux) and Ideapad kernel modules.
This is meant to offer an alternative to the official, proprietary and Windows-only Lenovo Vantage.

## Requirements

- [LenovoLegionLinux](https://github.com/johnfanv2/LenovoLegionLinux) kernel module for:
    - Windows key toggle
    - Touchpad toggle
    - Battery fast charge mode
    - Display overdrive
    - Hybrid GPU mode
- Ideapad kernel module (Included in mainline Linux) for:
    - Fn lock toggle
    - Battery conservation mode
    - Always ON USB charging
    - Fast, standard, and long-life charging on laptops that expose `/sys/class/power_supply/*/charge_types`

## Installing the restricted charging-mode helper

The plasmoid normally asks Polkit for authorization when it needs to write a root-owned sysfs control. For password-less charging-mode changes, install the included restricted helper and its policy as root:

```bash
sudo install -Dm755 package/contents/util/plasmavantage-helper /usr/lib/plasmavantage/plasmavantage-helper
sudo install -Dm644 package/contents/util/io.github.hycx233.plasmavantage.policy /usr/share/polkit-1/actions/io.github.hycx233.plasmavantage.policy
```

The policy permits an active local session to invoke only the root-owned helper. The helper discovers the battery itself and accepts only `Fast`, `Standard`, or `Long_Life`; it cannot write arbitrary paths or values. Other controls continue to request authorization. Do not make the sysfs controls globally writeable.

## Disclaimer

- This is just a hobby project and is **NOT AFFILIATED WITH LENOVO IN ANY WAY**.
- This plasmoid just uses sysfs interfaces provided by LenovoLegionLinux and ideapad modules. Since Lenovo never officially supported these interfaces on Linux, many of them were discovered through reverse engineering and ACPI disassembling.
Therefore, just like LLL or the Linux kernel, **THIS COMES WITH NO WARRANTY AND SHOULD BE USED AT YOUR OWN RISK**.

## Issues

Please open an issue if you can toggle options using legion_gui/_cli but not with this plasmoid.

- The controls state will not refresh if the plasmoid is expanded and the user uses Fn buttons or another tool to switch one of the controls.

## Translations

- [X] French
- [X] Italian (by ThePirate42)
- [X] Dutch (by Heimen Stoffels)
- [X] Ukrainian (by cappelikan)
- [X] Russian (by ThisUsernameHasBeenTaken)
- [X] Greek (by Apostolos Katranitsas)
- [X] Chinese (by Biaogo)
- [X] Spanish (by Javier López)
- [X] Polish (by Damian Kawałek)

If you wish to contribute your own, send your `language.po` made from `translate/template.pot` via a merge request or an issue.

## Roadmap / TODO

- [ ] Improve look and feel
- [ ] Customize and rearrange controls
- [ ] Customize plasmoid/tray icon
- [ ] Add an icons-only compact mode
- [X] Show prompt to reboot for settings that need it to apply (v0.21)
- [X] Localisation support (v0.25)
- [X] Password-less operation (v0.20)
- [X] Notifications (v0.22)
- [ ] OSD
- [ ] Requirements checks & better error detection
- [ ] Support Thinkpads and possibly other laptop drivers

## License

Mozilla Public License 2.0.

## Credits

Some of the icons used in this project are derivative work from [SVGRepo](https://www.svgrepo.com).

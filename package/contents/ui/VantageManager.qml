import QtQuick

import org.kde.plasma.private.sessions
import org.kde.plasma.plasma5support as Plasma5Support

// "/sys/module/legion_laptop/drivers/platform:legion/PNP0C09:00/"
// "/sys/module/ideapad_laptop/drivers/platform:ideapad_acpi/VPC2004:00/)"
// "/sys/class/leds/platform::ylogo/brightness"

Item {
    readonly property string sudoPrefix: "pkexec sh -c "
    readonly property string chargeModeHelper: "/usr/lib/plasmavantage/plasmavantage-helper"
    readonly property string ideapadModPath: "/sys/bus/platform/drivers/ideapad_acpi/VPC2004:00/"
    property string legionModPath: "/sys/bus/platform/drivers/legion/"
    readonly property string ylogoLedPath: "/sys/class/leds/platform::ylogo/brightness/"
    readonly property string ioportLedPath: "/sys/class/leds/platform::ioport/brightness/"
    property string chargeTypesPath: ""

    readonly property var vantageControls: [{
        "name" : i18n("Fn lock"),
        "desc" : i18n("Access multimedia keys without holding Fn"),
        "tip" : i18n("When enabled, the multimedia functions will be accessible without having to hold the Fn key."),
        "pIcon" : "fnlock",
        "param" : "fn_lock",
        "module" : "ideapad"
    },{
        "name" : i18n("Super key"),
        "desc" : i18n("Enables the Super/Windows key"),
        "tip" : i18n("Whether to enable or not the Super (Windows) key."),
        "pIcon" : "superkey",
        "param" : "winkey",
        "module" : "legion"
    },{
        "name" : i18n("Touchpad"),
        "desc" : i18n("Enables the laptop's touchpad"),
        "tip" : i18n("Whether to enable or not the laptop's touchpad."),
        "pIcon" : "touchpad",
        "param" : "touchpad",
        "module" : "legion"
    },{
        "name" : i18n("Battery conservation mode"),
        "desc" : i18n("Limits the charge of the battery to extend its lifespan"),
        "tip" : i18n("When enabled, the battery will not charge above a certain value (usually around 50-70%) in order to extend its lifespan."),
        "pIcon" : "batsave",
        "param" : "conservation_mode",
        "module" : "ideapad"
    },{
        "name" : i18n("Battery fast charge mode"),
        "desc" : i18n("Allows the battery to charge faster"),
        "tip" : i18n("When enabled, allows the battery to charge faster at the cost of its lifespan."),
        "pIcon" : "fastcharge",
        "param" : "rapidcharge",
        "module" : "legion"
    },{
        "name" : i18n("Always On USB"),
        "desc" : i18n("Keeps the USB ports always powered on"),
        "tip" : i18n("Keeps the USB ports powered on even if the laptop is suspended."),
        "pIcon" : "usbcharging",
        "param" : "usb_charging",
        "module" : "ideapad"
    },{
        "name" : i18n("Display Overdrive"),
        "desc" : i18n("Reduces the laptop's display latency"),
        "tip" : i18n("Reduces the display latency in order to limit ghosting and trailing images.\nIncreases power consumption and may introduce other graphical defects."),
        "pIcon" : "overdrive",
        "param" : "overdrive",
        "module" : "legion"
    },{
        "name" : i18n("Hybrid graphics mode"),
        "desc" : i18n("Enables the laptop's integrated graphics"),
        "tip" : i18n("Enables the processor's integrated graphics.\nDecreases power consumption by allowing the dedicated GPU to power down and work only when necessary but slighty decreases performance.\nReboot is required to apply the change."),
        "pIcon" : "hybrid",
        "param" : "gsync",
        "module" : "legion",
        "reboot" : true
    }]

    readonly property var chargeModeControl: {
        "name" : i18n("Battery charging mode"),
        "desc" : i18n("Select fast, standard, or battery-preserving charging"),
        "tip" : i18n("Fast charges as quickly as the firmware permits. Standard uses normal charging. Long life limits the maximum charge level to extend battery lifespan."),
        "pIcon" : "fastcharge",
        "param" : "charge_types",
        "module" : "charge_types",
        "controlType" : "chargeMode"
    }

    SessionManagement {
        id: session
    }

    function initialize() {
        alog("Initialization...")
        checkAndBuild()
    }

    function checkAndBuild() {
        alog("Looking for a battery charge_types interface...")
        executable.exec("for charge_types_file in /sys/class/power_supply/*/charge_types; do if [ -f \"$charge_types_file\" ]; then printf '%s\\n' \"$charge_types_file\"; break; fi; done")
    }

    function firstBuild() {
        alog("Set legion module path:" + legionModPath)
        for (let c of vantageControls) {
            if (chargeTypesPath && (c.param === "conservation_mode" || c.param === "rapidcharge")) continue
            appendControl(c)
        }
        if (chargeTypesPath) appendControl(chargeModeControl)
    }

    function appendControl(c) {
        vantageModel.append({
            "name" : c.name,
            "desc" : c.desc,
            "tip" : c.tip,
            "pIcon" : c.pIcon,
            "param" : c.param,
            "module" : c.module,
            "reboot" : "reboot" in c ? c.reboot : false,
            "controlType" : "controlType" in c ? c.controlType : "toggle",
            "busy" : false,
            "value" : -1,
        })
        readParam(c.module, c.param)
    }

    function readParam(module, param) {
        alog("Read request: Module=" + module + ", Param=" + param)
        let sysfsPath
        if (module == "legion") sysfsPath = legionModPath
        else if (module == "ideapad") sysfsPath = ideapadModPath
        else if (module == "charge_types") {
            if (!chargeTypesPath) return
            sysfsPath = chargeTypesPath
        }
        else return
        executable.exec("cat " + sysfsPath + param)
    }

    function toggleParam(module, param, value) {
        alog("Toggle request: Module=" + module + ", Param=" + param + ", Value=" + value)
        let sysfsPath
        if (module == "legion") sysfsPath = legionModPath
        else if (module == "ideapad") sysfsPath = ideapadModPath
        else if (module == "charge_types") {
            if (!chargeTypesPath) return
            sysfsPath = chargeTypesPath
        }
        else return
        if (module === "charge_types") {
            const chargeValues = ["Fast", "Standard", "Long_Life"]
            if (value < 0 || value >= chargeValues.length) return
            let chargeValue = chargeValues[value]
            executable.exec("if [ -x " + chargeModeHelper + " ]; then pkexec " + chargeModeHelper + " set-charge-mode " + chargeValue + "; else LANG=C echo " + chargeValue + " > " + sysfsPath + param + "; fi", false)
        } else {
            executable.exec("LANG=C echo "+ value + " > " + sysfsPath + param, false)
        }
    }

    // TODO: Give each control its own Datasource object
    Plasma5Support.DataSource {
        id: executable

        engine: "executable"
        connectedSources: []

        onNewData: (cmd, data) => {
            const stdout = data["stdout"]
            const stderr = data["stderr"]

            alog("Exec: " + cmd)
            if (stderr) alog("ERROR: " + stderr)

            disconnectSource(cmd)

            if (cmd.startsWith("for charge_types_file")) {
                const chargeTypesFile = stdout.trim()
                chargeTypesPath = chargeTypesFile ? chargeTypesFile.slice(0, chargeTypesFile.lastIndexOf("/") + 1) : ""
                if (chargeTypesPath) alog("Found charge_types at " + chargeTypesPath)
                else alog("No charge_types interface found")
                alog("Checking kernel version...")
                executable.exec("uname -r")
                return
            }

            // Workaround to set the correct module path on kernel >= 7.x
            if (cmd.startsWith("uname")) {
                if (stdout.startsWith("7")) {
                    legionModPath += "legion/"
                }
                else {
                    legionModPath += "PNP0C09:00/"
                }
                firstBuild()
                return
            }

            let index
            for (index = 0; index < vantageModel.count; index++) {
                if (cmd.includes(vantageModel.get(index).param)) break
            }

            if (index >= vantageModel.count) return

            let control = vantageModel.get(index)
            if (cmd.startsWith("cat") && !stderr) {
                let newValue
                if (control.module === "charge_types") {
                    if (stdout.includes("[Fast]")) newValue = 0
                    else if (stdout.includes("[Standard]")) newValue = 1
                    else if (stdout.includes("[Long_Life]")) newValue = 2
                    else newValue = -1
                } else {
                    newValue = parseInt(stdout)
                }
                if (newValue >= 0 && control.value != newValue) {
                    alog("Element update: " + control.param + " from " + control.value + " to " + newValue)
                    control.value = newValue
                }
                control.busy = false
            }
            else if (cmd.includes("echo") || cmd.includes(chargeModeHelper)) {
                if (stderr.includes("Permission")) {
                    alog("Permission denied, retrying as root...")
                    exec(cmd, true)
                    return
                }
                else if (!stderr) {
                    readParam(control.module, control.param)
                    ready(control.param, true)
                }
                else {
                    control.busy = false
                    ready(control.param, false)
                }
            }
        }

        function exec(cmd, root) {
            if (!root) connectSource(cmd)
            else connectSource(sudoPrefix + '"' + cmd + '"')
        }

    }

    function updateModel() {
        alog("Model update...")
        for (let i = 0; i < vantageModel.count; i++) {
            let control = vantageModel.get(i)
            readParam(control.module, control.param)
        }
    }

    function reboot() {
        session["requestReboot"](0)
    }

    function alog(msg) {
        console.log("PlasmaVantage: " + msg)
    }

    signal ready(string param, bool success)
}

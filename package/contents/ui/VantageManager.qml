import QtQuick

import org.kde.plasma.private.sessions
import org.kde.plasma.plasma5support as Plasma5Support

Item {
    readonly property var vantageControls: [{
        "name" : i18n("Fn lock"),
        "desc" : i18n("Access multimedia keys without holding Fn"),
        "tip" : i18n("When enabled, the multimedia functions will be accessible without having to hold the Fn key."),
        "pIcon" : "fnlock",
        "param" : "fn_lock"
    },{
        "name" : i18n("Super key"),
        "desc" : i18n("Enables the Super/Windows key"),
        "tip" : i18n("Whether to enable or not the Super (Windows) key."),
        "pIcon" : "superkey",
        "param" : "winkey"
    },{
        "name" : i18n("Touchpad"),
        "desc" : i18n("Enables the laptop's touchpad"),
        "tip" : i18n("Whether to enable or not the laptop's touchpad."),
        "pIcon" : "touchpad",
        "param" : "touchpad"
    },{
        "name" : i18n("Battery conservation mode"),
        "desc" : i18n("Limits the charge of the battery to extend its lifespan"),
        "tip" : i18n("When enabled, the battery will not charge above a certain value (usually around 50-70%) in order to extend its lifespan."),
        "pIcon" : "batsave",
        "param" : "conservation_mode"
    },{
        "name" : i18n("Battery fast charge mode"),
        "desc" : i18n("Allows the battery to charge faster"),
        "tip" : i18n("When enabled, allows the battery to charge faster at the cost of its lifespan."),
        "pIcon" : "fastcharge",
        "param" : "rapidcharge"
    },{
        "name" : i18n("Always On USB"),
        "desc" : i18n("Keeps the USB ports always powered on"),
        "tip" : i18n("Keeps the USB ports powered on even if the laptop is suspended."),
        "pIcon" : "usbcharging",
        "param" : "usb_charging"
    },{
        "name" : i18n("Display Overdrive"),
        "desc" : i18n("Reduces the laptop's display latency"),
        "tip" : i18n("Reduces the display latency in order to limit ghosting and trailing images.\nIncreases power consumption and may introduce other graphical defects."),
        "pIcon" : "overdrive",
        "param" : "overdrive"
    },{
        "name" : i18n("Hybrid graphics mode"),
        "desc" : i18n("Enables the laptop's integrated graphics"),
        "tip" : i18n("Enables the processor's integrated graphics.\nDecreases power consumption by allowing the dedicated GPU to power down and work only when necessary but slighty decreases performance.\nReboot is required to apply the change."),
        "pIcon" : "hybrid",
        "param" : "gsync",
        "reboot" : true
    }]

    readonly property string command: {
        const path = decodeURIComponent(Qt.resolvedUrl("../util/plasmavantage-control").toString().slice(7))
        return "/usr/bin/bash '" + path.split("'").join("'\\''") + "' "
    }
    readonly property var chargingModes: ["Fast", "Standard", "Long_Life"]
    readonly property string activeMode: snapshot.mode === "apm" || snapshot.mode === "aqm" ? snapshot.mode : snapshot.profile || ""
    readonly property string charging: chargingModes.find(m => (snapshot.charge_types || "").includes("[" + m + "]")) || ""
    readonly property bool busy: pending !== null
    property var snapshot: ({})
    property real watts: NaN
    property var pending: null
    property bool reading: false
    property bool staleRead: false
    property string error: ""
    property bool rebootNeeded: false

    SessionManagement { id: session }

    function supported(control) {
        if (snapshot.charge_types && ["conservation_mode", "rapidcharge"].includes(control.param)) return false
        return ["0", "1"].includes(snapshot[control.param])
    }

    function refresh() {
        if (reading || (pending && !pending.verify)) return
        reading = true
        executable.connectSource(command + "read")
    }

    function change(key, value, reboot = false) {
        if (busy) return
        error = ""
        pending = {key, value: String(value), reboot, verify: false}
        executable.connectSource(command + key + " " + value)
    }

    function update(stdout) {
        const next = {}
        for (const line of stdout.trim().split("\n")) {
            const i = line.indexOf("=")
            if (i > 0) next[line.slice(0, i)] = line.slice(i + 1)
        }
        const dt = parseFloat(next.uptime) - parseFloat(snapshot.uptime)
        let energy = Number(next.energy) - Number(snapshot.energy)
        if (energy < 0) energy += Number(next.range)
        // The 21VG PSys counter reports half the measured platform energy.
        watts = dt > 0.3 && dt < 6 ? 2 * energy / dt / 1e6 : NaN
        snapshot = next
    }

    function finish(ok) {
        if (!ok) {
            error = i18n("The change could not be confirmed. Check the current setting.")
        } else if (pending.reboot) {
            rebootNeeded = true
            requestRestart()
        }
        if (ok && pending.key !== "profile") {
            const control = vantageControls.find(c => c.param === pending.key)
            const label = control ? control.name : i18n("Battery charging mode")
            const mode = control ? (pending.value === "1" ? i18n("enabled") : i18n("disabled"))
                                 : [i18n("Fast"), i18n("Standard"), i18n("Long life")][chargingModes.indexOf(pending.value)]
            changed(label, mode, pending.reboot)
        }
        pending = null
    }

    Plasma5Support.DataSource {
        id: executable
        engine: "executable"
        connectedSources: []

        onNewData: (cmd, data) => {
            disconnectSource(cmd)
            const ok = data["exit code"] === 0
            if (!ok) console.warn("PlasmaVantage:", data.stderr, data["exit code"])
            if (cmd === command + "read") {
                reading = false
                if (staleRead) {
                    staleRead = false
                    Qt.callLater(refresh)
                    return
                }
                if (!ok) {
                    snapshot = {}
                    error = i18n("Could not read device status.")
                    if (pending && pending.verify) finish(false)
                    return
                }
                update(data.stdout)
                if (!pending || !pending.verify) return
                const actual = pending.key === "profile" ? activeMode
                             : pending.key === "charge_types" ? charging : snapshot[pending.key]
                finish(actual === pending.value || pending.reboot)
            } else if (pending) {
                staleRead = reading
                if (!ok) finish(false)
                else pending.verify = true
                refresh()
            }
        }
    }

    function reboot() { session.requestReboot(0) }
    signal changed(string label, string value, bool restart)
    signal requestRestart()
}

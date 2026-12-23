import QtQuick 2.12

Item {
    id: tile
    property var surface
    property string code
    property string secondary: ""
    property bool shortcut: false
    readonly property bool icon: ["emoji","enter","delete","globe","check","shift"].indexOf(code)>=0 &&
                                  !(code==="shift" && surface.numbers)
    readonly property bool primary: code==="enter" || code==="globe" || code==="check" ||
                                    (code==="shift" && surface.upper)
    readonly property bool utility: code==="shift" || code==="delete" || code==="emoji" || code==="more"
    readonly property bool control: ["mode","numbers","space","EN"].indexOf(code)>=0
    readonly property bool digit: secondary!=="" && !shortcut
    readonly property real u: surface.unit
    readonly property string caption: surface.labelFor(code)
    enabled: code!=="enter" || !surface.input || !surface.input.actionKeyOverride ||
             surface.input.actionKeyOverride.enabled
    opacity: enabled ? 1 : 0.5
    Accessible.name: {
        var names = {emoji:"Emoji", more:surface.extra?"Back to Sinhala":"More Sinhala characters",
            "\u200d":"Zero-width joiner", "\u200c":"Zero-width non-joiner", globe:"Languages", EN:surface.latin?"Switch to Sinhala":"Switch to English", delete:"Backspace",
            check:"Finish word", space:"Space", enter:"Enter", shift:"Shift",
            mode:surface.direct?"Switch to Singlish":"Direct Sinhala",
            numbers:surface.numbers?"Letters":"Numbers and symbols"}
        return names[code] || caption
    }
    Accessible.role: Accessible.Button
    Accessible.onPressAction: surface.press(code)
    Rectangle {
        id: face
        anchors.fill: parent
        anchors.leftMargin: surface.gap
        anchors.rightMargin: surface.gap
        anchors.topMargin: surface.gap*1.3
        anchors.bottomMargin: surface.gap*1.3
        radius: Math.min(height*0.24,u*0.225)
        color: {
            if (touch.pressed) return "#2699f2"
            if (tile.primary) return surface.accent
            if (tile.utility) return surface.dark ? "#516782" : "#526b89"
            if (tile.shortcut || (tile.control && code!=="space")) return surface.soft
            return surface.keyColor
        }
        Image {
            visible: tile.icon
            anchors.centerIn: parent
            source: tile.icon ? "icons/"+tile.code+".svg" : ""
            sourceSize.width: Math.round(Math.min(parent.width*0.74,parent.height*0.66,u*0.65))
            fillMode: Image.PreserveAspectFit
        }
        Text {
            anchors.centerIn: parent
            anchors.verticalCenterOffset: tile.shortcut ? -parent.height*0.155 : tile.digit ? parent.height*0.065 : 0
            width: parent.width*0.95
            height: tile.shortcut ? parent.height*0.6 : parent.height
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            visible: !tile.icon
            text: tile.caption
            font.family: /[\u0d80-\u0dff]/.test(text) ? "Noto Sans Sinhala" : "Ubuntu Sans"
            textFormat: Text.PlainText
            color: tile.utility || touch.pressed ? "white" :
                   code==="EN" || code==="mode" ? (surface.dark?"#8dcaff":"#064c98") : surface.ink
            font.pixelSize: u * (tile.shortcut ? 0.42 : code==="mode" && !surface.direct ? 0.54 :
                                  tile.control || tile.utility ? 0.39 : 0.56)
            fontSizeMode: Text.Fit
            minimumPixelSize: 8
            font.weight: tile.control || tile.shortcut ? Font.DemiBold : Font.Normal
        }
        Text {
            text: tile.secondary
            font.family: tile.shortcut ? "Noto Sans Sinhala" : "Ubuntu Sans"
            visible: text!==""
            color: touch.pressed ? "white" : surface.muted
            font.pixelSize: Math.min(tile.shortcut ? u*0.33 : u*0.26,parent.height*0.28)
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.horizontalCenterOffset: tile.shortcut ? 0 : parent.width*0.29
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: parent.height*(tile.shortcut?0.24:-0.33)
        }
    }
    // Keep the spaces between key faces tappable. A held key never also sends a tap.
    MouseArea {
        id: touch
        objectName: "key-"+tile.code
        anchors.fill: parent
        pressAndHoldInterval: 410
        property bool handled: false
        property real dragOrigin: 0
        property bool dragging: false
        onPressed: {
            dragOrigin = mouse.x
            dragging = false
            handled = false
            surface.feedback()
        }
        onPositionChanged: {
            if (!pressed || tile.code!=="space" || (handled && !dragging)) return
            var delta = mouse.x - dragOrigin
            var step = tile.u * 0.48
            if (Math.abs(delta) < step) return
            if (!dragging) {
                surface.commit()
                dragging = handled = true
            }
            var direction = delta > 0 ? 1 : -1
            var count = Math.floor(Math.abs(delta)/step)
            dragOrigin += direction * count * step
            for (var i = 0; i < count; ++i)
                surface.keyAction("", direction > 0 ? "right" : "left")
        }
        onPressAndHold: {
            if (handled || !containsMouse) return
            if (tile.code==="delete") {
                handled=true
                surface.press("delete")
                repeatDelete.start()
            } else if (tile.digit) {
                handled=true
                surface.press(tile.secondary)
            } else if (tile.code==="space" || tile.code==="EN") {
                handled=true
                surface.press("globe")
            } else if (tile.code===".") {
                handled=true
                surface.press(",")
            }
        }
        onReleased: {
            repeatDelete.stop()
            if (!handled && containsMouse) surface.press(tile.code)
        }
        onCanceled: repeatDelete.stop()
        Timer {
            id: repeatDelete
            interval: 90
            repeat: true
            onTriggered: {
                if (touch.pressed && touch.containsMouse && tile.visible) surface.press("delete")
                else stop()
            }
        }
    }
}

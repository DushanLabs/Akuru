import QtQuick 2.12

Rectangle {
    id: splash

    readonly property real scaleUnit: Math.min(1.2, width / 370, height / 540)

    objectName: "splash"
    clip: true

    Repeater {
        model: 5

        Rectangle {
            width: Math.max(splash.width, splash.height) * (1.05 + index * 0.15)
            height: width
            x: splash.width * 0.92 - width / 2
            y: splash.height * 1.32 - height / 2
            radius: width / 2
            color: "transparent"
            border.color: "#227ebaff"
            border.width: 1.5
        }

    }

    Column {
        anchors.centerIn: parent
        anchors.verticalCenterOffset: -14 * splash.scaleUnit
        spacing: 9 * splash.scaleUnit

        Image {
            width: 220 * splash.scaleUnit
            height: 134 * splash.scaleUnit
            anchors.horizontalCenter: parent.horizontalCenter
            source: "../assets/typing.svg"
            sourceSize.width: 720
            fillMode: Image.PreserveAspectFit
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "Akuru"
            color: "white"
            font.bold: true
            font.letterSpacing: -1.5
            font.pixelSize: 52 * splash.scaleUnit
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: win.t("Sinhala Keyboard")
            color: "#d7ebff"
            font.pixelSize: 18 * splash.scaleUnit
        }

    }

    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Math.min(42, parent.height * 0.065)
        font.pixelSize: 13
        font.letterSpacing: 1
        color: "#d6eaff"
        text: "DushanDev"
    }

    MouseArea {
        anchors.fill: parent
        onClicked: launch.active = false
    }

    SequentialAnimation {
        running: true

        PauseAnimation {
            duration: 640
        }

        ScriptAction {
            script: composer.open()
        }

        NumberAnimation {
            target: splash
            property: "opacity"
            to: 0
            duration: 190
        }

        ScriptAction {
            script: launch.active = false
        }

    }

    gradient: Gradient {
        GradientStop {
            position: 0
            color: "#102657"
        }

        GradientStop {
            position: 0.54
            color: "#123ca3"
        }

        GradientStop {
            position: 1
            color: "#155eef"
        }

    }

}

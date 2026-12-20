import QtQuick 2.12

Rectangle {
    id: splash

    readonly property real side: Math.max(48, Math.min(132, width * 0.28, height * 0.22))

    objectName: "splash"
    clip: true

    Repeater {
        model: 3

        Rectangle {
            width: splash.side * (2.5 + index * 1.8)
            height: width
            radius: width / 2
            color: "transparent"
            border.color: "#194f91ff"
            anchors.centerIn: parent
        }

    }

    Column {
        anchors.centerIn: parent
        spacing: splash.side * 0.1

        Image {
            anchors.horizontalCenter: parent.horizontalCenter
            width: splash.side
            height: width
            source: "../assets/akuru.png"
            sourceSize.width: 384
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "Akuru"
            font.bold: true
            font.pixelSize: splash.side * 0.38
            color: "white"
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: win.t("Private font library")
            font.pixelSize: Math.max(12, splash.side * 0.14)
            color: "#c6daff"
        }

    }

    Row {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Math.min(42, parent.height * 0.055)
        spacing: 6

        Image {
            source: "../assets/dushandev.png"
            width: 38
            height: width
            sourceSize.width: 128
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: "DushanDev"
            color: "white"
            font.pixelSize: 14
            font.bold: true
        }

    }

    MouseArea {
        anchors.fill: parent
        onClicked: launch.active = false
    }

    SequentialAnimation {
        running: true

        PauseAnimation {
            duration: 680
        }

        NumberAnimation {
            target: splash
            property: "opacity"
            to: 0
            duration: 200
        }

        ScriptAction {
            script: launch.active = false
        }

    }

    gradient: Gradient {
        GradientStop {
            position: 0
            color: "#102e74"
        }

        GradientStop {
            position: 1
            color: "#091b46"
        }

    }

}

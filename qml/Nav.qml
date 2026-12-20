import QtQuick 2.12
import QtQuick.Controls 2.5
import QtQuick.Layouts 1.12

ToolButton {
    property int pos
    readonly property bool labels: metrics.rail ? metrics.fullRail : metrics.footerHeight > 48

    objectName: "nav-" + pos
    padding: 0
    Accessible.role: Accessible.PageTab
    Accessible.selected: page === pos
    onClicked: go(pos)
    Accessible.name: titles[pos]

    background: Rectangle {
        radius: 12
        color: page === pos ? (dark ? "#203967" : "#e5edff") : "transparent"
    }

    contentItem: Item {
        Column {
            anchors.centerIn: parent
            width: parent.width
            spacing: 3

            Image {
                anchors.horizontalCenter: parent.horizontalCenter
                source: "../assets/nav" + pos + ".svg"
                sourceSize.width: 72
                width: 24
                height: 24
            }

            Text {
                width: parent.width
                visible: labels
                font.family: win.font.family
                text: titles[pos]
                horizontalAlignment: Text.AlignHCenter
                color: page === pos ? accent : muted
                font.pixelSize: metrics.fullRail ? 14 : 12
                font.bold: page === pos
                minimumPixelSize: 9
                fontSizeMode: Text.Fit
            }

        }

    }

}

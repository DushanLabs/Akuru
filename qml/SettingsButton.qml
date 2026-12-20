import QtQuick 2.12
import QtQuick.Controls 2.5
import QtQuick.Layouts 1.12

ToolButton {
    objectName: "openSettings"
    Accessible.name: win.t("Settings")
    Layout.preferredWidth: 48
    Layout.preferredHeight: 48
    padding: 12
    onClicked: {
        Qt.inputMethod.hide();
        preferences.open();
    }

    background: Rectangle {
        color: parent.down ? (win.dark ? "#203967" : "#e5edff") : win.paper
        radius: 16
    }

    contentItem: Image {
        source: "../assets/gear.svg"
        sourceSize.width: 72
        fillMode: Image.PreserveAspectFit
    }

}

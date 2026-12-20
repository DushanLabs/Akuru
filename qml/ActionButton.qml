import QtQuick 2.12
import QtQuick.Controls 2.5
import QtQuick.Layouts 1.12

Button {
    Layout.minimumHeight: 48
    Layout.minimumWidth: 0
    implicitHeight: Math.max(48, contentItem.implicitHeight + 20)
    Layout.fillWidth: true

    contentItem: Text {
        text: parent.text
        textFormat: Text.PlainText
        font: parent.font
        color: parent.highlighted ? "white" : ink
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        wrapMode: Text.Wrap
    }

    background: Rectangle {
        radius: 14
        color: parent.highlighted ? win.brand : paper
        opacity: parent.down ? 0.65 : 1
    }

}

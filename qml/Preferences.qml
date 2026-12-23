import QtQuick 2.12
import QtQuick.Controls 2.5
import QtQuick.Layouts 1.12

Popup {
    id: panel

    property int section: -1
    readonly property var sections: [t("Font settings"), t("Change language"), t("Notifications"), t("Account"), t("Help"), t("About")]
    readonly property var icons: ["font", "language", "bell", "person", "help", "info"]

    function showSection(index) {
        Qt.inputMethod.hide();
        section = index;
        body.contentItem.contentY = 0;
    }

    function back() {
        if (section < 0)
            close();
        else
            showSection(-1);
    }

    objectName: "settingsPanel"
    parent: Overlay.overlay
    modal: true
    focus: true
    closePolicy: Popup.CloseOnPressOutside
    padding: 0
    width: Math.min(480, win.width)
    height: Math.max(1, win.height - win.inset - (win.inset > 0 ? metrics.footerHeight : 0))
    x: win.width - width
    onOpened: showSection(-1)
    onClosed: Qt.inputMethod.hide()

    Shortcut {
        sequences: ["Escape", "Back"]
        enabled: panel.visible && !cacheDialog.visible && !problem.visible
        onActivated: panel.back()
    }

    background: Rectangle {
        color: win.color
    }

    contentItem: ColumnLayout {
        spacing: 0

        RowLayout {
            Layout.fillWidth: true
            Layout.margins: 8

            ToolButton {
                objectName: "settingsBack"
                Layout.preferredWidth: 48
                Layout.preferredHeight: 48
                text: "←"
                font.pixelSize: 24
                Accessible.name: t("Back")
                onClicked: panel.back()
            }

            Heading {
                text: panel.section < 0 ? t("Settings") : panel.sections[panel.section]
            }

        }

        ScrollView {
            id: body

            objectName: "settingsScroll"
            Layout.fillHeight: true
            Layout.fillWidth: true
            contentWidth: availableWidth
            clip: true

            ColumnLayout {
                x: 16
                width: body.availableWidth - 32
                spacing: 10

                Button {
                    objectName: "profile"
                    visible: panel.section < 0
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    implicitHeight: 98
                    padding: 14
                    Accessible.name: t("Account")
                    onClicked: panel.showSection(3)

                    background: Rectangle {
                        radius: 20

                        gradient: Gradient {
                            GradientStop {
                                position: 0
                                color: win.brand
                            }

                            GradientStop {
                                position: 1
                                color: "#103baf"
                            }

                        }

                    }

                    contentItem: RowLayout {
                        spacing: 12

                        Rectangle {
                            Layout.preferredWidth: 50
                            Layout.preferredHeight: 50
                            radius: 25
                            color: "#ffffff"

                            Image {
                                anchors.centerIn: parent
                                width: 26
                                height: 26
                                sourceSize.width: 78
                                visible: !prefs.profileName
                                source: "../assets/person.svg"
                            }

                            Text {
                                anchors.centerIn: parent
                                color: win.brand
                                font.pixelSize: 22
                                font.bold: true
                                text: prefs.profileName.slice(0, 1).toUpperCase()
                                textFormat: Text.PlainText
                            }

                        }

                        ColumnLayout {
                            Layout.minimumWidth: 0
                            Layout.fillWidth: true

                            Heading {
                                text: prefs.profileName || t("My profile")
                                font.pixelSize: 19
                                elide: Text.ElideRight
                                wrapMode: Text.NoWrap
                                color: "white"
                            }

                            Copy {
                                text: t("Edit profile")
                                color: "#e2ebff"
                                font.pixelSize: 13
                            }

                        }

                    }

                }

                Repeater {
                    model: panel.section < 0 ? panel.sections : []

                    Button {
                        objectName: "section-" + index
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        implicitHeight: Math.max(54, contentItem.implicitHeight + 18)
                        padding: 12
                        Accessible.name: modelData
                        onClicked: panel.showSection(index)

                        background: Rectangle {
                            radius: 14
                            color: parent.down ? win.color : win.paper
                        }

                        contentItem: RowLayout {
                            spacing: 12

                            Image {
                                Layout.preferredWidth: 23
                                Layout.preferredHeight: 23
                                sourceSize.width: 69
                                source: "../assets/" + panel.icons[index] + ".svg"
                            }

                            Copy {
                                text: modelData
                                font.pixelSize: 16
                            }

                            Text {
                                text: "›"
                                font.pixelSize: 22
                                color: win.muted
                            }

                        }

                    }

                }

                ColumnLayout {
                    visible: panel.section === 0
                    Layout.fillWidth: true
                    spacing: 10

                    Copy {
                        text: t("Appearance")
                    }

                    ComboBox {
                        Layout.minimumHeight: 48
                        Layout.fillWidth: true
                        model: [t("System"), t("Light"), t("Dark")]
                        currentIndex: prefs.theme
                        onActivated: prefs.theme = currentIndex
                    }

                    Copy {
                        text: t("Default preview") + " · " + prefs.size
                    }

                    TextField {
                        Layout.minimumHeight: 48
                        Layout.fillWidth: true
                        text: prefs.sample
                        onTextEdited: prefs.sample = text
                    }

                    Slider {
                        Layout.fillWidth: true
                        from: 14
                        to: 80
                        value: prefs.size
                        onMoved: prefs.size = Math.round(value)
                    }

                    Heading {
                        text: t("Downloads")
                    }

                    CheckBox {
                        Layout.fillWidth: true
                        Layout.minimumHeight: 48
                        text: t("Wi-Fi only")
                        checked: prefs.wifiOnly
                        onToggled: prefs.wifiOnly = checked
                    }

                    CheckBox {
                        Layout.fillWidth: true
                        Layout.minimumHeight: 48
                        checked: prefs.confirmData
                        text: t("Confirm data use")
                        onToggled: prefs.confirmData = checked
                    }

                    ActionButton {
                        enabled: library.writable && library.cachedBytes > 0
                        text: t("Clear download cache") + " · " + Math.ceil(library.cachedBytes / 1024) + " KiB"
                        onClicked: cacheDialog.open()
                    }

                }

                ColumnLayout {
                    visible: panel.section === 1
                    Layout.fillWidth: true

                    Repeater {
                        model: [t("System"), "English", "සිංහල"]

                        RadioButton {
                            objectName: "language-" + index
                            Layout.minimumHeight: 48
                            Layout.fillWidth: true
                            text: modelData
                            checked: prefs.language === index
                            onClicked: prefs.language = index
                        }

                    }

                }

                ColumnLayout {
                    visible: panel.section === 2
                    Layout.fillWidth: true

                    Switch {
                        objectName: "notificationsToggle"
                        Layout.minimumHeight: 48
                        Layout.fillWidth: true
                        checked: prefs.notifications
                        onToggled: prefs.notifications = checked
                        text: t("In-app alerts")
                    }

                    Copy {
                        text: t("Show a message when a font is downloaded, saved or removed. Errors always appear.")
                        color: win.muted
                    }

                }

                ColumnLayout {
                    visible: panel.section === 3
                    Layout.fillWidth: true
                    spacing: 12

                    Copy {
                        text: t("Display name")
                    }

                    TextField {
                        id: nickname

                        objectName: "profileName"
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        Layout.minimumHeight: 48
                        maximumLength: 48
                        placeholderText: t("My profile")
                        Accessible.name: t("Display name")
                        onVisibleChanged: {
                            if (visible)
                                text = prefs.profileName;

                        }
                        onAccepted: saveProfile.clicked()
                    }

                    ActionButton {
                        id: saveProfile

                        objectName: "saveProfile"
                        highlighted: true
                        text: t("Save profile")
                        onClicked: {
                            prefs.profileName = nickname.text.trim();
                            panel.back();
                        }
                    }

                    Copy {
                        text: t("Your profile stays on this device. Clear the name and save to reset it.")
                        color: win.muted
                    }

                }

                ColumnLayout {
                    visible: panel.section === 4
                    Layout.fillWidth: true
                    spacing: 12

                    Heading {
                        text: t("Sinhala keyboard")
                    }

                    Copy {
                        text: t("Paste this command in Terminal to add a missing Sinhala font and activate Si. Your other keyboards stay enabled. Reopen Notes and your browser afterwards.")
                    }

                    TextArea {
                        id: setupCommand

                        // Resolve from the loaded package so updates follow the installed version.
                        readonly property string helperPath: decodeURIComponent(Qt.resolvedUrl("../akuru-keyboard.py").toString().slice(7))

                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        text: "python3 '" + helperPath.split("'").join("'\\''") + "' setup"
                        textFormat: TextEdit.PlainText
                        readOnly: true
                        wrapMode: TextEdit.WrapAnywhere
                        color: win.ink

                        background: Rectangle {
                            color: win.paper
                            radius: 10
                        }

                    }

                    ActionButton {
                        objectName: "copySetup"
                        text: t(setupCopied.running ? "Copied" : "Copy setup command")
                        highlighted: true
                        onClicked: {
                            setupCommand.selectAll();
                            setupCommand.copy();
                            setupCommand.deselect();
                            setupCopied.restart();
                        }

                        Timer {
                            id: setupCopied

                            interval: 1500
                        }

                    }

                    Copy {
                        text: t("Before uninstalling, replace setup with remove in the command. The font stays available to other apps.")
                    }

                    Heading {
                        text: t("Import a font")
                    }

                    Copy {
                        text: t("Open Import, choose a file and preview a face. Use Back to return or Home to leave the preview.")
                    }

                    Copy {
                        text: t("Up to 16 MiB. Choose one face to preview and save privately. Your original stays in place.")
                    }

                    Heading {
                        text: t("Sinhala support")
                    }

                    Copy {
                        text: t("Akuru keeps fonts private. To use a font elsewhere, share its licensed ZIP with a compatible app. Use Type Sinhala on Home to write and copy text. System keyboards require separate setup.")
                    }

                    ActionButton {
                        text: t("Explore Sinhala Unicode")
                        onClicked: {
                            panel.close();
                            win.go(5);
                        }
                    }

                }

                ColumnLayout {
                    visible: panel.section === 5
                    Layout.fillWidth: true
                    spacing: 16

                    Image {
                        Layout.alignment: Qt.AlignHCenter
                        Layout.preferredHeight: 86
                        Layout.preferredWidth: 86
                        sourceSize.width: 258
                        source: "../assets/akuru.png"
                    }

                    Heading {
                        text: "Akuru 0.1.7"
                        horizontalAlignment: Text.AlignHCenter
                    }

                    Rectangle {
                        radius: 16
                        color: "#729eff"
                        Layout.fillWidth: true
                        implicitHeight: 82

                        Row {
                            anchors.centerIn: parent
                            spacing: 6

                            Image {
                                width: 64
                                height: 64
                                sourceSize.width: 192
                                source: "../assets/dushandev.png"
                            }

                            Text {
                                text: "DushanDev"
                                anchors.verticalCenter: parent.verticalCenter
                                font.bold: true
                                font.pixelSize: 18
                                color: "#092457"
                            }

                        }

                    }

                    ActionButton {
                        text: "GitHub · DushanLabs"
                        highlighted: true
                        onClicked: Qt.openUrlExternally("https://github.com/DushanLabs")
                    }

                    Copy {
                        text: t("GPL-3.0 · Google Fonts under OFL 1.1. Fonts stay private to Akuru. The GitHub link opens in your browser.")
                        color: win.muted
                    }

                }

                Item {
                    implicitHeight: 12
                }

            }

        }

    }

}

import "../keyboard/si"
import QtQuick 2.12
import QtQuick.Controls 2.5
import QtQuick.Layouts 1.12

Popup {
    id: composer

    // Keep the draft in memory. Only an explicit copy exports text.
    property string preedit: ""
    property string activeLanguage: "si"
    readonly property var enabledLanguages: ["si", "en"]
    property string before: ""
    property string after: ""
    property int caret: before.length + preedit.length
    readonly property bool compact: height < 430
    readonly property int margin: width < 350 ? 8 : width >= 800 ? 30 : 16
    readonly property int mode: board.latin ? 2 : board.direct ? 1 : 0

    function edit(value, action) {
        if (action === "commit") {
            before += preedit;
            preedit = "";
        } else if (action === "left") {
            after = before.slice(-1) + after;
            before = before.slice(0, -1);
        } else if (action === "right") {
            before += after.slice(0, 1);
            after = after.slice(1);
        } else if (action === "backspace") {
            before = before.slice(0, -1);
        } else {
            before += action === "return" ? "\n" : action === "space" ? " " : value;
        }
    }

    function positionCaret() {
        draft.cursorPosition = caret;
        var rect = draft.cursorRectangle;
        scroll.contentY = Math.max(0, Math.min(rect.y, Math.max(scroll.contentY, rect.y + rect.height + 12 - scroll.height)));
    }

    function changeMode(index) {
        board.commit();
        board.choosing = board.extra = board.numbers = board.upper = false;
        activeLanguage = index === 2 ? "en" : "si";
        board.direct = index === 1;
    }

    parent: Overlay.overlay
    width: parent.width
    height: parent.height
    padding: 0
    modal: true
    focus: true
    closePolicy: preferences.visible ? Popup.NoAutoClose : Popup.CloseOnEscape
    onOpened: Qt.inputMethod.hide()
    onAboutToHide: board.commit()
    onCaretChanged: Qt.callLater(positionCaret)

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        RowLayout {
            visible: !composer.compact
            Layout.fillWidth: true
            Layout.leftMargin: composer.margin
            Layout.rightMargin: composer.margin
            Layout.preferredHeight: 68
            spacing: 9

            Image {
                visible: composer.width >= 300
                source: "../assets/keyboard.svg"
                sourceSize.width: 96
                Layout.preferredWidth: 38
                Layout.preferredHeight: 38
            }

            Heading {
                text: "Akuru"
                font.pixelSize: 23
                Layout.minimumWidth: 0
            }

            ActionButton {
                objectName: "composerBack"
                Layout.fillWidth: false
                Layout.preferredWidth: Math.min(138, composer.width * 0.34)
                text: win.t("Fonts")
                onClicked: composer.close()
            }

            SettingsButton {
                objectName: "keyboardSettings"
            }

        }

        RowLayout {
            visible: !composer.compact
            Layout.fillWidth: true
            Layout.leftMargin: composer.margin
            Layout.rightMargin: composer.margin
            Layout.bottomMargin: 12
            spacing: 5

            Repeater {
                model: ["Singlish", "සිංහල", "English"]

                ActionButton {
                    objectName: "inputMode" + index
                    text: modelData
                    font.pixelSize: composer.width < 330 ? 13 : 15
                    font.bold: highlighted
                    font.family: index === 1 ? "Noto Sans Sinhala" : "Sans Serif"
                    Layout.preferredWidth: 1
                    highlighted: composer.mode === index
                    Accessible.checkable: true
                    Accessible.checked: highlighted
                    onClicked: composer.changeMode(index)
                }

            }

        }

        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.leftMargin: composer.margin
            Layout.rightMargin: composer.margin
            Layout.topMargin: composer.compact ? 5 : 0
            color: win.paper
            radius: 17
            border.width: 1
            border.color: win.dark ? "#304569" : "#dae4f8"

            Flickable {
                id: scroll

                anchors.fill: parent
                anchors.margins: 4
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                TextArea.flickable: TextArea {
                    id: draft

                    objectName: "sinhalaDraft"
                    readOnly: true
                    textFormat: TextEdit.PlainText
                    wrapMode: TextEdit.Wrap
                    font.pixelSize: composer.compact ? 18 : composer.width >= 650 ? 30 : 24
                    color: win.ink
                    padding: composer.compact ? 5 : 14
                    placeholderText: board.latin ? "Type in English" : board.direct ? "මෙහි ලියන්න…" : win.t("Type ayubowan for ආයුබෝවන්")
                    placeholderTextColor: win.muted
                    text: composer.before + composer.preedit + composer.after
                    onTextChanged: {
                        copied.stop();
                        Qt.callLater(composer.positionCaret);
                    }
                    cursorVisible: length > 0

                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            var pos = draft.positionAt(mouse.x, mouse.y);
                            var original = draft.text;
                            board.commit();
                            composer.before = original.slice(0, pos);
                            composer.after = original.slice(pos);
                        }
                    }

                    background: Item {
                    }

                }

            }

        }

        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: composer.margin
            Layout.rightMargin: composer.margin
            Layout.preferredHeight: composer.compact ? 52 : 70
            spacing: 7

            ActionButton {
                visible: composer.compact
                objectName: "composerBack"
                Layout.preferredWidth: 1
                text: win.t("Fonts")
                font.pixelSize: 13
                onClicked: composer.close()
            }

            Label {
                visible: !composer.compact && composer.width > 310
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                text: board.raw ? board.raw + "  →  " + composer.preedit : draft.length + " " + win.t("characters")
                color: board.raw ? win.accent : win.muted
                font.pixelSize: 14
                textFormat: Text.PlainText
                elide: Text.ElideRight
            }

            ActionButton {
                objectName: "composerClear"
                Layout.preferredWidth: composer.compact ? 1 : 82
                Layout.fillWidth: composer.compact || composer.width <= 310
                text: win.t("Clear")
                font.pixelSize: 14
                enabled: draft.length > 0
                opacity: enabled ? 1 : 0.55
                onClicked: {
                    board.commit();
                    composer.before = composer.after = "";
                }
            }

            ActionButton {
                objectName: "composerCopy"
                Layout.preferredWidth: composer.compact ? 1.4 : 112
                Layout.fillWidth: composer.compact || composer.width <= 310
                highlighted: true
                enabled: draft.length > 0
                opacity: enabled ? 1 : 0.6
                font.pixelSize: 14
                text: win.t(copied.running ? "Copied" : "Copy text")
                onClicked: {
                    board.commit();
                    draft.selectAll();
                    draft.copy();
                    draft.deselect();
                    positionCaret();
                    copied.restart();
                }

                Timer {
                    id: copied

                    interval: 1400
                }

            }

        }

        KeyboardSurface {
            id: board

            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(composer.height * (composer.compact ? 0.55 : 0.48), Math.max(257, composer.width * 0.52), 370)
            input: composer
            backgroundColor: win.paper
            latin: composer.activeLanguage === "en"
            onLanguageRequested: {
                direct = false;
                composer.activeLanguage = language;
            }
            onKeyAction: composer.edit(value, action)
        }

    }

    background: Rectangle {
        color: win.color
    }

}

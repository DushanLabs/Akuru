import Lomiri.Content 1.3
import QtQuick 2.12
import QtQuick.Controls 2.5
import QtQuick.Layouts 1.12

Rectangle {
    property var transfer
    readonly property bool sending: hub.outgoing.toString().length > 0
    property bool charged: false

    function cancelPicker() {
        if (transfer && transfer.state !== ContentTransfer.Finalized)
            transfer.state = ContentTransfer.Aborted;

        hub.active = false;
    }

    function handleTransferState() {
        if (!transfer)
            return ;

        var state = transfer.state;
        if (state === ContentTransfer.Aborted || state === ContentTransfer.Finalized) {
            hub.active = false;
        } else if (sending) {
            if (state === ContentTransfer.InProgress && !charged) {
                charged = true;
                transfer.items = [outbound];
                transfer.state = ContentTransfer.Charged;
            } else if (state === ContentTransfer.Collected) {
                hub.active = false;
            }
        } else if (state === ContentTransfer.Charged && !charged) {
            charged = true;
            visible = false;
            if (transfer.items.length)
                library.load(transfer.items[0].url);

            if (library.progress < 0)
                finishImport();

        }
    }

    function finishImport() {
        if (!sending && charged && library.progress < 0) {
            charged = false;
            if (transfer && transfer.state !== ContentTransfer.Finalized && transfer.state !== ContentTransfer.Aborted)
                transfer.finalize();

            hub.active = false;
        }
    }

    color: win.paper
    onTransferChanged: {
        if (transfer) {
            transfer.stateChanged.connect(handleTransferState);
            handleTransferState();
        }
    }
    Component.onCompleted: library.activity.connect(finishImport)
    Component.onDestruction: library.activity.disconnect(finishImport)

    ContentItem {
        id: outbound

        url: hub.outgoing
    }

    // Use the system peer model directly so the provider list can also
    // render on ports without a GPU-backed Lomiri Components scene.
    ContentPeerModel {
        id: providers

        handler: sending ? ContentHandler.Destination : ContentHandler.Source
        contentType: ContentType.All
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 16
        spacing: 12

        Heading {
            text: sending ? t("Share font with license") : t("Choose file")
        }

        ListView {
            id: peers

            objectName: "providers"
            Layout.fillHeight: true
            Layout.fillWidth: true
            clip: true
            spacing: 8
            model: providers.peers

            Label {
                width: parent.width
                wrapMode: Text.Wrap
                color: win.muted
                visible: peers.count === 0
                text: t("No compatible apps available")
            }

            delegate: ActionButton {
                width: peers.width
                text: modelData.name || modelData.appId
                enabled: !transfer
                onClicked: {
                    modelData.selectionType = ContentTransfer.Single;
                    transfer = modelData.request();
                    if (!transfer) {
                        win.showError("Content Hub unavailable");
                        hub.active = false;
                    }
                }
            }

        }

        ActionButton {
            text: t("Cancel")
            onClicked: cancelPicker()
        }

    }

}

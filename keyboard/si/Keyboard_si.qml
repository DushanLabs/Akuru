import QtQuick 2.12
import keys 1.0

KeyPad {
    id: board
    anchors.fill: parent
    content: surface
    // Register the packaged font only in the keyboard process.
    FontLoader {
        source: Qt.resolvedUrl(".").toString().indexOf("/akuru.dushandev/") >= 0 ? "../../assets/fonts/Noto.ttf" : ""
    }

    KeyboardSurface {
        id: surface
        anchors.fill: parent
        readonly property int maxNrOfKeys: 10
        readonly property int numberOfRows: 5
        input: maliit_input_method
        backgroundColor: fullScreenItem.theme.backgroundColor
        onKeyAction: {
            event_handler.onKeyPressed(value, action)
            event_handler.onKeyReleased(value, action)
        }
        onLanguageRequested: {
            // Clear Lomiri's temporary-layout flag before the synchronous loader swap.
            panel.switchBack = false
            maliit_input_method.activeLanguage = language
        }
        onFeedback: {
            if (maliit_input_method.useHapticFeedback)
                pressEffect.start()
            if (maliit_input_method.useAudioFeedback)
                audioFeedback.play()
        }
    }
    Component.onCompleted: console.info("Akuru Sinhala keyboard 3 ready")
}

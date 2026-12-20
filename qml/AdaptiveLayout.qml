import QtQuick 2.12

QtObject {
    property real windowWidth
    property real windowHeight
    property bool collapsed
    readonly property bool shortWindow: windowHeight < 480
    readonly property bool rail: windowWidth >= 600 || (shortWindow && windowWidth >= 540)
    readonly property bool split: windowWidth >= 840 && !shortWindow && windowWidth > windowHeight
    readonly property bool fullRail: windowWidth >= 1100 && !shortWindow && !collapsed
    readonly property int railWidth: fullRail ? 164 : 68
    readonly property int footerHeight: rail ? 0 : (windowWidth < 300 || shortWindow ? 48 : 68)
    readonly property int detailWidth: Math.min(480, Math.round(windowWidth * 0.41))

    function gutter(viewWidth) {
        return viewWidth < 320 ? 10 : viewWidth < 600 ? 16 : 24;
    }

}

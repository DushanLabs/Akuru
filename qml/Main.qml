import Qt.labs.settings 1.0
import QtQuick 2.12
import QtQuick.Controls 2.5
import QtQuick.Layouts 1.12

ApplicationWindow {
    id: win

    property bool dark: prefs.theme === 2 || (!prefs.theme && systemColors.window.hslLightness < 0.5)
    property bool si: prefs.language === 2 || (!prefs.language && Qt.locale().name.indexOf("si") === 0)
    property color ink: dark ? "#f3f6ff" : "#102650"
    property color muted: dark ? "#b5c6df" : "#536783"
    property color paper: dark ? "#182644" : "#ffffff"
    readonly property color brand: "#155eef"
    property color accent: dark ? "#91b6ff" : brand
    readonly property bool wide: metrics.split
    readonly property bool rail: metrics.rail
    property bool collapsed: false
    property int page: 0
    property bool details: false
    property bool expanded: false
    property bool compare: false
    property int alignment: Text.AlignLeft
    property var viewed: []
    property var recentInstalls: rows.filter(function(x) {
        return x.installed;
    }).sort(function(a, b) {
        return (b.installOrder || 0) - (a.installOrder || 0);
    }).slice(0, 3)
    property var variants: []
    property var item: library.detail
    property var rows: library.rows
    property var titles: [t("Home"), t("Browse"), t("Installed"), t("Import"), t("Settings"), t("Sinhala support")]
    property string sampleText: "ආයුබෝවන්!\nශ්‍රී ලංකා\nසිංහල භාෂාව\nමගේ රට ශ්‍රී ලංකාවයි.\nසිංහල අක්ෂර නිවැරදිව පෙන්වයි.\nශ්‍රී ලංකාවේ සංස්කෘතිය සහ තාක්ෂණය.\nක්‍රියාකාරී පද්ධතිය\nප්‍රජාතන්ත්‍රවාදය\nවිශ්වවිද්‍යාලය"
    // A docked keyboard can either resize the window or overlap the client.
    property rect inputBounds: Qt.inputMethod.visible ? Qt.inputMethod.keyboardRectangle : Qt.rect(0, 0, 0, 0)
    readonly property real inset: inputBounds.height > 0 && inputBounds.width >= width * 0.8 && inputBounds.y > 0 && inputBounds.y + inputBounds.height >= height - 1 ? Math.max(0, height - inputBounds.y - metrics.footerHeight) : 0

    function matchesFilter(x, index, needle) {
        var sinhala = x.covered > 0 || (!x.local && !!x.url);
        var keywords = [x.name, x.fullName, x.style, x.scripts, x.category, x.format, sinhala ? "Sinhala සිංහල" : ""].join(" ").toLowerCase();
        return (page !== 2 || x.installed) && (page !== 5 || sinhala) && [true, x.star, x.downloaded, sinhala, x.mono, x.category === "serif", x.category === "sans", x.category === "display", x.category === "handwriting", x.variable, x.installed, !!x.total, x.partial > 0][index] && keywords.indexOf(needle.toLowerCase().trim()) !== -1;
    }

    function localizeDialog(dialog) {
        if (dialog.standardButtons === Dialog.Ok) {
            dialog.standardButton(Dialog.Ok).text = t("OK");
        } else {
            dialog.standardButton(Dialog.Yes).text = t("Yes");
            dialog.standardButton(Dialog.No).text = t("No");
        }
    }

    function t(en) {
        return si ? library.sinhala(en) : en;
    }

    function remember(m) {
        if (!m.sha)
            return ;

        viewed = [m].concat(viewed.filter(function(x) {
            return x.sha !== m.sha;
        })).slice(0, 4);
    }

    function count(key) {
        return rows.filter(function(x) {
            return x[key];
        }).length;
    }

    function revealCursor() {
        var field = activeFocusItem;
        if (!field || !field.cursorRectangle || !field.visible)
            return ;

        var pane = field === live ? previewScroll : scroll;
        var flick = pane.contentItem;
        var box = field.cursorRectangle;
        var top = field.mapToItem(pane, box.x, box.y).y;
        var shift = top < 8 ? top - 8 : Math.max(0, top + box.height + 8 - pane.height);
        flick.contentY = Math.max(0, Math.min(flick.contentHeight - flick.height, flick.contentY + shift));
    }

    function closePreview() {
        Qt.inputMethod.hide();
        expanded = false;
        details = false;
    }

    function go(n) {
        if (hub.active) {
            if (hub.item)
                hub.item.cancelPicker();
            else
                hub.active = false;
        }
        closePreview();
        page = n;
        filter.currentIndex = 0;
        query.clear();
        scroll.contentItem.contentY = 0;
    }

    function noto() {
        for (var i = 0; i < rows.length; i++) if (rows[i].bundled) {
            library.openFont(rows[i].sha);
        }
    }

    function requestDownload() {
        if (prefs.wifiOnly && !library.wifiAvailable()) {
            showError("Wi-Fi could not be confirmed");
            return ;
        }
        library.download();
    }

    function choose() {
        if (touch)
            hub.active = true;
        else
            library.pick();
    }

    function selectionChanged() {
        variants = Array.prototype.slice.call(library.styles());
        styleChoice.currentIndex = 0;
        details = !!library.detail.sha;
        if (details)
            remember(library.detail);
        else
            expanded = false;
        previewScroll.contentItem.contentY = 0;
    }

    function showError(message) {
        failure.text = t(message);
        problem.open();
    }

    onInsetChanged: Qt.callLater(revealCursor)
    onActiveFocusItemChanged: {
        if (inset > 0)
            Qt.callLater(revealCursor);

    }
    visible: true
    width: 1040
    height: 740
    title: "Akuru"
    color: dark ? "#0c152b" : "#f3f6ff"
    palette.windowText: ink
    palette.text: ink
    palette.base: paper
    palette.button: paper
    palette.buttonText: ink
    palette.highlight: brand
    palette.highlightedText: "white"
    font.family: si ? "Noto Sans Sinhala" : "Sans Serif"
    font.pixelSize: 15
    Component.onCompleted: {
        library.selected.connect(selectionChanged);
        library.error.connect(showError);
        library.notification.connect(function(message) {
            if (prefs.notifications) {
                noticeLabel.text = t(message);
                notice.open();
                noticeDelay.restart();
            }
        });
    }

    AdaptiveLayout {
        id: metrics

        windowWidth: win.width
        windowHeight: win.height
        collapsed: win.collapsed
    }

    Settings {
        id: prefs

        property int theme: 0
        property int language: 0
        property string sample: "ආයුබෝවන්!"
        property int size: 38
        property bool confirmData: true
        property bool wifiOnly: false
        property string profileName: ""
        property bool notifications: true

        objectName: "preferences"
    }

    SystemPalette {
        id: systemColors
    }

    Loader {
        id: hub

        property url outgoing: ""

        objectName: "hubLoader"
        onActiveChanged: {
            if (!active && outgoing.toString().length) {
                outgoing = "";
                library.finishExport();
            }
        }
        onStatusChanged: {
            if (status === Loader.Error) {
                active = false;
                win.showError("Content Hub unavailable");
            }
        }
        anchors.fill: parent
        anchors.leftMargin: metrics.rail ? metrics.railWidth : 0
        z: 5
        active: false
        source: "Hub.qml"
    }

    RowLayout {
        anchors.fill: parent
        anchors.bottomMargin: win.inset
        spacing: 0

        Rectangle {
            visible: rail
            Layout.preferredWidth: metrics.railWidth
            Layout.fillHeight: true
            color: paper

            Flickable {
                anchors.fill: parent
                clip: true
                contentWidth: width
                contentHeight: railContent.height
                boundsBehavior: Flickable.StopAtBounds

                Column {
                    id: railContent

                    width: parent.width
                    topPadding: metrics.shortWindow ? 0 : 10
                    spacing: metrics.shortWindow ? 0 : 6

                    ToolButton {
                        visible: win.width >= 1100 && !metrics.shortWindow
                        text: collapsed ? "☰" : "☰   Akuru"
                        width: parent.width
                        height: 48
                        font.bold: true
                        Accessible.name: t("Toggle labels")
                        onClicked: collapsed = !collapsed
                    }

                    Repeater {
                        model: 4

                        Nav {
                            pos: index
                            width: railContent.width - 12
                            x: 6
                            height: metrics.shortWindow ? 48 : 64
                        }

                    }

                }

            }

        }

        ScrollView {
            id: scroll

            objectName: "collectionPane"
            Layout.minimumWidth: 0
            visible: (wide && !expanded) || !details
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentWidth: availableWidth
            clip: true

            ColumnLayout {
                id: collection

                objectName: "collectionContent"
                width: Math.max(0, Math.min(1120, scroll.availableWidth - 2 * metrics.gutter(scroll.availableWidth)))
                x: (scroll.availableWidth - width) / 2
                spacing: 14

                Item {
                    height: 6
                }

                Copy {
                    visible: !library.writable
                    text: t("Storage unavailable · preview only")
                    color: "#dc2626"
                }

                Rectangle {
                    id: banner

                    objectName: "hero"
                    visible: page === 0 || page === 5
                    Layout.fillWidth: true
                    implicitHeight: hero.implicitHeight + 40
                    radius: 20
                    color: "#062958"
                    Accessible.role: Accessible.Button
                    Accessible.name: t("Explore Sinhala Unicode")
                    Accessible.onPressAction: page === 5 ? noto() : go(5)

                    Text {
                        visible: banner.width > 475
                        anchors.right: parent.right
                        anchors.rightMargin: 28
                        anchors.verticalCenter: parent.verticalCenter
                        text: "අ"
                        color: "#8ab6ff"
                        opacity: 0.45
                        font.family: "Noto Sans Sinhala"
                        font.pixelSize: 138
                        Accessible.ignored: true
                    }

                    Column {
                        id: hero

                        x: 20
                        y: 20
                        width: Math.max(1, collection.width - 40)
                        spacing: 10

                        Copy {
                            width: hero.width
                            text: "NOTO SANS SINHALA   ·   " + t("OFFLINE")
                            font.letterSpacing: si ? 0 : 0.6
                            font.pixelSize: 12
                            color: "#e0ebff"
                        }

                        Copy {
                            width: hero.width
                            text: "ආයුබෝවන්!"
                            font.family: "Noto Sans Sinhala"
                            font.pixelSize: Math.max(18, Math.min(50, hero.width / 6.4))
                            color: "white"
                        }

                        Copy {
                            width: hero.width
                            text: t("Explore Sinhala Unicode") + "   →"
                            color: "white"
                        }

                    }

                    MouseArea {
                        anchors.fill: parent
                        onClicked: page === 5 ? noto() : go(5)
                    }

                    gradient: Gradient {
                        GradientStop {
                            position: 0
                            color: "#155eef"
                        }

                        GradientStop {
                            position: 1
                            color: "#103baf"
                        }

                    }

                }

                GridLayout {
                    visible: page === 0
                    Layout.fillWidth: true
                    columns: collection.width >= 550 ? 4 : 2
                    columnSpacing: 10
                    rowSpacing: 10

                    Repeater {
                        model: [titles[2], t("Favorites"), t("Downloaded"), t("Managed KiB")]

                        ActionButton {
                            property string metric: [count("installed"), count("star"), count("downloaded"), Math.round(rows.reduce(function(a, x) {
                                return a + (x.local ? x.size : 0);
                            }, 0) / 1024)][index]

                            text: metric + " " + modelData
                            leftPadding: collection.width < 270 ? 8 : 16
                            Layout.preferredWidth: 1
                            Layout.minimumHeight: 74
                            onClicked: {
                                go(index === 0 ? 2 : 1);
                                filter.currentIndex = [0, 1, 2, 0][index];
                            }

                            contentItem: Column {
                                spacing: 3

                                Text {
                                    font.family: "Sans Serif"
                                    text: metric
                                    color: accent
                                    font.pixelSize: 23
                                    font.bold: true
                                }

                                Text {
                                    font.family: "Sans Serif"
                                    text: modelData
                                    color: muted
                                    width: parent.width
                                    font.pixelSize: 13
                                    minimumPixelSize: 10
                                    fontSizeMode: Text.Fit
                                }

                            }

                        }

                    }

                }

                ActionButton {
                    objectName: "typeSinhala"
                    visible: page === 0 || page === 5
                    highlighted: true
                    text: t("Type Sinhala")
                    onClicked: composer.open()
                }

                ActionButton {
                    visible: page === 0
                    text: "+   " + t("Import a font")
                    onClicked: go(3)
                }

                ColumnLayout {
                    visible: page === 5
                    Layout.fillWidth: true

                    Copy {
                        text: t("Offline Unicode preview · inspect each font below for missing characters. Compare conjuncts and vowel marks visually. Coverage does not verify shaping. Legacy encodings may display Latin text.")
                    }

                    Copy {
                        text: t("Akuru keeps fonts private. To use a font elsewhere, share its licensed ZIP with a compatible app. Use Type Sinhala on Home to write and copy text. System keyboards require separate setup.")
                        color: muted
                    }

                    Copy {
                        text: sampleText
                        font.family: "Noto Sans Sinhala"
                        font.pixelSize: 22
                        lineHeight: 1.3
                    }

                    ActionButton {
                        text: t("Inspect Noto Sans Sinhala")
                        onClicked: noto()
                    }

                }

                ColumnLayout {
                    visible: page === 3
                    Layout.fillWidth: true

                    Heading {
                        text: t("Choose a Unicode font")
                    }

                    Copy {
                        text: "TTF · OTF · TTC · OTC" + (library.zipSupported ? " · ZIP" : "") + "\n" + t("Up to 16 MiB. Choose one face to preview and save privately. Your original stays in place.")
                    }

                    ActionButton {
                        text: t("Choose file")
                        highlighted: true
                        onClicked: choose()
                    }

                }

                Heading {
                    visible: page === 0 && recentInstalls.length > 0
                    text: t("Recently installed")
                }

                Repeater {
                    model: page === 0 ? recentInstalls : []

                    ActionButton {
                        text: modelData.name + " · " + (modelData.style || "")
                        onClicked: library.openFont(modelData.sha)
                    }

                }

                Heading {
                    visible: page === 0 && viewed.length > 0
                    text: t("Recently viewed")
                }

                Repeater {
                    model: page === 0 ? viewed.filter(function(v) {
                        return rows.some(function(r) {
                            return r.sha === v.sha;
                        });
                    }) : []

                    ActionButton {
                        text: modelData.name
                        onClicked: library.openFont(modelData.sha)
                    }

                }

                Heading {
                    visible: page === 0
                    text: t("Font collection") + "  ·  " + win.rows.length
                }

                TextField {
                    id: query

                    objectName: "query"
                    Layout.minimumHeight: 48
                    Layout.minimumWidth: 0
                    visible: page === 1 || page === 2
                    Layout.fillWidth: true
                    placeholderText: t("Search family or script")
                }

                GridLayout {
                    visible: query.visible
                    columns: collection.width < 335 ? 2 : 3
                    Layout.fillWidth: true

                    ComboBox {
                        id: filter

                        objectName: "filter"
                        Layout.minimumHeight: 48
                        Layout.minimumWidth: 0
                        Layout.columnSpan: collection.width < 335 ? 2 : 1
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        model: [t("All"), t("Favorites"), t("Downloaded"), "සිංහල", t("Monospace"), t("Serif"), t("Sans serif"), t("Display"), t("Handwriting"), t("Variable"), titles[2], t("Unicode checked"), t("Paused")]
                    }

                    ComboBox {
                        id: sort

                        Layout.minimumHeight: 48
                        Layout.minimumWidth: 0
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        model: ["A–Z", "KiB", t("Recent")]
                    }

                    ToolButton {
                        id: viewMode

                        property bool listMode: false

                        Layout.minimumHeight: 48
                        Layout.minimumWidth: 48
                        Accessible.name: t("Switch view")
                        text: listMode ? "▦" : "☰"
                        onClicked: listMode = !listMode
                    }

                }

                GridLayout {
                    visible: page <= 2 || page === 5
                    Layout.fillWidth: true
                    objectName: "fontGrid"
                    columns: viewMode.listMode ? 1 : Math.min(4, Math.max(1, Math.floor((collection.width + 12) / 275)))
                    columnSpacing: 12
                    rowSpacing: 12

                    Repeater {
                        id: cards

                        property int offset: 0
                        property int resultCount: matches.length
                        property var matches: {
                            var a = rows.filter(function(x) {
                                return win.matchesFilter(x, filter.currentIndex, query.text);
                            });
                            if (sort.currentIndex === 0)
                                a.sort(function(a, b) {
                                return a.name.localeCompare(b.name);
                            });

                            if (sort.currentIndex === 1)
                                a.sort(function(a, b) {
                                return b.size - a.size;
                            });

                            return a;
                        }

                        objectName: "cards"
                        onMatchesChanged: offset = 0
                        model: matches.slice(offset, offset + 24)

                        Rectangle {
                            id: fontTile

                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            objectName: "tile-" + index
                            implicitHeight: viewMode.listMode ? 84 : 108
                            Accessible.role: Accessible.Button
                            Accessible.name: modelData.name
                            Accessible.onPressAction: library.openFont(modelData.sha)
                            border.width: details && item.sha === modelData.sha ? 2 : 0
                            border.color: accent
                            radius: 15
                            color: paper

                            MouseArea {
                                anchors.fill: parent
                                onClicked: library.openFont(modelData.sha)
                            }

                            Rectangle {
                                id: thumbnail

                                visible: fontTile.width >= 295 && library.hasSpecimen(modelData.sha)
                                anchors.left: parent.left
                                anchors.leftMargin: 12
                                anchors.verticalCenter: parent.verticalCenter
                                width: 52
                                height: 56
                                radius: 14
                                color: ["#deeeff", "#e0f5ed", "#f8eada"][index % 3]

                                Image {
                                    anchors.centerIn: parent
                                    width: 35
                                    height: 35
                                    fillMode: Image.PreserveAspectFit
                                    sourceSize.width: 105
                                    source: thumbnail.visible ? "../assets/specimens/" + modelData.sha + ".svg" : ""
                                }

                            }

                            Column {
                                anchors.left: parent.left
                                anchors.leftMargin: thumbnail.visible ? 78 : 15
                                anchors.right: parent.right
                                anchors.rightMargin: 50
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 6

                                Text {
                                    font.family: "Sans Serif"
                                    width: parent.width
                                    text: modelData.name
                                    textFormat: Text.PlainText
                                    color: ink
                                    font.bold: true
                                    font.pixelSize: 17
                                    elide: Text.ElideRight
                                }

                                Text {
                                    font.family: "Sans Serif"
                                    width: parent.width
                                    color: muted
                                    font.pixelSize: 14
                                    text: Math.ceil(modelData.size / 1024) + " KiB   ·   " + (modelData.installed ? titles[2] : modelData.bundled ? t("Bundled") : modelData.local ? t("Saved") : t("Online"))
                                    elide: Text.ElideRight
                                }

                                Text {
                                    font.family: "Sans Serif"
                                    visible: !viewMode.listMode
                                    text: t("View details") + "   →"
                                    color: accent
                                    font.pixelSize: 13
                                }

                            }

                            ToolButton {
                                anchors.right: parent.right
                                width: 48
                                height: 48
                                anchors.top: parent.top
                                text: modelData.star ? "★" : "☆"
                                font.pixelSize: 23
                                onClicked: library.favorite(modelData.sha)
                                Accessible.name: t("Favorite")

                                background: Rectangle {
                                    radius: 14
                                    color: parent.down ? "#4069baff" : "transparent"
                                }

                            }

                        }

                    }

                }

                RowLayout {
                    visible: (page <= 2 || page === 5) && cards.resultCount > 24

                    ActionButton {
                        text: "←"
                        enabled: cards.offset > 0
                        Accessible.name: t("Previous")
                        onClicked: {
                            cards.offset -= 24;
                            scroll.contentItem.contentY = 0;
                        }
                    }

                    Label {
                        text: (cards.offset + 1) + "–" + (cards.offset + cards.count) + " / " + cards.resultCount
                    }

                    ActionButton {
                        text: "→"
                        enabled: cards.offset + 24 < cards.resultCount
                        Accessible.name: t("Next")
                        onClicked: {
                            cards.offset += 24;
                            scroll.contentItem.contentY = 0;
                        }
                    }

                }

                Copy {
                    visible: (page === 1 || page === 2) && !cards.count
                    text: t("No matching fonts")
                }

                Item {
                    height: 24
                }

            }

        }

        ColumnLayout {
            spacing: 0
            Layout.minimumWidth: 0
            visible: details
            Layout.fillHeight: true
            Layout.fillWidth: !wide || expanded
            Layout.preferredWidth: wide && !expanded ? metrics.detailWidth : 1

            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: 8
                Layout.rightMargin: 8

                ToolButton {
                    implicitHeight: 48
                    objectName: "closeDetail"
                    text: "←  " + t("Back")
                    onClicked: win.closePreview()
                }

                Item {
                    Layout.fillWidth: true
                }

                ToolButton {
                    implicitHeight: 48
                    objectName: "detailHome"
                    text: t("Home")
                    onClicked: win.go(0)
                }

                SettingsButton {
                    visible: !wide || expanded
                }

            }

            ScrollView {
                id: previewScroll

                objectName: "detailPane"
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumWidth: 0
                contentWidth: availableWidth
                clip: true

                ColumnLayout {
                    objectName: "detailContent"
                    x: (previewScroll.availableWidth - width) / 2
                    width: Math.max(0, Math.min(760, previewScroll.availableWidth - 2 * metrics.gutter(previewScroll.availableWidth)))
                    spacing: 14

                    Heading {
                        text: item.name || ""
                    }

                    Copy {
                        text: t("Private to Akuru. Other apps cannot use this copy.")
                        color: muted
                    }

                    ActionButton {
                        visible: !library.preview
                        enabled: library.writable && library.progress < 0
                        highlighted: true
                        text: (item.partial ? t("Resume") : t("Download")) + " · " + Math.ceil(((item.size || 0) - (item.partial || 0)) / 1024) + " KiB"
                        onClicked: prefs.confirmData ? dataDialog.open() : win.requestDownload()
                    }

                    ColumnLayout {
                        visible: !!library.preview
                        Layout.fillWidth: true
                        spacing: 10

                        TextArea {
                            id: live

                            onCursorRectangleChanged: {
                                if (activeFocus)
                                    Qt.callLater(win.revealCursor);

                            }
                            objectName: "livePreview"
                            Layout.minimumWidth: 0
                            Accessible.name: t("Preview")
                            Layout.fillWidth: true
                            wrapMode: TextEdit.Wrap
                            text: prefs.sample
                            horizontalAlignment: win.alignment
                            font.family: library.preview || "Sans Serif"
                            font.pixelSize: size.value
                            font.letterSpacing: spacingControl.value
                            font.styleName: styleChoice.currentIndex > 0 ? styleChoice.currentText : ""
                            font.bold: bold.checked
                            font.italic: italic.checked
                            color: invert.checked ? paper : ink
                            padding: 15
                            selectByMouse: true

                            background: Rectangle {
                                radius: 15
                                color: invert.checked ? ink : paper
                            }

                        }

                        RowLayout {
                            Label {
                                text: Math.round(size.value) + " px"
                            }

                            Slider {
                                id: size

                                Layout.minimumWidth: 0
                                Layout.minimumHeight: 48
                                from: 12
                                to: 100
                                value: prefs.size
                                Layout.fillWidth: true
                            }

                        }

                        RowLayout {
                            Layout.alignment: Qt.AlignHCenter
                            spacing: 14

                            ToolButton {
                                id: bold

                                Accessible.name: t("Bold")
                                Layout.minimumHeight: 48
                                Layout.minimumWidth: 48
                                text: "B"
                                font.bold: true
                                checkable: true
                            }

                            ToolButton {
                                id: italic

                                Accessible.name: t("Italic")
                                Layout.minimumHeight: 48
                                Layout.minimumWidth: 48
                                text: "I"
                                font.italic: true
                                checkable: true
                            }

                            ToolButton {
                                id: invert

                                Accessible.name: t("Invert colors")
                                Layout.minimumHeight: 48
                                Layout.minimumWidth: 48
                                text: "◐"
                                checkable: true
                            }

                        }

                        RowLayout {
                            Label {
                                text: t("Spacing")
                            }

                            Slider {
                                id: spacingControl

                                Layout.minimumWidth: 0
                                Layout.minimumHeight: 48
                                from: 0
                                to: 8
                                Layout.fillWidth: true
                            }

                        }

                        RowLayout {
                            ActionButton {
                                text: "≡"
                                Accessible.name: t("Alignment")
                                onClicked: win.alignment = win.alignment === Text.AlignLeft ? Text.AlignHCenter : win.alignment === Text.AlignHCenter ? Text.AlignRight : Text.AlignLeft
                            }

                            ActionButton {
                                objectName: "compare"
                                text: "A / අ"
                                Accessible.name: t("Compare with Noto")
                                highlighted: compare
                                onClicked: compare = !compare
                            }

                            ActionButton {
                                objectName: "expand"
                                text: "⛶"
                                Accessible.name: t("Expand")
                                onClicked: {
                                    if (wide)
                                        expanded = !expanded;
                                    else
                                        full.open();
                                }
                            }

                        }

                        Copy {
                            visible: compare
                            text: "Noto Sans Sinhala"
                            color: muted
                        }

                        Copy {
                            visible: compare
                            text: live.text
                            font.family: "Noto Sans Sinhala"
                            font.pixelSize: size.value
                            lineHeight: lineSpace.value
                            horizontalAlignment: win.alignment
                        }

                        ActionButton {
                            objectName: "sinhalaTest"
                            text: t("Sinhala test")
                            onClicked: live.text = sampleText
                        }

                        ActionButton {
                            objectName: "resetPreview"
                            text: t("Reset")
                            onClicked: {
                                win.alignment = Text.AlignLeft;
                                compare = false;
                                live.text = prefs.sample;
                                size.value = prefs.size;
                                spacingControl.value = 0;
                                lineSpace.value = 1;
                                styleChoice.currentIndex = 0;
                                bold.checked = italic.checked = invert.checked = false;
                            }
                        }

                        ComboBox {
                            id: styleChoice

                            objectName: "styles"
                            visible: variants.length > 1
                            model: [t("Default style")].concat(variants)
                            Layout.fillWidth: true
                            Layout.minimumHeight: 48
                            onActivated: {
                                if (currentIndex > 0) {
                                    bold.checked = false;
                                    italic.checked = false;
                                }
                            }
                        }

                        RowLayout {
                            Label {
                                text: t("Line height") + " " + Math.round(lineSpace.value * 100) + "%"
                            }

                            Slider {
                                id: lineSpace

                                objectName: "lineSpace"
                                Layout.minimumWidth: 0
                                Layout.minimumHeight: 48
                                Layout.fillWidth: true
                                from: 1
                                to: 2
                                stepSize: 0.05
                                value: 1
                            }

                        }

                        Copy {
                            visible: lineSpace.value > 1
                            text: live.text
                            font: live.font
                            lineHeight: lineSpace.value
                            horizontalAlignment: win.alignment
                            color: live.color
                            padding: 12

                            background: Rectangle {
                                color: invert.checked ? ink : paper
                                radius: 14
                            }

                        }

                        ActionButton {
                            visible: !item.installed
                            enabled: library.writable
                            highlighted: true
                            text: t("Install in Akuru")
                            onClicked: {
                                confirm.removing = false;
                                confirm.open();
                            }
                        }

                        ActionButton {
                            visible: !!item.local
                            text: t("Remove private copy")
                            onClicked: {
                                confirm.removing = true;
                                confirm.open();
                            }
                        }

                        Heading {
                            text: t("Sinhala coverage") + "  " + (item.covered || 0) + "/" + (item.total || 0)
                        }

                        Copy {
                            text: t("Missing code points") + ": " + (item.missing || "—")
                        }

                        Copy {
                            visible: !!item.scripts
                            text: t("Script samples") + " · " + (item.scripts || "")
                        }

                        Copy {
                            visible: !!item.ranges
                            text: t("Unicode ranges (first 48)") + "\n" + (item.ranges || "")
                            color: muted
                            font.pixelSize: 13
                        }

                        Copy {
                            text: [item.fullName, item.style, item.format, item.weight, item.version, item.variable ? t("Variable") : "", item.axes, Math.ceil((item.size || 0) / 1024) + " KiB", item.designer, item.manufacturer, item.glyphs + " " + t("glyphs"), item.copyright, item.licenseText].filter(Boolean).join("\n")
                        }

                    }

                    ActionButton {
                        visible: touch && library.zipSupported && !!library.preview && library.hasSpecimen(item.sha || "")
                        text: t("Share font with license")
                        onClicked: {
                            hub.outgoing = library.exportCatalogFont();
                            if (hub.outgoing.toString().length)
                                hub.active = true;

                        }
                    }

                    ActionButton {
                        visible: !!item.url
                        text: "SIL Open Font License 1.1"
                        onClicked: ofl.open()
                    }

                    Copy {
                        text: (item.url || "") + "\nSHA-256\n" + (item.sha || "")
                        font.pixelSize: 12
                        color: muted
                    }

                    Item {
                        height: 24
                    }

                }

            }

        }

    }

    Preferences {
        id: preferences
    }

    Popup {
        id: notice

        objectName: "notice"
        parent: Overlay.overlay
        closePolicy: Popup.NoAutoClose
        width: Math.min(win.width - 24, noticeLabel.implicitWidth + 40)
        x: (win.width - width) / 2
        y: Math.max(0, win.height - metrics.footerHeight - height - 14 - win.inset)

        Timer {
            id: noticeDelay

            interval: 2200
            onTriggered: notice.close()
        }

        background: Rectangle {
            radius: 14
            color: win.brand
        }

        contentItem: Copy {
            id: noticeLabel

            color: "white"
            horizontalAlignment: Text.AlignHCenter
        }

    }

    Loader {
        id: launch

        objectName: "launch"
        parent: Overlay.overlay
        anchors.fill: parent
        z: 100
        source: "Splash.qml"
        onActiveChanged: {
            if (!active && !composer.visible) {
                composer.open();
            }
        }
    }

    Composer {
        id: composer
    }

    Shortcut {
        sequences: ["Back", "Escape"]
        enabled: !composer.visible && !preferences.visible && library.progress < 0 && !chooseFace.visible && !full.visible && !ofl.visible && !problem.visible && !confirm.visible && !dataDialog.visible && !cacheDialog.visible && (hub.active || details || page !== 0)
        onActivated: {
            if (hub.item)
                hub.item.cancelPicker();
            else if (details)
                win.closePreview();
            else
                win.go(0);
        }
    }

    Popup {
        id: full

        width: win.width
        height: win.height
        parent: Overlay.overlay
        modal: true

        background: Rectangle {
            color: paper
        }

        contentItem: ColumnLayout {
            ToolButton {
                text: "←  " + t("Back")
                onClicked: full.close()
            }

            ScrollView {
                id: fullScroll

                Layout.fillWidth: true
                Layout.fillHeight: true
                contentWidth: availableWidth
                clip: true

                Text {
                    width: fullScroll.availableWidth
                    text: live.text
                    textFormat: Text.PlainText
                    font: live.font
                    lineHeight: lineSpace.value
                    wrapMode: Text.Wrap
                    color: ink
                    horizontalAlignment: win.alignment
                }

            }

        }

    }

    Popup {
        id: ofl

        modal: true
        width: Math.min(win.width - 24, 600)
        height: win.height * 0.75
        anchors.centerIn: parent

        contentItem: ColumnLayout {
            ToolButton {
                text: "←  " + t("Back")
                onClicked: ofl.close()
            }

            ScrollView {
                id: licenseView

                Layout.fillWidth: true
                Layout.fillHeight: true
                contentWidth: availableWidth
                clip: true

                Text {
                    width: licenseView.availableWidth
                    color: ink
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    font.family: "Sans Serif"
                    font.pixelSize: 14
                    text: ofl.visible ? library.license(item.sha) : ""
                }

            }

        }

    }

    Popup {
        id: chooseFace

        objectName: "chooseFace"
        modal: true
        anchors.centerIn: parent
        width: Math.min(440, win.width - 24)
        height: Math.min(500, win.height - 32)
        visible: library.choices.length > 0
        onClosed: {
            if (library.choices.length)
                library.discardChoices();

        }

        contentItem: ColumnLayout {
            Heading {
                text: t("Choose a face")
            }

            ListView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 6
                model: library.choices

                delegate: ActionButton {
                    objectName: "face-" + index
                    width: ListView.view.width
                    text: modelData
                    onClicked: library.selectImport(index)
                }

            }

            ActionButton {
                text: t("Cancel")
                onClicked: library.discardChoices()
            }

        }

    }

    Dialog {
        id: cacheDialog

        modal: true
        anchors.centerIn: parent
        width: Math.min(360, win.width - 24)
        standardButtons: Dialog.Yes | Dialog.No
        onOpened: win.localizeDialog(cacheDialog)
        onAccepted: library.clearCache()

        contentItem: Label {
            wrapMode: Text.Wrap
            text: t("Remove paused and uninstalled downloads? Installed fonts and originals stay in place.")
        }

    }

    Dialog {
        id: dataDialog

        objectName: "downloadConfirmation"
        modal: true
        anchors.centerIn: parent
        width: Math.min(360, win.width - 24)
        standardButtons: Dialog.Yes | Dialog.No
        onOpened: win.localizeDialog(dataDialog)
        onAccepted: win.requestDownload()

        contentItem: Label {
            wrapMode: Text.Wrap
            text: t("Download from GitHub? Data charges may apply. A resume can restart the full file.") + "\n" + Math.ceil((item.size || 0) / 1024) + " KiB"
        }

    }

    Dialog {
        id: confirm

        property bool removing: false

        objectName: "installConfirmation"
        onOpened: win.localizeDialog(confirm)
        anchors.centerIn: parent
        width: Math.min(360, win.width - 28)
        modal: true
        standardButtons: Dialog.Yes | Dialog.No
        onAccepted: removing ? library.remove() : library.save()

        contentItem: Label {
            wrapMode: Text.Wrap
            textFormat: Text.PlainText
            text: (confirm.removing ? t("Remove from Akuru?") : t("Save in Akuru only?")) + "\n" + (item.name || "")
            maximumLineCount: 5
            elide: Text.ElideRight
        }

    }

    Dialog {
        id: problem

        objectName: "errorDialog"
        onOpened: win.localizeDialog(problem)
        anchors.centerIn: parent
        width: Math.min(350, win.width - 28)
        modal: true
        standardButtons: Dialog.Ok

        contentItem: Label {
            id: failure

            textFormat: Text.PlainText
            wrapMode: Text.Wrap
        }

    }

    Popup {
        visible: library.progress >= 0
        modal: true
        closePolicy: Popup.NoAutoClose
        anchors.centerIn: parent
        width: Math.min(300, win.width - 24)

        contentItem: ColumnLayout {
            ProgressBar {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                value: library.progress
                indeterminate: !library.progress
            }

            ActionButton {
                visible: library.downloading
                enabled: library.progress > 0 && library.progress < 1
                text: t("Pause")
                onClicked: library.pause()
            }

            ActionButton {
                text: t("Cancel")
                onClicked: library.cancel()
            }

        }

    }

    header: Rectangle {
        visible: !hub.active && (!details || (wide && !expanded))
        height: 64
        color: win.color

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: metrics.gutter(win.width)
            anchors.rightMargin: anchors.leftMargin
            spacing: 10

            Image {
                source: "../assets/akuru.png"
                sourceSize.width: 128
                Layout.preferredWidth: 40
                Layout.preferredHeight: 40
            }

            ColumnLayout {
                spacing: 0
                Layout.fillWidth: true
                Layout.minimumWidth: 0

                Heading {
                    text: page === 0 ? "Akuru" : titles[page]
                    wrapMode: Text.NoWrap
                    fontSizeMode: Text.Fit
                    minimumPixelSize: 12
                    elide: Text.ElideRight
                }

                Copy {
                    text: t("Private font library")
                    font.pixelSize: 13
                    color: muted
                    wrapMode: Text.NoWrap
                    elide: Text.ElideRight
                }

            }

            SettingsButton {
            }

        }

    }

    background: Rectangle {
        color: win.color
    }

    footer: Rectangle {
        height: metrics.footerHeight
        visible: !rail
        color: paper

        Row {
            anchors.fill: parent

            Repeater {
                model: 4

                Nav {
                    pos: index
                    width: win.width / 4
                    height: metrics.footerHeight
                }

            }

        }

    }

}

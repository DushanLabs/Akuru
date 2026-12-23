import QtQuick 2.12
import "Singlish.js" as Sinhala

Rectangle {
    id: board
    property var input
    property color backgroundColor: "#e1e7ef"
    readonly property bool dark: backgroundColor.hslLightness < 0.5
    readonly property color ink: dark ? "#f3f7ff" : "#112744"
    readonly property color muted: dark ? "#aec3df" : "#426083"
    readonly property color keyColor: dark ? "#354359" : "#ffffff"
    readonly property color accent: "#0764bc"
    readonly property color soft: dark ? "#25344b" : "#cddbed"
    readonly property real unit: Math.min(width / 10, height / 4.6)
    readonly property real gap: Math.max(1,unit * 0.052)
    readonly property bool english: input && input.enabledLanguages.indexOf("en") >= 0
    readonly property bool hasEmoji: input && input.enabledLanguages.indexOf("emoji") >= 0
    property bool latin: false
    property bool extra: false
    property bool direct: false
    property bool upper: false
    property bool numbers: false
    property bool choosing: false
    property string raw: ""
    property string last: ""
    property bool changing: false
    signal keyAction(string value, string action)
    signal languageRequested(string language)
    signal feedback()
    color: dark ? "#182335" : "#e4ebf4"

    readonly property var shortcutHints: ({"aa":"ආ","ae":"ඇ","ee":"ඊ","th":"ත","sh":"ශ","ng":"ඟ","M":"ං"})
    readonly property var phonetic: [
        ["aa","ae","ee","th","sh","ng","M","check"],
        "qwertyuiop", "asdfghjkl", "zxcvbnm"
    ]
    readonly property var letters: [
        ["අඇඉඋඑඔං්ාි","කගචජටඩතදනප","බමයරලවසහඳ",
         ["ු","ෙ","ො","ඬ","ඞ","ඦ","්‍ර","්‍ය","‍"]],
        ["ආඈඊඌඒඕඓඖඍඃ","ඛඝඡඣඨඪථධඵභ","ණළශෂෆඥඤඟඹ","ැෑීූේෝෛෞෘ"]
    ]
    readonly property var punctuation: [
        ["1234567890","@#%&-+()/*","!?\"':;_=", [",",".","/","@","-","…","?"]],
        ["1234567890","~`|•√π÷×§Δ","£€$¥^°©®",["[","]","{","}","<",">","\\"]]
    ]
    // Rare Sinhala letters, vowel signs, punctuation and lith digits.
    readonly property var moreKeys: [
        "෦෧෨෩෪෫෬෭෮෯", "ඁඎඏඐෟෲෳ෴", ["\u200d","\u200c","්‍ර","්‍ය"],
        ["more","“","”","‘","’","–","—","…","delete"]
    ]
    function keyList(index) {
        if (extra) {
            var group=moreKeys[index]
            return typeof group==="string" ? group.split("") : group
        }
        var row
        if (numbers) row = punctuation[upper ? 1 : 0][index]
        else if (direct) row = letters[upper ? 1 : 0][index]
        else {
            row = latin && index === 0 ? "1234567890" : phonetic[index]
            if (upper && index > 0) row = row.toUpperCase()
        }
        var values = typeof row === "string" ? row.split("") : row
        if (index===2 && direct && !numbers) return values.concat(["more"])
        return index === 3 ? ["shift"].concat(values, ["delete"]) : values
    }
    function labelFor(key) {
        switch (key) {
        case "mode": return direct ? "abc" : "අ"
        case "numbers": return numbers ? (direct ? "අ" : "abc") : "123"
        case "EN": return latin ? "සි" : "EN"
        case "space": return latin ? "English" : direct ? "සිංහල" : "Singlish"
        case "\u200d": return "ZWJ"
        case "\u200c": return "ZWNJ"
        case "more": return extra ? "අ" : "…"
        case "emoji": return ""
        case "shift": return numbers ? (upper ? "123" : "#+=") : ""
        case "enter": case "globe": case "check": case "delete": return ""
        }
        // Use a sample consonant for the two joiner sequences. Only send the suffix.
        if (key === "්‍ර" || key === "්‍ය") return "ක" + key
        return key
    }
    function clearWord() { raw = ""; last = "" }
    function commit() {
        if (raw && input.preedit === last) keyAction("", "commit")
        clearWord()
    }
    function compose(value) {
        changing = true
        raw = value
        last = Sinhala.convert(value)
        input.preedit = last
        changing = false
    }
    function choose(language) {
        if (input.enabledLanguages.indexOf(language) < 0) return
        commit()
        choosing = false
        upper = false
        numbers = extra = false
        if (language !== input.activeLanguage) languageRequested(language)
    }
    function press(key) {
        if (input.preedit !== last) clearWord()
        switch (key) {
        case "globe": choosing = true; return
        case "EN": choose(latin ? "si" : "en"); return
        case "emoji": choose("emoji"); return
        case "more":
            commit()
            extra = !extra
            upper = false
            return
        case "shift": upper = !upper; return
        case "delete":
            if (raw) compose(raw.slice(0,-1))
            else keyAction("", "backspace")
            return
        case "mode":
            commit()
            if (latin) choose("si")
            direct = !direct
            numbers = extra = upper = false
            return
        case "numbers":
            commit()
            extra = false
            numbers = !numbers
            upper = false
            return
        case "check": commit(); return
        case "enter": case "space":
            commit()
            upper = false
            keyAction("", key === "enter" ? "return" : "space")
            return
        }
        if (!latin && !numbers && !direct && /^[A-Za-z]+$/.test(key)) {
            if (raw.length + key.length > 64) commit()
            compose(raw + key)
        } else {
            commit()
            keyAction(key, "")
            keyAction("", "commit")
        }
        if (!numbers) upper = false
    }
    onVisibleChanged: if (!visible) {
        clearWord()
        choosing = numbers = extra = upper = false
    }
    function syncPreedit() {
        if (!changing && input.preedit !== last) clearWord()
    }
    Component.onCompleted: input.preeditChanged.connect(syncPreedit)

    Column {
        id: pad
        anchors.fill: parent
        anchors.margins: board.gap
        visible: !board.choosing
        readonly property real rowHeight: height / 5
        Repeater {
            model: 4
            Row {
                id: line
                property int rowIndex: index
                readonly property var values: board.keyList(rowIndex)
                readonly property bool shortcuts: rowIndex === 0 && !board.latin && !board.numbers && !board.direct
                readonly property bool staggered: rowIndex === 2 && !board.direct && !board.numbers
                anchors.horizontalCenter: parent.horizontalCenter
                height: pad.rowHeight
                Repeater {
                    model: line.values
                    KeyTile {
                        surface: board
                        code: modelData
                        shortcut: line.shortcuts
                        secondary: shortcut && code !== "check" ? (board.shortcutHints[code] || "") :
                            line.rowIndex === 1 && !board.direct && !board.numbers ? String((index+1)%10) : ""
                        height: line.height
                        width: {
                            if (line.staggered) return pad.width / 10
                            if (line.rowIndex === 3 && line.values.length === 9)
                                return pad.width * (code === "shift" || code === "delete" ? 0.15 : 0.1)
                            return pad.width / line.values.length
                        }
                    }
                }
            }
        }
        Row {
            height: pad.rowHeight
            Repeater {
                model: ["numbers","globe"].concat(board.english?["EN"]:[],
                        board.hasEmoji?["emoji"]:[],["space","mode",".","enter"])
                KeyTile {
                    surface: board
                    code: modelData
                    height: pad.rowHeight
                    // Keep the space bar centered and return unused slots to it.
                    width: pad.width * (code==="space" ? 0.24 + (board.english?0:0.105) + (board.hasEmoji?0:0.105)
                           : code==="enter" ? 0.13 : code==="." ? 0.095 : code==="numbers" ? 0.115 : 0.105)
                }
            }
        }
    }

    Rectangle {
        anchors.fill: parent
        color: board.color
        visible: board.choosing
        Item {
            id: menuHeader
            width: parent.width
            height: pad.rowHeight
            Text {
                anchors.left: parent.left
                anchors.leftMargin: board.unit*0.38
                anchors.verticalCenter: parent.verticalCenter
                color: board.ink
                font.family: "Ubuntu Sans"
                text: "Languages   ·   භාෂා"
                font.pixelSize: board.unit*0.42
                font.bold: true
            }
            Rectangle {
                anchors.right: parent.right
                width: Math.max(parent.width*0.18,board.unit*1.6)
                height: parent.height
                color: "transparent"
                Text { anchors.centerIn: parent; text: "×"; color: board.ink; font.pixelSize: board.unit*0.8 }
                MouseArea { objectName:"closeMenu"; anchors.fill: parent; onClicked: board.choosing=false }
                Accessible.name: "Close"
                Accessible.role: Accessible.Button
                Accessible.onPressAction: board.choosing=false
            }
        }
        ListView {
            id: languages
            anchors.top: menuHeader.bottom
            anchors.bottom: parent.bottom
            width: parent.width
            clip: true
            model: board.input ? board.input.enabledLanguages : []
            onVisibleChanged: if (visible) positionViewAtBeginning()
            delegate: Item {
                id: option
                readonly property bool selected: board.input.activeLanguage === modelData
                width: languages.width
                height: languages.height/Math.min(3,Math.max(1,languages.count))
                Rectangle {
                    anchors.fill: parent
                    anchors.margins: board.gap
                    radius: board.unit*0.2
                    color: selectTap.pressed || option.selected ? board.accent : board.keyColor
                    Text {
                        id: languageName
                        font.family: "Ubuntu Sans"
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                        anchors.leftMargin: board.unit*0.45
                        width: parent.width - board.unit * 2.3
                        elide: Text.ElideRight
                        font.pixelSize: board.unit*0.45
                        color: option.selected || selectTap.pressed ? "white" : board.ink
                        text: {
                            if (modelData==="si") return "සිංහල  ·  Sinhala"
                            if (modelData==="en") return "English"
                            if (modelData==="emoji") return "Emoji"
                            var language=Qt.locale(modelData.replace("-","_")).nativeLanguageName
                            return language ? language+"  ("+modelData+")" : modelData
                        }
                    }
                    Image {
                        anchors.right: parent.right
                        anchors.rightMargin: board.unit*0.5
                        anchors.verticalCenter: parent.verticalCenter
                        visible: option.selected
                        source: "icons/check.svg"
                        sourceSize.width: board.unit*0.65
                    }
                }
                Accessible.name: languageName.text
                Accessible.role: Accessible.Button
                Accessible.onPressAction: board.choose(modelData)
                MouseArea {
                    id: selectTap
                    objectName: "select-"+modelData
                    anchors.fill: parent
                    onClicked: board.choose(modelData)
                }
            }
        }
    }
}

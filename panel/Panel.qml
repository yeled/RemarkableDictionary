// Full-entry panel for the keyless RemarkableDictionary mod
// (https://github.com/yeled/RemarkableDictionary).
//
// dictionaryEnglish.qmd creates it with
//   Qt.createComponent(".../remarkable-dictionary/Panel.qml").createObject(top, { word, entries })
// where entries is a list of
//   { lang, pos, ipa, forms, etym, senses: [[meaning, [[example, translation], ...]], ...] }
// (examples and translations are optional). Close dismisses it; Up and Down
// turn its pages. Drawn for e-ink: black on white, no animation, no flick
// momentum. Taps outside the card go to the page as usual.
//
// Every step writes a "[dict] panel" line to the journal
// (journalctl -u xochitl | grep dict), so a tablet that misbehaves shows
// how far the panel got.
import QtQuick

Item {
    id: panel
    // On the Move (OS 3.29.1.0, Qt 6.10.3) the parent is the window's root
    // item, 954x1696 at scale 1. Take the size from the window, then the
    // parent, ignoring anything implausibly small, then a 9:16 shape. The
    // parent is at the screen's top left.
    function plausible(v) { return v > 100 ? v : 0; }
    readonly property real screenWidth: plausible(Window.width) || plausible(parent ? parent.width : 0) || 340
    readonly property real screenHeight: plausible(Window.height) || plausible(parent ? parent.height : 0)
                                         || Math.round(screenWidth * 16 / 9)
    x: 0
    y: 0
    width: screenWidth
    height: screenHeight
    z: 100000

    property string word: ""
    property var entries: []
    property string credit: "Wiktionary, CC BY-SA"
    readonly property real unit: Math.max(10, Math.round(Math.min(width, height) / 28))
    readonly property real small: Math.round(unit * 0.8)
    readonly property real stroke: Math.max(2, Math.round(unit / 10))

    function log(message) {
        console.log("[dict] panel " + message);
    }
    // Logs the layout once per event loop pass, however often it changes.
    function report() {
        var h = body.item ? body.item.height : -1;
        log("layout: card " + card.width + "x" + card.height + ", entries " + h
            + (body.item ? " (" + body.item.children.length + " items)" : "")
            + ", text " + flick.contentHeight + ", pages " + footer.pages);
    }
    function close() {
        log("closing");
        panel.visible = false;
        panel.destroy();
    }
    function turn(pages) {
        flick.contentY = Math.max(0, Math.min(flick.last, flick.contentY + pages * flick.step));
        log("page " + footer.page + " of " + footer.pages);
    }
    function esc(s) {
        return String(s || "").replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
    }

    // Notes any touch on the screen while the panel is up, without taking it
    // from the page, to show whether input reaches the panel at all.
    PointHandler {
        onActiveChanged: if (active) panel.log("touch at " + Math.round(point.position.x) + "," + Math.round(point.position.y)
                                               + " by " + (point.device ? point.device.name || point.device.type : "?"))
    }

    Component.onCompleted: {
        try {
            log("created: window " + Window.width + "x" + Window.height
                + ", screen " + Screen.width + "x" + Screen.height + " at " + Screen.devicePixelRatio
                + ", parent " + String(parent) + " " + (parent ? parent.width + "x" + parent.height
                    + " at " + parent.x + "," + parent.y + " scale " + parent.scale : "")
                + ", panel " + width + "x" + height + ", unit " + unit
                + ", " + (entries ? entries.length : "no") + " entries");
        } catch (e) {
            log("created, but logging failed: " + e);
        }
        Qt.callLater(panel.loadEntries);
    }
    // The meanings are laid out after the card is drawn, so the journal shows
    // whether the card itself or its contents is the problem. Qt.callLater,
    // not a Timer: on the Move, QML Timers never fire (they run on the
    // animation clock, which xochitl doesn't drive).
    function loadEntries() {
        log("laying out the entries");
        body.active = true;
    }

    component PanelButton: Rectangle {
        id: button
        property alias label: caption.text
        signal tapped()
        width: caption.implicitWidth + panel.unit * 1.6
        height: Math.round(panel.unit * 2.4)
        color: "white"
        border.color: "black"
        border.width: panel.stroke
        opacity: enabled ? 1 : 0.3
        Text {
            id: caption
            anchors.centerIn: parent
            color: "black"
            font.pixelSize: panel.unit
        }
        // TapHandler, not MouseArea: on the Move no MouseArea in the panel ever
        // responded to a finger. Buttons act on the press, not the release,
        // in case the app takes the rest of the touch away.
        TapHandler {
            enabled: button.enabled
            onPressedChanged: {
                if (!pressed)
                    return;
                panel.log("press on " + button.label);
                button.tapped();
            }
        }
    }

    component Para: Text {
        width: parent ? parent.width : 0
        textFormat: Text.PlainText
        wrapMode: Text.Wrap
        color: "black"
        font.pixelSize: panel.unit
        lineHeight: 1.1
    }

    Rectangle {
        id: card
        readonly property real chrome: closeButton.height + footer.height + panel.stroke
                                       + Math.round(panel.unit * 0.6) * 3 + Math.round(panel.unit * 0.8)
                                       + Math.round(panel.unit * 0.4)
        // 80% of the screen, or less for a short entry once it is laid out.
        readonly property real full: Math.round(panel.height * 0.8)
        readonly property real fit: body.item && isFinite(body.item.height) && body.item.height > 0
                                    ? Math.ceil(chrome + body.item.height) + 2 : full
        x: panel.unit
        y: Math.round(panel.unit * 2.5)
        width: panel.width - 2 * panel.unit
        height: Math.min(full, fit)
        color: "white"
        border.color: "black"
        border.width: Math.max(2, Math.round(panel.unit / 7))
        onHeightChanged: Qt.callLater(panel.report)

        // Touches on the card don't reach the page underneath. A TapHandler
        // can't stop them (the page's own handlers still see them); a
        // MultiPointTouchArea takes them, and mouse presses too.
        MultiPointTouchArea {
            anchors.fill: parent
            mouseEnabled: true
            onPressed: panel.log("press on the card")
        }

        PanelButton {
            id: closeButton
            anchors.top: parent.top
            anchors.right: parent.right
            anchors.margins: Math.round(panel.unit * 0.6)
            label: "Close"
            onTapped: panel.close()
        }

        Text {
            anchors.left: parent.left
            anchors.right: closeButton.left
            anchors.verticalCenter: closeButton.verticalCenter
            anchors.leftMargin: panel.unit
            anchors.rightMargin: panel.unit
            text: panel.word
            textFormat: Text.PlainText
            color: "black"
            font.pixelSize: Math.round(panel.unit * 1.5)
            font.bold: true
            elide: Text.ElideRight
        }

        Rectangle {
            id: rule
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: closeButton.bottom
            anchors.topMargin: Math.round(panel.unit * 0.6)
            height: panel.stroke
            color: "black"
        }

        Flickable {
            id: flick
            readonly property real step: Math.max(1, Math.round(height * 0.92))
            readonly property real last: Math.max(0, contentHeight - height)
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: rule.bottom
            anchors.bottom: footer.top
            anchors.leftMargin: panel.unit
            anchors.rightMargin: panel.unit
            anchors.topMargin: Math.round(panel.unit * 0.8)
            anchors.bottomMargin: Math.round(panel.unit * 0.4)
            clip: true
            contentWidth: width
            contentHeight: body.item ? body.item.height : 0
            boundsBehavior: Flickable.StopAtBounds
            flickDeceleration: 100000
            maximumFlickVelocity: 4000

            Loader {
                id: body
                width: flick.width
                active: false
                sourceComponent: entriesView
                onLoaded: {
                    panel.log("entries loaded: " + item.height + " high");
                    Qt.callLater(panel.report);
                }
            }
        }

        Item {
            id: footer
            readonly property int pages: flick.last < 2 ? 1 : 1 + Math.ceil((flick.last - 1) / flick.step)
            readonly property int page: flick.contentY >= flick.last - 1 ? pages : 1 + Math.round(flick.contentY / flick.step)
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.leftMargin: panel.unit
            anchors.rightMargin: Math.round(panel.unit * 0.6)
            anchors.bottomMargin: Math.round(panel.unit * 0.6)
            height: Math.round(panel.unit * 2.4)

            Text {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: panel.credit
                color: "black"
                font.pixelSize: Math.round(panel.unit * 0.65)
            }

            Row {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: Math.round(panel.unit * 0.6)
                visible: footer.pages > 1

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: footer.page + " / " + footer.pages
                    color: "black"
                    font.pixelSize: Math.round(panel.unit * 0.85)
                }
                PanelButton {
                    label: "Up"
                    enabled: flick.contentY > 1
                    onTapped: panel.turn(-1)
                }
                PanelButton {
                    label: "Down"
                    enabled: flick.contentY < flick.last - 1
                    onTapped: panel.turn(1)
                }
            }
        }
    }

    Component {
        id: entriesView
        Column {
            id: content
            width: body.width
            spacing: panel.unit
            onHeightChanged: Qt.callLater(panel.report)

            Repeater {
                model: panel.entries
                delegate: Column {
                    id: entry
                    required property var modelData
                    width: content.width
                    spacing: Math.round(panel.unit * 0.3)

                    Text {
                        width: parent.width
                        textFormat: Text.StyledText
                        wrapMode: Text.Wrap
                        color: "black"
                        font.pixelSize: panel.unit
                        text: "<b>" + panel.esc(entry.modelData.lang) + "</b> · <i>" + panel.esc(entry.modelData.pos) + "</i>"
                              + (entry.modelData.ipa ? "&nbsp;&nbsp;&nbsp;" + panel.esc(entry.modelData.ipa) : "")
                    }
                    Para {
                        visible: !!entry.modelData.forms
                        text: entry.modelData.forms || ""
                        font.pixelSize: panel.small
                    }
                    Repeater {
                        model: entry.modelData.senses || []
                        delegate: Item {
                            id: sense
                            required property var modelData
                            required property int index
                            width: entry.width
                            height: meaning.height
                            Text {
                                id: number
                                width: Math.round(panel.unit * 1.35)
                                text: (sense.index + 1) + "."
                                color: "black"
                                font.pixelSize: panel.unit
                                lineHeight: 1.1
                            }
                            Column {
                                id: meaning
                                anchors.left: number.right
                                anchors.right: parent.right
                                spacing: Math.round(panel.unit * 0.15)
                                Para { text: sense.modelData[0] }
                                Repeater {
                                    model: sense.modelData[1] || []
                                    delegate: Column {
                                        id: example
                                        required property var modelData
                                        width: meaning.width
                                        leftPadding: Math.round(panel.unit * 0.8)
                                        Para {
                                            width: meaning.width - example.leftPadding
                                            text: example.modelData[0]
                                            font.italic: true
                                        }
                                        Para {
                                            width: meaning.width - example.leftPadding
                                            visible: !!example.modelData[1]
                                            text: example.modelData[1] ? "— " + example.modelData[1] : ""
                                        }
                                    }
                                }
                            }
                        }
                    }
                    Para {
                        visible: !!entry.modelData.etym
                        text: entry.modelData.etym || ""
                        font.pixelSize: panel.small
                    }
                }
            }
        }
    }
}

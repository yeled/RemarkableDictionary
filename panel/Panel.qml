// Full-entry panel for the keyless RemarkableDictionary mod
// (https://github.com/yeled/RemarkableDictionary).
//
// dictionaryEnglish.qmd creates it over the whole screen with
//   Qt.createComponent(".../remarkable-dictionary/Panel.qml").createObject(top, { word, entries })
// where entries is a list of
//   { lang, pos, ipa, forms, etym, senses: [[meaning, [[example, translation], ...]], ...] }
// (examples and translations are optional). Close, or a tap outside the card,
// dismisses it; Up and Down turn its pages. Drawn for e-ink: black on white,
// no animation, no flick momentum.
import QtQuick

Item {
    id: panel
    // The item the mod passes as parent may not have the screen's size: on the
    // Move (OS 3.29.1.0) it had the width but no height, so the card collapsed.
    // Size the panel from the window instead, falling back to the parent and a
    // 16:9 screen. The parent is at the screen's top left.
    readonly property real screenWidth: Window.width > 0 ? Window.width : (parent ? parent.width : 0)
    readonly property real screenHeight: Window.height > 0 ? Window.height
                                         : (parent && parent.height > 0 ? parent.height : screenWidth * 16 / 9)
    x: 0
    y: 0
    width: screenWidth
    height: screenHeight
    z: 100000

    property string word: ""
    property var entries: []
    property string credit: "Wiktionary, CC BY-SA"
    readonly property real unit: Math.max(10, Math.round(Math.min(width, height) / 28))

    // One journal line with the sizes, for checking the layout on a tablet.
    Timer {
        interval: 500
        running: true
        onTriggered: console.log("[dict] panel size: window " + panel.Window.width + "x" + panel.Window.height
                                 + ", parent " + (panel.parent ? panel.parent.width + "x" + panel.parent.height : "none")
                                 + ", panel " + panel.width + "x" + panel.height + ", unit " + panel.unit
                                 + ", card " + card.height + ", content " + content.height)
    }
    readonly property real small: Math.round(unit * 0.8)
    readonly property real stroke: Math.max(2, Math.round(unit / 10))

    function close() {
        panel.visible = false;
        panel.destroy();
    }
    function turn(pages) {
        flick.contentY = Math.max(0, Math.min(flick.last, flick.contentY + pages * flick.step));
    }
    function esc(s) {
        return String(s || "").replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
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
        MouseArea {
            anchors.fill: parent
            enabled: button.enabled
            onClicked: button.tapped()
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

    // A tap outside the card closes the panel; nothing reaches the page underneath.
    MouseArea {
        anchors.fill: parent
        onClicked: panel.close()
    }

    Rectangle {
        id: card
        readonly property real chrome: closeButton.height + footer.height + panel.stroke
                                       + Math.round(panel.unit * 0.6) * 3 + Math.round(panel.unit * 0.8)
                                       + Math.round(panel.unit * 0.4)
        x: panel.unit
        y: Math.round(panel.unit * 2.5)
        width: panel.width - 2 * panel.unit
        height: Math.min(Math.round(panel.height * 0.8), Math.ceil(chrome + content.height) + 2)
        color: "white"
        border.color: "black"
        border.width: Math.max(2, Math.round(panel.unit / 7))

        // Taps on the card itself don't close it.
        MouseArea { anchors.fill: parent }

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
            contentHeight: content.height
            boundsBehavior: Flickable.StopAtBounds
            flickDeceleration: 100000
            maximumFlickVelocity: 4000

            Column {
                id: content
                width: flick.width
                spacing: panel.unit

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
                                height: body.height
                                Text {
                                    id: number
                                    width: Math.round(panel.unit * 1.35)
                                    text: (sense.index + 1) + "."
                                    color: "black"
                                    font.pixelSize: panel.unit
                                    lineHeight: 1.1
                                }
                                Column {
                                    id: body
                                    anchors.left: number.right
                                    anchors.right: parent.right
                                    spacing: Math.round(panel.unit * 0.15)
                                    Para { text: sense.modelData[0] }
                                    Repeater {
                                        model: sense.modelData[1] || []
                                        delegate: Column {
                                            id: example
                                            required property var modelData
                                            width: body.width
                                            leftPadding: Math.round(panel.unit * 0.8)
                                            Para {
                                                width: body.width - example.leftPadding
                                                text: example.modelData[0]
                                                font.italic: true
                                            }
                                            Para {
                                                width: body.width - example.leftPadding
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
}

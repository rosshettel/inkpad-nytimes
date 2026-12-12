import QtQuick
import "Paper.js" as Paper

Item {
    id: reader
    property var story: ({})
    property var paragraphs: []
    property var pages: []
    property int page: 0
    property int typeSize: 45
    property int leading: Math.round(typeSize*1.46)
    property int margin: 90
    signal back()
    signal resizeType(int size)

    FontMetrics {
        id: metrics
        font.family: "PT Serif"; font.pixelSize: reader.typeSize
    }
    FontMetrics {
        id: captions
        font.family: "Liberation Sans"; font.pixelSize: 29
    }
    function compose(offset) {
        if (!paragraphs.length) return
        info.forceLayout()
        var available=height-252
        pages=Paper.paginate(paragraphs,width-2*margin-12,available-banner.height,available,
                             leading,function(s){return metrics.advanceWidth(s)},
                             function(s){return captions.advanceWidth(s)})
        page=Paper.pageAt(pages,offset)
    }
    function resize(delta) {
        var offset=pages[page] ? pages[page].start : 0
        resizeType(typeSize+delta)
        Qt.callLater(function(){reader.compose(offset)})
    }
    function turn(delta) {
        if (page+delta>=0 && page+delta<pages.length) page+=delta
    }
    Action { x: 28; width: 248; height: 110; label: "‹  Headlines"; onTapped: reader.back() }
    Label {
        x: 290; width: parent.width-580; height: 110; size: 38; font.bold: true
        horizontalAlignment: Text.AlignHCenter; maximumLineCount: 1
        text: reader.page ? reader.story.title || "" : "The New York Times"
    }
    Action {
        x: parent.width-270; width: 120; height: 110; label: "A−"; size: 34
        enabled: reader.typeSize>35; onTapped: reader.resize(-5)
    }
    Action {
        x: parent.width-150; width: 120; height: 110; label: "A+"; size: 43
        enabled: reader.typeSize<65; onTapped: reader.resize(5)
    }
    Rectangle { x: 48; y: 110; width: parent.width-96; height: 3; color: "black" }
    Item {
        id: banner
        visible: reader.page===0; x: reader.margin; y: 142
        width: parent.width-2*x; height: info.implicitHeight+54
        Column {
            id: info
            width: parent.width; spacing: 19
            Label {
                visible: text.length>0; size: 28; font.bold: true; sans: true
                font.letterSpacing: 2; width: parent.width; maximumLineCount: 1
                text: (reader.story.topic || "").toUpperCase()
            }
            Label {
                width: parent.width; size: 66; font.bold: true; font.letterSpacing: -1
                text: reader.story.title || ""
            }
            Label {
                width: parent.width; size: 30; sans: true; font.bold: true
                visible: text.length>0
                text: reader.story.author ? "By "+reader.story.author : ""
            }
        }
    }
    Item {
        x: reader.margin; y: 142+(reader.page ? 0 : banner.height)
        width: parent.width-2*x
        Repeater {
            model: reader.visible && reader.pages[reader.page] ? reader.pages[reader.page].photos : []
            Item {
                id: figure
                property var layout: modelData
                width: parent.width; y: layout.y
                Photo {
                    width: parent.width; height: figure.layout.height
                    block: figure.layout.block
                }
                Repeater {
                    model: figure.layout.labels
                    Label {
                        y: figure.layout.height+12+modelData.y; width: parent.width
                        height: 38; size: 29; sans: true; color: "#444444"
                        text: modelData.text; maximumLineCount: 1
                    }
                }
            }
        }
        Repeater {
            model: reader.pages[reader.page] ? reader.pages[reader.page].lines : []
            Label {
                text: modelData.text; y: modelData.y; size: reader.typeSize
                width: parent.width; height: reader.leading
                wrapMode: Text.NoWrap; elide: Text.ElideNone
            }
        }
    }
    MouseArea {
        y: 118; width: parent.width; height: parent.height-220
        onClicked: function(mouse) { reader.turn(mouse.x<width*0.38 ? -1 : 1) }
    }
    Rectangle {
        x: 48; y: parent.height-95; height: 3; width: parent.width-96; color: "#aaa"
        Rectangle {
            height: 6; color: "black"
            width: reader.pages.length ? parent.width*(reader.page+1)/reader.pages.length : 0
        }
    }
    Action { x: 24; y: parent.height-91; width: 226; label: "‹  Previous"; enabled: reader.page>0; onTapped: reader.turn(-1) }
    Label {
        y: parent.height-91; height: 90; width: 400; horizontalAlignment: Text.AlignHCenter; anchors.horizontalCenter: parent.horizontalCenter
        size: 30; sans: true; text: (reader.page+1)+" / "+reader.pages.length
    }
    Action {
        x: parent.width-252; y: parent.height-91; width: 228
        label: reader.page+1<reader.pages.length ? "Next  ›" : "Done"
        onTapped: reader.page+1<reader.pages.length ? reader.turn(1) : reader.back()
    }
}

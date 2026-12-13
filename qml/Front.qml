import QtQuick
import "Paper.js" as Paper

Item {
    id: front
    property var stories: []
    property int section: 0
    property int page: 0
    property string status: ""
    property bool connecting: false
    readonly property string displayStatus: connecting ? "Connecting to Wi-Fi…" : status
    property string editionDate: ""
    property var lead: stories[5*page] || ({})
    property int pages: Math.ceil(stories.length/5)
    signal openStory(var story)
    signal selectSection(int index)
    signal signIn()
    signal preview()
    signal refresh()
    function turn(delta) {
        if (page+delta>=0 && page+delta<pages) page+=delta
    }
    Action { x: 20; width: 180; label: "Sign in"; onTapped: front.signIn() }
    Label {
        x: 230; width: parent.width-460; height: 92; size: 30; sans: true
        horizontalAlignment: Text.AlignHCenter; text: front.editionDate
    }
    Action { x: parent.width-274; width: 166; label: "Refresh"; onTapped: front.refresh() }
    Action { x: parent.width-108; width: 100; size: 45; label: "×"; onTapped: Qt.quit() }
    Rectangle { x: 48; y: 92; width: parent.width-96; height: 2; color: "black" }
    Label {
        y: 94; width: parent.width; height: 151; size: 108
        horizontalAlignment: Text.AlignHCenter
        font.bold: true; font.letterSpacing: -4
        text: "The New York Times"
    }
    Rectangle { x: 48; y: 246; width: parent.width-96; height: 7; color: "black" }
    Row {
        x: 48; y: 261
        Repeater {
            model: Paper.sections
            Action {
                width: (front.width-96)/6; height: 84
                label: modelData[0]; selected: index===front.section
                onTapped: front.selectSection(index)
            }
        }
    }
    Rectangle { x: 48; y: 353; width: parent.width-96; height: 3; color: "black" }
    Item {
        visible: front.stories.length>0
        x: 48; y: 361; width: parent.width-96; height: parent.height-y-108
        Item {
            id: feature
            width: parent.width; height: Math.floor(parent.height*0.37)
            property bool hasPhoto: photo.ready
            Photo {
                id: photo
                anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                width: parent.width*0.49; height: parent.height-48
                cover: true; clip: true
                block: front.lead
            }
            Label {
                anchors.verticalCenter: parent.verticalCenter
                anchors.horizontalCenter: feature.hasPhoto ? undefined : parent.horizontalCenter
                width: feature.hasPhoto ? photo.x-72 : parent.width-112
                height: photo.height
                font.bold: true; font.letterSpacing: -1
                size: feature.hasPhoto ? 55 : 73
                horizontalAlignment: feature.hasPhoto ? Text.AlignLeft : Text.AlignHCenter
                text: front.lead.title || ""
            }
            MouseArea { anchors.fill: parent; onClicked: front.openStory(front.lead) }
        }
        Rectangle { width: parent.width; height: 4; y: feature.height; color: "black" }
        Item {
            id: grid
            width: parent.width; y: feature.height+6; height: parent.height-y
            Repeater {
                model: 4
                Item {
                    property var story: front.stories[front.page*5+index+1] || ({})
                    visible: !!story.title
                    x: (index%2)*width; y: Math.floor(index/2)*height
                    width: grid.width/2; height: grid.height/2
                    Rectangle { visible: index%2===1; y: 24; height: parent.height-48; width: 2; color: "black" }
                    Rectangle { visible: index>=2; width: parent.width; height: 2; color: "black" }
                    Item {
                        x: index%2 ? 34 : 0; y: 23; width: parent.width-34
                        height: parent.height-2*y
                        clip: true
                        Label {
                            id: topic
                            width: parent.width; size: 25; sans: true; font.bold: true
                            font.letterSpacing: 1.6; maximumLineCount: 1
                            text: (story.topic || Paper.sections[front.section][0]).toUpperCase()
                        }
                        Label {
                            id: headline
                            anchors.top: topic.bottom; anchors.topMargin: 12
                            width: parent.width; size: 44; font.bold: true; maximumLineCount: 3
                            text: story.title || ""
                        }
                        Label {
                            id: summary
                            anchors.top: headline.bottom; anchors.topMargin: 12
                            width: parent.width; size: 33
                            height: Math.max(0, parent.height-y)
                            visible: height>=summaryMetrics.height
                            verticalAlignment: Text.AlignTop
                            FontMetrics { id: summaryMetrics; font: summary.font }
                            text: story.summary || ""
                        }
                    }
                    MouseArea { anchors.fill: parent; onClicked: front.openStory(story) }
                }
            }
        }
    }
    Column {
        visible: !front.stories.length
        width: parent.width-200; anchors.centerIn: parent; spacing: 52
        Label {
            width: parent.width; size: 48; horizontalAlignment: Text.AlignHCenter
            text: front.displayStatus
        }
        Action {
            visible: front.status!=="Getting headlines…"
            anchors.horizontalCenter: parent.horizontalCenter; width: 310
            label: "Try again"; selected: true; onTapped: front.refresh()
        }
        Action {
            visible: front.status!=="Getting headlines…"
            anchors.horizontalCenter: parent.horizontalCenter; width: 400
            label: "View sample edition"; onTapped: front.preview()
        }
    }
    Rectangle { x: 48; y: parent.height-106; width: parent.width-96; height: 4; color: "black" }
    Action {
        x: 24; y: parent.height-101; width: 226; label: "‹  Previous"
        enabled: front.page>0; onTapped: front.turn(-1)
    }
    Label {
        x: 252; y: parent.height-101; height: 92; width: parent.width-504
        horizontalAlignment: Text.AlignHCenter; size: 28; sans: true; maximumLineCount: 1
        text: front.pages ? (front.page+1)+" / "+front.pages+"     ·     "+front.displayStatus : ""
    }
    Action {
        x: parent.width-250; y: parent.height-101; width: 226; label: "Next  ›"
        enabled: front.page+1<front.pages; onTapped: front.turn(1)
    }
}

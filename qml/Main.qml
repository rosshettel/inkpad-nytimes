import QtQuick
import QtQuick.Window
import "Paper.js" as Paper
import "Device.js" as Device
import "Platform.js" as Platform
import "Sample.js" as Sample

Window {
    id: app
    visible: true
    width: Device.width
    height: Device.height
    color: "white"
    title: Platform.title
    property string mode: "front"
    property string message: ""
    property var pending: null
    property string feedKey
    property bool sample: Device.demo
    property bool busy: mode==="loading"
    property string preparing: ""
    property var queue: []
    property bool online: false
    Store { id: store }

    function stopPreparing() {
        preload.stop()
        queue=[]
        preparing=""
        if (browser.item) browser.item.cancel()
    }
    function queuePage() {
        if (!online || sample || mode!=="front") return
        var first=5*front.page
        queue=front.stories.slice(first,first+5)
        preload.restart()
    }
    Timer {
        id: preload; interval: 750
        onTriggered: {
            if (app.preparing || app.sample || app.mode!=="front") return
            while (app.queue.length) {
                var url=app.queue.shift().url
                if (!Paper.isArticle(url) || store.cached(url,true)) continue
                browser.active=true
                if (!browser.item) return
                app.preparing=url
                browser.item.start(url)
                return
            }
            if (browser.item) browser.item.cancel()
        }
    }
    function showEdition(data) {
        front.stories=data.stories
        var when=new Date(data.time)
        front.editionDate=Qt.formatDate(when,"dddd, MMMM d, yyyy")
        front.status="Updated "+Qt.formatTime(when,"h:mm AP")
    }
    function preview() {
        feed.cancel()
        stopPreparing()
        sample=true
        front.page=0
        front.section=0
        showEdition(Sample.edition)
        front.editionDate="Sample edition"
        front.status="Sample · Refresh to go online"
    }
    function loadSection(index) {
        stopPreparing()
        online=false
        sample=Device.demo
        feed.cancel()
        front.section=index
        front.page=0
        front.stories=[]
        front.editionDate=Qt.formatDate(new Date(),"dddd, MMMM d, yyyy")
        var key="feed"+index
        try {
            var saved=JSON.parse(store.value(key,"null"))
            if (saved && saved.stories.length) showEdition(saved)
        } catch (e) {}
        if (Device.demo) { preview(); return }
        front.status="Getting headlines…"
        feedKey=key
        feed.start("https://rss.nytimes.com/services/xml/rss/nyt/"+Paper.sections[index][1]+".xml")
    }
    NetworkRequest {
        id: feed
        onFailed: function(message) {
            front.status=(front.stories.length ? "Saved edition · " : "")+message
        }
        onReceived: function(text) {
            var rows=Paper.parseFeed(text)
            if (!rows.length) {
                front.status=front.stories.length ? "Saved edition · Refresh failed" : "Couldn’t load headlines. Check Wi-Fi."
                return
            }
            var data={time:Date.now(),stories:rows}
            front.page=0
            app.showEdition(data)
            app.online=true
            app.queuePage()
            store.setValue(app.feedKey,JSON.stringify(data))
            store.sync()
        }
    }
    function fail(text) {
        message=text
        mode="error"
        canvas.forceActiveFocus()
    }
    function showText(paragraphs) {
        stopPreparing()
        if (feed.lease) { feed.cancel(); front.status="Saved edition" }
        reader.pages=[]
        reader.page=0
        reader.paragraphs=paragraphs
        mode="reading"
        canvas.forceActiveFocus()
        Qt.callLater(function(){reader.compose(0)})
    }
    function open(story) {
        pending=story
        if (!Paper.isArticle(story.url)) { fail("Invalid Times link."); return }
        reader.story=story
        if (sample) { showText(Sample.article(story)); return }
        var saved=store.cached(story.url,online)
        if (saved) { showText(saved); return }
        mode="loading"
        if (preparing===story.url) return
        browser.active=true
        if (browser.item) {
            preparing=story.url
            browser.item.start(story.url)
        }
        else fail("Qt WebEngine is unavailable on this firmware.")
    }
    function login() {
        if (Device.demo) return
        stopPreparing()
        store.clearArticles()
        mode="login"
        browser.active=true
        if (browser.item) browser.item.showPage("https://www.nytimes.com/login")
        else fail("Qt WebEngine is unavailable on this firmware.")
    }
    function readOnSite() {
        stopPreparing()
        mode="website"
        browser.item.showPage(pending.url)
    }
    function home() {
        if (!preparing || busy) stopPreparing()
        mode="front"
        pending=null
        queuePage()
        canvas.forceActiveFocus()
    }
    function back() {
        if (mode==="front") Qt.quit()
        else home()
    }
    Component.onCompleted: loadSection(0)
    Item {
        id: canvas
        width: 1404
        height: app.height/scale
        scale: app.width/1404
        transformOrigin: Item.TopLeft
        focus: true
        Keys.onPressed: function(event) {
            var key=event.key
            if (key===Qt.Key_Escape || key===Qt.Key_Back) { app.back(); event.accepted=true; return }
            if (app.mode!=="reading" && app.mode!=="front") return
            var target=app.mode==="reading" ? reader : front
            if ([Qt.Key_Right,Qt.Key_PageDown,Qt.Key_Down,Qt.Key_Forward,Qt.Key_Space].indexOf(key)!==-1) target.turn(1)
            else if ([Qt.Key_Left,Qt.Key_PageUp,Qt.Key_Up].indexOf(key)!==-1) target.turn(-1)
            else return
            event.accepted=true
        }
        Front {
            id: front; anchors.fill: parent; visible: app.mode==="front"
            connecting: feed.checking && !!feed.manager && feed.manager.connecting
            onPageChanged: app.queuePage()
            onSelectSection: function(index){app.loadSection(index)}
            onPreview: app.preview()
            onRefresh: app.loadSection(section)
            onOpenStory: function(story){app.open(story)}
            onSignIn: app.login()
        }
        Reader {
            id: reader; anchors.fill: parent; visible: app.mode==="reading"
            typeSize: store.typeSize
            onBack: app.home()
            onResizeType: function(size){store.typeSize=size; store.sync()}
        }
        Column {
            anchors.centerIn: parent; spacing: 44; width: parent.width-248
            visible: app.busy || app.mode==="error"
            Label {
                text: app.pending ? app.pending.title : "The New York Times"
                width: parent.width; font.bold: true; size: 56; horizontalAlignment: Text.AlignHCenter
            }
            Label {
                width: parent.width; size: 39; horizontalAlignment: Text.AlignHCenter
                text: !app.busy ? app.message : feed.manager && feed.manager.connecting
                      ? "Connecting to Wi-Fi…" : "Preparing article…"
            }
            Row {
                spacing: 24; anchors.horizontalCenter: parent.horizontalCenter
                Action { width: 242; label: "Headlines"; onTapped: app.home() }
                Action { visible: !!app.pending && !!browser.item; width: 280; label: "Read on site"; onTapped: app.readOnSite() }
                Action { visible: !app.busy; width: 242; label: "Sign in"; selected: true; onTapped: app.login() }
                Action { visible: !app.busy && !!app.pending; width: 242; label: "Retry"; onTapped: app.open(app.pending) }
            }
        }
    }
    Loader {
        id: browser; anchors.fill: parent; active: false; visible: app.mode==="login" || app.mode==="website"
        source: "Session.qml"
        focus: visible
    }
    Connections {
        target: browser.item
        function onArticle(paragraphs) {
            var url=app.preparing
            app.preparing=""
            if (!url) return
            store.remember(url,paragraphs)
            if (app.busy && app.pending.url===url) app.showText(paragraphs)
            if (app.mode==="front") preload.restart()
        }
        function onProblem(message,skip) {
            app.preparing=""
            if (app.busy || app.mode==="login" || app.mode==="website") app.fail(message)
            else if (skip) preload.restart()
        }
        function onDone() {
            if (app.mode==="login" && app.pending) app.open(app.pending)
            else app.home()
        }
    }
}

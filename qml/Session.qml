import QtQuick
import QtWebEngine
import "Script.js" as Script

Item {
    id: session
    property bool interactive: false
    property int generation: 0
    property string target: ""
    property bool fetching: false
    property double started: 0
    readonly property string base: "https://www.nytimes.com/rss"
    signal article(var paragraphs)
    signal problem(string message, bool skip)
    signal done()
    function cancel() {
        if (fetching) view.runJavaScript("window.inkpadRequest?.controller.abort();void 0")
        ++generation
        poll.stop()
        deadline.stop()
        target=""
        fetching=false
        if (interactive) {
            interactive=false
            view.stop()
            view.url="about:blank"
        }
    }
    function showPage(url) {
        cancel()
        interactive=true
        view.url=url
    }
    function start(url) {
        cancel()
        started=Date.now()
        target=url.replace(/^https:\/\/nytimes\.com\//,"https://www.nytimes.com/")
        deadline.start()
        if (view.url.toString()!==base) view.url=base
        poll.inspect()
    }
    function fail(message, skip) {
        cancel()
        if (!skip) view.url="about:blank"
        problem(message,!!skip)
    }
    WebEngineProfile {
        id: times
        storageName: "InkpadTimes"
        offTheRecord: false
        persistentStoragePath: "/mnt/ext1/system/inkpad-nytimes/profile"
        httpCacheType: WebEngineProfile.MemoryHttpCache
        persistentCookiesPolicy: WebEngineProfile.AllowPersistentCookies
    }
    Timer {
        id: deadline; interval: 15000
        onTriggered: session.fail("The story took too long. Check Wi-Fi and retry.")
    }
    Timer {
        id: poll; interval: 120
        onTriggered: inspect()
        function inspect() {
            var ticket=session.generation
            var js=session.fetching
                ? "window.inkpadRequest?.ticket==="+ticket+" ? window.inkpadRequest.result : null"
                : Script.extract+"("+JSON.stringify(session.target)+","+ticket+")"
            view.runJavaScript(js,function(result) {
                if (ticket!==session.generation || !session.target) return
                if (!result || result.state==="warming" || result.state==="fetching") {
                    session.fetching=!!result && result.state==="fetching"
                    poll.interval=session.fetching ? 100 : 300
                    poll.restart()
                    return
                }
                console.log("Article",result.state,Date.now()-session.started,"ms")
                if (result.state==="ready") {
                    session.cancel()
                    session.article(result.paragraphs)
                } else if (result.state==="access")
                    session.fail("Couldn’t confirm full article access. Check your Times sign-in.")
                else if (result.state==="unsupported")
                    session.fail("No text edition found for this story.",true)
                else session.fail("Couldn’t download the story. Check Wi-Fi and retry.")
            })
        }
    }
    Rectangle {
        width: parent.width; height: 108; visible: session.interactive
        Label {
            x: 44; width: parent.width-310; height: 108; size: 31; sans: true
            text: view.url.toString().split("/")[2] || "The New York Times"
        }
        Action {
            anchors.right: parent.right; width: 245; height: 108; label: "Done"
            onTapped: session.done()
        }
    }
    WebEngineView {
        id: view
        profile: times
        y: 108; height: parent.height-y; width: parent.width
        visible: session.interactive
        focus: session.interactive
        zoomFactor: session.interactive ? 1.75 : 1
        settings.autoLoadImages: session.interactive
        settings.focusOnNavigationEnabled: session.interactive
        settings.javascriptCanOpenWindows: false
        onNavigationRequested: function(request) {
            var target=request.url.toString()
            if (request.isMainFrame && target!=="about:blank" &&
                    !/^https:\/\/([a-z0-9-]+\.)*nytimes\.com\//i.test(target)) request.action=WebEngineNavigationRequest.IgnoreRequest
        }
    }
}

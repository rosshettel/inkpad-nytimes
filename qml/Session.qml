import QtQuick
import QtWebEngine
import "Platform.js" as Platform
import "Script.js" as Script

Item {
    id: session
    property bool interactive: false
    property int generation: 0
    property string target: ""
    property bool fetching: false
    property bool warming: false
    property bool retried: false
    property string page: ""
    property double started: 0
    readonly property string base: "https://www.nytimes.com/rss"
    signal article(var paragraphs)
    signal problem(string message, bool skip)
    signal done()
    function cancel(keepBase) {
        if (target) view.runJavaScript("window.inkpadRequest?.controller.abort();void 0")
        ++generation
        connection.cancel()
        poll.stop()
        deadline.stop()
        target=""
        page=""
        warming=false
        fetching=false
        if (!keepBase || interactive || view.loading) {
            interactive=false
            view.stop()
            view.url="about:blank"
        }
    }
    function showPage(url) {
        cancel()
        interactive=true
        page=url
        connection.start(url)
    }
    function start(url) {
        cancel(true)
        retried=false
        started=Date.now()
        target=url.replace(/^https:\/\/nytimes\.com\//,"https://www.nytimes.com/")
        prepare()
    }
    function prepare() {
        warming=view.url.toString()!==base
        connection.start(warming ? base : target)
    }
    function retry() {
        if (interactive || retried) {
            fail("Couldn’t download the page. Check Wi-Fi and retry.")
            return
        }
        console.log("Wi-Fi: retrying article GET")
        var url=target
        cancel()
        target=url
        retried=true
        prepare()
    }
    NetworkRequest {
        id: connection
        browser: true
        onFailed: function(message) { session.fail(message) }
        onReady: {
            deadline.restart()
            if (session.interactive) view.url=session.page
            else {
                if (session.warming) view.url=session.base
                poll.inspect()
            }
        }
    }
    function fail(message, skip) {
        cancel(skip)
        problem(message,!!skip)
    }
    WebEngineProfile {
        id: times
        storageName: Platform.profileName
        offTheRecord: false
        persistentStoragePath: Platform.directory+"/profile"
        httpCacheType: WebEngineProfile.MemoryHttpCache
        persistentCookiesPolicy: WebEngineProfile.AllowPersistentCookies
    }
    Timer {
        id: deadline; interval: 15000
        onTriggered: session.retry()
    }
    Timer {
        id: poll; interval: 120
        onTriggered: inspect()
        function inspect() {
            var ticket=session.generation
            var js=session.warming
                ? "location.href==="+JSON.stringify(session.base)+" && !!document.querySelector('main, #app')"
                : session.fetching
                ? "window.inkpadRequest?.ticket==="+ticket+" ? window.inkpadRequest.result : null"
                : Script.extract+"("+JSON.stringify(session.target)+","+ticket+")"
            view.runJavaScript(js,function(result) {
                if (ticket!==session.generation || !session.target) return
                if (session.warming && result===true) {
                    deadline.stop()
                    session.warming=false
                    connection.start(session.target)
                    return
                }
                if (!result || result.state==="warming" || result.state==="fetching") {
                    session.fetching=!!result && result.state==="fetching"
                    poll.interval=session.fetching ? 100 : 300
                    poll.restart()
                    return
                }
                console.log("Article",result.state,Date.now()-session.started,"ms")
                if (result.state==="ready") {
                    session.cancel(true)
                    session.article(result.paragraphs)
                } else if (result.state==="access")
                    session.fail("Couldn’t confirm full article access. Check your Times sign-in.")
                else if (result.state==="unsupported")
                    session.fail("No text edition found for this story.",true)
                else if (result.state==="transient") session.retry()
                else session.fail("Couldn’t download the story. Check Wi-Fi and retry.")
            })
        }
    }
    Rectangle {
        width: parent.width; height: 108; visible: session.interactive
        Label {
            x: 44; width: parent.width-310; height: 108; size: 31; sans: true
            text: connection.manager && connection.manager.connecting ? "Connecting to Wi-Fi…"
                  : connection.checking ? "Loading page…" : view.url.toString().split("/")[2] || "The New York Times"
        }
        Action {
            anchors.right: parent.right; width: 245; height: 108; label: "Done"
            onTapped: { session.cancel(); session.done() }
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
        onLoadingChanged: function(info) {
            if (!session.interactive || connection.checking || info.url.toString()==="about:blank") return
            if (info.status===WebEngineView.LoadStartedStatus) deadline.restart()
            if (info.status===WebEngineView.LoadSucceededStatus) deadline.stop()
            if (info.status===WebEngineView.LoadFailedStatus)
                session.fail("Couldn’t load the page. Check Wi-Fi and try again.")
        }
        onNavigationRequested: function(request) {
            var target=request.url.toString()
            if (!request.isMainFrame || target==="about:blank") return
            if (!/^https:\/\/([a-z0-9-]+\.)*nytimes\.com\//i.test(target)) {
                request.reject()
                return
            }
            // Recheck explicit links. Chromium owns redirects, subresources
            // and form submissions under the interactive lease.
            if (session.interactive && !request.hasFormData &&
                    request.navigationType===WebEngineNavigationRequest.LinkClickedNavigation) {
                request.reject()
                deadline.stop()
                session.page=target
                connection.start(target)
            }
        }
    }
}

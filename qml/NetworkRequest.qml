import QtQuick

// One cancellable lease. WebEngine owns its transfers; ordinary GETs share
// this XHR implementation and retry only transient failures, once.
Item {
    id: job
    visible: false
    property var manager: typeof wifi === "undefined" ? null : wifi
    property int lease: 0
    property string address
    property string responseType: "text"
    property var xhr: null
    property bool retried: false
    property bool browser: false
    property bool checking: false
    signal ready()
    signal received(var data)
    signal failed(string message)

    function cancel() {
        deadline.stop()
        checking=false
        if (lease && manager) manager.release(lease)
        lease=0
        var old=xhr
        xhr=null
        if (old) old.abort()
    }
    function start(url) {
        cancel()
        address=url
        retried=false
        prepare()
    }
    function prepare() {
        if (!manager) { failed("Wi-Fi manager unavailable."); return }
        checking=true
        lease=manager.acquire(address)
        deadline.interval=25000
        deadline.start()
    }
    function finishError(message, retryable) {
        cancel()
        if (retryable && !browser && !retried) {
            retried=true
            console.log("Wi-Fi: retrying GET")
            prepare()
        } else failed(message)
    }
    function send() {
        var request=new XMLHttpRequest()
        xhr=request
        request.open("GET",address)
        request.responseType=responseType
        request.onreadystatechange=function() {
            if (request!==xhr || request.readyState!==XMLHttpRequest.DONE) return
            xhr=null
            var code=request.status
            if (code!==200) {
                finishError("Download failed. Check Wi-Fi.",!code || code===408 || code>=500)
                return
            }
            cancel()
            received(responseType==="text" ? request.responseText : request.response)
        }
        deadline.interval=20000
        deadline.start()
        request.send()
    }
    Timer {
        id: deadline
        onTriggered: job.finishError(job.xhr ? "Download timed out." : "Wi-Fi connection timed out.",!!job.xhr)
    }
    Connections {
        target: job.manager
        function onChecked(id,error) {
            if (id!==job.lease) return
            job.checking=false
            deadline.stop()
            if (error) job.finishError(error,false)
            else if (job.browser) job.ready()
            else job.send()
        }
    }
    Component.onDestruction: cancel()
}

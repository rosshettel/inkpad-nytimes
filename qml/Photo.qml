import QtQuick
import QtCore

Item {
    id: photo
    required property var block
    property bool cover: false
    readonly property bool ready: image.status===Image.Ready
    property bool failed: false
    readonly property string url: block.photo || ""

    // One file per slot so saving a photo never rewrites the other images.
    Settings {
        id: catalog
        location: "file:///mnt/ext1/system/inkpad-nytimes/photos.ini"
    }
    Settings {
        id: disk
        location: "file:///mnt/ext1/system/inkpad-nytimes/photo-0.ini"
    }
    function selectSlot(slot) {
        disk.location="file:///mnt/ext1/system/inkpad-nytimes/photo-"+slot+".ini"
    }
    // Qt.btoa converts its input to UTF-8, corrupting binary JPEG bytes.
    function dataUrl(buffer) {
        var bytes=new Uint8Array(buffer)
        var alphabet="ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
        var chunks=[bytes[0]===137 ? "data:image/png;base64," : "data:image/jpeg;base64,"]
        var result=""
        for (var i=0;i<bytes.length;i+=3) {
            var n=(bytes[i]<<16)|(bytes[i+1]<<8)|bytes[i+2]
            result+=alphabet[n>>18]+alphabet[(n>>12)&63]+
                    (i+1<bytes.length ? alphabet[(n>>6)&63] : "=")+
                    (i+2<bytes.length ? alphabet[n&63] : "=")
            if (result.length===4096) { chunks.push(result); result="" }
        }
        chunks.push(result)
        return chunks.join("")
    }
    function load() {
        download.cancel()
        image.source=""
        failed=false
        if (!url) return
        var keys=catalog.value("keys","").split(",")
        var slot=keys.indexOf(Qt.md5(url))
        if (slot>=0) selectSlot(slot)
        if (slot>=0 && disk.value("url","")===url) {
            var saved=disk.value("data","")
            if (saved) { image.source=saved; return }
        }
        download.start(url)
    }
    NetworkRequest {
        id: download
        responseType: "arraybuffer"
        onFailed: photo.failed=true
        onReceived: function(buffer) {
            if (!buffer || !buffer.byteLength) {
                photo.failed=true
                return
            }
            var data=photo.dataUrl(buffer)
            image.source=data
            if (buffer.byteLength>512*1024) return
            // Another photo may have finished while the request was running.
            var keys=catalog.value("keys","").split(",")
            var slot=Number(catalog.value("next",0))
            photo.selectSlot(slot)
            disk.setValue("url",photo.url)
            disk.setValue("data",data)
            disk.sync()
            keys[slot]=Qt.md5(photo.url)
            catalog.setValue("keys",keys.join(","))
            catalog.setValue("next",(slot+1)%32)
            catalog.sync()
        }
    }
    property bool initialized: false
    Component.onCompleted: { initialized=true; load() }
    onUrlChanged: if (initialized) load()
    onVisibleChanged: if (!visible && cover) download.cancel()
    Label {
        anchors.centerIn: parent; width: parent.width-60
        visible: !photo.cover && image.status!==Image.Ready
        horizontalAlignment: Text.AlignHCenter; size: 30; sans: true; maximumLineCount: 4
        text: photo.failed || image.status===Image.Error ? photo.block.alt || "Photo unavailable" : "Loading photo…"
    }
    Image {
        id: image
        anchors.fill: parent; fillMode: photo.cover ? Image.PreserveAspectCrop : Image.PreserveAspectFit
        asynchronous: true; cache: false
        sourceSize.width: photo.cover ? 760 : 1024
    }
}

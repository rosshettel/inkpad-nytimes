import QtCore
import "Platform.js" as Platform

Settings {
    location: Platform.settingsFile("edition.ini")
    property int typeSize: 45
    // Keep a bounded ring so a story lookup only decodes one article.
    function articleIndex() {
        try {
            var entries=JSON.parse(value("articleIndex","[]"))
            if (Array.isArray(entries)) return entries
        } catch (e) {}
        return []
    }
    function cached(url, requirePhotos) {
        var index=articleIndex()
        var slot=index.findIndex(function(entry){return entry.url===url})
        if (slot<0 || Date.now()-index[slot].time>24*3600000) return null
        if (requirePhotos && !index[slot].photos) return null
        try {
            var item=JSON.parse(value("story"+slot,"null"))
            if (item && item.url===url && item.paragraphs.length) return item.paragraphs
        } catch (e) {}
        return null
    }
    function remember(url, paragraphs) {
        var index=articleIndex()
        var slot=index.findIndex(function(entry){return entry.url===url})
        if (slot<0) {
            slot=index.length
            if (slot>=20) {
                slot=0
                for (var i=1;i<index.length;i++) if (index[i].time<index[slot].time) slot=i
            }
        }
        index[slot]={url:url,time:Date.now(),photos:true}
        setValue("story"+slot,JSON.stringify({url:url,paragraphs:paragraphs}))
        setValue("articleIndex",JSON.stringify(index))
        sync()
    }
    function clearArticles() {
        var index=articleIndex()
        for (var i=0;i<index.length;i++) setValue("story"+i,"")
        setValue("articleIndex","[]")
        sync()
    }
}

function photoUrl(value) {
    var url=(value || "").split("?")[0]
    return /^https:\/\/static01\.nyt\.com\/images\/[^\s\\]+\.(?:jpe?g|png)$/i.test(url) ? url : ""
}

// Lazy figures have captions but no img. Read only caption/rendition pairs
// from the page's media metadata, without evaluating the page's JavaScript.
function lazyPhotos(doc) {
    var photos=new Map()
    var pattern=/"legacyHtmlCaption"\s*:\s*("(?:[^"\\]|\\.)*")\s*,\s*"crops"\s*:\s*\[\s*\{\s*"renditions"\s*:\s*(\[[^\]]*\])/g
    var label=document.createElement("template")
    doc.querySelectorAll("script:not([src])").forEach(function(script) {
        var source=script.textContent
        if (!source.includes("legacyHtmlCaption")) return
        var match
        while ((match=pattern.exec(source))) {
            try {
                label.innerHTML=JSON.parse(match[1])
                var key=label.content.textContent.replace(/\s+/g," ").trim()
                var sizes=JSON.parse(match[2]).filter(function(r){return photoUrl(r.url) && r.width && r.height})
                sizes.sort(function(a,b){return Math.abs(a.width-1024)-Math.abs(b.width-1024)})
                if (key && sizes.length) photos.set(key,sizes[0])
            } catch (e) { /* Unknown metadata format: leave this figure out. */ }
        }
    })
    return photos
}

function figurePhoto(img, figure, lazy) {
    var caption=figure && figure.querySelector("figcaption")
    var parts=caption ? caption.textContent.split(/Credit(?:\.\.\.|…)/) : []
    var text=(parts[0] || "").replace(/\s+/g," ").trim()
    var credit=(parts[1] || "").trim()
    var url="", ratio=1.5, alt=""
    if (img) {
        alt=img.getAttribute("alt") || ""
        ratio=Number(img.getAttribute("width"))/Number(img.getAttribute("height"))
        url=photoUrl(img.getAttribute("src")) || photoUrl(img.getAttribute("data-src"))
        var distance=Infinity
        ;(img.getAttribute("srcset") || "").split(",").forEach(function(entry) {
            var pair=entry.trim().match(/^(\S+)\s+(\d+)w$/)
            if (!pair || !photoUrl(pair[1]) || Math.abs(pair[2]-1024)>=distance) return
            distance=Math.abs(pair[2]-1024)
            url=photoUrl(pair[1])
        })
    }
    if (!url && text) {
        var size=lazy().get(text)
        if (size) { url=photoUrl(size.url); ratio=size.width/size.height }
    }
    if (!url) return null
    return {photo:url,ratio:ratio>0 && isFinite(ratio) ? ratio : 1.5,
            caption:text,credit:credit,alt:alt}
}

function readArticle(doc) {
    if (doc.querySelector('#gateway-content,[data-testid="gateway-content"],[data-testid="paywall"],[aria-modal="true"],[data-testid="regiwall"],[data-testid="inline-message"]'))
        return {state:"access"}
    var root=doc.querySelector("article")
    if (!root) return {state:"unsupported"}
    // Be conservative with preview pages. This control was present on the
    // signed-in story pages tested; it isn't a guarantee of completeness.
    if (!root.querySelector('[data-testid="gift-article-button"]')) return {state:"access"}
    var body='section[name="articleBody"], [data-testid="article-body"]'
    var blocks=[], seen=new Set(), lazy, prose=0
    function metadata() {
        if (!lazy) lazy=lazyPhotos(doc)
        return lazy
    }
    var hidden='[hidden],[aria-hidden="true"],[inert],script,style,noscript,template'
    root.querySelectorAll(hidden).forEach(function(node){node.remove()})
    root.querySelectorAll("figure,img,p,h2,h3,li").forEach(function(node) {
        if (node.closest('aside,nav,footer,form,[data-testid="related-links"],[data-testid="ad"],[data-testid="VideoBlock"]')) return
        var inBody=node.closest(body)
        var figure=node.closest("figure")
        if (node.tagName==="FIGURE" || node.tagName==="IMG") {
            if (!inBody && !(figure && (node.closest("header") || figure.parentElement===root))) return
            if (node===figure && !node.querySelector('[data-testid="lazy-image"]')) return
            if (node!==figure && !figure && !node.closest("picture")) return
            var photo=figurePhoto(node===figure ? null : node,figure,metadata)
            if (photo && !seen.has(photo.photo)) {
                seen.add(photo.photo)
                blocks.push(photo)
            }
            return
        }
        if (!inBody || figure || node.closest("header") || (node.tagName==="LI" && node.querySelector("p"))) return
        var text=node.textContent.replace(/\s+/g," ").trim()
        if (text && !/^(Advertisement|SKIP ADVERTISEMENT|Supported by|Share full article)$/i.test(text)) {
            blocks.push(text)
            prose++
        }
    })
    if (prose<2) return {state:"unsupported"}
    return {state:"ready",paragraphs:blocks}
}

// Qt 6.8 runJavaScript cannot return a Promise. Start once and collect
// the plain result on a subsequent call in the same browser document.
function requestArticle(url, ticket) {
    if (location.origin!=="https://www.nytimes.com" || location.pathname!=="/rss"
            || !document.querySelector("main, #app")) return {state:"warming"}
    var current=window.inkpadRequest
    if (current && current.ticket===ticket) return current.result
    if (current) current.controller.abort()
    var job={ticket:ticket,controller:new AbortController(),result:{state:"fetching"}}
    window.inkpadRequest=job
    fetch(url,{mode:"same-origin",credentials:"same-origin",redirect:"error",signal:job.controller.signal})
        .then(async function(response) {
            if (response.status===401 || response.status===403) return {state:"access"}
            if (response.status===408 || response.status>=500) return {state:"transient"}
            if (!response.ok) return {state:"failed"}
            var html=await response.text()
            // A detached template keeps scripts and subresource loads inert.
            var template=document.createElement("template")
            template.innerHTML=html
            return readArticle(template.content)
        })
        .then(function(result){job.result=result})
        .catch(function(){job.result={state:"transient"}})
    return job.result
}

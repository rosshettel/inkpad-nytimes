// Shared between Qt Quick and the desktop test suite.
var sections = [
    ["Front Page", "HomePage"], ["World", "World"], ["U.S.", "US"],
    ["Business", "Business"], ["Tech", "Technology"], ["Opinion", "Opinion"]
]

function isArticle(url) {
    return /^https:\/\/(?:www\.)?nytimes\.com\/[^\s\\]+$/.test(url)
}

function plain(value) {
    var s = value.trim().replace(/^<!\[CDATA\[([\s\S]*)\]\]>$/, "$1")
    var entities = {amp:"&", gt:">", lt:"<", quot:'"', apos:"'", nbsp:" ", rsquo:"’", lsquo:"‘", mdash:"—", ndash:"–"}
    return s.replace(/&(#x[\da-fA-F]+|#\d+|\w+);/g, function(full, key) {
        if (key[0] !== "#") return Object.prototype.hasOwnProperty.call(entities,key) ? entities[key] : full
        var code = key[1] === "x" ? parseInt(key.slice(2),16) : Number(key.slice(1))
        return code > 0 && code <= 0x10ffff ? String.fromCodePoint(code) : ""
    }).replace(/<[^>]*>/g," ").replace(/\s+/g," ").trim()
}

// Only read the fixed subset of RSS 2.0 used by the Times. No DTD or HTML execution.
function parseFeed(xml) {
    if (!xml || xml.length > 1048576 || /<!DOCTYPE/i.test(xml) || !/<\/rss>\s*$/i.test(xml)) return []
    var stories = [], seen = {}
    function field(item, name) {
        var match = item.match(new RegExp("<"+name+"(?:\\s[^>]*)?>([\\s\\S]*?)</"+name+">","i"))
        return match ? plain(match[1]) : ""
    }
    var items = xml.match(/<item(?:\s[^>]*)?>[\s\S]*?<\/item>/gi) || []
    for (var i=0; i<items.length && stories.length<80; ++i) {
        var item=items[i], title=field(item,"title"), url=field(item,"link")
        if (!title || !isArticle(url) || seen[url]) continue
        seen[url]=true
        var image = item.match(/<media:content\b[^>]*\burl=["'](https:\/\/static01\.nyt\.com\/[^"'\s]+)["']/i)
        stories.push({title:title, url:url, author:field(item,"dc:creator").replace(/^By /,""),
                      topic:field(item,"category"), summary:field(item,"description"),
                      photo:image ? plain(image[1]) : "", credit:field(item,"media:credit")})
    }
    return stories
}

// Layout at word boundaries, retaining source offsets to preserve the reader's place
// across changes of font size. A paragraph break costs half a line.
function paginate(paragraphs, width, firstHeight, height, leading, measure, captionMeasure) {
    var pages=[], lines=[], photos=[], y=0, offset=0, space=measure(" "), cache=Object.create(null)
    function finish() {
        var start=Math.min(lines.length ? lines[0].offset : offset,photos.length ? photos[0].offset : offset)
        pages.push({lines:lines,photos:photos,start:start})
        lines=[]
        photos=[]
        y=0
    }
    function addPhoto(block) {
        var caption=[block.caption,block.credit].filter(Boolean).join(" — ")
        var labels=caption ? paginate([caption],width,Infinity,Infinity,38,captionMeasure || measure)[0].lines : []
        var limit=Math.max(1,Math.floor(height*0.42/38))
        if (labels.length>limit) {
            labels.length=limit
            labels[limit-1].text+="…"
        }
        var below=labels.length ? 12+38*labels.length : 0
        var desired=Math.min(Math.round(width/block.ratio),Math.floor(height*0.69),height-below)
        var room=(pages.length ? height : firstHeight)-y-below
        // Scale down a little to fit, otherwise move the whole figure.
        if (room<desired*0.7) {
            finish()
            // A headline-only first page needs its own reflow anchor.
            if (!offset) offset++
            room=height-below
        }
        var h=Math.min(desired,room)
        photos.push({block:block,y:y,height:h,labels:labels,offset:offset++})
        y+=h+below
    }
    function addLine(text,start) {
        if (y+leading > (pages.length ? height : firstHeight)) finish()
        lines.push({text:text, y:y, offset:start})
        y+=leading
    }
    for (var i=0; i<paragraphs.length; ++i) {
        var block=paragraphs[i]
        if (lines.length || photos.length) y+=Math.round(leading*0.45)
        if (block.photo) { addPhoto(block); continue }
        var p=block.trim()
        if (!p) continue
        var words=p.split(/\s+/), line="", used=0, start=offset
        for (var j=0; j<words.length; ++j) {
            var word=words[j], w=cache[word]
            if (w===undefined) { w=measure(word); cache[word]=w }
            if (line && used+space+w>width) {
                addLine(line,start)
                line=""; used=0; start=offset
            }
            if (w>width) {
                var part=""
                for (var k=0; k<word.length; ++k) {
                    var ch=word[k]
                    if (/[\uD800-\uDBFF]/.test(ch) && k+1<word.length) ch+=word[++k]
                    if (part && measure(part+ch)>width) {
                        addLine(part,start); start+=part.length; part=""
                    }
                    part+=ch
                }
                offset+=word.length-part.length
                word=part; w=measure(word)
            }
            used+=w+(line ? space : 0)
            line+=(line ? " " : "")+word
            offset+=word.length+1
        }
        if (line) addLine(line,start)
    }
    if (lines.length || photos.length) finish()
    return pages
}

function pageAt(pages, offset) {
    var i=pages.length-1
    while (i>0 && pages[i].start>offset) --i
    return Math.max(0,i)
}

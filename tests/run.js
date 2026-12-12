// Run with node tests/run.js or concatenate after Paper.js and Extract.js.
if (typeof require==="function") {
    const vm=require("node:vm")
    for(const name of ["Paper","Extract"]) vm.runInThisContext(require("node:fs").readFileSync("qml/"+name+".js","utf8"))
}
function check(test,what) { if (!test) throw new Error(what) }
var url="https://www.nytimes.com/2026/01/01/science/test.html"
var one='<item><title><![CDATA[Clouds &amp; Rain]]></title><link>'+url+'?a=1&amp;b=2</link><category domain="nyt">Science</category>'+
        '<media:content medium="image" url="https://static01.nyt.com/a.jpg"/><dc:creator>By Ada</dc:creator>'+
        '<description>&lt;b&gt;Story&lt;/b&gt; &#x2014; today</description></item>'
var rss="<rss><channel>"+one+one+one.replace("nytimes.com","nytimes.com.invalid")+"</channel></rss>"
var rows=parseFeed(rss)
check(rows.length===1 && rows[0].author==="Ada" && rows[0].topic==="Science","duplicates and metadata")
check(rows[0].summary==="Story — today" && rows[0].title==="Clouds & Rain","RSS entities")
check(rows[0].photo==="https://static01.nyt.com/a.jpg" && rows[0].url===url+"?a=1&b=2","RSS URLs")
check(!parseFeed(rss.slice(0,-7)).length && !parseFeed("<!DOCTYPE foo>"+rss).length,"reject broken XML")
check(!isArticle("http://www.nytimes.com/") && !isArticle("https://www.nytimes.com@other.org/news"),"trusted links")
function measure(s) {return Array.from(s).length}
var paragraphs=["A short paragraph with many words.", "constructor __proto__ 🙂🙂🙂🙂🙂🙂🙂🙂🙂🙂🙂🙂", "The final sentence."]
for (var width=3;width<32;width++) {
    var pages=paginate(paragraphs,width,20,37,10,measure)
    var lines=pages.flatMap(function(page){return page.lines})
    check(lines.map(function(line){return line.text}).join("").replace(/\s/g,"")===paragraphs.join("").replace(/\s/g,""),"no text dropped")
    pages.forEach(function(page,index){
        check(index===pageAt(pages,page.start),"reflow anchor")
        page.lines.forEach(function(line){check(line.y+10<=(index?37:20) && measure(line.text)<=width,"line bounds")})
    })
}
var gate=false, gift=true
function paragraph(text,aside) {
    return {textContent:text,closest:function(s){return s.startsWith("section") || (aside && s.startsWith("aside"))},tagName:"P"}
}
var blocks=[paragraph("First."),paragraph("Aside.",true),paragraph("ADVERTISEMENT"),paragraph("Last.")]
var root={querySelector:function(){return gift},querySelectorAll:function(s){return s.startsWith("figure") ? blocks : []}}
var document={querySelector:function(selector){return selector==="article" ? root : gate}}
check(readArticle(document).paragraphs.join(" ")==="First. Last.","clean article text")
gate=true
check(readArticle(document).state==="access","reject gate")
gate=false
gift=false
check(readArticle(document).state==="access","reject unconfirmed preview")
gift=true
blocks=[paragraph("Teaser")]
check(readArticle(document).state==="unsupported","reject solitary teaser")
var jpg="https://static01.nyt.com/images/story.jpg"
var img={getAttribute:function(key){return {width:600,height:400,src:jpg+"?auto=avif",srcset:jpg+" 600w, "+jpg.replace("story","jumbo")+" 1024w"}[key]}}
var photo=figurePhoto(img,{querySelector:function(){return {textContent:"At sea.Credit...Ada"}}})
check(photo.photo.endsWith("jumbo.jpg") && photo.caption==="At sea." && photo.credit==="Ada","photo source and caption")
check(!photoUrl("https://static01.nyt.com.example.org/images/story.jpg"),"untrusted image origin")
var spread=paginate(["First",photo,"After",photo],600,200,900,50,measure,measure)
check(spread[0].lines[0].text==="First" && !spread[0].photos.length,"avoid splitting figure at page break")
check(spread.flatMap(function(page){return page.photos}).length===2,"all figures retained")
spread.forEach(function(page,i){
    check(pageAt(spread,page.start)===i,"photo reflow anchor")
    page.photos.forEach(function(pic){
        check(pic.y+pic.height+12+pic.labels.length*38<=(i?900:200),"caption fits page")
    })
})


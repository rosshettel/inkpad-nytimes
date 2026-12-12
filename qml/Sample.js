var edition={time:new Date(2026,11,11,8,30).getTime(), stories:[
{title:"A Rainy City Finds Room for the River Again",topic:"Environment",summary:"On a stretch of industrial waterfront, a new park is designed to disappear beneath the water every winter.",author:"Nora West",url:"https://www.nytimes.com/demo"},
{title:"The Long Night Shift at a Mountain Observatory",topic:"Science",summary:"Above the clouds, a small crew keeps watch over an aging telescope as the rest of the valley sleeps."},
{title:"Inside a Workshop Where Trains Get a Second Life",topic:"Business",summary:"A handful of mechanics are keeping a century of rail history on the move, one carriage at a time."},
{title:"At the Corner Bakery, a Recipe Written in Pencil",topic:"Food",summary:"The key to this neighborhood favorite was hidden on the back of an old grocery receipt."},
{title:"Why Our Streets Need a Little More Shade",topic:"Opinion",summary:"The trees we plant along sidewalks today will shape how our cities feel for generations."}
]}
var body=[]
body.push("By the time the sun rose on Tuesday, the river had already taken back the lower path. The benches appeared to float, the tips of young willows just visible in the current.","From the bridge, the park looked as though it had always been there. A year ago this was a sheet of cracked concrete, home to a few stubborn weeds and the occasional gull.","“We used to think of this water as a problem to solve,” said one of the gardeners, standing at the edge of the bank. “Now it’s part of the design.”")

body.push("At the top of the slope, a narrow strip of pavement marks the highest point the water reached last year. Children stopped to measure the distance in footsteps. It took them twelve.","The city bought the land in three pieces. For years the parcels sat behind a chain-link fence while engineers puzzled over where to put the trail. Each proposed route brought them back to the same stretch of mud.","Then a landscape architect suggested two paths instead of one. On dry days, walkers could get close to the river. When the rains came, the higher path would keep the neighborhood connected.","On Tuesday morning, a pair of ducks paddled across the place where cyclists lock their bikes in summer.","A woman in a yellow coat stopped to take a picture. She had followed the work from her kitchen window and this was the first time she had seen the river reach the new steps.")

for (var j=0; j<edition.stories.length; j++) edition.stories[j].url="https://www.nytimes.com/sample/"+j
var extra=[
    ["The observatory sits above a bank of clouds. At sundown, a technician opens the dome to let the warm air out before the first star appears.","A degree or two of difference between the telescope mirror and the night air is enough to blur the image. The crew waits until both have cooled."],
    ["The shop doors open just after dawn. A carriage rolls in at walking speed, stopping above a narrow pit cut into the floor.","From below, the underside looks like a map. A mechanic traces the route of a single brake line with a piece of white chalk."],
    ["In the drawer beneath the scale, the bakery keeps a tin of old receipts. One of them, folded into quarters, holds the formula for the morning rolls.","The original directions were six words long. Mix at dusk. Bake at dawn."],
    ["Walk a mile in July and you will notice the gaps. The first two blocks are cool, the next three all pavement and afternoon sun.","To make a walk comfortable, we need to think about the shade along a whole route, including the place where we wait for the bus."]
]
function article(story) {
    return extra[edition.stories.indexOf(story)-1] || body
}

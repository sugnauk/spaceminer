const fs=require("node:fs");
const path=require("node:path");
const assert=require("node:assert/strict");
const html=fs.readFileSync(path.join(__dirname,"../index.html"),"utf8");
const script=html.split("<script>")[1].split("</script>")[0];
const stub=()=>({style:{},classList:{contains:()=>false,add(){},remove(){}},getContext:()=>new Proxy({},{get:()=>()=>{}}),addEventListener(){},setPointerCapture(){},getBoundingClientRect(){return {left:0,top:0,width:960,height:540}},innerHTML:"",textContent:"",width:122,height:80});
const dom={};
const document={getElementById:id=>dom[id]||(dom[id]=stub()),querySelectorAll:()=>[],createElement:stub};
const window={innerWidth:1536,innerHeight:864,addEventListener(){}};
let saved=null;
const localStorage={getItem:()=>saved,setItem:(k,v)=>saved=v};
const checks = [
'S.planets.length===8 && S.planets[0].rocks.length===84',
'S.stats.mined>0',
'sum(p.cargo)>0',
'S.credits>0&&sum(p.cargo)===0',
'w.done&&S.unlocked===2',
'S.credits>=584',
'S.won&&S.unlocked===8',
'save()&&JSON.parse(localStorage.getItem(SAVE)).won'
];
const test=[
'const results=[]; results.push('+checks[0]+');',
'const initial=S.planets[0].rocks[0]; let p=P(); p.x=initial.x;p.y=initial.y;keys[" "]=true;for(let i=0;i<350;i++){p.x=initial.x;p.y=initial.y;step(.033);if(S.stats.mined>0)break;}for(let i=0;i<150;i++)step(.033);keys={};results.push('+checks[1]+','+checks[2]+');',
'p.x=p.y=p.vx=p.vy=0;step(.033);results.push('+checks[3]+');',
'S=fresh();const w=world();w.rocks=[{id:0,x:100,y:0,size:20,type:1,hp:30,max:30,seed:1,amount:12,rare:false}];w.units=[{kind:0,slot:0,x:0,y:0,cargo:Array(RES.length).fill(0)},{kind:1,slot:1,x:0,y:0,cargo:Array(RES.length).fill(0)}];for(let i=0;i<1500&&!w.done;i++)step(.033);results.push('+checks[4]+','+checks[5]+');',
'S=fresh();for(let i=0;i<8;i++){const w=S.planets[i];w.rocks=[];finish(w,i);}results.push('+checks[6]+','+checks[7]+');',
'S=fresh();results.push(RES.length===14&&UNITS.length===10&&HULLS.length===6);results.push(drawPower("",0)===4&&!fits("weapon",3));S.credits=10000;equipModule("reactor.1");equipModule("weapon.2");results.push(mod("weapon")===2&&mod("reactor")===1);buildStructure(0);results.push(world().structures.length===1&&depot(world(),world().structures[0])===world().structures[0]);world().rocks=[];finish(world(),0);let balance=S.credits;for(let j=0;j<100;j++)step(.033);results.push(S.credits>balance&&incomeRate()===2);S.blueprints=4;S.research.void=true;results.push(fits("weapon",3)&&EQUIPMENT.weapon[3].research==="void");render();results.push(true);S=fresh();let sample=world().rocks[0],sx=sample.x,sy=sample.y,rad=Math.hypot(sx,sy);orbitStep(world(),1);results.push(Math.hypot(sample.x-sx,sample.y-sy)>10&&Math.abs(Math.hypot(sample.x,sample.y)-rad)<1e-6&&Number.isFinite(sample.spin));return results;'
].join("\n");
checks.push("Expanded content registry","Reactor power limits","Module purchases","Physical depot selection","Recurring clearance income","Research equipment compatibility","Canvas render smoke check","Orbit movement and radius preservation");
const result=new Function("document","window","localStorage","requestAnimationFrame","confirm",script+"\n"+test)(document,window,localStorage,()=>{},()=>true);
result.forEach((pass,i)=>{assert.ok(pass,checks[i]);console.log("PASS:",checks[i]);});

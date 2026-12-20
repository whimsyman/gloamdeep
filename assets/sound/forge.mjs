// Deterministic synthesis for Gloamdeep. Regenerate with node assets/sound/forge.mjs.
// No source recordings. Effects are mono for positional playback. Beds are stereo.
import {writeFileSync} from "node:fs"
const TAU = Math.PI * 2, {sin,cos,exp,log,abs,sqrt,min,max,round,floor,pow}=Math
let R=24000, seed=733184
function rand(){
    seed ^= seed<<13
    seed ^= seed>>>17
    seed ^= seed<<5
    return (seed>>>0) / 4294967296
}
const white=()=>2*rand()-1
const between=(a,b)=>a+(b-a)*rand()
const seconds=n=>new Float32Array(round(n*R))
const rms=a=>sqrt(a.reduce((tot,v)=>tot+v*v,0)/a.length)
const peak=a=>a.reduce((top,v)=>max(abs(v),top),0)
const pole=f=>1-exp(-TAU*f/R)
const each=(out,start,duration,fn)=>{
    const off=round(start*R), n=min(round(duration*R),out.length-off)
    for(let i=0;i<n;i++) out[off+i]+=fn(i/R,i/n,i)
}
function write(name,channels,target,limit){
    for(const c of channels){
        let dc=0
        for(let i=0;i<c.length;i++){
            dc+=(c[i]-dc)*.003
            c[i]-=dc
        }
    }
    const gain=min(target/max(...channels.map(rms)), limit/max(...channels.map(peak)))
    if(!Number.isFinite(gain)) throw Error("Silent or invalid track "+name)
    const n=channels.length, len=channels[0].length, bytes=len*n*2
    const wav=Buffer.alloc(44+bytes)
    wav.write("RIFF")
    wav.writeUInt32LE(36+bytes,4)
    wav.write("WAVEfmt ",8)
    wav.writeUInt32LE(16,16)
    wav.writeUInt16LE(1,20)
    wav.writeUInt16LE(n,22)
    wav.writeUInt32LE(R,24)
    wav.writeUInt32LE(2*R*n,28)
    wav.writeUInt16LE(n*2,32)
    wav.writeUInt16LE(16,34)
    wav.write("data",36)
    wav.writeUInt32LE(bytes,40)
    for(let i=0;i<len;i++) for(let j=0;j<n;j++){
        const sample=channels[j][i]*gain
        wav.writeInt16LE(round(32765*sample),44+2*(i*n+j))
    }
    writeFileSync(new URL(name+".wav",import.meta.url),wav)
}
function tone(out,start,len,f,power,end=f,attack=.002,tail=5,bend=0){
    let phase=0
    each(out,start,len,(t,a)=>{
        const p=f*pow(end/f,a)*(1+bend*sin(t*35))
        phase+=TAU*p/R
        return sin(phase)*power*min(1,t/attack)*exp(-tail*a)
    })
}
function wind(out,start,len,low,high,amp,attack=.003,decay=5,sweep=1){
    const lo=pole(low), hi=pole(high)
    let a=0,b=0
    each(out,start,len,(t,x)=>{
        const src=white()
        a+=(src-a)*lo
        b+=(src-b)*min(.99,hi*(1+(sweep-1)*x))
        return amp*(b-a)*min(1,t/attack)*exp(-decay*x)
    })
}
// Damped inharmonic modes for wood, metal, bell and glass.
function modes(out,start,f,dur,power,ratios=[1,2.05,2.9,4.16,5.7,8.85]){
    ratios.forEach((ratio,j)=>{
        const hz=f*ratio
        if(hz<R*.44) tone(out,start,dur/(1+j*.28),hz,power/(1+j*.61))
    })
}
function burst(out,start,f,amp,duration=.27){
    wind(out,start,.048,340,7900,.54*amp,.0006,6)
    wind(out,start,duration,41,1260,1.31*amp,.001,8,.15)
    tone(out,start,duration,f*1.85,amp,f*.48,.001,8)
    tone(out,start+.004,duration*.7,f*.95,.83*amp,f*.52,.001,6)
}
function chips(out,start,span,count,f,material=1){
    for(let i=0;i<count;i++){
        const at=rand()
        const level=(1-at)*between(.21,.6)
        const hz=f*between(.58,2.55)
        wind(out,start+span*at,.053,hz*.5,hz*3,level,.0007,8)
        modes(out,start+span*at,hz,material*between(.047,.18),level*.37,[1,1.49,2.21])
    }
}
function rush(out,delay,dur,bass,treble,amp=1){
    let a=0,b=0
    each(out,delay,dur,(t,x)=>{
        const env=sin(Math.PI*x)**2
        const n=white()
        a+=pole(bass)*(n-a)
        b+=pole(bass+treble*(1-.63*x))*(n-b)
        return amp*(b-a)*env
    })
}
function chimes(out,start,notes,dur=.7,interval=.065,amp=.47){
    notes.forEach((hz,i)=>{
        modes(out,start+interval*i,hz,dur,amp/(1+.1*i),[1,2.009,3.94,6.13])
        tone(out,start+interval*i,dur,hz*1.012,amp*.3)
    })
}
function drops(out,start,dur,n,base,amp){
    for(let i=0;i<n;i++){
        const hz=base*between(.38,2.66)
        const t=rand()
        tone(out,start+t*dur,between(.019,.079),hz,amp*(1-t*.7)*rand(),hz*between(1.26,2.56),.002,3)
    }
}
function wood(out,t,amp){
    burst(out,t,128,amp)
    modes(out,t,294,.293,amp*.39,[1,1.69,2.36,4.52])
    chips(out,t,.24,7,588,.53)
}
function creak(out,start,len,hz,amp){
    let phase=0,mod=0
    each(out,start,len,(t,x)=>{
        mod+=TAU*(54+17*sin(x*TAU)+white()*5)/R
        phase+=TAU*hz*(.8+x*.41+.13*sin(x*10)+.046*sin(mod)+white()*.051)/R
        return amp*(sin(phase)+.48*sin(2*phase)+.24*sin(3*phase))*pow(.5+.5*sin(mod),3)*sin(Math.PI*x)
    })
}
// Jittered periodic impulses feeding a three-formant resonator bank.
function voice(out,at,len,f,formants,amp,rasp=.28,fall=.59){
    let phase=0
    const filters=formants.map((hz,i)=>{
        const q=exp(-Math.PI*(82+hz*.098)/R)
        return [2*cos(TAU*hz/R)*q,-q*q,0,0, .053/(1+i*.44)]
    })
    let pitch=0,air=0
    each(out,at,len,(t,x)=>{
        pitch+=.033*(white()-pitch)
        const freq=f*(1-(1-fall)*x+.11*sin(20*t)+.06*sin(57*t)+.1*sin(t*10)+.34*pitch)
        phase=(phase+freq/R)%1
        air+=.73*(white()-air)
        let pulse=pow(1-phase,14)-.07+rasp*air
        let sum=0
        for(const b of filters){
            const v=b[0]*b[2]+b[1]*b[3]+pulse
            b[3]=b[2]; b[2]=v; sum+=b[4]*v
        }
        return amp*min(1,x*14)*pow(1-x,1.37)*Math.tanh(sum)
    })
}
function reverb(out,amount){
    const fx=new Float32Array(out.length)
    for(const [delay,feedback] of [[.02341,.52],[.03763,.56],[.04317,.51],[.06789,.43],[.08941,.31]]){
        const n=round(delay*R), ring=new Float32Array(n)
        let low=0
        for(let i=0;i<out.length;i++){
            const p=i%n
            low+=.39*(ring[p]-low)
            ring[p]=out[i]+low*feedback
            fx[i]+=low
        }
    }
    for(let i=0;i<out.length;i++) out[i]+=fx[i]*amount
}
function sound(name,len,fn,gain=.125,room=.078){
    const out=seconds(len)
    fn(out)
    reverb(out,room)
    for(let i=0;i<out.length;i++){
        out[i]=Math.tanh(out[i]*1.24)*min(1,i/9,(out.length-i)/(.025*R))
    }
    write(name,[out],gain,.81)
}
sound("hover",.105,o=>{tone(o,0,.08,634,.21,590);wind(o,0,.032,520,3200,.14)},.054,.02)
sound("select",.33,o=>{chimes(o,0,[392,588],.25,.022);wind(o,0,.076,415,3322,.31)},.092)
sound("level",2.6,o=>{chimes(o,0,[146.83,220,293.66,440,587.33,739.99],1.92,.101);rush(o,.1,1.35,1260,4530,.11)},.117,.16)
sound("loot",.73,o=>{chimes(o,0,[1051,1568,2093],.46,.036);chips(o,0,.19,6,1098,1.3)},.096)
sound("bell",4.1,o=>{burst(o,0,82,.33);modes(o,.001,145,4,1,[.501,1,1.189,1.492,2.008,2.517,3.073,3.901,5.94]);tone(o,0,4,146.9,.56)},.121,.17)
for(let i=0;i<4;i++){
    sound(i?"step"+i:"step",.42,o=>{
        const f=between(78,113)
        burst(o,.005,f,.38,.12)
        wind(o,.058,.23,70,1230,.49,.006,5)
        chips(o,.057,.133,6,820,.44)
        tone(o,.068,.165,95,.23,49)
    },.088)
}
sound("jump",.43,o=>{burst(o,0,94,.33,.12);rush(o,.015,.19,91,1220,.88);wind(o,0,.29,454,1862,.31)},.083)
sound("land",.69,o=>{burst(o,0,83,.8);burst(o,.078,62,.6);chips(o,0,.34,9,352);wind(o,.07,.35,112,1523,.81)},.137)
sound("splash",.76,o=>{burst(o,0,93,.36);wind(o,0,.51,53,3807,.71,.017,5);drops(o,0,.47,96,542,.14)},.109)
sound("drink",.8,o=>{for(let j=0;j<3;j++)drops(o,j*.172,.13,11,169,.35);wind(o,0,.57,288,1458,.16)},.089)
sound("wood",.59,o=>wood(o,0,.88))
sound("stone",.79,o=>{burst(o,0,84,.89);chips(o,0,.48,23,878);modes(o,.043,313,.31,.23)})
sound("metal",1,o=>{burst(o,0,131,.54);modes(o,.002,437,.87,.62,[1,1.41,2.69,4.29,5.83,8.46]);chips(o,.01,.2,7,1460)})
sound("blood",.59,o=>{burst(o,0,77,.84);drops(o,.004,.33,68,178,.23);wind(o,.043,.42,280,2835,.54)})
sound("bone",.59,o=>{for(let j=0;j<4;j++)burst(o,j*.044,between(152,330),.49/(j+1),.074);chips(o,0,.21,18,1308,.68)})
sound("door",1.42,o=>{wood(o,0,.62);creak(o,.038,.93,385,.62);wood(o,.87,.56);modes(o,.899,281,.41,.34)})
sound("secret",2.27,o=>{wind(o,0,1.48,32,280,1.69,.11,2);chips(o,0,1.16,39,492);burst(o,1.22,61,.72);chimes(o,.57,[349,522,698],1.18,.13,.19)},.112,.17)
sound("chest",.89,o=>{modes(o,0,712,.35,.41);wood(o,.047,.5);creak(o,.055,.53,472,.45);chimes(o,.327,[881,1174,1762],.47,.02,.21)})
sound("shatter",1.12,o=>{burst(o,0,256,.49,.089);chips(o,.005,.79,47,1981,2.73);modes(o,.011,1843,.41,.24)})
sound("ice",1.1,o=>{chips(o,0,.56,29,2454,2.3);tone(o,.076,.32,427,.31,126,.004);modes(o,.003,1094,.86,.32)})
sound("ignite",1.07,o=>{rush(o,0,.35,106,2474,1.24);wind(o,.071,.74,28,281,1.85,.02,3);chips(o,.12,.58,27,1663,.31)})
sound("parry",1.16,o=>{burst(o,0,138,.72);modes(o,.004,817,1.01,.59,[1,1.74,2.35,3.29,5.7]);tone(o,.033,.76,1455,.22,1290)},.128,.129)
sound("spikes",.73,o=>{wind(o,0,.16,1176,7231,.9);for(let i=0;i<6;i++)modes(o,.018*i,433+108*i,.49,.246);burst(o,.119,111,.48)})
sound("trap",.96,o=>{burst(o,0,109,.47);creak(o,.01,.34,620,.27);modes(o,.283,487,.49,.6);burst(o,.288,81,.81)})
sound("guard",.94,o=>{burst(o,0,97,.84);wood(o,.026,.48);modes(o,.019,573,.64,.34,[1,1.45,2.34,4.7])})
sound("hit",.45,o=>{burst(o,0,116,.85);wind(o,.013,.28,243,2912,.71);chips(o,0,.12,8,424,.46)})
sound("hurt",.67,o=>{burst(o,0,71,.62);voice(o,.034,.43,139,[441,1103,2341],.89,.32)})


for(const [id,span,low,hi,f] of [
    ["swing",.32,92,1312,106],["sword",.37,83,2121,149],["axe",.45,45,821,93],
    ["staff",.41,73,1194,129],["dagger",.21,241,3255,232],["mace",.47,39,620,78]
]){
    sound(id,span+.35,o=>{
        rush(o,0,span,low,hi,1.49)
        rush(o,.057,span*.85,low*.52,hi*.48,1.4)
        tone(o,.017,span,f*1.6,.28,f*.53,span*.36,2)
        if(id=="staff")creak(o,.012,.21,193,.15)
        if(["dagger","sword"].includes(id))modes(o,.013,f*6,span,.089,[1,1.72,2.66])
        if(id=="mace")modes(o,.057,271,.31,.083,[1,2.33,4.51])
        if(id=="axe")wind(o,.105,.24,61,426,.84)
    },.117)
}
sound("bow",.75,o=>{
    wind(o,0,.13,470,6230,.43)
    for(const f of [128,243,511,893])tone(o,0,.36,f*1.54,.27,f*.71,.002,7,.11)
    rush(o,.032,.21,353,3154,.64)
})
sound("cast",.91,o=>{rush(o,0,.59,539,4357,.42);tone(o,.024,.71,195,.44,937,.13,3);chimes(o,.25,[592,883,1186],.45,.065,.19)},.113,.15)
sound("bolt",.74,o=>{tone(o,0,.46,1102,.46,122,.01,4);rush(o,0,.38,73,2377);modes(o,.081,294,.51,.27,[1,1.51,3.51])})
sound("fire",1.38,o=>{rush(o,0,.59,34,814,2.2);burst(o,.239,55,1,.61);wind(o,.264,.73,41,2793,.71);chips(o,.247,.78,35,722,.39)})
sound("frost",1.26,o=>{chimes(o,0,[1108,1661,2218,3322],.83,.078,.22);rush(o,.05,.9,1159,3700,.59);chips(o,.261,.32,17,1605,1.6)},.105,.11)
sound("thunder",2.1,o=>{for(const t of [0,.041,.17,.243,.383])burst(o,t,between(39,125),.82,.54);wind(o,.11,1.97,21,189,2.42,.14,4);wind(o,0,.27,1103,8412,.68)},.146,.157)
sound("heal",1.81,o=>{chimes(o,0,[293.66,440,587.33,739.99,880,1108.73],1.29,.083,.22);rush(o,0,1.28,408,2964,.11)},.101,.144)
sound("drain",1.63,o=>{voice(o,.02,.91,95,[308,1007,1614],.72,.71,2.22);tone(o,.01,1.4,99,.22,29,.055,2);drops(o,.13,.41,35,187,.077)},.114,.162)
sound("shadow",1.49,o=>{rush(o,0,1.13,72,693,1);rush(o,0,.68,914,3207,.21);tone(o,.072,.91,263,.096,108,.398,1.45,.063)},.084,.209)
for(const [id,f,vowels,grit,fall,dur] of [
    ["roar",74,[299,842,1556],.42,.68,1.23],["flesh",83,[256,654,2279],.87,.6,.81],
    ["rat",713,[1447,2946,3691],.09,.67,.36],["skeleton",149,[408,1319,2836],.87,.73,.83],
    ["goblin",189,[664,1579,2703],.19,.68,.87],["troll",51,[249,533,1405],.19,.78,1.56],
    ["imp",311,[791,2103,3422],.18,1.43,.68],["spider",276,[1931,3344,4212],1.05,.59,.51],
    ["wraith",243,[486,786,2673],.32,1.69,1.76],["king",75,[375,694,1518],.12,.82,1.93],
    ["husk",113,[388,1003,1968],.57,.52,1.04]
]){
    sound(id,dur*1.35,o=>{
        voice(o,0,dur,f,vowels,.78,grit,fall)
        if(["troll","roar","king","wraith","imp"].includes(id)){
            voice(o,.063,dur*1.1,f*.732,vowels.map(v=>v*1.12),.57,grit*.75,fall*.83)
        }
        if(id=="king")modes(o,.15,78,1.82,.46,[1,1.49,3.17,6.62])
        if(id=="wraith")tone(o,0,dur,440,.24,582,.26,3,.11)
        if(id=="skeleton")chips(o,0,.69,16,706,.78)
        if(id=="spider")for(let j=0;j<5;j++)burst(o,.067*j,698,.17,.038)
        if(id=="rat")tone(o,0,.196,1825,.35,1071,.024)
        if(id=="husk"||id=="flesh")drops(o,0,.26,32,92,.13)
        wind(o,.07,dur*.91,246,1793,.24)
    },.099,.099)
}
// Texture beds. Different floor resonances share a soft, wide stereo air layer.
R=16000
const span=14, seam=2
for(const [name,root,wet,heat,air] of [
    ["crypt",36.71,0,0,.46],["cistern",41.2,1,0,.41],["mire",49,1,0,.55],
    ["fungal",46.25,1,0,.35],["mine",34.65,0,0,.52],["icehall",55,0,0,1.11],
    ["maze",43.65,0,0,.81],["forge",32.71,0,1,.51],["deep",30.87,0,1,.68],
    ["village",55,0,0,.52]
]){
    const dur=span+seam, center=seconds(dur)
    const layers=[seconds(dur),seconds(dur)]
    each(center,0,dur,(t)=>{
        const f=TAU*t*root
        const breath=sin(t*.774+.41*sin(t*1.44))
        return .14*sin(f)+(.077+.031*breath)*sin(f*2.003+sin(t*.73)*1.71)+
            .067*sin(f*3.018+sin(t*1.47))+.038*sin(f*4.002)+
            .018*breath*sin(f*5.995+1.01*sin(t*.77))
    })
    for(let side=0;side<2;side++){
        let a=0,b=0,c=0,d=0,e=0
        const layer=layers[side]
        each(layer,0,dur,(t,x,i)=>{
            const n=white()
            a+=.015*(n-a)
            b+=.086*(n-b)
            c+=.39*(n-c)
            d+=.006*(n-d)
            e+=.44*((white()>.966?white():0)-e)
            const gust=.64+.19*sin(t*.84+sin(t*.5+side))+.13*cos(t*2.08+side)
            let value=((a-d)*1.92+(b-a)*.31+(c-b)*.032)*gust*air
            value+=(wet?.124:0)*(c-a)*(.64+.19*cos(t*.94+side))
            value+=heat*(a*.41+(c-b)*.051+.06*e)
            return center[i]+value
        })
        rush(layer,3+side*3.4,2.34,153,1125,.062)
        rush(layer,7+side*2.7,2.72,133,694,.077)
        if(wet){
            for(let j=0;j<96;j++)drops(layer,rand()*15,.18,3,between(270,716),.057)
            if(name=="mire")voice(layer,4.83+side*4.73,.93,86,[228,612,1391],.072,.12,.93)
            if(name=="fungal")chimes(layer,8+side*1.38,[664,987],1.89,.48,.014)
        }
        if(heat){
            chips(layer,0,15,195,1178,.48)
            if(name=="forge"){
                for(const t of [1.6,2.7,6.3,7.4,10.8])modes(layer,t+side*.055,229,1.06,.091,[1,2.67,3.45,5.17])
            } else wind(layer,6+side,.0+4.3,23,207,.59,.54,3)
        }
        if(name=="mine"){
            creak(layer,1.34+side*3.68,1.2,282,.088)
            for(const t of [5.31,7.63,9.84])modes(layer,t+side*.084,289,.84,.079)
        }
        if(name=="crypt"){
            voice(layer,1.8+side*4.6,2.21,79,[238,997,1821],.053,1.44,.7)
            for(let i=0;i<3;i++)drops(layer,rand()*14,.1,3,703,.076)
        }
        if(name=="icehall"||name=="maze"){
            tone(layer,2+side,5.5,root*5.99,.031,root*6.25,1.63,1.54,.007)
            if(side==0)creak(layer,8.2,1.82,171,.062)
        }
        if(name=="village"){
            modes(layer,2.17+side*.103,220,3.94,.114,[.5,1,1.187,1.501,2.029])
            chips(layer,0,15,89,1767,.27)
            voice(layer,9.71+side,1.69,137,[297,674,1978],.034,.73,.91)
        }
        reverb(layer,.072)
    }
    const tracks=layers.map(layer=>{
        const result=layer.slice(seam*R)
        for(let i=0;i<seam*R;i++){
            const w=.5-.5*cos(Math.PI*i/(seam*R))
            result[result.length-seam*R+i]=layer[span*R+i]*(1-w)+layer[i]*w
        }
        return result
    })
    write("bed_"+name,tracks,.068,.49)
}

// The rope, release plate, submerged movement and the thing behind the wall.
R=24000
seed=169889
sound("draw",.54,o=>{
    creak(o,0,.42,143,.44)
    for(let i=0;i<7;i++) modes(o,.019+i*.049,238+24*i,.091,.092,[1,1.51,2.27])
    wind(o,0,.49,119,1709,.22,.16,2)
},.071)
sound("click",.31,o=>{wood(o,0,.56);modes(o,.033,861,.212,.52,[1,2.1,2.77,4.93]);burst(o,.06,122,.28,.12)},.084)
sound("dive",1.34,o=>{burst(o,0,52,.52,.6);wind(o,.012,1.2,26,309,1.69,.02,3,.21);drops(o,.07,1.17,47,133,.22)},.096)
sound("swim",.89,o=>{rush(o,.0,.56,44,323,1.4);drops(o,.13,.51,14,207,.087);tone(o,0,.54,92,.3,54,.19,3)},.082)
sound("harrow",3.1,o=>{
    voice(o,.08,2.11,65,[196,472,1521],.8,.41,.54)
    voice(o,.18,2.35,82,[298,792,1363],.55,.72,.36)
    creak(o,.46,1.47,433,.41)
    wind(o,0,3.0,32,722,.36,.31,1.6,.51)
    for(let i=0;i<5;i++) modes(o,.16+i*.39,67+3*i,.87,.13,[1,1.51,2.49])
},.131,.26)
sound("carapace",1.05,o=>{
    wind(o,.12,.79,750,4170,.61,.12,3)
    for(let i=0;i<12;i++) chips(o,.034*i+.001*i*i,.08,2,788-i*49,.58)
    voice(o,.036,.58,401,[869,2038,3159],.35,.58,.37)
},.107,.099)
sound("collapse",.93,o=>{
    wood(o,0,.87);wood(o,.13,.66);wood(o,.34,.29)
    chips(o,.012,.48,21,262,.85)
    burst(o,.062,71,.68,.51)
},.113)
sound("arc",.73,o=>{
    for(let i=0;i<14;i++) {
        const t=between(0,.32)
        wind(o,t,.053,399,7472,between(.27,.89))
        burst(o,t,between(122,398),.37,.097)
    }
    tone(o,0,.52,123,.31,50,.02,4,.1)
},.103)

// Singing Vaults. Separate seed so revisiting an unrelated cue never retunes
// the puzzle. The three tower voices form an open D major triad at the same gain.
R=24000
seed=532498
for(const [index,f] of [220,293.665,369.994].entries()){
    sound("tower"+index,2.9,o=>{
        burst(o,0,72,.41,.33)
        modes(o,.008,f,2.8,.78,[.5,1,1.191,1.5,2.017,2.54,3.07,3.93])
        tone(o,.007,2.53,f+.92,.41)
        tone(o,.005,2.1,f*2-.82,.19)
    },.102,.19)
}
sound("tuned",2.8,o=>{
    chimes(o,.03,[110,146.83,185,220,293.665,369.994,440],1.87,.094,.43)
    creak(o,.12,1.77,41,.21)
    rush(o,.25,1.25,110,2400,.32)
},.104,.15)
sound("sidestep",.48,o=>{
    wind(o,0,.31,110,841,.7,.05,2,.19)
    rush(o,.006,.26,113,1670,.92)
    burst(o,.167,81,.39,.24)
    chips(o,.196,.07,5,486,.49)
},.092)
sound("page",.32,o=>{
    rush(o,0,.158,423,6012,.35)
    wind(o,.112,.181,284,2328,.46,.011,5)
    modes(o,.13,170,.14,.22,[1,3.1,4.6])
},.061,.014)
sound("briar",.83,o=>{
    creak(o,0,.39,116,.5)
    for(let i=0;i<5;i++) wood(o,.01+i*.056,.52-i*.05)
    chips(o,.08,.61,33,1200,.4)
    tone(o,.05,.7,412,.22,157,.019)
},.099)
sound("peal",1.96,o=>{
    rush(o,0,.19,68,2228,.44)
    burst(o,.06,69,.89,.67)
    modes(o,.062,123.47,1.79,1.09,[.5,1,1.14,1.53,2.1,3.08,4.04])
    tone(o,.103,1.8,246,.31,220,.13)
},.124,.18)
sound("moths",1.11,o=>{
    for(let i=0;i<16;i++) rush(o,i*.037,.041,805,2809,between(.34,.84))
    chimes(o,.03,[739.989,1108.73,1318.51],.83,.103,.24)
},.076,.11)
sound("glass",1.19,o=>{
    chips(o,0,.14,18,1870,2)
    for(const hz of [261.62,392,587.33,784]) tone(o,.01,1.06,hz*1.2,.39,hz,.07,3)
    modes(o,.13,659.26,.95,.4,[1,1.5,2.413,4.91])
},.098,.12)
sound("lance",.71,o=>{
    wind(o,0,.35,730,6218,1.17,.019,3,.25)
    tone(o,.018,.271,1260,.51,93,.003,3)
    burst(o,.086,168,.83,.37)
    modes(o,.076,372,.61,.68,[1,1.53,2.7,4.11])
},.096)
sound("hook",.95,o=>{
    for(let j=0;j<7;j++){
        const t=.007+.036*j
        modes(o,t,between(578,877),.193,.29,[1,1.61,2.312,3.47])
        wind(o,t,.07,490,5170,.36)
    }
    burst(o,.251,109,.88,.4)
    creak(o,.26,.49,162,.31)
},.089)
sound("gale",1.22,o=>{
    rush(o,0,.5,190,4102,.7)
    rush(o,.156,.81,55,2454,.66)
    for(let i=0;i<3;i++) tone(o,.11*i,.72,201*i+244,.09,332*i+355,.16,4,.056)
},.085,.14)
sound("well",1.86,o=>{
    drops(o,.03,.99,66,635,.24)
    rush(o,0,.622,273,3060,.52)
    chimes(o,.09,[293.66,440,587.33,879.9],1.19,.143,.31)
},.092,.13)
sound("watch",1.3,o=>{
    burst(o,.08,91,.51,.33)
    wind(o,0,.94,72,1569,.71,.02,3)
    modes(o,.22,466.16,1.09,.42,[1,1.001,1.498,2.021])
    chips(o,.13,.62,20,1019,.7)
},.087)
sound("starfall",1.103,o=>{
    rush(o,.0,1.08,147,2635,.96)
    tone(o,0,1.037,710,.19,82,.67,.71)
    tone(o,.07,.944,1033,.12,77,.58,1.2)
},.093,.086)
sound("impact",1.45,o=>{
    burst(o,.0,72,.95,1.11)
    burst(o,.057,46,.88,.83)
    chips(o,.036,.82,37,442,1.22)
    wind(o,.04,1.33,29,670,1.4,.018,4,.16)
},.129,.17)
sound("clock",1.74,o=>{
    for(let i=0;i<5;i++){
        const t=i*.13+i*i*.039
        modes(o,t,1680-(i%2)*673,.15,.41,[1,1.27,1.81])
        wood(o,t,.31)
    }
    tone(o,0,1.46,440,.38,55,.06,2)
},.094,.13)
sound("blight",1.18,o=>{
    drops(o,0,.73,42,84,.39)
    voice(o,.045,.77,109,[282,875,1451],.59,.67,.47)
    rush(o,.15,.61,270,3060,.36)
},.097)
sound("tithe",1.23,o=>{
    for(const t of [0,.51]){
        burst(o,t,64,.79,.27)
        burst(o,t+.144,93,.54,.23)
    }
    wind(o,.027,.88,156,1947,.62,.25,2,2.2)
    tone(o,.02,.93,163,.25,365,.04,3)
},.095)
sound("brand",1.14,o=>{
    modes(o,0,201,.74,.72,[.5,1,1.423,2.19,2.91])
    burst(o,.04,161,.65,.29)
    wind(o,.06,.94,630,6990,.51,.016,4,.31)
},.098,.12)
sound("thread",1.55,o=>{
    for(let j=0;j<6;j++){
        const hz=[660,880,988,1320,1480,1760][j]
        tone(o,.026+j*.079,.97,hz*.88,.21,hz,.025,5)
    }
    chips(o,0,.68,21,2151,1.4)
},.074,.17)
sound("eclipse",1.69,o=>{
    for(const f of [49,73.42,98,147,197]) tone(o,.01,1.39,f*1.71,.235,f,.143,2)
    rush(o,.007,.941,41,721,1.06)
    voice(o,.031,1.29,78,[216,561,903],.48,.41,.79)
    burst(o,.21,53,.76,.58)
},.109,.18)

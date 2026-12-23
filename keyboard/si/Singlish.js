// Original offline transliteration. Longest spelling wins.
var vowels = {
    a:["අ",""], aa:["ආ","ා"], A:["ආ","ා"], ae:["ඇ","ැ"], aee:["ඈ","ෑ"],
    i:["ඉ","ි"], ii:["ඊ","ී"], ee:["ඊ","ී"], I:["ඊ","ී"],
    u:["උ","ු"], uu:["ඌ","ූ"], oo:["ඌ","ූ"], U:["ඌ","ූ"],
    e:["එ","ෙ"], E:["ඒ","ේ"], ai:["ඓ","ෛ"], o:["ඔ","ො"], O:["ඕ","ෝ"],
    au:["ඖ","ෞ"], R:["ඍ","ෘ"], RR:["ඎ","ෲ"]
}
var consonants = {
    k:"ක",kh:"ඛ",g:"ග",gh:"ඝ",ng:"ඟ",Ng:"ඞ",ch:"ච",c:"ච",chh:"ඡ",j:"ජ",jh:"ඣ",ny:"ඤ",gn:"ඥ",
    T:"ට",Th:"ඨ",D:"ඩ",Dh:"ඪ",N:"ණ",t:"ට",th:"ත",Thh:"ථ",d:"ද",dh:"ධ",n:"න",
    p:"ප",ph:"ඵ",b:"බ",bh:"භ",m:"ම",y:"ය",r:"ර",l:"ල",v:"ව",w:"ව",sh:"ශ",Sh:"ෂ",s:"ස",h:"හ",L:"ළ",f:"ෆ",
    nD:"ඬ",nd:"ඳ",mb:"ඹ",nj:"ඦ"
}
var special = {M:"ං",H:"ඃ",x:"ං",X:"ඃ",q:"්",Q:"‍",z:"්‍",Z:"‌"}
var common = {
    sinhala:"සිංහල",sri:"ශ්‍රී",shri:"ශ්‍රී",shree:"ශ්‍රී",lanka:"ලංකා",
    ayubowan:"ආයුබෝවන්",aayubowan:"ආයුබෝවන්",ayubowAn:"ආයුබෝවන්",
    mage:"මගේ",rata:"රට",kohomada:"කොහොමද",amma:"අම්මා",istuti:"ස්තුති"
}
function match(table, word, at) {
    for (var len=Math.min(3,word.length-at);len>0;--len) {
        var token=word.substr(at,len)
        if (Object.prototype.hasOwnProperty.call(table,token)) return token
    }
    return ""
}
function convert(word) {
    if (Object.prototype.hasOwnProperty.call(common,word)) return common[word]
    // Preserve explicitly mapped capitals and avoid stray Latin letters for
    // shifted keys without a separate phonetic meaning.
    var out="", pos=0
    while (pos<word.length) {
        var v=match(vowels,word,pos)
        if (v) {out+=vowels[v][0];pos+=v.length;continue}
        var k=match(consonants,word,pos)
        if (!k && consonants[word.charAt(pos).toLowerCase()] && !special[word.charAt(pos)])
            k = word.charAt(pos).toLowerCase()
        if (!k) {
            var ch=word.charAt(pos++)
            out+=special[ch] || ch
            continue
        }
        out+=consonants[k]
        pos+=k.length
        if (word.charAt(pos)==="r" || word.charAt(pos)==="y") {
            out+="්‍"+consonants[word.charAt(pos++)]
        }
        v=match(vowels,word,pos)
        out+=v?vowels[v][1]:"්"
        pos+=v.length
    }
    return out
}

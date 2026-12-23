(function(){var S=["en","ko","ja"];document.documentElement.classList.add("js");
function pick(){var q=new URLSearchParams(location.search).get("lang");if(S.indexOf(q)>=0)return q;
try{var s=localStorage.getItem("mellow.lang");if(S.indexOf(s)>=0)return s}catch(e){}
var L=navigator.languages||[navigator.language||"en"];for(var i=0;i<L.length;i++){var c=(L[i]||"").toLowerCase().split("-")[0];if(S.indexOf(c)>=0)return c}return "en"}
function set(l,save){document.documentElement.lang=l;document.querySelectorAll("[data-lang]").forEach(function(e){e.classList.toggle("on",e.getAttribute("data-lang")===l)});
document.querySelectorAll("nav.lang button").forEach(function(b){b.setAttribute("aria-pressed",b.value===l?"true":"false")});
document.querySelectorAll("a[data-keep-lang]").forEach(function(a){var u=new URL(a.getAttribute("href"),location.href);u.searchParams.set("lang",l);a.href=u.pathname+u.search});
var t=document.querySelector('meta[name="title-'+l+'"]');if(t)document.title=t.content;
if(save){try{localStorage.setItem("mellow.lang",l)}catch(e){}var u=new URL(location.href);u.searchParams.set("lang",l);history.replaceState(null,"",u.pathname+u.search+u.hash)}}
document.addEventListener("DOMContentLoaded",function(){document.querySelectorAll("nav.lang button").forEach(function(b){b.addEventListener("click",function(){set(b.value,true)})});set(pick(),false)})})();

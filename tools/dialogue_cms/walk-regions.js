'use strict';
const $=id=>document.getElementById(id),ns='http://www.w3.org/2000/svg',W=941,H=1672;
let doc,draft=null,dirty=false,saving=false;
async function request(url,options){const r=await fetch(url,options),d=await r.json();if(!r.ok)throw Error(d.error||'通信エラー');return d;}
const current=()=>$('area').value;
const status=m=>$('status').textContent=m;
function draw(poly,color,fill){const e=document.createElementNS(ns,'polygon');e.setAttribute('points',poly.map(([x,y])=>[x*W,y*H].join(',')).join(' '));e.setAttribute('fill',fill);e.setAttribute('stroke',color);e.setAttribute('stroke-width','4');$('overlay').append(e);}
function render(){
 const polygons=doc.areas[current()];
 $('overlay').replaceChildren();$('regions').replaceChildren();
 polygons.forEach((poly,i)=>{draw(poly,'#087d40','#36c66d55');const li=document.createElement('li'),b=document.createElement('button');li.textContent='範囲 '+(i+1)+'（'+poly.length+'頂点） ';b.textContent='削除';b.disabled=draft!==null||saving;b.onclick=()=>{polygons.splice(i,1);dirty=true;render();};li.append(b);$('regions').append(li);});
 if(draft!==null){draw(draft,'#ff9d00','#ffb90033');draft.forEach(([x,y])=>{const p=document.createElementNS(ns,'circle');p.setAttribute('cx',x*W);p.setAttribute('cy',y*H);p.setAttribute('r','9');p.setAttribute('fill','#ff9d00');$('overlay').append(p);});}
 $('area').disabled=draft!==null||saving;$('start').disabled=draft!==null||saving;$('undo').disabled=!draft?.length||saving;$('finish').disabled=!(draft?.length>=3)||saving;$('cancel').disabled=draft===null||saving;$('save').disabled=draft!==null||saving||!dirty;
}
function changeArea(){$('background').src='/api/area-background?id='+encodeURIComponent(current());render();}
$('area').onchange=changeArea;
$('start').onclick=()=>{draft=[];render();status('頂点を順番にクリックしてください');};
$('overlay').onclick=e=>{if(draft===null||saving||draft.length>=16)return;const r=$('overlay').getBoundingClientRect();draft.push([(e.clientX-r.left)/r.width,(e.clientY-r.top)/r.height].map(v=>Math.round(Math.max(0,Math.min(1,v))*10000)/10000));render();};
$('undo').onclick=()=>{draft.pop();render();};
$('cancel').onclick=()=>{draft=null;render();};
$('finish').onclick=()=>{doc.areas[current()].push(draft);draft=null;dirty=true;render();status('未保存の変更があります');};
$('save').onclick=async()=>{saving=true;render();try{await request('/api/walk-regions',{method:'PUT',headers:{'Content-Type':'application/json'},body:JSON.stringify(doc)});dirty=false;status('保存しました。アプリを再ビルドしてください。');}catch(e){status('保存できません: '+e.message);}finally{saving=false;render();}};
window.addEventListener('beforeunload',e=>{if(dirty||draft!==null){e.preventDefault();e.returnValue='';}});
for(const id of ['area','start','undo','finish','cancel','save'])$(id).disabled=true;
(async()=>{try{const [regions,areas]=await Promise.all([request('/api/walk-regions'),request('/api/areas')]);doc=regions;for(const a of areas.areas.filter(a=>Object.hasOwn(doc.areas,a.id))){const o=document.createElement('option');o.value=a.id;o.textContent=a.label;$('area').append(o);if(a.id==='park'){const n=document.createElement('option');n.value='park_night';n.textContent=a.label+'（夜）';$('area').append(n);}}changeArea();}catch(e){status('読み込み失敗: '+e.message);}})();

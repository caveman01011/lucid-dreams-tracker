// Renders every board in this folder to ../boards/*.png and ../design-boards.pdf.
// Usage: node docs/design/src/render.js   (needs Playwright + Chromium)
// Private fonts: drop the owner's font files into ./fonts/private/ (gitignored). Without them, OFL fallbacks are used.
const {chromium}=require('playwright');const fs=require('fs');const path=require('path');
(async()=>{
 const dir=__dirname;const files=fs.readdirSync(dir).filter(f=>/^\d\d-.*\.html$/.test(f)).sort();
 const b=await chromium.launch();const p=await b.newPage({viewport:{width:1920,height:1200},deviceScaleFactor:+(process.env.DSF||1)});
 const pngs=[];
 for(const f of files){await p.goto('file://'+path.join(dir,f));await p.evaluate(()=>document.fonts.ready);await p.waitForTimeout(800);
  const out=path.join(dir,'..','boards',f.replace('.html','.png'));await (await p.$('.board')).screenshot({path:out});pngs.push(out);console.log(out)}
 // PDF: one landscape page per board, image fitted
 const html='<html><body style="margin:0;background:#100E22">'+pngs.map(x=>`<div style="width:1920px;height:1200px;display:flex;align-items:center;justify-content:center;page-break-after:always;background:#100E22"><img src="file://${x}" style="max-width:1920px;max-height:1200px"></div>`).join('')+'</body></html>';
 const tmp=path.join(require('os').tmpdir(),'boards-pdf.html');fs.writeFileSync(tmp,html);
 await p.goto('file://'+tmp);await p.waitForTimeout(500);
 await p.pdf({path:path.join(dir,'..','design-boards.pdf'),width:'1920px',height:'1200px',printBackground:true,margin:{top:0,bottom:0,left:0,right:0}});
 await b.close();
})();

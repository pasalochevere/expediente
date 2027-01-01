const fs=require('fs'), html=fs.readFileSync(process.argv[2]||'descargas/index.html','utf8')
const fn=html.match(/function pickCumbia[^]*?\n}/)[0]
const cases=fs.readFileSync(__dirname+'/test-repair.cjs','utf8')
for(const name of ['CACH','HIT','ROCK','2000','URB']){
 const test=cases.replace("const assert=require('node:assert/strict'),{pickCumbia}=require('./repair.cjs');","const assert=require('node:assert/strict');"+fn).replaceAll('BINGO-CACH-30','BINGO-'+name+'-30').replace('pickCumbia(xs,now)',"pickCumbia(xs,'BINGO-"+name+"-30',now)")
 new Function('require',test)(require)
}

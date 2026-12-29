// Run: node qa/pc-easy-01/test-qr.cjs (no network, no customer data).
const fs=require('node:fs'),path=require('node:path'),assert=require('node:assert/strict');
const html=fs.readFileSync(path.join(__dirname,'../../portal-v2/index.html'),'utf8');
const src=html.match(/<script>\s*(\/\* PC-EASY-01C:[\s\S]*?)<\/script>/)?.[1];
assert.ok(src);
const capture=new Function('location','history','window','sessionStorage','URL',src);
const cases=[['old QR','?code=ML-TEST-123456','code','ML-TEST-123456','/'],['new QR','#code=ML-TEST-123456','code','ML-TEST-123456','/'],['claim','#claim='+'a'.repeat(43),'claim','a'.repeat(43),'/'],['auth callback','#access_token=fake&refresh_token=fake',null,null,null],['payment return','?payment=approved',null,null,null],['preserve payment','?code=ML-TEST-123456&payment=approved','code','ML-TEST-123456','/?payment=approved'],['invalid code','#code=abc',null,null,null]];
for(const [name,q,kind,value,clean] of cases){
 const w={},s={};let actual=null;
 capture(new URL('https://example.invalid/'+q),{replaceState:(_,__,v)=>actual=v},w,{setItem:(k,v)=>s[k]=v,removeItem:k=>delete s[k]},URL);
 assert.equal(w.pcEasyInput?.kind??null,kind);assert.equal(w.pcEasyInput?.value??null,value);assert.equal(actual,clean);
 if(kind)assert.equal(JSON.parse(s.pc_easy_input_v2).value,value);
 console.log('PASS',name);
}

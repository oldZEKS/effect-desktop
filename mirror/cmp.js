const fs=require('fs'),vm=require('vm');
const s=fs.readFileSync(process.argv[2],'utf8');
function fnAt(start){let i=s.indexOf('{',start);if(i<0)return null;let depth=0,inStr=null,esc=false;for(let j=i;j<s.length;j++){const c=s[j];if(inStr){if(esc)esc=false;else if(c==='\\')esc=true;else if(c===inStr)inStr=null;continue;}if(c==='"'||c==="'"||c==='`'){inStr=c;continue;}if(c==='{')depth++;else if(c==='}'){depth--;if(depth===0)return s.slice(start,j+1);}}return null;}
const iB=s.indexOf('function B(');const acc=fnAt(iB);const iO=s.indexOf('function O(');const arrFn=fnAt(iO);
const iifeStart=s.lastIndexOf('(function(',iB);let mark=s.indexOf('}(O,0x',iifeStart);let iifeEnd=s.indexOf(');',mark)+2;const iife=s.slice(iifeStart,iifeEnd);
for(const [label,run] of [
 ['A: plain once',(c)=>{vm.runInContext(';'+iife,c);}],
 ['B: decode4 style twice',(c)=>{vm.runInContext(iife.replace(/O$/,'this.ARR'),c);vm.runInContext(';'+iife,c);}]
]){
 const ctx={Math,Object,Array,String,Number,parseInt,isNaN,console};vm.createContext(ctx);
 vm.runInContext(acc+';'+arrFn+';this.ACC=B;this.ARR=O;',ctx);
 run(ctx);
 console.log(label,'| 0xef0=',JSON.stringify(ctx.ACC(0xef0)),'| 0xef4=',JSON.stringify(ctx.ACC(0xef4)),'| len',ctx.ARR().length);
}

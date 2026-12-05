const fs=require('fs'),vm=require('vm');
const s=fs.readFileSync(process.argv[2],'utf8');
function fnAt(start){let i=s.indexOf('{',start);if(i<0)return null;let depth=0,inStr=null,esc=false;for(let j=i;j<s.length;j++){const c=s[j];if(inStr){if(esc)esc=false;else if(c==='\\')esc=true;else if(c===inStr)inStr=null;continue;}if(c==='"'||c==="'"||c==='`'){inStr=c;continue;}if(c==='{')depth++;else if(c==='}'){depth--;if(depth===0)return s.slice(start,j+1);}}return null;}
const iB=s.indexOf('function B(');const acc=fnAt(iB);const iO=s.indexOf('function O(');const arrFn=fnAt(iO);
const ctx={Math,Object,Array,String,Number,parseInt,isNaN,console};vm.createContext(ctx);
vm.runInContext(acc+';'+arrFn+';this.ACC=B;this.ARR=O;',ctx);
const base=ctx.ARR();const len=base.length;
function rot(k){const a=base.slice();for(let i=0;i<k;i++)a.push(a.shift());return a;}
const target='downloadCanvasWithScaling';
const hits=[];
for(let k=0;k<len;k++){const a=rot(k);if(a[0xef0-0x194]===target)hits.push(k);}
console.log('forward hits',hits);
const hits2=[];
for(let k=0;k<len;k++){const a=base.slice();for(let i=0;i<k;i++)a.unshift(a.pop());if(a[0xef0-0x194]===target)hits2.push(k);}
console.log('reverse hits',hits2.slice(0,20));

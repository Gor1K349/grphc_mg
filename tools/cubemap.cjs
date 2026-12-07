#!/usr/bin/env node
// Deterministic texture-format conversion: equirectangular source -> Roblox cubemap.
// Requires sharp 0.35.5. Uses one direction sampler for all faces, including shared edges.
const fs=require('node:fs');const path=require('node:path');const sharp=require('sharp');
const faces={
 SkyboxFt:(u,v)=>[u,-v,-1], SkyboxBk:(u,v)=>[-u,-v,1],
 SkyboxRt:(u,v)=>[1,-v,u], SkyboxLf:(u,v)=>[-1,-v,-u],
 SkyboxUp:(u,v)=>[u,1,v], SkyboxDn:(u,v)=>[u,-1,-v]
};
function coordinates(face,u,v){const [x,y,z]=faces[face](u,v);const len=Math.hypot(x,y,z);return [((Math.atan2(x,-z)/(2*Math.PI)+0.5)%1+1)%1,0.5-Math.asin(y/len)/Math.PI];}
function sampler(data,w,h){
 function at(x,y,c){return data[(Math.min(h-1,Math.max(0,y))*w+((x%w)+w)%w)*3+c];}
 function raw(u,v,c){const px=u*w,py=Math.min(h-1,Math.max(0,v*(h-1)));const x=Math.floor(px),y=Math.floor(py),fx=px-x,fy=py-y;return (at(x,y,c)*(1-fx)+at(x+1,y,c)*fx)*(1-fy)+(at(x,y+1,c)*(1-fx)+at(x+1,y+1,c)*fx)*fy;}
 const poles=[[],[]];for(let c=0;c<3;c++){for(let p=0;p<2;p++){let sum=0;for(let x=0;x<w;x++)sum+=at(x,p?(h-1):0,c);poles[p][c]=sum/w;}}
 return (u,v,c)=>{
  let color=raw(u,v,c);
  // Close the generated panorama's wrap and poles for a continuous spherical texture.
  const d=Math.min(u,1-u), band=0.018;
  if(d<band){const t=d/band;const edge=(raw(0,v,c)+raw((w-1)/w,v,c))/2;color=edge*(1-t)+color*t;}
  const polar=Math.min(v,1-v),cap=0.028;
  if(polar<cap){const t=polar/cap;color=poles[v<0.5?0:1][c]*(1-t)+color*t;}
  return Math.round(Math.min(255,Math.max(0,color)));
 };
}
async function convert(source,dest,size=512){
 fs.mkdirSync(dest,{recursive:true});
 const sourceBuffer=fs.readFileSync(source);
 const {data,info}=await sharp(sourceBuffer).removeAlpha().toColourspace('srgb').raw().toBuffer({resolveWithObject:true});
 if(Math.abs(info.width/info.height-2)>0.03) throw Error('Input must be a 2:1 equirectangular panorama');
 const sample=sampler(data,info.width,info.height);const tiles=[];
 for(const face of Object.keys(faces)){
  const bytes=Buffer.alloc(size*size*3);
  for(let y=0;y<size;y++)for(let x=0;x<size;x++){
   const [u,v]=coordinates(face,2*x/(size-1)-1,2*y/(size-1)-1);
   for(let c=0;c<3;c++)bytes[(y*size+x)*3+c]=sample(u,v,c);
  }
  const target=path.join(dest,face+'.jpg');await sharp(bytes,{raw:{width:size,height:size,channels:3}}).jpeg({quality:95,chromaSubsampling:'4:4:4'}).toFile(target);
  tiles.push({face,bytes});
 }
 await sharp(sourceBuffer).jpeg({quality:92,chromaSubsampling:'4:4:4'}).toFile(path.join(dest,'Panorama.jpg'));
 await sharp(sourceBuffer).resize({width:640}).jpeg({quality:86}).toFile(path.join(dest,'Preview.jpg'));
 // Edge test on pre-JPEG pixels; compression may introduce tiny independent block differences.
 const map=Object.fromEntries(tiles.map(t=>[t.face,t.bytes]));let max=0;
 const edge=(f,x,y,c)=>map[f][(y*size+x)*3+c];
 for(let t=0;t<size;t++)for(let c=0;c<3;c++){
  max=Math.max(max,Math.abs(edge('SkyboxFt',size-1,t,c)-edge('SkyboxRt',0,t,c)));
  max=Math.max(max,Math.abs(edge('SkyboxRt',size-1,t,c)-edge('SkyboxBk',0,t,c)));
  max=Math.max(max,Math.abs(edge('SkyboxBk',size-1,t,c)-edge('SkyboxLf',0,t,c)));
  max=Math.max(max,Math.abs(edge('SkyboxLf',size-1,t,c)-edge('SkyboxFt',0,t,c)));
  max=Math.max(max,Math.abs(edge('SkyboxUp',t,0,c)-edge('SkyboxFt',t,0,c)));
  max=Math.max(max,Math.abs(edge('SkyboxDn',t,size-1,c)-edge('SkyboxFt',t,size-1,c)));
 }
 if(max>1)throw Error('Shared edge mismatch: '+max);
 return {sourceWidth:info.width,sourceHeight:info.height,faceSize:size,maxRawEdgeError:max};
}
module.exports={convert,coordinates};
if(require.main===module){
 const root=path.resolve(__dirname,'..');
 const manifestPath=path.join(root,'assets/skies/manifest.json');
 const previous=fs.existsSync(manifestPath)?JSON.parse(fs.readFileSync(manifestPath,'utf8')).skies:[];
 const jobs=process.argv[2]?JSON.parse(fs.readFileSync(process.argv[2],'utf8')):JSON.parse(fs.readFileSync(manifestPath,'utf8')).skies.map(x=>({slug:x.directory,path:path.join(root,'assets/skies',x.directory,'Panorama.jpg')}));
 (async()=>{
  const manifest={version:1,faceSize:512,publication:'pending Roblox Asset IDs',skies:[]};
  for(const job of jobs){
   const dest=path.join(root,'assets','skies',job.slug);const result=await convert(job.path,dest,512);
   const sky={Enabled:true,Sun:true,Moon:true,StarCount:job.slug.includes('Hour')?2200:0};
   for(const face of Object.keys(faces))sky[face]='';
   const config={version:1,name:job.slug.replaceAll('_',' '),description:'Generated sky: publish the six JPG faces to Roblox and insert their image Asset IDs.',config:{sky}};
   fs.writeFileSync(path.join(dest,'Preset.json'),JSON.stringify(config,null,2)+'\n');
   manifest.skies.push({name:config.name,directory:job.slug,...result,assetIds:(previous.find(x=>x.directory===job.slug)||{}).assetIds||Object.fromEntries(Object.keys(faces).map(k=>[k,'']))});
   console.log(job.slug,result);
  }
  fs.writeFileSync(path.join(root,'assets/skies/manifest.json'),JSON.stringify(manifest,null,2)+'\n');
  if(jobs.every(x=>x.prompt))fs.writeFileSync(path.join(root,'assets/skies/prompts.json'),JSON.stringify(jobs.map(({slug,prompt})=>({slug,prompt})),null,2)+'\n');
 })().catch(e=>{console.error(e);process.exitCode=1;});
}

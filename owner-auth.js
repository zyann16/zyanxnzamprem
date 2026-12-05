const crypto=require('crypto');
const {sendJson}=require('./qsr');
const NAME='zyan_owner_session', TTL=8*60*60;
function cookies(h=''){return Object.fromEntries(h.split(';').map(x=>x.trim()).filter(Boolean).map(x=>{const i=x.indexOf('=');return [x.slice(0,i),decodeURIComponent(x.slice(i+1))]}))}
function signature(p){return crypto.createHmac('sha256',process.env.OWNER_SESSION_SECRET||'').update(p).digest('base64url')}
function valid(req){if(!process.env.OWNER_SESSION_SECRET)return false;const t=cookies(req.headers.cookie||'')[NAME];if(!t)return false;const [p,s]=t.split('.');if(!p||!s)return false;const a=Buffer.from(s),b=Buffer.from(signature(p));if(a.length!==b.length||!crypto.timingSafeEqual(a,b))return false;try{const d=JSON.parse(Buffer.from(p,'base64url').toString());return d.role==='owner'&&d.exp>Date.now()/1000}catch{return false}}
function requireOwner(req,res){if(!valid(req)){sendJson(res,401,{status:false,message:'Masuk dengan password Owner terlebih dahulu.'});return false}return true}
function loginCookie(res){const p=Buffer.from(JSON.stringify({role:'owner',exp:Math.floor(Date.now()/1000)+TTL})).toString('base64url');res.setHeader('Set-Cookie',`${NAME}=${encodeURIComponent(p+'.'+signature(p))}; HttpOnly; Secure; SameSite=Strict; Path=/api/owner; Max-Age=${TTL}`)}
function logoutCookie(res){res.setHeader('Set-Cookie',`${NAME}=; HttpOnly; Secure; SameSite=Strict; Path=/api/owner; Max-Age=0`)}
function checkPassword(v){const a=Buffer.from(String(v||'')),b=Buffer.from(process.env.OWNER_PASSWORD||'');return !!b.length&&a.length===b.length&&crypto.timingSafeEqual(a,b)}
module.exports={requireOwner,loginCookie,logoutCookie,checkPassword,valid};

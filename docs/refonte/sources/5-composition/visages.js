/* Les photos des joueurs, comme dans l'appli : la tête découpée, avec le maillot du club. Visages dessinés, personne de réel.
   PHOTO(nom, initiales) : ni rond ni fond derrière le joueur, nulle part. Seul un joueur qui a fourni une image avec un fond la garde, dans un rond (FOND).
   Un joueur sans photo a une silhouette grise, la même pour tous. */
(function(){
const PEAU=[['#f2c9a8','#dfa984'],['#e3ae85','#c98d63'],['#c68a5e','#a86d44'],['#96603c','#7a4a2c'],['#6b432b','#52311e']],
 POIL=['#1d1613','#3b2619','#6b4426','#a9793f','#8d3f1f','#8b8783'];
/* peau, cheveux, coupe, barbe, 1 = gardien */
const QUI={Corentin:[0,2,'meche',0],Aurélien:[0,3,'court',1],Gaël:[0,4,'boucle',2],Hugo:[1,1,'meche',0],Margaux:[0,2,'queue',0],Élodie:[0,3,'queue',0],'Pierre-Emmanuel':[0,5,'court',2],Rayan:[2,0,'boucle',1],'Thomas Ra.':[1,2,'court',1],'Thomas Pe.':[0,1,'rase',2],Tiago:[1,0,'meche',1],Yanis:[2,0,'court',0,1],Karim:[2,0,'court',2],'Marie-Antoinette':[0,1,'queue',0],'Anne-Charlotte':[0,3,'queue',0],Emmanuelle:[2,0,'queue',0],'Karim Benali':[2,0,'court',2],Théo:[0,3,'boucle',0],Baptiste:[0,1,'court',0],Driss:[2,0,'rase',2],Franck:[3,0,'rase',1],Adam:[3,0,'boucle',0],Mehdi:[1,0,'court',1]},
 FOND=['Thomas Pe.','Théo'],
 SANS=['Samba','Nassim','Franck'];
const CHEVEUX={
 court:'<path d="M19.500 26c-1.500-11 4-17 12.500-17s14 6 12.500 17c-.8-5-2.200-8-4.500-9.500-5 1.500-11 1.500-16 0-2.300 1.500-3.700 4.500-4.500 9.500Z"/>',
 meche:'<path d="M19.300 27C17 14 23 7.500 33 8c8.500.4 13.500 7 11.700 19-.8-4-2-7-4-9-6 1-11-.5-14.500-3-1.500 4-5.500 6-6.900 12Z"/>',
 boucle:'<path d="M19 28c-3.500-3-3.500-7.500-1-10-.5-4 3-7.500 6.500-7.500C27 7 33 6.500 36 9c4-.5 8 2.500 8.500 6.500 3 3 3.500 9 .5 12.500-.5-4-1.500-7-3.500-9.500-2 .8-4 .3-5.500-1-2.500 1.500-5.500 1.500-8 0-1.500 1.300-3.500 1.800-5.500 1-2 2.500-3 5.500-3.500 9.500Z"/>',
 rase:'<path opacity=".55" d="M19.800 25C19 14.500 24 10 32 10s13 4.500 12.200 15c-1-4.500-2.500-7-4.700-8.500-5 1-10 1-15 0-2.200 1.500-3.700 4-4.700 8.500Z"/>',
 queue:'<path d="M19.200 30C16.500 15 22.500 8 32 8s15.500 7 12.800 22c-.6-5.500-2.300-9.500-4.800-12-5 .5-9-.8-12-3-2 5-6.500 7-8.800 15Z"/>'};
const n_=t=>[...t].reduce((h,c)=>(h*31+c.codePointAt(0))>>>0,7);
window.SILHOUETTE='<i class="av ph"><svg viewBox="4 6 56 58" aria-hidden="true"><g fill="#8a95a3"><path d="M25.500 36h13v13c-2 5-11 5-13 0Z"/><path d="M4 64c.5-10 5-14 21-17.500 2 3 12 3 14 0C55 50 59.500 54 60 64Z"/><ellipse cx="32" cy="26" rx="12.500" ry="15.500"/></g></svg></i>';
window.PHOTO=(nom,ini)=>{const p=nom.trim().split(' ')[0];if(SANS.includes(p))return SILHOUETTE;
 const h=n_(p),q=QUI[nom]||QUI[p]||[h%5,(h>>>3)%4,['court','meche','boucle','rase'][(h>>>5)%4],(h>>>7)%3],[pe,po,coupe,barbe,gb]=q,[c,o]=PEAU[pe],k=POIL[po],fo=FOND.includes(nom);
 return`<i class="av ph${fo?' fo':''}"><svg viewBox="${fo?'0 0 64 64':'4 6 56 58'}" aria-hidden="true">${fo?'<path fill="#8fb3cf" d="M0 0h64v38H0z"/><path fill="#5f8a4c" d="M0 38h64v26H0z"/>':''}${coupe==='queue'?`<path fill="${k}" d="M42 14c8 3 9 16 5 27-3 3-6 1-6-2 3-8 3-16 1-25Z"/>`:''}<path fill="${o}" d="M25.500 36h13v13c-2 5-11 5-13 0Z"/><path style="fill:${gb?'var(--g1,#e8b91f)':'var(--c1,#d71932)'}" d="M4 64c.5-10 5-14 21-17.500 2 5.500 12 5.500 14 0C55 50 59.500 54 60 64Z"/><path fill="none" stroke="#fff" stroke-width="2.400" d="M24.300 46.700c2 7.300 13.400 7.300 15.400 0"/><ellipse cx="19.500" cy="28.500" rx="2.400" ry="3.600" fill="${o}"/><ellipse cx="44.500" cy="28.500" rx="2.400" ry="3.600" fill="${o}"/><path fill="${c}" d="M20 24c0-9 5-13 12-13s12 4 12 13c0 10-5 18.500-12 18.500S20 34 20 24Z"/>${barbe?`<path fill="${k}" opacity="${barbe===2?.9:.32}" d="M20.200 27c.6 9.500 5.200 16.800 11.800 16.800S43.200 36.500 43.800 27c-1.300 4-2.600 5.800-4.800 6.200-2.500-1.400-4.500-1.700-7-1.700s-4.500.3-7 1.700c-2.200-.4-3.500-2.200-4.800-6.200Z"/>`:''}<path fill="none" stroke="${k}" stroke-width="1.700" stroke-linecap="round" d="M24.300 23.200q2.500-1.500 5 0M34.700 23.200q2.500-1.500 5 0"/><g fill="#1b1512"><circle cx="27" cy="26.400" r="1.500"/><circle cx="37" cy="26.400" r="1.500"/></g><path fill="none" stroke="${o}" stroke-width="1.600" stroke-linecap="round" d="M32.300 26.500l-1.300 4.700h2.200"/><path fill="none" stroke="${pe>2?'#3a1c14':'#9c4b3c'}" stroke-width="1.700" stroke-linecap="round" d="M28.300 35.600q3.700 2.600 7.400 0"/><g fill="${k}">${CHEVEUX[coupe]}</g></svg></i>`};
})();
window.PION=(n,i)=>PHOTO(n,i).replace('class="av','aria-hidden="true" class="pion');

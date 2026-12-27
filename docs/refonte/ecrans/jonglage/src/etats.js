/* Deux situations de l'accueil : un seul joueur a répondu, ou deux. Le reste de l'écran ne change pas. */
(function(){
const B={titre:'Prochain match',comp:'Championnat · J12',eq:['ES Valbrume','AS Montcornu'],txt:'10h00',ha:'Dimanche<br>10 janvier',hb:'',adr:'Stade des Tilleuls, 4 rue du Lavoir',zone:'pa',
 der:{d:'Dimanche 3 janvier',comp:'Championnat · J11',a:'ES Valbrume',s:'3 – 1',b:'FC Pont-Merlan',r:'gagne',ad:'Stade des Tilleuls, 4 rue du Lavoir'}};
/* les maillots du club, tels que l'admin les règle dans l'appli : corps, manches et col, motif ; puis ceux du gardien.
   Le premier est celui par défaut. L'admin en choisit un pour chaque match */
const M=(nom,j,g)=>({nom,j:PF.tenue(...j),g:PF.tenue(...g,0,1)}),NOIR='#1d2622';
PF.maillots=()=>PF.kits||(PF.kits=[M('Domicile',['#e01b36','#ffffff'],['#ffc21f',NOIR]),M('Extérieur',['#ffffff','#e01b36'],['#7b4bd6','#ffffff']),
 M('Rayures',['#1a4ac0','#ffffff',1],['#ffc21f',NOIR]),M('Bandes',['#0b6b3a','#ffffff',2],['#ff8a1f',NOIR]),M('Diagonale',['#1b1f2a','#ffd23c',3],['#1fb6e8',NOIR])]);
const E=(id,n)=>PF.reg(Object.assign({},B,{id,g:0,nom:id,scene:'cercle',o:{places:16,n},outils:[],dit:[]}));
E('seul',1);E('deux',2);
})();

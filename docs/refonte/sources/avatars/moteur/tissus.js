/* ---------- la tenue : motifs calculés sur le tissu au repos, donc nets et sans image */
export const tenue0 = `uniform vec3 uC1,uC2,uC3;uniform float uMotif;float bd(float d,float w){return smoothstep(-w,w,d);}`;
export const maillotFrag0 = `float uBasM(vec3 P){vec2 h=vec2(P.x,P.z-.095);float c=h.y/max(1e-4,length(h));return P.y-(.892-.016*c);}`;
export const maillotFrag = `{vec3 P=vRest;vec3 M=vec3(abs(P.x),P.yz);float px=max(length(dFdx(P)),length(dFdy(P)))*.7+1e-5;vec3 c=uC1;
 vec3 Q=vec3(M.x/.943,M.yz);float t=dot(Q-vec3(.185,1.335,.045),vec3(.3547,-.9238,-.1444));float enM=smoothstep(.45,.62,vBras)*step(.12,Q.x);float man=bd(dot(Q.xy-vec2(.176,1.36),vec2(.968,.250)),px);
 if(uMotif>.5&&uMotif<1.5){float s=abs(fract(P.x/.084+.5)-.5)*.084;c=mix(uC2,uC1,bd(.021-s,px));if(man>.5)c=uC1;}
 else if(uMotif>1.5&&uMotif<2.5){float s=abs(fract((P.y+.02)/.110+.5)-.5)*.110;c=mix(uC2,uC1,bd(.0275-s,px));if(man>.5){float u=abs(fract(t/.070+.5)-.5)*.070;c=mix(uC2,uC1,bd(.0175-u,px));}}
 else if(uMotif>2.5&&uMotif<3.5){c=mix(uC1,uC2,bd(P.x,px));}
 else if(uMotif>3.5&&uMotif<4.5){float s=dot(P.xy-vec2(0.,1.13),normalize(vec2(.62,.78)));c=mix(uC1,uC2,bd(.045-abs(s),px)*(1.-man));}
 else if(uMotif>4.5&&uMotif<5.5){c=mix(uC1,uC2,man);}
 else if(uMotif>5.5){float s=min(P.y-1.085,1.215-P.y);c=mix(uC1,uC2,bd(s,px)*(1.-man));}
 c=mix(c,uC3,bd(t-.1530,px)*enM);c*=1.-.16*(1.-smoothstep(.0004,.0016+px,abs(t-.1530)))*enM;
 /* écusson */if(P.z>0.){vec2 q=(P.xy-vec2(.088,1.268))/.0232;float hb=q.y>.15?1.-.05*(q.y-.15)*(q.y-.15):1.-pow(max(0.,.15-q.y)/1.36,2.1);float haut=1.02-.05*(1.-q.x*q.x);float d=min((hb-abs(q.x))*.84,min(haut-q.y,q.y+1.21))*.0232;c=mix(c,uC1*.78,bd(d+.0020,px)*.55);c=mix(c,uC3,bd(d,px));}
 /* coutures : bas et emmanchures */float o=abs(uBasM(P)-.0135);c*=1.-.10*(1.-smoothstep(.0005,.0018+px,o));c*=1.-.09*(1.-smoothstep(.0005,.0020+px,abs(dot(Q.xy-vec2(.176,1.36),vec2(.968,.250)))));
 diffuseColor.rgb=c;}`;
export const shortFrag = `{vec3 P=vRest;float px=max(length(dFdx(P)),length(dFdy(P)))*.7+1e-5;vec3 c=uC1;float o=abs(P.y-.632-.03*(abs(P.x)-.11));c*=1.-.09*(1.-smoothstep(.0005,.0018+px,o));
 if(uMotif>.5){float a=atan(abs(P.x)-.108,P.z-.090);float s=abs(a-1.62);c=mix(c,uC2,bd(.20-s,px*8.)*step(P.y,.90));}diffuseColor.rgb=c;}`;
export const chaussetteFrag = `{vec3 P=vRest;float y=P.y-.10*(P.z-.05);float px=max(length(dFdx(P)),length(dFdy(P)))*.7+1e-5;vec3 c=uC1;float a=min(y-.366,.394-y),b=min(y-.312,.340-y);c=mix(c,uC2,bd(max(a,b),px));
 float f=1.-smoothstep(.0003,.0010,px);float w=.5+.5*sin(atan(P.x-.165*sign(P.x),P.z-.05)*190.);c*=1.-.06*w*f;diffuseColor.rgb=c;}`;

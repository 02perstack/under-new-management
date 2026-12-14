from pathlib import Path
import numpy as np, wave, math, csv
from scipy.signal import butter,sosfilt
out=Path(__file__).resolve().parent
sr=22050
rng=np.random.default_rng(410)
def save(name,y,level):
 y-=y.mean()
 y*=min(.79/np.max(abs(y)),level/np.sqrt(np.mean(y*y)))
 with wave.open(str(out/(name+'.wav')),'wb') as w:
  w.setparams((1,2,sr,0,'NONE',''))
  w.writeframes(np.round(y*32767).astype('<i2').tobytes())
def render(name,notes,bpm,kind,level=.072):
 beat=60/bpm
 result=np.zeros(round(sr*sum(d for n,d in notes)*beat))
 cursor=0
 for i,(n,d) in enumerate(notes):
  t=np.arange(int(sr*(.52+beat*d*1.7)))/sr
  f=440*2**((n-69)/12)
  p=2*np.pi*f*t
  colour=[.36,.15,.22,.07,.32,.19][kind]
  env=(1-np.exp(-t/(.005 if kind!=3 else .022)))*np.exp(-t*(2.65 if kind in (0,2,4) else 2.15))
  env*=np.clip((beat*d*1.35+.31-t)/.24,0,1)
  tone=np.sin(p+colour*np.sin(2*p)*np.exp(-t*12))+.19*np.sin(2*p)*np.exp(-t*4)+colour*.54*np.sin(3*p)*np.exp(-t*7)
  if kind in (1,3,5): tone+=.12*np.sin(5*p)*np.exp(-t*8)+.12*np.sin(2.001*p)
  # Rounded electric keys and a muted pluck, all partials follow the score.
  if kind in (0,2,4):
   tone=np.sin(p+.75*np.sin(p*2)*np.exp(-19*t))+.12*np.sin(3*p)*np.exp(-9*t)
   env*=.6+.4*np.exp(-5*t)
  else:
   tone=np.tanh(1.5*tone)+.24*np.sin(p+.17*np.sin(t*24))
  tone+=.21*np.sin(p*.5)*np.exp(-4*t)
  a=tone*env*(.92+.08*math.cos(cursor*math.pi/2))
  ix=round(cursor*beat*sr)
  for delay,gain in [(0,1),(.026,.12),(.75*beat,.125),(1.5*beat,.055)]:
   result[(ix+int(delay*sr)+np.arange(len(t)))%len(result)]+=a*gain
  cursor+=d
 save(name,result,level*.67)
# J.S. Bach, WTC I, BWV 846, prelude. Simplified articulation, BGA XIV (1866).
bars=[[48,52,55,60,64],[48,50,57,62,65],[47,50,55,62,65],[48,52,55,60,64],
[48,52,57,64,69],[48,50,54,57,62],[47,50,55,62,67],[47,48,52,55,60],
[45,48,52,55,60],[38,45,50,54,60],[43,47,50,55,59],[43,46,52,55,61],
[41,45,50,57,62],[41,44,50,53,59],[40,43,48,55,60],[40,41,45,48,53],
[38,41,45,48,53],[31,38,43,47,53],[36,40,43,48,52]]
def bach(a,b):
 return [(m[i]+12,.25) for m in bars[a:b] for i in [0,1,2,3,4,2,3,4]*2]
# C. Petzold, Minuet in G, BWV Anh.114, 1725 Anna Magdalena notebook, opening strain, upper voice.
minuet=[[74,67,69,71,72],[74,67,67],[76,72,74,76,78],[79,67,67],[72,74,72,71,69],[71,72,71,69,67],[66,67,69,71,67],[71,69],[74,67,69,71,72],[74,67,67],[76,72,74,76,78],[79,67,67],[72,74,72,71,69],[71,72,71,69,67],[69,71,69,67,66],[67]]
mel=[(n,d) for m in minuet for n,d in zip(m,{5:[1,.5,.5,.5,.5],3:[1,1,1],2:[1,2],1:[3]}[len(m)])]
# Beethoven Symphony 9 finale, Schott 1826. Ode to Joy theme, single voice reduction.
ode=[[66,66,67,69],[69,67,66,64],[62,62,64,66],[66,64,64],[66,66,67,69],[69,67,66,64],[62,62,64,66],[64,62,62],[64,64,66,62],[64,66,67,66,62],[64,66,67,66,64],[62,64,57],[66,66,67,69],[69,67,66,64],[62,62,64,66],[64,62,62]]
joy=[(n,d) for i,m in enumerate(ode) for n,d in zip(m,[1,1,2] if i==11 else {3:[1.5,.5,2],4:[1]*4,5:[1,.5,.5,1,1]}[len(m)])]
render('arrival',bach(0,19),88,0)
render('floor_a',mel+[(n-12,d) for n,d in mel],111,1,.058)
render('floor_b',[(n-12,d) for n,d in bach(0,19)],82,2,.058)
render('floor_c',[(n-12,d) for n,d in mel]+mel,96,3,.058)
render('queue',bach(5,19),103,4,.061)
render('close',joy,112,5,.07)
# Non-musical foley, filtered paper fibres, sprung keys, hydraulic air and latch impacts.
def noise(t,lo,hi):
 return sosfilt(butter(2,[lo,hi],btype='bandpass',fs=sr,output='sos'),rng.normal(size=len(t)))
for name,sec in [('paper',.36),('key',.092),('drawer',.28),('latch',.17),('reject',.19),('stamp',.21),('ratchet',.22),('air',.2),('rattle',.23),('relay',.153),('coin',.24),('printer',.26)]:
 t=np.arange(int(sr*sec))/sr
 def hit(at,decay,lo,hi):
  return noise(t,lo,hi)*np.exp(-np.maximum(0,t-at)*decay)*(t>=at)
 if name=='paper':
  y=noise(t,850,7400)*(.32*np.exp(-((t-.13)/.064)**2)+.18*np.exp(-((t-.245)/.038)**2))
  y+=noise(t,180,850)*np.exp(-((t-.18)/.095)**2)+hit(.268,44,220,1340)
  for at in rng.uniform(.06,.26,24): y+=.22*hit(at,550,2700,7800)
 elif name=='drawer': y=.28*noise(t,140,1280)*np.sin(np.pi*t/sec)+hit(.18,40,80,570)+.35*hit(.198,130,750,2700)
 elif name in ['key','latch','reject','stamp']:
  at,lo,hi={'key':(.046,450,2020),'latch':(.087,260,1420),'reject':(.092,90,480),'stamp':(.07,65,390)}[name]
  y=hit(.004,65,lo,hi)+.62*hit(at,100,lo*2,hi*2)+.19*hit(.008,270,1700,4800)
 else:
  f={'ratchet':1850,'air':3900,'rattle':730,'relay':2310,'coin':4700,'printer':1250}[name]
  y=.12*noise(t,300,3900)*np.sin(np.pi*t/sec)
  for at in np.linspace(.006,sec*.78,{'ratchet':6,'printer':9,'air':2,'relay':2}.get(name,4)):
   y+=hit(at,32 if name=='air' else 115,f*.5,f*1.55)
 y*=np.minimum(1,np.minimum(t/.003,(sec-t)/.014))
 save(name,y,.046 if name!='paper' else .037)
for i,name in enumerate(['room','drive','travel']):
 t=np.arange(sr*5)/sr
 y=noise(t,55+75*i,380+i*470)+.08*noise(t,700,3100)
 y*=.82+.09*np.sin(2*np.pi*t*(.4+i))+.035*np.sin(t*2*np.pi*6)
 n=sr//4
 y[:n]=y[:n]*np.linspace(0,1,n)+y[-n:]*np.linspace(1,0,n)
 save(name,y[:-n],.019 if not i else .054)

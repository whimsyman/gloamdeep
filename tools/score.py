import soundfile as sf,numpy as np
np.random.seed(91)
R=22050
def score(title):
 global audio
 L=48
 audio=np.zeros((R*L,2))
 def note(t,key,dur,vol,kind):
  x=np.arange(int(R*dur))/R
  hz=440*2**((key-69)/12)
  a=2*np.pi*x*hz
  if kind=='string':
   wave=sum(np.sin(a*i+np.sin(3*x)*.2)*.7**i+np.sin(a*i*1.004)*.5**i for i in range(1,6))
   wave*=np.sin(np.pi*x/dur)**1.7
  if kind=='harp':
   wave=sum(np.sin(a*i)*np.exp(-(i**.7)*x*.9)/i for i in range(1,7))
   wave*=np.minimum(1,x*120)
  if kind=='bell':
   wave=sum(np.sin(a*i)*np.exp(-i**.8*x*.48)/i for i in [1,1.006,2.002,3.02,4.3,5.41,7.22])
   wave*=np.minimum(1,x*120)
  if kind=='drum':
   wave=np.sin(a+9*(1-np.exp(-x*20)))*np.exp(-x*6)*np.minimum(1,x*60)
  pos=(int(t*R)+np.arange(len(x)))%len(audio)
  p=np.random.uniform(.22,.78)
  audio[pos]+=np.outer(wave*vol*np.minimum(1,(dur-x)*3),[p,1-p])
 chords=[[38,45,53,57,64],[34,41,53,57,62],[36,43,52,55,62],[33,40,50,53,60],[38,45,50,57,65],[31,38,50,58,62],[34,41,53,57,64],[33,40,52,55,61]]
 for i,notes in enumerate(chords):
  if not title:notes=[notes[0],notes[1],notes[2]-12,notes[3],notes[4]]
  for j,k in enumerate(notes[:4]):note(i*6-1.4+j*.2,k,8.4,[.24,.115,.09,.06][j],'string')
  if title:
   for j,index in enumerate([0,1,2,4,3,2,1,2]):note(i*6+j*.75,notes[index]+12,4,.10-j*.004,'harp')
   for j,k in enumerate([[74,69,77],[76,74,69],[67,72,76],[74,69,65],[74,77,81],[79,77,74],[76,74,69],[73,69,64]][i]):
    note(i*6+j*1.5,k,3.8,.073,'string')
  if i%2==0:note(i*6,notes[2],7,.08,'bell')
  if not title or i>=4:
   note(i*6,33,2,.27,'drum')
   note(i*6+2.25,35,2,.11,'drum')
   note(i*6+3,33,2,.18,'drum')
  if not title:
   note(i*6+4,notes[4]+12,5,.04,'harp')
   note(i*6+2,notes[3],4,.03,'bell')
 dry=audio.copy()
 for i in range(1,32):
  audio+=np.roll(dry[:,::(-1 if i%2 else 1)],int(R*(.058*i+np.random.rand()*.04)),axis=0)*(.13*np.exp(-i*.11))
 with sf.SoundFile('assets/'+('caerholt' if title else 'depths')+'.ogg','w',R,2) as out:
  for chunk in np.array_split(np.tanh(audio*1.4),360): out.write(chunk)
score(True)
score(False)

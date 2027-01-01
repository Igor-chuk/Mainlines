#!/usr/bin/env python3
"""Original procedural NONMUSICAL rolling-stock sound assets; no source recordings.
Deterministic periodic spectra, physically suggested motor orders and resonances.
Designed to be controlled continuously by actual game state; not a measured train recording."""
from pathlib import Path
import numpy as np
from scipy import signal
import subprocess, hashlib, json, os, copy
R=32000
out=Path(__file__).resolve().parents[1]/'game/assets/sound8'
out.mkdir(parents=True,exist_ok=True)
seed=np.random.default_rng(116253)
manifest={}
def time(sec):return np.arange(int(sec*R))/R
def noise(t,lo,hi,power=0):
    freq=np.fft.rfftfreq(len(t),1/R)
    shaped=(1+(lo/np.maximum(freq,.001))**6)**-.5*(1+(freq/hi)**8)**-.5
    shaped*=np.maximum(freq,10)**power
    a=np.fft.irfft(np.fft.rfft(seed.normal(size=len(t)))*shaped,n=len(t))
    return a/(np.std(a)+1e-12)
def wave(t,hz,phase=0):return np.sin(2*np.pi*hz*t+phase)
def wobble(t,rate=.37,amount=.1):
    return 1+amount*(.6*wave(t,round(rate*t.size/R)/(t.size/R),.8)+.4*wave(t,round(rate*2.7*t.size/R)/(t.size/R),2))
def res(t,component,freq,q):
    f=np.fft.rfftfreq(len(t),1/R); response=1/np.sqrt(1+((f-freq)/(freq/q))**4)
    a=np.fft.irfft(np.fft.rfft(component)*response,n=len(t));return a/(np.std(a)+1e-12)
def emit(name,t,a,loop,target=.20):
    a=np.asarray(a)-np.mean(a); a=a/(np.sqrt(np.mean(a*a))+1e-12)*target
    # Soft peak shaping, ample mixer headroom. Transients deliberately finite.
    a=.88*np.tanh(a/.88)
    if not loop:
        n=min(int(.009*R),len(a)//4);attack=min(int(.0018*R),n) if name.startswith('joint') else n;a[:attack]*=np.linspace(0,1,attack);a[-n:]*=np.linspace(1,0,n)
    pcm=np.round(a*32767).astype('<i2').tobytes()
    f=out/(name+'.ogg')
    only=os.environ.get('SOUND8_ONLY','')
    if only and name not in only.split(","):
        manifest[name]=json.loads((out/'manifest.json').read_text())['assets'][name];return
    subprocess.run(['ffmpeg','-hide_banner','-loglevel','error','-y','-f','s16le','-ac','1','-ar',str(R),'-i','pipe:0','-c:a','libvorbis','-q:a','2','-map_metadata','-1','-fflags','+bitexact',str(f)],input=pcm,check=True)
    manifest[name]={'file':f.name,'sha256':hashlib.sha256(f.read_bytes()).hexdigest(),'bytes':f.stat().st_size,'duration':len(t)/R,'loop':loop,'rms_lin':round(float(np.sqrt(np.mean(a*a))),6),'peak_lin':round(float(np.max(np.abs(a))),6)}
def periodic(name,sec,fn,target=.18):
    t=time(sec);emit(name,t,fn(t),True,target)
# 16 cylinder four-stroke exhaust: eight combustion impulses per revolution.
# Base loop 60 Hz pulse order, 450 rpm nominal synthesis (pitch changes with load).
def diesel(t):
    # Strong low exhaust orders, unequal banks plus machinery rumble. Not a sine.
    p=2*np.pi*60*t+.07*wave(t,7.5)
    pulses=sum((1/k**.81)*np.sin(k*p+(.55*k*k)%6.28) for k in range(1,13))
    ratt=.18*wave(t,30,.8)+.12*wave(t,120,1.3)+.08*wave(t,15)
    return wobble(t,.23,.17)*(.69*pulses+.22*noise(t,32,280)+.14*res(t,noise(t,50,800),148,3.8)+ratt)+.12*noise(t,220,1700)
periodic('diesel_exhaust',8,diesel,.23)
periodic('diesel_block',7,lambda t:wobble(t,.52,.19)*(.43*noise(t,40,330)+.36*wave(t,30)+.21*wave(t,90)+.12*wave(t,180)+.25*noise(t,270,2400)),.18)
periodic('turbo',9,lambda t:wobble(t,.61,.25)*(.44*noise(t,220,4800)+.33*res(t,noise(t,800,4000),1340,4)+.17*wave(t,970)+.06*wave(t,1940)),.14)
# Asynchronous motor/inverter approximations, different spectra by installed model.
# The rotating orders follow speed; the switched electrical field is a distinct layer.
def emotor(t,f,weights):
    p=2*np.pi*f*t+.09*wave(t,5)
    a=sum(w*np.sin((i+1)*p+i*.73) for i,w in enumerate(weights))
    return wobble(t,.41,.13)*(.53*a+.24*noise(t,90,1200)+.13*res(t,noise(t,200,2300),f*5.0,5)+.10*noise(t,1200,4200))
periodic('es_motor',7,lambda t:emotor(t,108,[.19,.82,.16,.44,.10,.08,.04]),.19)
periodic('iv_motor',7,lambda t:emotor(t,92,[.35,.17,.82,.15,.25,.08,.09]),.19)
periodic('es_inverter',9,lambda t:wobble(t,.51,.17)*(.48*wave(t,774,.6)+.25*wave(t,1118)+.12*wave(t,1548)+.12*noise(t,480,4000)+.10*wave(t,773)*wave(t,18)),.13)
periodic('iv_inverter',9,lambda t:wobble(t,.39,.2)*(.51*wave(t,485)+.28*wave(t,970,.7)+.09*wave(t,1455)+.13*noise(t,320,5200)+.10*wave(t,485)*wave(t,24)),.14)
periodic('gear',8,lambda t:wobble(t,.55,.18)*(.39*res(t,noise(t,200,4000),466,5)+.29*res(t,noise(t,200,4000),901,6)+.32*noise(t,100,2500)+.13*wave(t,296)),.19)
# Broadband rolling/contact layers: stochastic roughness, vehicle resonances,
# and weak periodic wheel/body modulation; no clack every sleeper.
periodic('roll_low',11,lambda t:wobble(t,.72,.28)*(.55*noise(t,24,230)+.26*res(t,noise(t,35,800),87,3.4)+.19*noise(t,170,980)),.23)
periodic('roll_high',13,lambda t:wobble(t,.43,.20)*(.59*noise(t,240,4700,-.20)+.23*res(t,noise(t,360,3600),860,3)+.21*noise(t,70,480)),.20)
periodic('freight_rattle',10,lambda t:wobble(t,.57,.45)*(.41*noise(t,40,350)+.30*res(t,noise(t,130,2200),358,8)+.22*res(t,noise(t,300,3400),987,7)+.16*noise(t,1300,5000)),.20)
periodic('flange',7,lambda t:wobble(t,.84,.55)*(.46*res(t,noise(t,850,4600),1750,9)+.25*res(t,noise(t,1100,6000),3260,8)+.29*noise(t,500,6800)),.14)
periodic('brake_drag',9,lambda t:wobble(t,.64,.34)*(.53*noise(t,190,3600)+.31*res(t,noise(t,500,4200),1390,7)+.16*noise(t,40,320)),.16)
periodic('blower',11,lambda t:wobble(t,.36,.15)*(.60*noise(t,115,3300,-.22)+.20*res(t,noise(t,150,1800),285,4)+.17*wave(t,112)+.08*wave(t,224)),.17)
periodic('compressor',8,lambda t:wobble(t,.83,.3)*(.43*noise(t,60,1250)+.39*wave(t,54)+.22*wave(t,162,.7)+.15*wave(t,270,2)+.18*noise(t,1000,3000)),.18)
periodic('air_hiss',7,lambda t:wobble(t,.41,.24)*(.7*noise(t,700,7800,-.2)+.22*res(t,noise(t,350,4600),1900,2)+.08*noise(t,150,500)),.18)
periodic('door_slide',5,lambda t:wobble(t,1.2,.3)*(.45*noise(t,140,2100)+.39*res(t,noise(t,80,900),247,4)+.17*wave(t,144)+.11*wave(t,288)),.16)
periodic('wind',13,lambda t:wobble(t,.23,.48)*(.65*noise(t,25,650,-.12)+.28*noise(t,350,3500)+.07*noise(t,4500,8000)),.18)
periodic('rain_air',14,lambda t:wobble(t,.47,.22)*(.48*noise(t,330,9000,.1)+.27*noise(t,150,1800)+.25*res(t,noise(t,1700,8000),3500,2)),.17)
def drops(t):
    a=.36*noise(t,300,7600)
    for k in range(570):
        i=seed.integers(len(t));n=int(R*seed.uniform(.008,.045));z=np.arange(n)/R
        v=seed.uniform(.15,1)*np.exp(-z/seed.uniform(.006,.015))*(wave(z,seed.uniform(600,2800))+0.55*seed.normal(size=n))
        a[(np.arange(n)+i)%len(t)]+=v
    return a
periodic('rain_shell',12,drops,.19)
periodic('snow_wind',12,lambda t:wobble(t,.36,.48)*(.7*noise(t,35,330)+.30*noise(t,300,1800)),.13)
periodic('station_air',15,lambda t:wobble(t,.29,.26)*(.55*noise(t,40,350)+.25*noise(t,350,1400)+.14*res(t,noise(t,500,2500),730,5)),.13)
# Nonverbal, indistinct crowd texture (not a fabricated announcement/voice).
def crowd(t):
    # Preserve the precise old RNG position for every following cue;
    # revision of one asset cannot silently replace the rest of the bank.
    prior=copy.deepcopy(seed.bit_generator.state)
    _=noise(t,130,2000)
    for i in range(11):
        _=seed.integers(93,220);_=seed.uniform(0,6.28);_=seed.uniform(.4,2.1)
    after=copy.deepcopy(seed.bit_generator.state)
    seed.bit_generator.state=prior
    a=.20*noise(t,130,2200)
    for i in range(155):
        # Aperiodic murmur, no intelligible words; individual short
        # formant-like resonances and breath/noise bursts.
        ix=seed.integers(len(t));sec=seed.uniform(.14,.52)
        n=int(R*sec);z=np.arange(n)/R
        f0=seed.uniform(95,235);shape=np.sin(np.pi*z/sec)**1.25
        phase=2*np.pi*(f0*z+seed.uniform(-40,40)*z*z)
        glottal=sum(np.sin(k*phase+seed.uniform(0,6.28))/(k**1.25) for k in range(1,17))
        f=np.fft.rfftfreq(n,1/R)
        form=.2*np.exp(-.5*((f-seed.uniform(280,760))/160)**2)+.32*np.exp(-.5*((f-seed.uniform(850,1900))/400)**2)+.12*np.exp(-.5*((f-seed.uniform(1950,2800))/500)**2)
        voice=np.fft.irfft(np.fft.rfft(glottal)*form,n=n)
        v=shape*(voice/(np.std(voice)+1e-8)*.16+noise(z,750,4500)*.05)
        a[(np.arange(n)+ix)%len(t)]+=v*seed.uniform(.3,1)
    seed.bit_generator.state=after
    return a
periodic('crowd',12,crowd,.12)
def transient(name,sec,fn,target=.17):
    t=time(sec);emit(name,t,fn(t),False,target)
def hit(t,f,decay):
    return np.exp(-t/decay)*(.48*wave(t,f,.3)+.27*wave(t,f*2.29)+.15*wave(t,f*3.8)+.32*noise(t,210,4700))
def rail_contact(t,i):
    # Preserve the old recipe's random sequence for the next non-joint
    # effects; this is a targeted replacement of THREE files only.
    prior=copy.deepcopy(seed.bit_generator.state)
    q=time(.25);_=hit(q,102+i*14,.040);_=hit(q,170+i*9,.033)
    after=copy.deepcopy(seed.bit_generator.state)
    seed.bit_generator.state=prior
    # Single wheel/rail contact: short broadband steel impact, several
    # inharmonic quickly damped structural modes, a small body thud.
    # No baked double wooden knock. The game places each axle crossing.
    b=.57*np.exp(-t/.0085)*noise(t,650,7800,-.08)
    modes=[(730+i*23,.021,.34),(1210-i*31,.017,.26),(1830+i*41,.014,.19),(2870+i*67,.010,.12)]
    modal=sum(g*np.exp(-t/tau)*wave(t,f,.23+i*.51) for f,tau,g in modes)
    thud=.16*np.exp(-t/.024)*noise(t,65,410)+.09*np.exp(-t/.023)*wave(t,116+i*13)
    a=b+modal+thud
    seed.bit_generator.state=after
    return a
for i in range(3):
    transient('joint'+str(i),.16,lambda t,i=i:rail_contact(t,i),.105)
    transient('step_hard'+str(i),.32,lambda t,i=i:np.exp(-t/.053)*(.45*noise(t,80,750)+.28*noise(t,500,3400)+.17*wave(t,105+i*14))+.27*np.exp(-((t-.12)/.05)**2)*noise(t,160,2400),.14)
    transient('step_car'+str(i),.30,lambda t,i=i:np.exp(-t/.056)*(.59*noise(t,55,500)+.16*wave(t,78+i*6)+.15*noise(t,500,1750))+.18*np.exp(-((t-.11)/.045)**2)*noise(t,150,2300),.13)
    transient('step_snow'+str(i),.34,lambda t:np.exp(-((t-.08)/.07)**2)*(.65*noise(t,450,4200)+.35*noise(t,100,650)),.12)
transient('plug_latch',.36,lambda t:hit(t,133,.035)+.65*np.roll(hit(t,206,.029),int(.095*R))*(t>=.095),.18)
transient('coupler',.52,lambda t:hit(t,73,.09)+.5*np.roll(hit(t,148,.06),int(.105*R))*(t>=.105),.18)
transient('lever',.14,lambda t:hit(t,245,.018)+.28*hit(t,657,.012),.12)
transient('contact',.27,lambda t:hit(t,268,.027)+.55*np.exp(-t/.038)*noise(t,750,6500),.13)
# Short functional warning pulses, no copied tone sequence or music.
def alert(t,f,starts,width):
    a=np.zeros_like(t)
    for b in starts:
        z=t-b;env=np.where((z>=0)&(z<width),np.minimum(np.maximum(z,0)/.018,1)*np.clip((width-z)/.035,0,1),0)
        a+=env*(wave(z,f)+.12*wave(z,2*f))
    return a
transient('door_warning_es',.62,lambda t:alert(t,880,[.025,.30],.18),.13)
transient('door_warning_iv',.68,lambda t:alert(t,1010,[.01,.22,.43],.13),.125)
transient('cab_alarm',.95,lambda t:alert(t,631,[.04,.39,.74],.17),.16)
transient('pa_notice',.66,lambda t:alert(t,740,[.025,.35],.16),.10)
# Original pneumatic horn voices, intentionally nonmelodic, low tonal clusters.
def horn(t,fs):
    env=np.clip(t/.10,0,1)*np.clip((t[-1]-t)/.15,0,1)
    return env*(sum((1+.03*wave(t,5.5))*wave(t,f,phase=.7*k) + .21*wave(t,f*2) + .08*wave(t,f*3) for k,f in enumerate(fs))+.18*noise(t,120,4000))
transient('horn_es',1.45,lambda t:horn(t,[386,485]),.24)
transient('horn_iv',1.45,lambda t:horn(t,[310,415]),.24)
transient('horn_diesel',1.80,lambda t:horn(t,[178,265]),.27)
# Original historical 2TE116 1A-5D49, 16-cylinder four-stroke.
# Lower order emphasis and less high-frequency turbo than our modern 18-9DG approximation.
def te116(t):
    p=2*np.pi*52*t+.052*wave(t,6.5)
    pulses=sum((1/k**1.05)*np.sin(k*p+(.69*k*k)%6.28) for k in range(1,11))
    return wobble(t,.29,.12)*(.76*pulses+.22*noise(t,29,235)+.12*res(t,noise(t,55,650),104,4.2)+.18*wave(t,26,.7))+.07*noise(t,190,1150)
periodic('te116_exhaust',8,te116,.23)
periodic('te116_block',8,lambda t:wobble(t,.38,.16)*(.50*noise(t,32,280)+.30*wave(t,26)+.22*wave(t,78)+.14*wave(t,156)+.18*noise(t,220,1500)),.18)
periodic('te116_turbo',9,lambda t:wobble(t,.45,.16)*(.54*noise(t,170,3800)+.28*res(t,noise(t,450,3500),1100,4)+.12*wave(t,730)+.04*wave(t,1460)),.13)
transient('horn_te116',1.72,lambda t:horn(t,[155,233]),.26)
# Distinct synthetic high-speed B2 inverter/motor order approximation.
periodic('sapsan_motor',9,lambda t:wobble(t,.23,.09)*(.48*wave(t,87)+.28*wave(t,174,.6)+.19*wave(t,261)+.10*wave(t,435)+.25*noise(t,100,1700)),.18)
periodic('sapsan_inverter',8,lambda t:wobble(t,.31,.10)*(.50*wave(t,630)+.24*wave(t,840)+.13*wave(t,1260)+.20*res(t,noise(t,450,3000),920,5)),.13)
transient('horn_sapsan',1.45,lambda t:horn(t,[355,454]),.25)
# Prospective EVS360: deliberately distinct original synthesized sound; no
# operated train recording/production sound exists in this release.
periodic('kestrel_motor',9,lambda t:wobble(t,.23,.065)*(.50*wave(t,103)+.27*wave(t,206,1.1)+.14*wave(t,309)+.075*wave(t,515)+.24*noise(t,100,2100)),.16)
periodic('kestrel_inverter',8,lambda t:wobble(t,.38,.07)*(.37*wave(t,912)+.21*wave(t,1368)+.11*wave(t,1824)+.27*res(t,noise(t,650,3500),1130,5)),.12)
transient('horn_kestrel',1.45,lambda t:horn(t,[417,542]),.24)
# Original non-musical approximation of three installed national EMUs;
# each has a different traction motor/inverter spectral family. No rail
# recording, reconstruction of a tune, or authentic control-alarm sample.
periodic('en76_motor',7,lambda t:emotor(t,126,[.31,.72,.24,.31,.11,.08]),.18)
periodic('en76_inverter',9,lambda t:wobble(t,.57,.13)*(.47*wave(t,620)+.27*wave(t,930)+.12*wave(t,1240)+.16*res(t,noise(t,350,4600),1220,4)),.135)
transient('horn_en76',1.45,lambda t:horn(t,[375,498]),.23)
periodic('epm_motor',8,lambda t:emotor(t,86,[.52,.38,.72,.18,.09,.07]),.18)
periodic('epm_inverter',9,lambda t:wobble(t,.38,.11)*(.41*wave(t,702)+.22*wave(t,1053)+.20*wave(t,1404)+.17*res(t,noise(t,400,4100),980,4)),.13)
transient('horn_epm',1.45,lambda t:horn(t,[327,438]),.24)
periodic('tarpan_motor',8,lambda t:emotor(t,101,[.32,.81,.21,.27,.11,.06]),.18)
periodic('tarpan_inverter',9,lambda t:wobble(t,.46,.12)*(.47*wave(t,538)+.21*wave(t,1076)+.13*wave(t,1614)+.19*res(t,noise(t,360,4300),910,5)),.13)
transient('horn_tarpan',1.52,lambda t:horn(t,[296,402]),.24)
(out/'manifest.json').write_text(json.dumps({'sample_rate':R,'origin':'Original procedural nonmusical audio, no source recording or music','assets':manifest},indent=2)+'\n')
print(f"{len(manifest)} original clips; {sum(m['bytes'] for m in manifest.values()):,} bytes")

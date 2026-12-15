import os, subprocess, numpy as np, sys
sys.path.insert(0, "/home/user/coop-game/tools/audio")
SRC = "/tmp/sfxwork/src/meta/corpora/oculus-audio-pack/ogg/"
OUT = "/home/user/coop-game/game/assets/audio/"
SR = 44100
rng = np.random.default_rng(7)

def load(n):
    r = subprocess.run(["ffmpeg","-v","error","-i",SRC+n+".ogg","-f","f32le","-ac","1","-ar",str(SR),"-"],capture_output=True,check=True)
    return np.frombuffer(r.stdout, dtype="<f4").astype(np.float64)

def speed(x, f):  # pitch+speed by factor f
    idx = np.arange(0, len(x)-1, f)
    return np.interp(idx, np.arange(len(x)), x)

def ramp(x, f0, f1):
    n = len(x); pos=[0.0]
    while pos[-1] < n-1:
        frac = min(pos[-1]/ (n-1),1)
        pos.append(pos[-1] + f0 + (f1-f0)*frac)
    pos = np.array(pos[:-1])
    return np.interp(pos, np.arange(n), x)

def band(x, lo, hi):
    X=np.fft.rfft(x); f=np.fft.rfftfreq(len(x),1/SR); g=np.ones_like(f)
    if lo>0: g*=1/(1+(lo/np.maximum(f,1e-3))**4)
    if hi: g*=1/(1+(f/hi)**4)
    return np.fft.irfft(X*g,len(x))

def mix(*layers):  # (x, offset_s, gain)
    n = max(int(o*SR)+len(x) for x,o,g in layers)
    out=np.zeros(n)
    for x,o,g in layers:
        i=int(o*SR); out[i:i+len(x)]+=x*g
    return out

def trim(x, start=0, dur=None, thr=0.01, fade=0.03):
    x = x[int(start*SR):]
    nz = np.where(np.abs(x) > thr*np.max(np.abs(x)))[0]
    if len(nz): x = x[max(nz[0]-int(0.004*SR),0):]
    if dur: x = x[:int(dur*SR)]
    f=int(fade*SR); x=x.copy(); x[-f:]*=np.linspace(1,0,f)
    return x

def loopify(x, xf):
    C=int(xf*SR); L=len(x)-C; t=np.linspace(0,np.pi/2,C)
    y=x[:L].copy(); y[:C]=x[:C]*np.sin(t)+x[L:]*np.cos(t); return y

def write(rel, x, peak=-1.0):
    x = x - x.mean()
    x = x*(10**(peak/20)/np.max(np.abs(x)))
    p=OUT+rel; os.makedirs(os.path.dirname(p),exist_ok=True)
    pcm=(np.clip(x,-1,1)*32767).astype("<i2").tobytes()
    subprocess.run(["ffmpeg","-y","-v","error","-f","s16le","-ar",str(SR),"-ac","1","-i","-","-c:a","libvorbis","-q:a","5","-ar",str(SR),p],input=pcm,check=True)
    print(rel, round(len(x)/SR,2))

def static(dur, lo=500, hi=4000, decay=None):
    n=int(dur*SR); s=band(rng.standard_normal(n),lo,hi); s/=np.std(s)
    t=np.arange(n)/SR
    return s*(np.exp(-t*decay) if decay else 1)

W=lambda n: trim(load(n),fade=0.01)
# interact
write("interact/door_open.ogg", trim(band(speed(load("DOORWood_FrontDoorOpen_OS_01"),0.75),0,5000)))
write("interact/door_close.ogg", trim(band(speed(load("DOORWood_FrontDoorClose_OS_01"),0.75),0,5000)))
write("interact/lever_pull.ogg", trim(load("MECHLvr_LeverPull_OS_03")))
write("interact/laser_zap.ogg", trim(load("LASRGun_LaserShootUI_OS_01"),dur=0.9))
hatch=speed(load("DOORMetl_HatchOpen_OS_01"),0.7)
hyd=trim(load("MACHInd_Hydraulic_OS_01"),dur=2.2,fade=0.4)
write("interact/vault_open.ogg", trim(mix((hatch,0,1.0),(band(hyd,1500,None)*0+hyd,0.25,0.5)),dur=3.0,fade=0.3))
coin=trim(load("OBJCoin_CoinDrop_OS_01")); pw=trim(load("UIMisc_Powerup_OS_02"),dur=1.4,fade=0.3)
write("interact/prize_grab.ogg", mix((pw,0,0.8),(coin,0.05,0.7)))
write("interact/canister_pickup.ogg", trim(speed(load("UIClick_MagicalConfirm_OS_01"),1.12),fade=0.15))
write("interact/revive.ogg", trim(load("UIMisc_BelltreeUp_OS_01"),dur=1.8,fade=0.5))
punch=speed(load("FGHTImpt_PunchHarder_OS_02"),0.8); boing=trim(load("TOONBoing_BounceCartoony_OS_04"),fade=0.1)
write("interact/knockout.ogg", trim(mix((punch,0,1.0),(boing,0.08,0.6)),fade=0.1))
write("interact/car_start.ogg", trim(load("VEHCar_CarStartRunStop_OS_01"),dur=3.5,fade=0.3))
car=load("VEHCar_CarEngineSlow_LOOP_01"); write("interact/car_loop.ogg", loopify(car[:int(3.6*SR)],0.6),-3)
sv=load("MOTRSrvo_Servo_OS_01"); sv=speed(sv[int(1.0*SR):int(3.8*SR)],1.25); write("interact/zipline_loop.ogg", loopify(sv,0.5),-3)
# collapse rumble
rb=mix((load("METLImpt_MetalObjDrop_OS_04"),0.25,0.8),(load("METLImpt_BucketDrop_OS_01"),0.9,0.7),(load("CERMImpt_CeramicSmallImpact_OS_01"),1.4,0.6),(load("PLASImpt_PlasticObjOnMetalDrop_OS_01"),1.9,0.5),(speed(load("WOODImpt_LargeWoodDrop_OS_01"),0.6),0,1.2))
n=len(rb); env=np.concatenate([np.linspace(0,1,int(0.1*SR)),np.exp(-np.arange(n-int(0.1*SR))/SR*1.1)])
rum=band(rng.standard_normal(n),30,350); rum=rum/np.std(rum)*env*0.5
rb=band(rb,0,6000)+rum*np.std(rb)*3
write("interact/collapse_rumble.ogg", trim(rb,dur=3.5,fade=0.8))
write("interact/ping.ogg", trim(load("UIAlert_Notification_OS_05")))
write("interact/countdown_tick.ogg", trim(load("CLOCKTick_ClockCreepy_OS_01"),dur=0.12,fade=0.04))
write("interact/thud.ogg", trim(load("WOODImpt_LargeWoodDrop_OS_01")))
# movement
write("movement/jump.ogg", trim(mix((load("CLOTHMvmt_MovementWithGear_OS_02"),0,0.8),(load("WHSH_WhooshSmall_OS_02"),0.02,0.6)),dur=0.5,fade=0.1))
write("movement/slide.ogg", trim(mix((load("SWSH_Swoosh_OS_03"),0,0.8),(load("CLOTHMvmt_ClothingMovement_OS_03"),0.05,0.5)),dur=0.6,fade=0.2))
write("movement/mantle.ogg", trim(mix((load("CLOTHMvmt_ClothingMovement_OS_04"),0,0.7),(trim(load("VOXEfrt_Female01Effort_OS_01"),dur=0.55,fade=0.1),0.22,0.9)),dur=1.0,fade=0.2))
write("powers/power_denied.ogg", trim(speed(load("UIAlert_ScifiHightechError_OS_01"),0.8),fade=0.05))
# fusion
bd=mix((speed(load("SWSH_Swoosh_OS_01"),0.45),0,1.0),(speed(load("METLImpt_MetalHitSurface_OS_05"),0.5),0.7,1.0),(speed(load("WOODImpt_LargeWoodDrop_OS_01"),0.5),0.75,0.8))
write("fusion/fusion_big_door.ogg", trim(band(bd,0,4500),fade=0.3))
sv2=load("MOTRSrvo_Servo_OS_02"); up=ramp(sv2[int(1.0*SR):int(4.0*SR)],0.7,1.5)
wh=speed(load("WHSH_WhooshMedium_OS_02"),0.35)
e=mix((up,0,1.0),(wh,0.1,0.6)); write("fusion/fusion_elevator.ogg", trim(e,fade=0.3))
r=ramp(load("SWSH_Swoosh_OS_05"),0.9,2.4); r2=ramp(load("WHSH_WhooshMedium_OS_03"),0.5,1.4)
write("fusion/fusion_pocket_rocket.ogg", trim(mix((r,0,1.0),(r2,0,0.7)),fade=0.05))
# guards
def tele(x): 
    y=band(x,400,3400); return np.tanh(y/np.std(y)*2.0)
v1=tele(trim(load("VOXMale_Male02Hurt_OS_02"),fade=0.02)); v2=tele(trim(load("VOXEfrt_Male02Effort_OS_01"),fade=0.02))
st=static(1.6,600,4500)*0.25
sq=np.zeros(len(st)); 
gs=mix((static(0.08,500,5000),0,0.6),(v1,0.12,0.7),(v2,0.7,0.6),(v1[::1]*0.8,1.05,0.5),(static(0.12,500,5000,decay=18),1.45,0.4))
gs[:len(st)]+=st[:len(gs)]*np.concatenate([np.ones(int(1.4*SR)),np.zeros(max(len(gs)-int(1.4*SR),0))])[:len(gs)]
write("guards/guard_search.ogg", trim(gs,dur=1.6,fade=0.1))
clk=trim(load("MECHSwtch_SwitchSmallOff_OS_01"),fade=0.01)
ga=mix((band(clk,300,5000),0,1.0),(static(0.45,800,5000,decay=7)*0.15,0.06,1.0))
write("guards/guard_all_clear.ogg", trim(ga,fade=0.1))

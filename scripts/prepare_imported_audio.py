#!/usr/bin/env python3
"""Prepare the user's nine verified Pixabay tracks from local downloaded originals.

No network requests. The original files and verified download URLs are retained in
resources/audio-reference/. Requires macOS afconvert; all PCM editing uses stdlib.
"""
from array import array
import hashlib
import json
import math
from pathlib import Path
import subprocess
import sys
import wave

ROOT = Path(__file__).resolve().parents[1]
REFERENCE = ROOT / 'resources/audio-reference'
OUTPUT = ROOT / 'KanshanApp/Resources/Sounds'
DECODED = ROOT / 'tmp/audio-decoded'
RATE = 44100
# name, title, artist, uploader, user-supplied page, actual URL observed from Download.
TRACKS = [
 ('ambient','Cozy - Cozy Coffee Music','andriih','andriih','https://pixabay.com/music/lofi-cozy-cozy-coffee-music-576318/','https://cdn.pixabay.com/download/audio/2026/07/29/audio_0316a39459.mp3?filename=andriih-cozy-cozy-coffee-music-576318.mp3'),
 ('letter','New Notification 018','Universfield','Universfield','https://pixabay.com/sound-effects/film-special-effects-new-notification-018-363746/','https://cdn.pixabay.com/download/audio/2025/06/22/audio_0c4a98c8b5.mp3?filename=universfield-new-notification-018-363746.mp3'),
 ('departure','Opening Door','SoundReality','SoundReality','https://pixabay.com/sound-effects/household-opening-door-411632/','https://cdn.pixabay.com/download/audio/2025/09/28/audio_a08fbaf339.mp3?filename=soundreality-opening-door-411632.mp3'),
 ('paper','Rustling Paper','HarpyHarpHarp (Freesound)','freesound_community','https://pixabay.com/sound-effects/film-special-effects-rustling-paper-46380/','https://cdn.pixabay.com/download/audio/2022/03/10/audio_7b0be95681.mp3?filename=freesound_community-rustling-paper-46380.mp3'),
 ('stranger','Wind Chime (G-003) +','GnoteSoundz (Freesound)','freesound_community','https://pixabay.com/sound-effects/film-special-effects-wind-chime-g-003-89307/','https://cdn.pixabay.com/download/audio/2022/03/15/audio_8fc013d10b.mp3?filename=freesound_community-wind-chime-g-003-89307.mp3'),
 ('sparkle','Shine 11','BenKirb','BenKirb','https://pixabay.com/sound-effects/film-special-effects-shine-11-268907/','https://cdn.pixabay.com/download/audio/2024/11/26/audio_2133d71af7.mp3?filename=benkirb-shine-11-268907.mp3'),
 ('reply','Bubble Pop','Universfield','Universfield','https://pixabay.com/sound-effects/film-special-effects-bubble-pop-293342/','https://cdn.pixabay.com/download/audio/2025/01/27/audio_68e78552c6.mp3?filename=universfield-bubble-pop-293342.mp3'),
 ('send','Jug Pop 3','floraphonic','floraphonic','https://pixabay.com/sound-effects/film-special-effects-jug-pop-3-186888/','https://cdn.pixabay.com/download/audio/2024/01/18/audio_02b41c2cce.mp3?filename=floraphonic-jug-pop-3-186888.mp3'),
 ('checkin','Drop Coin','freesound_gamestudio','freesound_gamestudio','https://pixabay.com/sound-effects/film-special-effects-drop-coin-384921/','https://cdn.pixabay.com/download/audio/2025/08/05/audio_92c853a122.mp3?filename=freesound_gamestudio-drop-coin-384921.mp3'),
]

def sha(path): return hashlib.sha256(path.read_bytes()).hexdigest()
def pcm_read(path):
 with wave.open(str(path)) as w:
  assert w.getsampwidth() == 2 and w.getnchannels() == 1 and w.getframerate() == RATE
  samples = array('h',w.readframes(w.getnframes()))
  if sys.byteorder != 'little': samples.byteswap()
  return samples

def trim(samples,name):
 # Only remove leading/trailing near-silence (retain 25 ms around the signal).
 threshold = int(32768 * 10**(-48/20))
 first=next((i for i,v in enumerate(samples) if abs(v)>threshold),0)
 last=next((i for i,v in enumerate(reversed(samples)) if abs(v)>threshold),0)
 samples=samples[max(0,first-int(.025*RATE)):min(len(samples),len(samples)-last+int(.08*RATE))]
 # A single rustle or sparkling gesture should not occupy the room for 6 sec.
 cap={'paper':1.6,'sparkle':2.5}.get(name)
 if name=='paper' and len(samples)>round(cap*RATE):
  # Select one clearly audible rustle instead of the quiet lead-in to the take.
  peak_index=max(range(len(samples)),key=lambda i:abs(samples[i]))
  start=min(max(0,peak_index-round(.45*RATE)),len(samples)-round(cap*RATE))
  samples=samples[start:start+round(cap*RATE)]
 elif cap: samples=samples[:round(cap*RATE)]
 return samples

def pcm_write(path,samples,target_db):
 peak=max(abs(v) for v in samples)
 # Attenuate louder recordings; never boost quiet source recordings.
 gain=min(1,32767*10**(target_db/20)/max(peak,1))
 fade=min(int(.025*RATE),len(samples)//2)
 processed=[]
 for i,v in enumerate(samples):
  edge=min(1,i/max(fade,1),(len(samples)-1-i)/max(fade,1))
  processed.append(round(v*gain*max(0,edge)))
 a=array('h',processed)
 if sys.byteorder != 'little': a.byteswap()
 with wave.open(str(path),'wb') as w:
  w.setnchannels(1);w.setsampwidth(2);w.setframerate(RATE);w.writeframes(a.tobytes())
 actual_peak=max(abs(v) for v in processed)/32768
 rms=math.sqrt(sum(v*v for v in processed)/len(processed))/32768
 return dict(duration_seconds=round(len(processed)/RATE,4),peak_dbfs=round(20*math.log10(max(actual_peak,1e-12)),2),rms_dbfs=round(20*math.log10(max(rms,1e-12)),2),sample_rate=RATE,channels=1)

def main():
 OUTPUT.mkdir(parents=True,exist_ok=True);DECODED.mkdir(parents=True,exist_ok=True)
 records={}
 for name,title,artist,uploader,page,download in TRACKS:
  original=REFERENCE/'originals'/f'{name}.mp3'
  if not original.exists(): raise FileNotFoundError(original)
  decoded=DECODED/f'{name}.wav'
  if decoded.exists(): decoded.unlink()
  subprocess.run(['afconvert','-f','WAVE','-d',f'LEI16@{RATE}','-c','1',str(original),str(decoded)],check=True)
  samples=pcm_read(decoded)
  original_seconds=round(len(samples)/RATE,4)
  if name!='ambient': samples=trim(samples,name)
  prepared=OUTPUT/f'{name}.wav'
  metrics=pcm_write(prepared,samples,-9 if name not in ['paper','departure','ambient'] else (-12 if name!='ambient' else -5))
  if name=='ambient':
   final=OUTPUT/'ambient.m4a'
   if final.exists():final.unlink()
   subprocess.run(['afconvert','-f','m4af','-d','aac','-b','128000',str(prepared),str(final)],check=True)
   prepared.unlink()
  else:final=prepared
  records[name]={'status':'downloaded_and_prepared','title':title,'artist':artist,'uploader':uploader,'source_url':page,'download_url_observed_in_browser':download,'license':'Pixabay Content License','license_url':'https://pixabay.com/service/license-summary/','original_file':str(original.relative_to(ROOT)),'original_sha256':sha(original),'original_duration_seconds':original_seconds,'file':final.name,'sha256':sha(final),'encoding':'MPEG-4 AAC, 128 kbps, mono' if name=='ambient' else 'WAVE PCM Int16 little-endian, mono',**metrics}
  if name=='ambient':records[name]['content_id_registered']=True
  if name=='stranger':records[name]['integration']='Reserved only: real stranger-to-user messaging is not implemented.'
 # iOS local notifications accept CAF PCM; keep it short and in app bundle.
 notification=OUTPUT/'arrival-notification.caf'
 if notification.exists():notification.unlink()
 subprocess.run(['afconvert','-f','caff','-d',f'LEI16@{RATE}','-c','1',str(OUTPUT/'letter.wav'),str(notification)],check=True)
 records['letter']['notification_variant']={'file':notification.name,'sha256':sha(notification),'encoding':'CAF PCM Int16 mono 44100Hz','duration_seconds':records['letter']['duration_seconds']}
 data={'version':2,'prepared_date':'2026-11-18','source_document':'app具体内容设置.docx','download_method':'Actual CDN links observed by clicking the supplied Pixabay pages in Chrome; HTTP transfer used after client-side download-navigation blocking. No guessed source URLs.','processing':'Mono 44100Hz; attenuated loud tracks; 25ms edge fades; paper capped 1.6sec, sparkle capped 2.5sec; originals unchanged.','sounds':records}
 (REFERENCE/'manifest.json').write_text(json.dumps(data,ensure_ascii=False,indent=2)+'\n')
 (OUTPUT/'imported-audio-manifest.json').write_text(json.dumps(data,ensure_ascii=False,indent=2)+'\n')
 existing=json.loads((OUTPUT/'sound-manifest.json').read_text()) if (OUTPUT/'sound-manifest.json').exists() else {}
 existing['version']=2;existing['source']='User-selected Pixabay imports plus original generated pet/feed cues.';existing['encoding']='Per-record; imported PCM 44100Hz or AAC; generated pet/feed PCM 22050Hz.';existing['ambient_loop_seconds']=records['ambient']['duration_seconds'];existing.setdefault('sounds',{}).update(records)
 (OUTPUT/'sound-manifest.json').write_text(json.dumps(existing,ensure_ascii=False,indent=2)+'\n')
 for name,item in records.items():print(name,item['file'],item['duration_seconds'],item['peak_dbfs'])
if __name__=='__main__':main()

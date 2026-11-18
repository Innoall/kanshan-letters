#!/usr/bin/env python3
"""Extract exact Figma icon outlines and the original cropped avatar.

The icon paths are copied from the supplied final-page PDF, not redrawn.
Requires bundled pdfplumber/reportlab/Pillow plus macOS Swift/CoreGraphics.
Only creates ui_* assets; the existing 60-asset build is left untouched.
"""
from pathlib import Path
import json,subprocess,tempfile,hashlib
import pdfplumber
from reportlab.pdfgen import canvas
from reportlab.lib.colors import Color
ROOT=Path(__file__).resolve().parents[1]
SOURCE=ROOT/'resources/figma-reference/screens/最终版-页面参考.pdf'
ART=ROOT/'KanshanApp/Resources/Art'
CAT=ROOT/'KanshanApp/Resources/Assets.xcassets'
PREVIEW=ROOT/'tmp/ui-reference/extracted'
# PDF page numbers are one-based. Rectangles use x0, top, x1, bottom in PDF pt.
# All seven home icons are directly taken from final home frame, page 8.
SPECS={
 'home':(8,(216,62,240,86),None),
 'shop':(8,(276,62,300,86),None),
 'calendar':(8,(336,62,360,86),None),
 'chat':(8,(32,740,56,764),None),
 'mail':(8,(336,668,360,692),'warm-gray'),
 'travel':(8,(336,732,360,756),'warm-gray'),
 'snowflake':(8,(26,64,42,82),None),
 'send':(41,(337,781,357,801),'white'),
 'back':(50,(24,62,48,86),None),
 'close':(50,(24,62,48,86),None),
}
SWIFT=r'''
import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers
let args=Array(CommandLine.arguments.dropFirst())
let source=URL(fileURLWithPath:args[0]);let target=URL(fileURLWithPath:args[1])
guard let doc=CGPDFDocument(source as CFURL),let page=doc.page(at:1) else{fatalError("PDF unavailable")}
let rect=page.getBoxRect(.mediaBox);let scale:CGFloat=4
let width=Int(ceil(rect.width*scale));let height=Int(ceil(rect.height*scale))
guard let context=CGContext(data:nil,width:width,height:height,bitsPerComponent:8,bytesPerRow:width*4,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue) else{fatalError("context")}
context.scaleBy(x:scale,y:scale);context.translateBy(x:-rect.minX,y:-rect.minY)
if args.count>2 && args[2]=="circle" {context.addEllipse(in:rect);context.clip()}
context.drawPDFPage(page)
guard let image=context.makeImage(), let out=CGImageDestinationCreateWithURL(target as CFURL,UTType.png.identifier as CFString,1,nil) else{fatalError("output")}
CGImageDestinationAddImage(out,image,nil);guard CGImageDestinationFinalize(out) else{fatalError("png")}
'''

def color(value):
 if isinstance(value,(int,float)):return Color(value,value,value)
 return Color(*value[:3])
def write_set(name,path):
 d=CAT/f'{name}.imageset';d.mkdir(parents=True,exist_ok=True)
 import shutil
 shutil.copyfile(path,d/path.name)
 (d/'Contents.json').write_text(json.dumps({'images':[{'filename':path.name,'idiom':'universal'}],'info':{'author':'xcode','version':1},'properties':{'preserves-vector-representation':path.suffix=='.pdf'}},indent=2)+'\n')
def render(pdf,png,circle=False):
 args=['/usr/bin/xcrun','swift',str(swift),str(pdf),str(png)]
 if circle:args.append('circle')
 subprocess.run(args,check=True,env={**__import__('os').environ,'DEVELOPER_DIR':'/Applications/Xcode.app/Contents/Developer'},stdout=subprocess.DEVNULL)

ART.mkdir(exist_ok=True);CAT.mkdir(exist_ok=True);PREVIEW.mkdir(parents=True,exist_ok=True)
manifest={'source':str(SOURCE.relative_to(ROOT)),'source_sha256':hashlib.sha256(SOURCE.read_bytes()).hexdigest(),'coordinate_convention':'PDF points [x0, top, x1, bottom]','icons':{},'note':'Icons are exact transformed curve/path geometry copied from final Figma PDF. close is the original back chevron, matching ordinary-page navigation.'}
with tempfile.TemporaryDirectory(prefix='kanshan-ui-') as temp:
 swift=Path(temp)/'render.swift';swift.write_text(SWIFT)
 with pdfplumber.open(SOURCE) as pdf:
  for name,(page_number,bounds,filter_color) in SPECS.items():
   page=pdf.pages[page_number-1];x0,top,x1,bottom=bounds
   curves=[c for c in page.curves if c['x0']>=x0 and c['top']>=top and c['x1']<=x1 and c['bottom']<=bottom]
   if filter_color=='warm-gray':curves=[c for c in curves if isinstance(c['non_stroking_color'],tuple) and abs(c['non_stroking_color'][0]-.431373)<.001]
   if filter_color=='white':curves=[c for c in curves if c['non_stroking_color']==1 or c['non_stroking_color']==(1,1,1)]
   assert curves,(name,bounds)
   target=ART/f'ui_icon_{name}.pdf';out=canvas.Canvas(str(target),pagesize=(x1-x0,bottom-top),pageCompression=1)
   out.setTitle(f'Original Figma {name} icon');out.setAuthor('Original supplied Figma design')
   for curve in curves:
    p=out.beginPath()
    for command in curve['path']:
     op,*pts=command
     pts=[(x-x0,bottom-y) for x,y in pts]
     if op=='m':p.moveTo(*pts[0])
     elif op=='l':p.lineTo(*pts[0])
     elif op=='c':p.curveTo(*(n for point in pts for n in point))
     elif op=='h':p.close()
     else:raise ValueError(op)
    out.setFillColor(color(curve['non_stroking_color']));out.setStrokeColor(color(curve['stroking_color']));out.setLineWidth(curve['linewidth'])
    out.drawPath(p,stroke=int(curve['stroke']),fill=int(curve['fill']),fillMode=0 if curve['evenodd'] else 1)
   out.save();write_set('ui_icon_'+name,target)
   render(target,PREVIEW/f'ui_icon_{name}.png')
   manifest['icons'][name]={'page':page_number,'bounds':bounds,'curve_count':len(curves),'resource':str(target.relative_to(ROOT))}
 # Avatar preserves the exact circle and head framing on page 41, 40 pt diameter.
 from pypdf import PdfReader,PdfWriter,Transformation
 from pypdf.generic import ContentStream,DictionaryObject,NameObject,DecodedStreamObject
 reader=PdfReader(SOURCE)
 # Exact page background from page 50: white base, blue axial wash, and the
 # two original peach/butter blur forms. All foreground paths are excluded.
 original=reader.pages[49]['/Resources']['/XObject']['/X1'].get_object()
 stream=ContentStream(original,reader)
 blocks=[];current=[];depth=0
 for operands,op in stream.operations:
  if op==b'q':
   if depth==0:current=[]
   depth+=1
  if depth>0:current.append((operands,op))
  if op==b'Q':
   depth-=1
   if depth==0:blocks.append(current)
 assert len(blocks)>3
 retained=blocks[:3]+[b for b in blocks[3:] if any(op==b'Do' and str(args[0]) in ['/X1','/X2'] for args,op in b)]
 assert len(retained)==5, len(retained)
 source_resources=original['/Resources']
 resources=DictionaryObject({
  NameObject('/ColorSpace'):source_resources['/ColorSpace'],
  NameObject('/Pattern'):source_resources['/Pattern'],
  NameObject('/ExtGState'):DictionaryObject({NameObject(n):source_resources['/ExtGState'][n] for n in ['/E1','/E2']}),
  NameObject('/XObject'):DictionaryObject({NameObject(n):source_resources['/XObject'][n] for n in ['/X1','/X2']})
 })
 blank=PdfWriter();background=blank.add_blank_page(width=390,height=844)
 background[NameObject('/Resources')]=resources.clone(blank)
 content=ContentStream(None,blank)
 content.operations=[([NameObject('/C1')],b'CS'),([NameObject('/C1')],b'cs')]+[op for b in retained for op in b]
 content_data=DecodedStreamObject();content_data.set_data(content.get_data())
 background[NameObject('/Contents')]=blank._add_object(content_data)
 background_pdf=ART/'ui_page_background.pdf'
 with background_pdf.open('wb') as f:blank.write(f)
 write_set('ui_page_background',background_pdf)
 render(background_pdf,PREVIEW/'ui_page_background.png')
 manifest['background']={'page':50,'size_points':[390,844],'retained':'first three background vector groups, original upper-right warm and lower-left blue blur forms /X1 and /X2 with opacities .45/.6','excluded':'all text, stars, status bar, navigation, paper, controls and home indicator','resource':str(background_pdf.relative_to(ROOT))}
 page=reader.pages[40];left,top,right,bottom=16,94,56,134
 # Translate the existing content to a 40x40 crop, preserving original image and paths.
 lower=844-bottom
 page.add_transformation(Transformation().translate(-left,-lower))
 page.mediabox.lower_left=(0,0);page.mediabox.upper_right=(40,40);page.cropbox=page.mediabox
 writer=PdfWriter();writer.add_page(page);avatar_pdf=Path(temp)/'avatar.pdf'
 with avatar_pdf.open('wb') as f:writer.write(f)
 avatar=ART/'ui_avatar_kanshan.png';render(avatar_pdf,avatar,True);write_set('ui_avatar_kanshan',avatar)
 manifest['avatar']={'page':41,'bounds':[16,94,56,134],'size_pixels':[160,160],'source_character':'character_standing.png (1145x1374), scaled/cropped by the original Figma avatar component','resource':str(avatar.relative_to(ROOT))}
(ART/'ui-reference-manifest.json').write_text(json.dumps(manifest,ensure_ascii=False,indent=2)+'\n')
print('Extracted',len(SPECS),'vector icons, original Figma avatar and exact page background')

import os
from PIL import Image, ImageDraw, ImageFilter, ImageFont
D="/Users/imac/Downloads/IMG_%s.PNG"
OUT="/Volumes/Data/Project/RemindCall/app-store/screenshots"
W,H=1206,2622
FONTS={"ko":("/System/Library/Fonts/AppleSDGothicNeo.ttc",(6,0)),  # bold idx, regular idx guessed
       "en":("/System/Library/Fonts/SFNS.ttf",None),
       "ja":("/System/Library/Fonts/ヒラギノ角ゴシック W6.ttc","/System/Library/Fonts/ヒラギノ角ゴシック W3.ttc"),
       "zh-Hans":("/System/Library/Fonts/Hiragino Sans GB.ttc",(1,0))}
def font(lang,size,bold):
    f,x=FONTS[lang]
    if lang=="en":
        ft=ImageFont.truetype(f,size)
        try: ft.set_variation_by_name("Bold" if bold else "Regular")
        except Exception: pass
        return ft
    if lang=="ja":
        p=f if bold else x
        return ImageFont.truetype(p,size)
    return ImageFont.truetype(f,size,index=x[0] if bold else x[1])
SL={
"ko":[(9438,"번호만 눌러도 누군지 바로","뒷자리를 입력하면 연락처가 나타나요"),
      (9417,"즐겨찾기를 누르면 바로 전화","태그·생일·메모를 한눈에"),
      (9419,"통화 전에 한 번 더 기억","생일과 메모를 카드에서 확인하고 바로 적기"),
      (9418,"연락 기록은 사람별로","펼쳐 보고 통화·메모로 골라 보기"),
      (9420,"필요한 알림만 켜고 끄기","통화 후 메모 · 생일 · 모르는 번호 이름표")],
"en":[(9421,"Know who it is, instantly","Type a few digits to find the contact"),
      ("9439 2","Tap a favorite to call","Tags, birthdays and notes at a glance"),
      (9425,"Remember before you call","Check birthdays and notes, add new ones"),
      ("9440 2","History grouped by person","Expand it, or filter calls and notes"),
      (9424,"Only the alerts you want","After-call notes · Birthdays · Unknown labels")],
"ja":[(9426,"番号を押すだけで誰か分かる","下桁を入力すると連絡先が表示されます"),
      (9428,"お気に入りはタップで発信","タグ・誕生日・メモをひと目で"),
      (9431,"電話の前にもう一度確認","誕生日とメモを見て、その場で追記"),
      (9429,"履歴は相手ごとにまとめて","開いて確認、通話とメモで絞り込み"),
      (9430,"必要な通知だけをオンに","通話後メモ・誕生日・不明な番号のラベル")],
"zh-Hans":[(9432,"按几位号码就知道是谁","输入号码后几位即可显示联系人"),
      (9434,"轻点个人收藏即可拨打","标签、生日、备忘录一目了然"),
      (9437,"打电话前先想起来","查看生日和备忘录，随手记录"),
      (9435,"记录按联系人归类","展开查看，按通话或备忘录筛选"),
      (9436,"只开启需要的提醒","通话后备忘 · 生日 · 陌生号码标签")],
}
STYLES={"indigo":((67,56,202),(15,23,42),(255,255,255),(199,210,254),(255,255,255)),
        "black":((28,28,30),(0,0,0),(255,255,255),(174,174,178),(72,72,74)),
        "light":((242,242,247),(229,229,234),(28,28,30),(99,99,102),(209,209,214)),
        "warm":((255,138,91),(162,28,175),(255,255,255),(255,228,240),(255,255,255)),
        "green":((22,101,52),(5,46,22),(255,255,255),(187,247,208),(134,239,172))}
STYLE=os.environ.get("STYLE","warm"); TOP,BOT,TC,SC,OC=STYLES[STYLE]
ONLY=os.environ.get("ONLY")
def gradient():
    top,bottom=TOP,BOT
    img=Image.new("RGB",(W,H)); d=ImageDraw.Draw(img)
    for y in range(H):
        t=y/(H-1); d.line([(0,y),(W,y)],fill=tuple(int(top[i]+(bottom[i]-top[i])*t) for i in range(3)))
    return img
def rmask(size,r):
    s=3; m=Image.new("L",(size[0]*s,size[1]*s),0)
    ImageDraw.Draw(m).rounded_rectangle((0,0,size[0]*s-1,size[1]*s-1),r*s,fill=255)
    return m.resize(size,Image.LANCZOS)
def center(d,y,text,f,fill):
    w=d.textlength(text,font=f); d.text(((W-w)/2,y),text,font=f,fill=fill)
for lang,slides in SL.items():
    if ONLY and lang!=ONLY.split(":")[0]: continue
    od=os.environ.get("OUTDIR") or os.path.join(OUT,lang); os.makedirs(od,exist_ok=True)
    if not ONLY:
        for f in os.listdir(od): os.remove(os.path.join(od,f))
    for i,(img,title,sub) in enumerate(slides,1):
        if ONLY and i!=int(ONLY.split(":")[1]): continue
        c=gradient()
        shot=Image.open(D%img).convert("RGB")
        # 사진 앱에서 넘어올 때 생긴 "◀ Photos" 표시를 지운다.
        if str(img).endswith(" 2"): ImageDraw.Draw(shot).rectangle((20,101,260,142),fill=shot.getpixel((10,120)))
        sw=935; sh=int(shot.height*sw/shot.width)
        shot=shot.resize((sw,sh),Image.LANCZOS); x,y=(W-sw)//2,487
        sd=Image.new("RGBA",(W,H),(0,0,0,0)); ImageDraw.Draw(sd).rounded_rectangle((x,y+24,x+sw,y+sh+24),84,fill=(0,0,0,120))
        c=Image.alpha_composite(c.convert("RGBA"),sd.filter(ImageFilter.GaussianBlur(36))).convert("RGB")
        c.paste(shot,(x,y),rmask((sw,sh),84))
        d=ImageDraw.Draw(c); d.rounded_rectangle((x-2,y-2,x+sw+2,y+sh+2),86,outline=OC,width=3)
        ts=92
        while d.textlength(title,font=font(lang,ts,True))>W-110: ts-=2
        center(d,190,title,font(lang,ts,True),TC)
        ss=46
        while d.textlength(sub,font=font(lang,ss,False))>W-140: ss-=2
        center(d,318,sub,font(lang,ss,False),SC)
        c.save(os.path.join(od,f"{STYLE}-{i:02d}.png" if ONLY else f"{i:02d}.png"))
print("ok")

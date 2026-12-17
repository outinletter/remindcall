import os
from PIL import Image, ImageDraw, ImageFilter, ImageFont
D="/Users/imac/Downloads/IMG_%s.PNG"
OUT="/Volumes/Data/Project/RemindCall/app-store/screenshots-1.3"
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
"ko":[("0227","전화번호가 기억 안 나나요?","생일을 잊었나요? 카드에서 바로 확인"),
      ("0228","번호만 눌러도 누군지 바로","뒷자리를 입력하면 연락처가 나타나요"),
      ("0225","생일과 띠가 한눈에","이름 옆에 띠·D-day·태그를 표시"),
      ("0226","최근 기록에도 자세히","번호·띠·생일을 기록 아래에 표시")],
"en":[("0231","Can't recall a number?","Forgot a birthday? See it on the card"),
      ("0232","Know who it is, instantly","Type a few digits to find the contact"),
      ("0229","Birthdays and zodiac at a glance","Zodiac sign, D-day and tags by each name"),
      ("0230","Recents with the details","Number, zodiac and birthday under each entry")],
"ja":[("0235","電話番号を思い出せない？","誕生日を忘れた？カードですぐ確認"),
      ("0236","番号を押すだけで誰か分かる","下桁を入力すると連絡先が表示されます"),
      ("0233","誕生日も干支もひと目で","名前の横に干支・誕生日・タグを表示"),
      ("0234","履歴にも詳しい情報を","番号・干支・誕生日を履歴の下に表示")],
"zh-Hans":[("0239","记不起电话号码？","忘了生日？在卡片上一看便知"),
      ("0240","按几位号码就知道是谁","输入号码后几位即可显示联系人"),
      ("0237","生日和生肖一目了然","姓名旁显示生肖、生日和标签"),
      ("0238","最近通话也有详情","记录下方显示号码、生肖和生日")],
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
        # 다이내믹 아일랜드(라이브 액티비티 포함)가 있으면 상태 막대 배경색으로 덮는다.
        px=shot.load()
        dark=[(x,y) for y in range(30,175) for x in range(300,950) if sum(px[x,y])<150]
        if dark:
            xs=[p[0] for p in dark]; ys=[p[1] for p in dark]
            ImageDraw.Draw(shot).rectangle((min(xs)-10,min(ys)-10,max(xs)+10,max(ys)+10),fill=px[600,2])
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

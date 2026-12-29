"""Caption plates for the five social covers, using the same type as the edit."""
from PIL import Image,ImageFont,ImageDraw
from art import ff, Path

COVERS = [
    ("01_sunroof","sunroof",5.77,(434,0,620,1104),"JUST A","TRIM?",1270),
    ("02_evidence","glasses",3.86,(438,68,570,1014),"SPOT THE","MISTAKE",1240),
    ("03_trust","salute",2.34,(304,0,620,1104),"SHE TRUSTED","ME.",1290),
    ("04_perfect_score","glasses",10.66,(472,110,486,864),"I GOT","100%*",1310),
    ("05_one_fan","fan",4.66,(496,188,450,800),"MY BIGGEST","FAN",315),
]
def posters():
    for label,name,sec,region,first,second,cy in COVERS:
        x,y,w,h = region
        # Draw original lettering only. The background is an unretouched gameplay frame.
        layer = Image.new("RGBA",(1080,1920))
        ink,cream,yellow = "#1c1035","#fffdf7","#ffd340"
        def line(words,at,size,color,maxwidth=876):
            draw = ImageDraw.Draw(layer)
            while True:
                font = ImageFont.truetype("C:/Windows/Fonts/ariblk.ttf",size)
                if draw.textlength(words,font=font)<maxwidth: break
                size -= 2
            sw=max(6,size//13)
            for bump,fill in [(9,ink),(0,color)]:
                draw.text((518,at+bump),words,font=font,anchor="mm",fill=fill,
                          stroke_width=sw,stroke_fill=ink)
        line(first,cy-90,109,cream)
        line(second,cy+61,192,yellow)
        tag = "RAGDOLL SERVICE   /   ROBLOX"
        if label=="04_perfect_score":
            line("* FOR SPEED",cy+212,53,cream)
        line(tag,1628,47,cream,800)
        layer.save("work/lettering.png")
        ff("-ss",sec,"-i",f"raw/{name}.mp4","-i","work/lettering.png",
           "-filter_complex",f"[0:v]crop={w}:{h}:{x}:{y},scale=1080:1920:flags=lanczos,"
           "setsar=1,unsharp=5:5:0.42[bg];[bg][1:v]overlay=0:0:format=rgb[out]",
           "-map","[out]","-frames:v",1,f"ads/{label}.png")

if __name__=="__main__":
    Path("ads").mkdir(exist_ok=True)
    posters()
    from review import contact
    contact()

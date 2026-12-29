"""Five 15-second solo social cuts using the same verified source takes."""
def campaigns(timeline):
    buzz, rewind = timeline["buzz"], timeline["rewind"]
    key, fan = timeline["KEY"], timeline["FAN"]
    score, cover = timeline["SCORE"], timeline["COVER"]
    # Each headline resolves into the brand without Discord or extra copy.
    end = (15, "open", .1, "end", "")
    bell = (13.03, "bell", .16)
    close = (480, 154, 468, 832)
    yield "01_sunroof", [
        (1.5,"sunroof",4.52,784,"She said trim."),
        (3,"sunroof",6.02,close,"I heard sunroof."),
        (5,"sunroof",5.83,724,"How bad is it?"),
        (6.8,"sunroof",7.96,718,"Undo. Undo. Undo."),
        (8.4,"sunroof",9.64,close,"Good as new."),
        (11,"rating",1.65,720,"She’s checking\nthe back."),
        (13,"verdict",.02,cover,""), end
    ], [*buzz(0,1.1), (1.5,"boing",.12), *rewind(5.5), (6.03,"gasp",.21),
        (8.66,"whoosh",.12), (11.04,"grumble",.2),bell]
    yield "02_evidence", [
        (1.8,"glasses",2.05,803,"Spot the mistake."),
        (3.3,"glasses",3.85,748,""),
        (5,"glasses",3.86,(500,244,468,832),"There.","freeze"),
        (6.6,"glasses",9.4,key,"Rewind 10 seconds.","freeze"),
        (8.5,"glasses",9.57,736,""),
        (10.3,"glasses",1.1,close,"Before."),
        (11.5,"glasses",11.6,close,"After."),
        (13,"glasses",10.42,732,"Where are\nher glasses?"),end
    ], [*buzz(.94,2.27),(1.86,"gasp",.18),(3.32,"drop",.13),(5.02,"pick",.17),
        *rewind(7.06),(8.54,"boop",.12),(10.32,"pop",.15),(11.58,"squeaky_gasp",.23),bell]
    yield "03_trust", [
        (2.0,"salute",1.53,(192,130,1008,672,1080),"She waved back."),
        (4.1,"salute",3.74,(68,100,1072,700,1080),"She liked the idea."),
        (6.1,"salute",6.15,720,"She trusted me."),
        (6.6,"salute",6.83,close,"She trusted me.","freeze"),
        (8.3,"glasses",2.18,787,"Then I picked\nthese up."),
        (10.4,"glasses",3.88,748,""),
        (11.6,"glasses",10.39,734,"That’s fair."),
        (13,"verdict",.1,cover,""),end
    ], [(.2,"giggle",.2),(2.5,"boop",.13),(4.61,"happy",.19),
        (6.61,"grab",.16),*buzz(7.73,2.25),(8.47,"drop",.16),(10.54,"gasp",.23),bell]
    yield "04_perfect_score", [
        (1.8,"rating",1.55,722,"I got 100%."),
        (3.6,"verdict",.11,score,"For speed."),
        (5.4,"salute",3.91,(57,88,1090,792,1080),"My technique?"),
        (7.2,"sunroof",4.5,782,"One pass."),
        (9.1,"sunroof",6.3,close,"Instant regret."),
        (11,"sunroof",8.1,740,"One rewind."),
        (13,"verdict",.01,cover,""),end
    ], [(.08,"whoosh",.16),(1.82,"ding",.14),(3.67,"boop",.12),
        *buzz(5.4,1.3),(7.3,"drop",.13),*rewind(9.52),(11.04,"grumble",.18),bell]
    yield "05_one_fan", [
        (1.9,"glasses",2.3,798,"My first client."),
        (3.4,"glasses",10.41,728,"My last client."),
        (5.2,"verdict",.08,cover,""),
        (7.7,"rating",1.6,726,"I’ve been\nreassigned."),
        (10.3,"fan",.66,(240,68,960,1024,915),"I decorate now."),
        (11.5,"fan",3.28,fan,"Still got"),
        (13,"fan",4.48,(541,265,360,640),"one fan."),end
    ], [*buzz(.65,1.25),(1.91,"gasp",.2),(3.45,"grumble",.19),(5.4,"whoosh",.12),
        (8.12,"pick",.15),(8.82,"pick",.14),(9.51,"pick",.14),(11.55,"boop",.15),bell]

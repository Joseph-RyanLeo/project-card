"""长棺、半启棺及冰封变体。外壁与内腔共用棺型，浮雕与冰挂按铭文分别安装。"""
from atelier import *
from royal import lock, visage, sword, cushion
from bones import skull

def coffin(short=False):
    if short:
        shape=[(-83,-23),(-58,-52),(53,-47),(71,-15),(71,22),(55,46),(-56,51),(-83,26)]
    else:
        shape=[(-38,-107),(38,-107),(49,-92),(49,69),(32,104),(-32,104),(-49,69),(-49,-92)]
    def outline(scale):
        return [(x*scale,y*scale) for x,y in shape]
    prism('Foot course',(0,0,6),outline(1),12,dusk,1.8,I,'rock')
    frame((0,0,25),outline(.974),outline(.82),32,'766979',I,1.72,'rock')
    frame((0,0,43),outline(1.015),outline(.832),15,stone,I,1.79,'rock')
    if short:
        trim((-23,-51,23),(14,9,44))
        trim((-23,-52,41),(22,14,22),2)
        for x in [-81,71]:
            trim((x,0,24),(9,17,43))
            trim((x,0,40.6),(14,22,21.2))
    else:
        for sign in [-1,1]:
            for y in [-71,65]:
                trim((50*sign,y,22),(7.5,15,42))
                trim((50*sign,y,42),(14,18,17),1.77)
    return shape

def effigy(knight):
    # 人物朝上平躺。胸甲、带指节的双手和剑柄依次叠在同一根轴线上。
    with group((0,0,61)):
        rings('Surcoat',[[ (x*w,y,z*h) for x,z in [(-1,0),(-.89,.55),(-.46,.92),(0,1),(.46,.92),(.89,.55),(1,0),(.8,-.29),(-.8,-.29)]]
              for y,w,h in [(-96,16,6),(-86,24,10),(-58,26,15),(-22,25,21),(10,25,28),(39,32,31),(54,23,23),(63,16,14)]],
              'b6a2a3',1.05,'rock')
        for side in [-1,1]:
            with group((side*27,0,0)):
                badge(O,[(side*x,y) for x,y in [(-8,24),(6,14),(13,6),(10,-17),(1,-44),(-6,-40)]],18,ash,2.22,I,'rock')
                sweep('Upper arm',[(side*-2,41,16),(side*6,28,14),(side*6,14,14)],[10.4,10.7,9.8],ash,8,'rock',2)
                sweep('Vambrace',[(side*7,14,14),(0,11,18),(side*-13,11,25)],[10.6,9.7,8],ash,8,'rock',2)
                if knight:
                    block((side*3,40,22),(24,27,17),pearl,3.4,ry(side*.36),.79)
                else:
                    block((side*2,39,16),(19,28,17),ash,2.2,ry(side*.26),.86)
        with group((0,-97,10),rx(-pi/2+.166),.867):
            sword(O,stonework=True)
        for side in [-1,1]:
            for i in range(4):
                x=side*(2.13+i*3.5)
                sweep('Gauntlet',[(x,3,24),(x,7,31),(x,14,33),(x,18,27)],[1.49,2.25,2.25,1.86],
                      pearl,7,'rock',2)
            bulb((side*10,17,29),(4,6,3.4),ash,ry(side*.63),7,'rock','Thumb')
        if knight:
            with group((0,72,15),rx(-pi/2),.96):
                bulb(O,(18,18,21),ash,n=12,style='rock',name='Bascinet')
                rings('Visor',[[ (x*w,y*d,z) for x,y in [(-1,0),(-.75,-.63),(0,-1),(.75,-.63),(1,0),(0,.2)]]
                      for z,w,d in [(-20,5,16),(-7,16,22),(3,18,21),(12,16,16)]],pearl,.23,'rock')
                for side in [-1,1]:
                    beam('Eye slit',(0,-22,-.2),(side*13,-14,.5),2.73,3.31,'43374d',.6,'rock')
                disk((0,0,10),18.3,4,pearl,16,.6,I,'Brow','rock')
        else:
            with group((0,73,17),rx(-pi/2),.465):
                visage(True)

def long_coffin(kind):
    pts=coffin()
    prism('Ledger',(0,0,55),[(x*.91,y*.96) for x,y in pts],13,'a2929f',2.3,I,'rock')
    if kind!='knight':
        trim((0,-107,21),(16,8,41))
        trim((0,-107,42),(21,14,18),1.65)
    if kind=='king':
        with group((51,-5,30),rz(pi/2),1.19):
            lock(O)
        boulder((36,-94,0),13,11,14,.2,'6a7829')
    if kind=='crown':
        crown_mark((0,0,64),27,rz(-pi/2),True)
        scar([(10,-57,61),(26,-62,61),(32,-68,61),(40,-67,61),(45,-68,61)],1,'685764')
        frost([(-40,67,60,8),(-21,68,62,33),(1,74,62,30),(26,69,62,28),(45,56,58,14)],
              [(.16,11,.05),(.47,12,.037),(.95,18,.05)],h=5.3)
    else:
        effigy(kind=='knight')
        if kind=='knight':
            frost([(17,28,90,13),(28,25,94,23),(40,26,91,25),(46,28,78,22),(49,30,65,16)],
                  [(.72,20,.055),(.94,16,.047)],h=4)
    if kind!='king':
        frost([(-41,-98,54,18),(-33,-107,60,28),(-8,-107,65 if kind=='knight' else 62,25),(17,-107,63,19),(35,-107,60,11)],
              [(.07,18,.041),(.35,28,.034),(.66,16,.041),(.83,23,.03)],h=5.2,n=44)

def king():
    long_coffin('king')

def frost_crown():
    long_coffin('crown')

def frost_knight():
    long_coffin('knight')

def opened(ice):
    shape=coffin(True)
    cushion((-3,0,13),128,81,29,'75277d')
    skull((-34,1,48),.52,rz(.86)@rx(-.64),False,False)
    if not ice:
        coin((15,-26,42),9)
        coin((33,-14,43),9)
    else:
        frost([(-82,-24,50,9),(-58,-51,51,12),(-44,-53,51,10),(-35,-52,50,7)],
              [(.32,17,.046),(.62,22,.05),(.83,8,.042)],h=4.2,n=27)
    with group((34,34,64),rz(-.31)@ry(.133)@rx(-.072)):
        prism('Slipped lid',O,shape,17,stone,2.32,I,'rock')
        frame((0,0,8),[(x*.966,y*.966) for x,y in shape],[(x*.858,y*.82) for x,y in shape],4,ash,I,.9,'rock')
        cross=[(-54,-4),(-31,-4),(-31,-19),(-22,-19),(-22,-4),(37,-4),(49,0),(37,4),(-22,4),(-22,19),(-31,19),(-31,4),(-54,4)]
        badge((0,0,8.36),cross,1.2,'56495e',.37,I,'rock')
        outer=[(-55,-5),(-32,-5),(-32,-20),(-21,-20),(-21,-5),(37,-5),(52,0),(37,5),(-21,5),(-21,20),(-32,20),(-32,5),(-55,5)]
        frame((0,0,9.07),outer,cross,1.03,pearl,I,0,'rock')
        if ice:
            frost([(-80,-24,9,10),(-73,-34,11,24),(-58,-50,11,24),(-41,-52,10,9)],
                  [(.47,16,.04),(.66,13,.04),(.89,9,.035)],h=4)
            frost([(37,-47,10,8),(52,-46,11,15),(64,-28,10,11),(74,-10,9,9)],
                  [(.3,16,.064),(.64,21,.06)],h=4)

def open_coffin():
    opened(False)

def frost_coffin():
    opened(True)


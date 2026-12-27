"""只在生成灵染之森时调用。旧款在原始颜色上换色，继续用原网格的遮蔽和色阶。"""
from math import sin, cos, tau
from mathutils import Vector as V

# 其他系列也会调用 build 的叶、岩、蘑菇等构件，故不改这些构件的入参和默认色。
palette = {}
for old,new in [
    ('16736b 17696f 13896b 138466 23a066 219263 44b966 36ab58',
     '326974 326376 47887e 468181 6ca58e 629c89 84adc4 7da6bc'),
    ('75c63e 9cd33c 59b839 82bc2c 289558 239862 1c8a61 4eaa43 3cae57 b6d952 b6dc50',
     '71b4a8 83b9af 5b9a8e 70a291 438580 478886 337480 548e79 499888 a8d2c0 93c6ab'),
    ('146e55 148678 167768 177454 187c69 1b8f68 269464 56b746 72c83c 43b855 1c9260 269e6f 289c5a 4bc349 59c646 62bb49 80cf38',
     '2a595e 427b79 356663 2b5559 376369 3b716e 497773 589587 71a695 639e93 307174 3b797a 3b7974 559380 579b8b 6ea690 79a698'),
    ('46942e 499828 59822c 6a9437 6b9b29 86b635 95c231 7e6029',
     '54875d 548d6d 4e7b65 497864 498569 729764 60a887 765948'),
    ('878184 817b79 a09485 89837d 858081 988e7d 7a7264 a69e8c a19990 958775 b09c85 908777 414a4d',
     '867990 776e84 998a9d 908094 82758b 928398 796d80 a391aa a893b1 928296 99899c 897c8d 3a4157'),
    ('8fb632 78a337 779934 699235 799730 80a132',
     'a6b65b 92a351 8e9a4a 83924f 95a552 9eae57'),
    ('a95c31 935130 ab5e32 985532 bb6d36 96532b 965030 a15930 a35b30 985223 844021 c9813e 8e4b27 9b5228 99512b ab6030 ae6737 d39b52 c67b37 f5b764',
     '82675e 80685d 80675d 735b55 937568 705854 87695e 82645b 886d61 80584c 644a45 c19875 73544e 816254 8b705f 8d7162 a0806b d5b283 997051 e5bf8a'),
    ('96522e 6c3721 a86136 bc7443 753d26 ecae62 e9a85f ffc258 ffcb51 709642 9f542e 355d31 8d9853 af884b 95a553 dc8d36 ea9d3a',
     '7e6156 543e40 976f5d b28c76 65483e e5bf89 dcb482 e7ae58 f0c575 528c81 8a6451 2e544f 4d8589 467777 559799 b18b71 c6a182'),
    ('e49541 834327 9d552e 704026 b35e2a b97031 ce8940 df963a 6c351e 97522a b56d36 c27b3b a6602b',
     'c28b59 6f4d42 87604e 664b40 985b3c a7754e b4875a d19b65 604339 865b46 9e745b b3835f 93654e'),
    ('7746d4 6742c1 8755e2 482077 ed3923 d52c26 fd4533 7a2420 ec983c',
     '6162a2 59568e 7072b3 37315a c54c50 b84145 de6255 61263a d6a065'),
    ('e43829 ffdb9b ffa452 ffdf89 ffe499 ffedb9 ffae24 9cf6f8 187ff8 48e9ff 7cffff 8dffff ffd882',
     'c04d48 e1cfb4 c49975 fae5bb fceece eff3db e9b554 a9d5d5 576db6 80cbe5 baf9ff cafaff f2d8a0'),
]:
    palette.update(zip(old.split(),new.split(),strict=True))


def materials(i, mats, mat):
    mats.update(wisp=mat('Firelight',.54,.18,fire=(.012,.58,.68)),
                gill=mat('Gill',.62,.22,fire=(.022,.075,.31)))
    if i==18:
        mats['sun']=mat('Lamplight',.52,.18,fire=(.012,.51,.62))
    # 萤蓝菇保留斑点和伞盖分开的微光。
    if i==23:
        bsdf=next(n for n in mats['blue'].node_tree.nodes if n.type=='BSDF_PRINCIPLED')
        bsdf.inputs['Emission Color'].default_value=(.022,.086,.28,1)


def rgb(h):
    return V(bytes.fromhex(h))


def sources(parts):
    # 用实际导出后的部件位置烘入灵火反光。按米制重定标，保留远端冷色。
    for obj,c,k in parts:
        if k in ('wisp','rune','gill','sun'):
            r=max(v.co.length for v in obj.data.vertices)*100
            if k=='sun' and c!='ffce44':
                continue
            glow=V((9,33,78)) if k=='gill' else V((2,82,97))
            yield obj.location*100, min(78, r*1.9+9), glow


def shade(obj,k,p,t,n,color,idx,lights):
    name=obj.name.split('.')[0]
    if k in ('wisp','rune') or name=='Lantern glass':
        return rgb('3cd3e6').lerp(rgb('befcff'), t*.82)
    if k=='gill':
        return rgb('5265a8').lerp(rgb('88b8fa'),t)
    if name=='Blade' and idx%10 in (0,4,5,9):color+=V((15,15,17))
    if k in ('bark','trunk','wood'):
        color*=.98+.031*cos(p.x*.34+p.y*.17+p.z*.052)
        color+=V((11,10,12))*max(0,n.z)
    if k=='limb':
        color*=1.02+.107*cos(idx*tau/obj['grooves'])
        color+=V((17,15,12))*max(0,n.z)
    if k=='rock':
        color+=V((9,10,16))*max(0,n.z)
        color*=.975+.028*sin(p.x*.17+p.y*.11+p.z*.12)
    if k=='leaf' and name=='Fir bough':
        color+=V((4,1,6))*max(0,n.z)
    if k=='blade':
        # 叶脉和上表面留一条明线，叶背保持深色。
        color*=1.04 if idx%10 in (0,4) else .98
        if idx%10==2:color=color.lerp(rgb('d2ebe2'),.17)
        color+=V((8,14,17))*max(0,n.z)
    if k in ('canopy','needle','pendant'):
        color=color.lerp(rgb('1a3e4c'),.24*(1-t))
        color+=V((21,24,28))*max(0,n.z)
        if k=='pendant' and idx%8==2:color+=V((13,16,15))
        if name=='Scalloped fir':
            color*=.99+.125*cos(tau*idx/7)
            if idx%7==0:color+=V((10,9,9))
    if name=='Steel blade':
        color+=V((42,39,43))*max(0,-n.x)
    if name=='Jade cap':
        color+=V((1,14,19))*max(0,1-t)**2
    if name=='Bellflower':
        color=color.lerp(rgb('9aa2ff'),.4*t)
        color+=V((29,34,36))*(1-t)**5
    if k=='metal':
        color+=V((17,16,15))*max(0,n.z)
    if k not in ('blue','sun'):
        for centre,r,glow in lights:
            delta=centre-p
            if delta.length<r:
                color+=glow*((1-delta.length/r)**2*(.55+.6*max(0,n.dot(delta.normalized()))))
    return color

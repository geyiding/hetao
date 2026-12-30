-- Shared by the workbench and newly drawn fruit. Keep IDs stable for
-- previously purchased pieces. Sizes are playable spans (tenths of a mm),
-- not natural extrema. First code in each list is the representative form.
-- See docs/核桃品种考据.md for observations, trade names and design choices.
local all={1,2,3,4,5,6}
local triple={1,2,3,4}
local pair={1}
local thick={3,2,4}
local slim={1,2,4}
local regular={2,3,1,4}
local full={2,3}
local round={3,2}
local low={3,2}
local tall={1,2}
local P={
    [1]={size={360,412,480},summary="小攒尖，厚边托着饱满的肚子",
        shape="身子偏矮，肩膀舒展，侧看肚子鼓起。",
        apex="小攒尖常有浅分岔，也有尖藏在肩里的闷白。",
        foot="底座宽而端正，脐周平坦或稍稍内收。",
        skin="纹沟细密连贯，起伏比粗筋型狮子头秀气。",
        ribs=all,edges=thick,piles=low,bellies=full,tips={2,3},bases={3,2},grains={3,1,2},
        aliases={[6]={[2]="小攒尖"}},height=.855,depth=.969},
    [2]={size={380,410,450},summary="扁圆如磨，低尖夹在两肩之间",
        shape="边宽胜过桩高，两只上下叠放，像两扇石磨。",
        apex="尖低于两肩，沿顶部能看到浅浅的 W 形。",
        foot="底面铺开，细沟从脐边向外放射。",
        skin="纹肉饱满圆钝，老树纹沟较深，嫁接果也有浅纹。",
        ribs=all,edges=regular,piles={3},bellies={3,2,1},tips={3},bases={3,2},grains={1,2,4},
        height=.815,depth=1.005},
    [3]={size={360,425,485},summary="肩坡较陡，帽边薄，底耳收得小",
        shape="正面偏高窄，肩线下行较快，侧面肚子较收。",
        apex="这里取闷尖型，核尖短，肩线比公子帽陡。",
        foot="边棱在底脐两侧略弯，耳小，兜起的弧度浅。",
        skin="两侧薄边向外舒展，腹面可见线纹或块纹。",
        ribs=triple,edges=slim,piles=tall,bellies={1,2},tips={3},bases={2,3},grains={1,2},
        height=1.045,depth=.916},
    [4]={size={365,427,475},summary="矮壮宽肩，翻底看菊花状放射纹",
        shape="两肩宽，肚子饱满，正面看矮而稳。",
        apex="尖头短，常被两肩包住，也有低圆的小尖。",
        foot="大平底最醒目，沟纹像菊瓣一样从脐周散开。",
        skin="筋脉舒展，深沟间有圆厚的纹肉，粗细有变化。",
        ribs=all,edges=thick,piles=low,bellies=round,tips={3,2},bases={3},grains={4,1,2},
        height=.846,depth=.988},
    [5]={size={350,418,475},summary="宽厚棱，粗深纹，底脐呈菱形",
        shape="也称南将石。老款可高桩溜肩，嫁接果也见矮桩。",
        apex="尖端常有短十字，闷尖或小钝尖都能见到。",
        foot="先认菱形气门。底座多内收，也有宽平底。",
        skin="粗筋厚实，沟壑深，块状纹肉常与长沟交错。",
        ribs=all,edges=thick,piles={2,1,3},bellies=full,tips={3,2},bases={2,3},grains={4,2,1},
        height=.936,depth=.963},
    [6]={size={350,420,465},summary="高桩长脸，端肩大肚，底座偏平",
        shape="正面显长，所以俗称驴脸。肩膀端正，肚子有肉。",
        apex="尖部十字交会明显，尖可略凸，也有较钝的。",
        foot="边从两侧落到宽平的底座，和长脸形成反差。",
        skin="棱边厚实，深沟沿着长脸伸展，主筋清晰。",
        ribs=triple,edges=thick,piles=tall,bellies=full,tips={1,2},bases={3},grains={1,4,2},
        height=1.075,depth=.964},
    [7]={size={300,350,405},summary="高尖长身，边窄肚鼓，形似鸡心",
        shape="边窄、桩高，转到侧面会发现肚宽可超过边宽。",
        apex="肩部向上收得快，顶端出尖，轮廓像一颗心。",
        foot="下腹鼓起，底缘圆收，也能见到内收的小底脐。",
        skin="柳叶型的长纹两头收窄，纹沟顺着果身向下走。",
        ribs=pair,edges={2,1,4},piles={1},bellies=round,tips={1},bases={1,2},grains={1,3},
        aliases={[3]={[1]="柳叶纹"}},height=1.205,depth=1.043},
    [8]={size={340,395,450},summary="碎密星点连成片，厚边配凹底",
        shape="也叫百花山狮子头。身形较规整，桩高有变化。",
        apex="老款常出较大的尖，厚边向上聚在尖旁。",
        foot="底脐向内收，外面留有一圈厚实的底缘。",
        skin="细小纹肉相互连缀，疏密不齐，像散落的星点。",
        ribs=triple,edges=thick,piles={2,1,3},bellies={2,1,3},tips={1,2},bases={2},grains={3,2},
        aliases={[3]={[3]="星点纹"}},height=.958,depth=.951},
    [9]={size={360,421,480},summary="宽直厚棱，分支斜列如麦穗",
        shape="自然桩常偏高，肩背厚实，侧面饱满。",
        apex="两道宽棱直上尖部，尖头可凸起或偏圆钝。",
        foot="底面平中带凹，脐孔偏扁长，干后底部常收缩。",
        skin="顺主筋看，两侧短纹斜向排开，像穗轴两边的麦粒。",
        ribs=triple,edges=thick,piles=tall,bellies=full,tips={2,1},bases={2,3},grains={4,1},
        aliases={[3]={[4]="麦穗纹"}},height=1.035,depth=.963},
    [10]={size={340,412,480},summary="肩线外展，薄边大耳兜住底脐",
        shape="以盘山型为例。边向两侧舒展，比官帽宽扁。",
        apex="尖头露出，两肩向外画弧，像书生帽檐。",
        foot="大边延至底部，左右两耳弯向脐眼，兜成半圆。",
        skin="看薄边与腹面深沟的交界，也有粗筋和厚边异形。",
        ribs=all,edges={1,2,3,4},piles=low,bellies={2,1,3},tips={1,2},bases={2,1},grains={1,4,2},
        height=.861,depth=.954},
    [11]={size={315,372,420},summary="小巧闷尖，细筋分叉如珊瑚",
        shape="秦岭闷尖狮子头。个头偏小，身子低，腹部有肉。",
        apex="短尖夹在两肩之间，顶线略呈小山字。",
        foot="小脐眼周围有细纹散开，底面可平可略凹。",
        skin="细筋密而不断，末端分成小枝，像一丛珊瑚。",
        ribs=pair,edges={2,3,4},piles=low,bellies={2,3,1},tips={3},bases={3,2},grains={2,3},
        aliases={[3]={[2]="珊瑚纹"}},height=.842,depth=.953},
    [12]={size={300,366,465},summary="壳厚纹浅，边往底部渐渐收细",
        shape="铁核桃有多种地方类型，常见圆形、卵形和多棱形。",
        apex="尖有圆钝和突出之分，俯看可辨两、三或四道棱。",
        foot="主棱往下变窄，近底渐隐，不一定顶到脐眼。",
        skin="壳厚不等于筋高。浅沟和麻点之间留着平缓的壳面。",
        ribs=all,edges=regular,piles={2,1,3},bellies={2,3,1},tips={2,1},bases={1,2},grains={2,3},
        aliases={[3]={[2]="浅麻纹",[3]="浅细纹"}},height=.952,depth=.958},
}
for _,p in ipairs(P) do
    p.options={p.ribs,{3,2,1},p.grains,p.piles,p.bellies,p.tips,p.bases,false,{1,2,3,4,5},p.edges}
    p.options[11]={1,2,3} -- The fourth maturity tag is an appraisal outcome.
    p.options[12]={1,2,3,4}
    p.options[13]={2,1,3,4}
    p.options[14]={2,1,3}
    p.options[15]={2,1,3}
    p.options[16]={2,1,3}
    p.options[17]={1,2,3,4,5}
    p.options[18]={1,2,3,4}
end
return P

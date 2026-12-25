"""Three chat-only halls, with independent NPC histories and approved portrait sizing."""
from pathlib import Path
import json
from PIL import Image

from content_build import batch, options

if __name__ == '__main__':
    cli = options()

ROOT = Path(__file__).resolve().parents[1]
SPECS = [
    dict(id='fangzhili', portrait_slug='shenzhizhou', name='沈知州', hall='执事堂', node='n07',
         bio='男，执事堂堂主沈知州，沈砚舟的亲哥；负责入籍名册与住处安排，说话平和细致。',
         registered_chat_extra=[('player', '您平日也这样叮嘱砚舟师兄？'), ('npc', '他小时候就嫌我叮嘱得多。如今出了门，还是报喜不报忧。'), ('player', '他倒是一直挺照顾我的。'), ('npc', '他认准了朋友，就肯用心。你们往后相互照应，我也放心些。')],
         welcome=[('npc','来执事堂找人，还是有事想问？我叫沈知州，堂里的名册和住处安排由我经手。'),('player','沈堂主，我想问问宗里的事。'),('npc','问吧。初来不熟悉，多问几句，往后便少走些弯路。')],
         topics=[
             ('duties','堂里的事',[('player','执事堂平日都管些什么？'),('npc','新弟子录籍、核对名册、安排住处，这些归我们经手。'),('player','那宗里的差事也是在这里领？'),('npc','差事归任务堂管，和山外驻点往来则找外事堂。要是哪处没弄明白，先来问，我给你指路。')]),
             ('life','入门日常',[('player','沈堂主，平日在宗里，有什么要留心的？'),('npc','先说听讲习吧，碰上没听懂的地方，随手记下来。修炼也得有个次序。'),('player','讲习时没听懂的，也能留下来问吗？'),('npc','能。等教习讲完再问就是，别把疑问一直攒着。有不懂的地方，问清楚就好。')]),
             ('chat','案前闲谈',[('player','（案边压着几张写得整齐的纸，沈知州顺手把翘起的一角抚平。）'),('player','这么多名字和住处，您都记得清？'),('npc','常见的记得。人一多，也有记混的时候，还是翻册子稳妥些。'),('player','名字若是写错了，可就不好找人了。'),('npc','是啊。宁可在这里多核一遍，也省得让人拿着错名册到处问。')]),
         ]),
    dict(id='peizhaoheng', name='裴照衡', hall='戒律堂', node='n19',
         bio='男，外貌约41岁，戒律堂堂主。长脸、眉骨较分明、细长眼、净面与少许灰鬓；严谨沉稳，先听经过、再核实，不以声势压人。修为与实际年龄未定。',
         welcome=[('player','（堂里很安静。案前那人合上卷宗，抬眼看向你。）'),('npc','有事便进来说，不必站在门边。'),('player','我路过这里，想问问门规。'),('npc','可以。我叫裴照衡，掌管戒律堂。你问吧。')],
         topics=[
             ('rules','门规与分寸',[('player','平日在宗里，最该留心些什么？'),('npc','看见有人闭门修炼，别冒失闯进去；借了旁人的器物，约好什么时候还。'),('player','我还以为您会先说些更大的规矩。'),('npc','大的规矩自然要讲。可平日来这里争执的，常常就为这些事。借时说一声，还时守约，许多争执原本就不会有。')]),
             ('disputes','遇上争执',[('player','若和同门起了争执，能来这里说吗？'),('npc','能。先把什么时候、在何处、发生了什么说清楚。有在场的人，也一并说明。'),('player','若双方说得不一样呢？'),('npc','那就分开说，在场的人我也会问。先来的能先开口，可不能先占理。'),('player','只是听旁人说的事呢？'),('npc','便明说是听来的。亲眼所见和转述，得分清。')]),
             ('chat','闲话几句',[('player','您在这里待久了，会不会听见争吵就头疼？'),('npc','会。所以你若只是来闲聊，我倒乐得歇一歇耳朵。'),('player','我还以为您不爱说闲话。'),('npc','平日来问事的，一见我板着脸，话就先忘了一半。坐吧，今儿这盏茶你只管喝。')]),
         ]),
    dict(id='wenjianxi', name='温见溪', hall='外事堂', node='n20',
         bio='女，外貌约31岁，外事堂堂主。略带菱形感的椭圆脸、舒展凤眼、较平长眉、利落编发低髻；漂亮爽朗，熟悉驻点往来与山外人情。喜爱收集各地小见闻，办事重视把话问明白。修为与实际年龄未定。',
         welcome=[('player','（窗边的信匣分得整齐。案前的女子放下手里的文书，招呼你进来。）'),('npc','找哪处驻点的人，还是来问路？'),('player','先随便看看。这里是外事堂吧？'),('npc','对。我叫温见溪，宗里与山外的往来，多半经我这里。来，坐下聊。想问什么都成。')],
         topics=[
             ('duties','山外往来',[('player','外事堂和任务堂有什么不同？'),('npc','想问差事，去任务堂找方管事。驻点送来的消息、对外的文书和接洽，多半从我们这里过。'),('player','那您认识不少山外的人？'),('npc','常来往的那些，大多认得。有人几年不见，再碰面才知道换了住处；如今多在堂里，我也得靠回来的人捎些消息。')]),
             ('travel','出门见闻',[('player','您常往山外走吗？'),('npc','从前跑得多。这几年多在堂里，听回来的人讲，也能攒一肚子见闻。'),('player','有什么印象深的？'),('npc','有回问路，三个人指了三个方向。我还以为遇上了什么阵法，后来才知道，附近有三个名字差不多的小村子。'),('player','那最后怎么找到的？'),('npc','后来想起那村口有棵老榕树，一问这个，总算对上了。再早想起来，我也不用站在岔路口发那么久的愁。😄')]),
             ('chat','家常闲话',[('player','修行的人离家远了，也会常想着家里吗？'),('npc','怎么不会？别看有些师兄平时练剑威风，头一回出门办差，十个里有八个回来先问家里有没有捎信。😄'),('player','我以后也得记着报平安。'),('npc','那就把收信人的名字和住处写清楚，托给可靠的人。信里不必尽写漂亮话，过得怎么样，家里人最想知道。')]),
         ]),
]


def dump(path, value):
    batch.stage(path, json.dumps(value, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')


def build():
    for spec in SPECS:
        slug=spec['id']; prefix=f'base.dialogue.{slug}.'
        def lines(rows): return [{'speaker':a,'text':b} for a,b in rows]
        segments={prefix+'welcome':dict(topic='welcome',label='初次招呼',lines=lines(spec['welcome']))}
        if slug=='fangzhili':
            segments[prefix+'welcome']['variants']=[dict(id='registered',requires_flags=['base.story.qinglan.joined'],lines=lines([
                ('npc','手续已经办妥了。还有哪处没弄清楚？'),('player','想再向沈堂主请教几句。'),('npc','好，你说。')]))]
        topics=[]
        for tid,label,rows in spec['topics']:
            sid=prefix+tid+'.01'
            segments[sid]=dict(topic=tid,label=label,lines=lines(rows))
            if tid=='chat' and spec.get('registered_chat_extra'):
                segments[sid]['variants']=[dict(id='registered_brothers',requires_flags=['base.story.qinglan.joined'],lines=lines(rows+spec['registered_chat_extra']))]
            topics.append(dict(id=tid,label=label,fixed_label=True,initial=[sid],story=[],revisits=[]))
        portrait=f'res://assets/ui-portrait-npc-{spec.get("portrait_slug",slug)}.webp'
        with Image.open(ROOT/portrait.removeprefix('res://')) as im: dims=im.size
        definition=dict(id=f'base.npc.{slug}',name=spec['name'],portrait=portrait,portrait_region=[0,0,*dims],
                        portrait_frame='res://assets/UI-portrait-putongren.webp',welcome=prefix+'welcome',topics=topics,clues={},segments=segments)
        dump(ROOT/f'data/dialogues/{slug}.json',definition)


if __name__ == '__main__':
    build()
    batch.finish(cli)

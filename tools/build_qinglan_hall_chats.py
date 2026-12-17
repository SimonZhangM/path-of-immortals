"""Three chat-only halls, with independent NPC histories and approved portrait sizing."""
from pathlib import Path
import hashlib
import json
import shutil
import sys
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
ART = ROOT / 'output/imagegen/人物与剧情图片/人物头像/青岚宗'
SPECS = [
    dict(id='fangzhili', portrait_slug='shenzhizhou', name='沈知州', hall='执事堂', node='n07',
         bio='男，执事堂堂主沈知州，沈砚舟的亲哥；负责入籍名册与住处安排，说话平和细致。',
         registered_chat_extra=[('player', '您平日也这样叮嘱砚舟师兄？'), ('npc', '他小时候就嫌我叮嘱得多。如今出了门，还是报喜不报忧。'), ('player', '他倒是一直挺照顾我的。'), ('npc', '他认准了朋友，就肯用心。你们往后相互照应，我也放心些。')],
         welcome=[('npc','来执事堂找人，还是有事想问？我叫沈知州，堂里的名册和住处安排由我经手。'),('player','沈堂主，我想问问宗里的事。'),('npc','问吧。初来不熟悉，多问几句，往后便少走些弯路。')],
         topics=[
             ('duties','堂里的事',[('player','执事堂平日都管些什么？'),('npc','新弟子录籍、核对名册、安排住处，这些归我们经手。'),('player','那宗里的差事也是在这里领？'),('npc','差事归任务堂管，和山外驻点往来则找外事堂。要是哪处没弄明白，先来问，我给你指路。')]),
             ('life','入门日常',[('player','刚入门，有什么要留心的？'),('npc','先认清自己的住处和常去的地方，听讲习时把不懂的记下来。修炼也得有个次序。'),('player','讲习时没听懂的，也能留下来问吗？'),('npc','能。等教习讲完再问就是，别把疑问一直攒着。才入门，有不懂的很寻常。')]),
             ('chat','案前闲谈',[('player','（案边压着几张写得整齐的纸，沈知州顺手把翘起的一角抚平。）'),('player','这么多名字和住处，您都记得清？'),('npc','常见的记得。人一多，也有记混的时候，还是翻册子稳妥些。'),('player','名字若是写错了，可就不好找人了。'),('npc','是啊。宁可在这里多核一遍，也省得让人拿着错名册到处问。')]),
         ]),
    dict(id='peizhaoheng', name='裴照衡', hall='戒律堂', node='n19',
         bio='男，外貌约41岁，戒律堂堂主。长脸、眉骨较分明、细长眼、净面与少许灰鬓；严谨沉稳，先听经过、再核实，不以声势压人。修为与实际年龄未定。',
         welcome=[('player','（堂里很安静。案前那人合上卷宗，抬眼看向你。）'),('npc','有事便进来说，不必站在门边。'),('player','我路过这里，想问问门规。'),('npc','可以。我叫裴照衡，掌管戒律堂。你问吧。')],
         topics=[
             ('rules','门规与分寸',[('player','初来宗里，最该留心些什么？'),('npc','看见有人闭门修炼，别冒失闯进去；借了旁人的器物，约好什么时候还。'),('player','我还以为您会先说些更大的规矩。'),('npc','大的规矩自然要讲。可平日来这里争执的，常常就为这些事。借时说一声，还时守约，许多争执原本就不会有。')]),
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
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(value, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')


def portraits(downloads=False):
    for name, slug, version in [('裴照衡','peizhaoheng','v02_20261123'),('温见溪','wenjianxi','v01_20261123')]:
        source = ART / name / version / f'ui-portrait-{slug}.png'
        portrait_stem = f'ui-portrait-npc-{slug}'
        digest = hashlib.sha256(source.read_bytes()).hexdigest()
        delivery = ART / name / '交付40%' / f'{portrait_stem}.png'
        delivery.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(source, delivery)
        with Image.open(delivery) as image:
            original_size = image.size
            assert image.width == image.height
            image = image.resize(tuple(int(v * .4 + .5) for v in image.size), Image.Resampling.LANCZOS)
            delivery_size = image.size
            assert image.convert('RGBA').getextrema()[3] == (255,255)
            image.save(delivery)
            image.save(ROOT / 'assets' / f'{portrait_stem}.webp', lossless=True, method=6)
        assert hashlib.sha256(source.read_bytes()).hexdigest() == digest
        if downloads:
            target = Path.home() / 'Downloads' / delivery.name
            if target.exists():
                backup = ART / name / '下载旧版备份' / delivery.name
                backup.parent.mkdir(parents=True, exist_ok=True)
                shutil.copy2(target, backup)
            shutil.copy2(source, target)
            with Image.open(target) as image:
                image.resize(tuple(int(v*.4+.5) for v in image.size), Image.Resampling.LANCZOS).save(target)
            assert hashlib.sha256(target.read_bytes()).hexdigest() == hashlib.sha256(delivery.read_bytes()).hexdigest()
        references = ['assets/ui-portrait-npc-xieyunshu.webp','assets/ui-portrait-npc-luhuaizhen.webp' if slug=='peizhaoheng' else 'assets/ui-portrait-npc-suqinghe.webp','assets/ui-portrait-npc-linwanqing.webp','assets/map-quyu-qinglanzong.webp']
        dump(ART/name/version/'manifest.json', dict(tool='built-in image_gen', character=name,
             source=str(source), sha256=digest, original_size=original_size, delivery_size=delivery_size,
             current_version=version, references_v01=references,
             references_v02=references[:3]+[str(ART/name/'v01_20261123'/source.name)] if slug=='peizhaoheng' else [],
             prompt_files=['../prompt-v01.txt','../prompt-v02.txt'] if slug=='peizhaoheng' else ['../prompt-v01.txt'],
             downloads=str(target) if downloads else 'pending'))


def build(dialogue_only=True):
    document = ['# 青岚宗三堂｜纯聊天与新增人物', '',
                '2026-11-23。按用户要求，执事堂、戒律堂、外事堂首版仅提供聊天。执事堂沿用沈知州；戒律堂与外事堂新增以下两位人物与头像，姓名及外貌为本轮设计，待用户视觉审阅。当前不追加交易、领任务、寄信结算、贡献或处罚功能。', '',
                '复用已有聊天记录与三话题机制，每人首次招呼＋三个短话题，无定时回访。执事堂4-10登记仍优先，完成后再次点击才打开日常聊天；不改变主线进度。所有括号旁白由主角显示。', '']
    paths=[]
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
        if dialogue_only: continue
        ep=f'data/map_events/qinglanzong_chat_{spec["node"]}.json'
        event=dict(id=f'base.map_event.qinglanzong.chat_{slug}',type='conversation',point_id=f'base.map.quyu.qinglanzong.point.{spec["node"]}',
                   trigger='click',title=spec['hall'],description=f'{spec["name"]} · {spec["hall"]}堂主',leave_label='告辞',dialogue=f'res://data/dialogues/{slug}.json',
                   presentation=dict(background='res://assets/tanchuang-tongyong-zongmenshangpu-chat.webp',illustration=portrait,frame='',simple_chat=True))
        dump(ROOT/ep,event); paths.append('res://'+ep)
        document += [f'## {spec["hall"]}｜{spec["name"]}', '',f'节点：{spec["node"].upper()}。'+spec['bio'],'']
        for title,rows in [('初次招呼',spec['welcome'])]+[(label,rows) for _,label,rows in spec['topics']]:
            document += ['### '+title,'']
            for who,line in rows: document += [f'**{"主角" if who=="player" else spec["name"]}：**'+line,'']
        if spec.get('registered_chat_extra'):
            document += ['### 登记后的兄弟闲谈补充','']
            for who,line in spec['registered_chat_extra']: document += [f'**{"主角" if who=="player" else spec["name"]}：**'+line,'']
        if slug=='fangzhili': document += ['完成4-10登记后的首次招呼使用“手续已经办妥了。还有哪处没弄清楚？”分支，不重复向已办理过登记的玩家自我介绍。','']
    if dialogue_only: return
    p=ROOT/'data/maps/qinglanzong.json'; d=json.loads(p.read_text(encoding='utf-8'))
    d['event_files'] += [v for v in paths if v not in d['event_files']]; dump(p,d)
    document += ['## 头像与交付','',
                 '- 裴照衡采用v02，v01原图保留；温见溪为v01。两张1254²原稿与完整提示词位于人物头像/青岚宗各自目录。',
                 '- 下载PNG与接入WebP均从原稿宽高各40%导出为502²；无裁切，原图不动。采用精细半写实国风标准，参考现用谢云舒、陆怀真／苏清禾、母亲与青岚宗实景。',
                 '- 聊天页左侧显示完整正方形头像，右侧三话题；不把头像拉伸成全身插图，不新增logo。',
                 '- 人物不自动知晓玩家支线经历，不揭露《借来的仙名》宗内幕后人物；戒律堂对白是处事建议，未新增系统处罚。','',
                 '验证结果见PROJECT_PROGRESS最新条目；真实存档不修改。','']
    (ROOT/'docs/qinglanzong-three-halls-chat.md').write_text('\n'.join(document),encoding='utf-8')


if __name__=='__main__':
    # The original import also wrote early map layouts and artwork. Keep it opt-in.
    if '--downloads' in sys.argv:
        portraits(True)
    elif '--initial-import' in sys.argv:
        portraits()
        build(dialogue_only=False)
    else:
        build()

# 其余既有对白复审｜措辞与男女主语气建议

2026-12-02。**状态：用户已批准，34组改句与纯动作旁白归属均已接入。**[正式实施与585项验证](remaining-dialogue-integration-20261202.md)。下表“当前原句／建议”保留审阅时的改前／改后对照。青岚宗上一轮已获批准的修改已经接入，见[实施记录](qinglanzong-dialogue-integration-20261202.md)。本稿承接“其余已有对话全部再过一遍”，与上一轮已采用范围分开记录。

## 审阅结论

本轮提炼34组建议。较明显的问题是答非所问、重复提问、对常识或他人本领无端惊讶，以及本来已经有温度的收尾又加一句道理。不是每句话都需要改，人物可以说简短的话，也可以在熟人面前开玩笑。

男女主的性格只作适度区分：男主可以更利落、直接接话，女主在少数亲近或关心人的地方说得柔和一些。两者都能主动、判断、调侃，也都懂得关心人；不把女主写得处处客气、退让。本稿6组、7个位置提供不同版本，其余共用。此前已确认的女主7组9处台词继续保留。

## 改前／改后

下表句位按审阅时JSON的一基顺序。NPC条目默认使用完整稳定ID；条件分支若原句相同一并列出。表中“建议共用”包括NPC台词和男女皆适用的主角句。“男／女”只用于确有语气差异的主角句。没有表明删除的句子均原位替换，不改变句数。

### 01．母亲教引气：接住“娘陪你学”，不再重复没看懂

前面已说过薄册看不明白。这里应回应娘愿意陪着学，让亲近感自然落下来；主线与母亲弹窗同句一起处理。

| 位置 | 当前原句 | 建议 |
| --- | --- | --- |
| [mother](../data/dialogues/mother.json)<br>base.dialogue.mother.cultivation 第10句 | 我想学。光看这书，好些地方心里都没底。 | 男主：嗯，娘，你教教我吧。<br>女主：嗯。有你陪着，我心里也踏实些。 |
| [homecoming_story](../data/quests/homecoming_story.json)<br>scenes/guidance/lines/第10句 | 我想学。光看这书，好些地方心里都没底。 | 男主：嗯，娘，你教教我吧。<br>女主：嗯。有你陪着，我心里也踏实些。 |

### 02．突破成功：别连续叮嘱两遍“起来慢些”

第18句已经提醒起身慢些；吃饭时直接接娘去盛饭，保留关心而不重复。

| 位置 | 当前原句 | 建议 |
| --- | --- | --- |
| [homecoming_story](../data/quests/homecoming_story.json)<br>scenes/rejoice/lines/第20句 | 饭还温着呢。起来慢些，娘去给你盛。😊 | 建议共用：饭还温着呢，正好吃。娘去给你盛。😊 |

### 03．苏清禾补衣袖：把“跟你学的”改成被你惹得操心

上一句说她像叶伯，不是像主角。“跟你学的”接错了对象。

| 位置 | 当前原句 | 建议 |
| --- | --- | --- |
| [suqinghe](../data/dialogues/suqinghe.json)<br>base.dialogue.suqinghe.visit.02 第9句 | 那也是跟你学的。谁让你总叫人操心。 | 建议共用：还不是被你磨出来的。谁让你总叫人操心。 |

### 04．苏清禾学医：问她的初衷，别像在质疑选择

“辛苦，怎么还想学医”容易读成不理解她。男女都关心她，问法可以略有不同。

| 位置 | 当前原句 | 建议 |
| --- | --- | --- |
| [suqinghe](../data/dialogues/suqinghe.json)<br>base.dialogue.suqinghe.visit.05 第3句 | 那你当初怎么还想学医？ | 男主：你当初是怎么想着学医的？<br>女主：清禾姐，你是从什么时候开始想学医的？ |

### 05．苏清禾与陆丹师：主角能听懂医案，不贬低她的本事

主角本就在药铺学过，不必对记录不确定之处、两位医者互相请教都惊讶。结尾接“都忘了吃饭”的玩笑，也不再装作刚知道她会忙过饭点。

| 位置 | 当前原句 | 建议 |
| --- | --- | --- |
| [suqinghe](../data/dialogues/suqinghe.json)<br>base.dialogue.suqinghe.medical.lu_followup 第5句 | 连拿不准的也记？ | 建议共用：拿不准的，也留着以后对照？ |
| [suqinghe](../data/dialogues/suqinghe.json)<br>base.dialogue.suqinghe.medical.lu_followup 第6句 | 当然要记。若只留下顺利的地方，往后再看，还以为每次都那么顺当呢。 | 建议共用：嗯。若只留下顺利的地方，往后再看，还以为每次都那么顺当呢。 |
| [suqinghe](../data/dialogues/suqinghe.json)<br>base.dialogue.suqinghe.medical.lu_followup 第8句 | 他懂得那么多，也会向你问这些？ | 建议共用：他还会特意过来和你一起看？ |
| [suqinghe](../data/dialogues/suqinghe.json)<br>base.dialogue.suqinghe.medical.lu_followup 第13句 | 原来清禾姐也有忘记饭点的时候。 | 建议共用：这回可不能只说我忘了吃饭了。 |

### 06．叶松年旧药秤：承认念旧，不无端惊讶

“您也会舍不得旧东西”把老人写得像平日毫无人情。保留旧秤只作念想、不再称药的说明。

| 位置 | 当前原句 | 建议 |
| --- | --- | --- |
| [yesongnian](../data/dialogues/yesongnian.json)<br>base.dialogue.yesongnian.revisit.02 第6句 | 原来您也会舍不得旧东西。 | 男主：这可是铺里的老伙计了。<br>女主：难怪舍不得，它陪您这么多年了。 |

### 07．叶松年看街灯：认真回应，不用“以后就懂”挡回去

老人说的是多年生活的踏实感。让主角试着理解，老人再具体回答，最后的“有人等着”才有着落。

| 位置 | 当前原句 | 建议 |
| --- | --- | --- |
| [yesongnian](../data/dialogues/yesongnian.json)<br>base.dialogue.yesongnian.revisit.04 第6句 | 这有什么特别的？ | 建议共用：看见大家都忙完回家了，心里就踏实？ |
| [yesongnian](../data/dialogues/yesongnian.json)<br>base.dialogue.yesongnian.revisit.04 第7句 | 等你以后走过的地方多了，就明白了。 | 建议共用：是啊。白日里各忙各的，到了这时候，街上有饭香，有人隔着门喊孩子回家。听着就安心。 |

### 08．叶松年年轻时：修掉拗口问句和空泛捧哏

去掉“怎么从来没怎么”的重复；不再用“您还吃过亏？”硬制造惊讶。

| 位置 | 当前原句 | 建议 |
| --- | --- | --- |
| [yesongnian](../data/dialogues/yesongnian.json)<br>base.dialogue.yesongnian.revisit.05 第4句 | 真的？您怎么从来没怎么说过？ | 建议共用：以前怎么没听您说过？ |
| [yesongnian](../data/dialogues/yesongnian.json)<br>base.dialogue.yesongnian.revisit.05 第7句 | 您还吃过亏？ | 建议共用：这么说，您那时也没少走弯路？ |
| [yesongnian](../data/dialogues/yesongnian.json)<br>base.dialogue.yesongnian.revisit.05 第8句 | 你以为呢？ | 建议共用：可不是。 |

### 09．谢云舒的理想：回答要对上问题

问“想自己开商铺吗”，应答“想”，不能答“是真的”。

| 位置 | 当前原句 | 建议 |
| --- | --- | --- |
| [xieyunshu](../data/dialogues/xieyunshu.json)<br>base.dialogue.xieyunshu.chat.02 第2句 | 当然是真的。 | 建议共用：当然想呀。 |

### 10．谢云舒听水声：顺着她的感受问

不把喜欢听水声当作需要解释的怪事，顺着她故乡靠海的线索接话。

| 位置 | 当前原句 | 建议 |
| --- | --- | --- |
| [xieyunshu](../data/dialogues/xieyunshu.json)<br>base.dialogue.xieyunshu.visit.03 第4句 | 听水声有什么特别的？ | 建议共用：和你家那边的海浪声不一样吧？ |

### 11．谢云舒辨货：留住认真，也留住她的俏皮

前面已解释“纹样不同不等于作用不同”，结尾无需再讲一轮观察与猜测的原则。以熟人间的玩笑收尾。

| 位置 | 当前原句 | 建议 |
| --- | --- | --- |
| [xieyunshu](../data/dialogues/xieyunshu.json)<br>base.dialogue.xieyunshu.shop.02 第11句 | 你倒分得挺清楚。 | 男主：还以为你要拿它们考我，哪件更好呢。<br>女主：我还等着你告诉我，哪件更好呢。 |
| [xieyunshu](../data/dialogues/xieyunshu.json)<br>base.dialogue.xieyunshu.shop.02 第12句 | 当然。眼力好，可不能连自己看见的和自己猜的都混在一起。 | 建议共用：这可不能乱夸。你真买回去，发现只多了一道花纹，还不得回来找我？🙂 |

### 12．韩铁山器具心得：说的是阵盘配置，不是行囊装载

后面谈体力、格子与防具，开头却说往行囊里放兵器，会混淆携带与上阵。这里同时改善措辞和意思准确性。

| 位置 | 当前原句 | 建议 |
| --- | --- | --- |
| [hantieshan](../data/dialogues/hantieshan.json)<br>base.dialogue.hantieshan.equipment.01 第1句 | 韩师傅，行囊里多放几件兵器，进山是不是更稳妥？ | 建议共用：韩师傅，阵盘上多放几件兵器，进山是不是更稳妥？ |
| [hantieshan](../data/dialogues/hantieshan.json)<br>base.dialogue.hantieshan.equipment.02 第5句 | 我回头也得仔细检查一下自己的行囊。 | 建议共用：我回头再看看阵盘，兵器和防具得一起配。 |

### 13．韩铁山炉边闲聊：不让主角问铁匠夏天是否烧炉

保留韩师傅朴实的冷幽默，把接话改成关心高温下干活的辛苦。男女版本都接得上最后“我又不是铁打的”。

| 位置 | 当前原句 | 建议 |
| --- | --- | --- |
| [hantieshan](../data/dialogues/hantieshan.json)<br>base.dialogue.hantieshan.chat.01 第9句 | 夏天也这么烧？ | 建议共用：夏天守着这炉子，更难熬吧？ |
| [hantieshan](../data/dialogues/hantieshan.json)<br>base.dialogue.hantieshan.chat.01 第10句 | 不烧炉子，打什么铁？ | 建议共用：夏天就更热了，一天下来，衣裳能拧出水。 |
| [hantieshan](../data/dialogues/hantieshan.json)<br>base.dialogue.hantieshan.chat.01 第11句 | 那倒也是。 | 建议共用：那可不能一直守着。 |
| [hantieshan](../data/dialogues/hantieshan.json)<br>base.dialogue.hantieshan.chat.01 第12句 | 不过夏天也得歇口气。烧铁可以，不能把自己也给烧糊了。 | 建议共用：所以也得歇口气。烧铁可以，不能把自己也给烧糊了。 |
| [hantieshan](../data/dialogues/hantieshan.json)<br>base.dialogue.hantieshan.chat.01 第13句 | 哈哈，韩师傅，您也会开玩笑。 | 男主：我还当您真不怕热呢。😄<br>女主：听您这么说，我就放心了，还怕您忙起来不肯歇呢。 |

### 14．韩铁山修锅盖：补清热汤在锅里

原句主语一路是盖子，接“盛着热汤”容易误读。

| 位置 | 当前原句 | 建议 |
| --- | --- | --- |
| [hantieshan](../data/dialogues/hantieshan.json)<br>base.dialogue.hantieshan.visit.04 第4句 | 提手松了。盖子又沉，盛着热汤的时候脱了手，可不是闹着玩的。 | 建议共用：提手松了。锅里盛着热汤，揭盖时脱了手，可不是闹着玩的。 |

### 15．钱万顺的口音：听出来，不是消息灵通

主角明确是从口音猜出他来自外地，掌柜应接这个观察。

| 位置 | 当前原句 | 建议 |
| --- | --- | --- |
| [qianwanshun](../data/dialogues/qianwanshun.json)<br>base.dialogue.qianwanshun.tianhe.01 第2句 | 哟，你消息倒挺灵通。 | 建议共用：哟，这也叫你听出来了。 |

### 16．钱万顺说名字：接个玩笑，不复述“原来也不顺”

前面已经讲了赔钱与吃苦，主角可顺着名字打趣，掌柜仍接“名字是家里盼个好”。

| 位置 | 当前原句 | 建议 |
| --- | --- | --- |
| [qianwanshun](../data/dialogues/qianwanshun.json)<br>base.dialogue.qianwanshun.chat.01 第7句 | 听着这么吉利，原来也免不了有不顺的时候。 | 建议共用：看来这名字，也没替您少操心。 |

### 17．钱万顺算盘：问经历，不再“您也会犯错？”

把空泛惊讶变成有兴趣听一次具体经历。

| 位置 | 当前原句 | 建议 |
| --- | --- | --- |
| [qianwanshun](../data/dialogues/qianwanshun.json)<br>base.dialogue.qianwanshun.visit.01 第2句 | 您也会算错账？ | 建议共用：哪一笔账，让您记到现在？ |
| [qianwanshun](../data/dialogues/qianwanshun.json)<br>base.dialogue.qianwanshun.visit.01 第3句 | 怎么不会？ | 建议共用：有啊，至今想起来还心疼。 |

### 18．钱万顺朋友话题：不要凭空还有一件正事

这一段本来就是主角问他交朋友，末尾反问“方才想问什么”“正事岔过去”不成立。自然把话头交回主角。

| 位置 | 当前原句 | 建议 |
| --- | --- | --- |
| [qianwanshun](../data/dialogues/qianwanshun.json)<br>base.dialogue.qianwanshun.visit.06 第10句 | 对了，你方才想问什么？光听我说了，倒把正事岔过去了。 | 建议共用：光顾着说我了。你这阵子在忙什么，也跟我说说？ |

### 19．陆怀真灵材：主角听懂了，不连续反问同一个结论

已说明珍贵材料未必适合方子，接下来由主角说出理解，NPC再补药性区别。

| 位置 | 当前原句 | 建议 |
| --- | --- | --- |
| [luhuaizhen](../data/dialogues/luhuaizhen.json)<br>base.dialogue.luhuaizhen.alchemy.02 第9句 | 这么说，贵的不一定有用？ | 建议共用：得看方子需要什么，不能只看价钱。 |
| [luhuaizhen](../data/dialogues/luhuaizhen.json)<br>base.dialogue.luhuaizhen.alchemy.02 第10句 | 要看用在何处。 | 建议共用：正是。 |

### 20．陆怀真再谈功法：回答主角选的“后一个”

已问是入门要求不清，还是不知哪门适合；主角明确选后者，下一句却又讲入门要求。仅改review分支，首次教学保留。

| 位置 | 当前原句 | 建议 |
| --- | --- | --- |
| [luhuaizhen](../data/dialogues/luhuaizhen.json)<br>base.dialogue.luhuaizhen.cultivation.review 第4句 | 那就先看功法的入门要求。灵根是否合适，需要什么根基，这些比名字听着厉不厉害更要紧。 | 建议共用：那就看你眼下缺什么。想练的功法能帮上什么，消耗又能不能支撑，放在一起想。 |

### 21．陆怀真讲修炼消耗：主角刚发现的问题，不要马上再问一遍

开头主角已说转得快、消耗也快，第4句又问“还要看消耗？”显得没听懂自己的话。

| 位置 | 当前原句 | 建议 |
| --- | --- | --- |
| [luhuaizhen](../data/dialogues/luhuaizhen.json)<br>base.dialogue.luhuaizhen.cultivation.03 第4句 | 还要看消耗？ | 建议共用：我只顾着看转得快，没留意还能撑多久。 |

### 22．陆怀真的炼丹房：不再惊讶丹师也要做买卖

主角在镇上生活多年，炼丹房出售丹药并不陌生。把对话改成材料开销的实际话题，保留常用丹药惠及乡邻的后半段。

| 位置 | 当前原句 | 建议 |
| --- | --- | --- |
| [luhuaizhen](../data/dialogues/luhuaizhen.json)<br>base.dialogue.luhuaizhen.chat.01 第4句 | 原来炼丹房也做买卖。 | 建议共用：那这炉火一开，也得算着用料和开销。 |
| [luhuaizhen](../data/dialogues/luhuaizhen.json)<br>base.dialogue.luhuaizhen.chat.01 第5句 | 若只顾着炼丹，不管药材从何处来、日常开销从何处出，这炉火也烧不了多久。 | 建议共用：是啊。炼一炉要用多少药、花多少灵石，心里总得有数。 |
| [luhuaizhen](../data/dialogues/luhuaizhen.json)<br>base.dialogue.luhuaizhen.chat.01 第6句 | 我还以为修仙的人都不怎么在意钱财。 | 建议共用：修士要花灵石的地方，看来也不少。 |
| [luhuaizhen](../data/dialogues/luhuaizhen.json)<br>base.dialogue.luhuaizhen.chat.01 第8句 | 更何况，你若想炼一炉丹，先得有药材吧？ | 建议共用：有些稀罕材料，一时还不一定买得着。 |

### 23．陆怀真与清禾：两人的长处不同，不是她不配提意见

与清禾那边的同一话题同步，避免“您炼的丹药，还要听她说？”带出轻视。结尾夸奖没被听见的笑话保留。

| 位置 | 当前原句 | 建议 |
| --- | --- | --- |
| [luhuaizhen](../data/dialogues/luhuaizhen.json)<br>base.dialogue.luhuaizhen.visit.03 第3句 | 您炼出来的丹药，还需要听她怎么说？ | 男主：她的记录，也能帮您琢磨丹方？<br>女主：原来她记的那些医案，也能帮上您的忙？ |
| [luhuaizhen](../data/dialogues/luhuaizhen.json)<br>base.dialogue.luhuaizhen.visit.03 第5句 | 我还以为都是她向您请教。 | 建议共用：这么说，丹药出炉了，也还得接着留心。 |
| [luhuaizhen](../data/dialogues/luhuaizhen.json)<br>base.dialogue.luhuaizhen.visit.03 第6句 | 我也会问她。不能因为丹药是自己炼的，就把后面的事都当成理所当然。 | 建议共用：嗯，我也会问她。药用下去究竟怎样，不能只凭自己估摸。 |

### 24．陆怀真谈珍材：少一句无端捧高，修顺“错过过”

“不好答”并不等于“想不出来”。接成对问题的理解，也保留他不愿细说旧事的余地。

| 位置 | 当前原句 | 建议 |
| --- | --- | --- |
| [luhuaizhen](../data/dialogues/luhuaizhen.json)<br>base.dialogue.luhuaizhen.visit.05 第3句 | 连您也想不出来？ | 建议共用：是因为要看拿它做什么？ |
| [luhuaizhen](../data/dialogues/luhuaizhen.json)<br>base.dialogue.luhuaizhen.visit.05 第4句 | 不是想不出来，而是不同的人，缺的东西也不一样。 | 建议共用：也得看是谁在找。每个人缺的东西不一样。 |
| [luhuaizhen](../data/dialogues/luhuaizhen.json)<br>base.dialogue.luhuaizhen.visit.05 第10句 | 找到过一些，也错过过一些。 | 建议共用：找到过一些，也错过了一些。 |

### 25．佟婉棠客栈近况：不把留意客人感受说成多此一举

主角可以好奇常住的人与初来客人看到的不同，不必用反问否定；“亲自上楼”也不需要被当成稀奇的事。

| 位置 | 当前原句 | 建议 |
| --- | --- | --- |
| [tongwantang](../data/dialogues/tongwantang.json)<br>base.dialogue.tongwantang.inn.01 第4句 | 这些您自己不也看得见？ | 建议共用：客人头一回来，看见的还和您不一样？ |
| [tongwantang](../data/dialogues/tongwantang.json)<br>base.dialogue.tongwantang.inn.01 第8句 | 怪不得您有时还亲自上楼瞧。 | 建议共用：怪不得客房收拾完了，您还会上楼再看一遍。 |

### 26．佟婉棠讲休养：少一点功能分类口吻

保留客栈休养与医馆诊治的区别，用正常交谈来说明。

| 位置 | 当前原句 | 建议 |
| --- | --- | --- |
| [tongwantang](../data/dialogues/tongwantang.json)<br>base.dialogue.tongwantang.inn.02 第9句 | 一个是有地方休养，一个是替人诊治。 | 建议共用：歇养归歇养，真有病症，还是得去医馆。 |
| [tongwantang](../data/dialogues/tongwantang.json)<br>base.dialogue.tongwantang.inn.02 第10句 | 对。我把住的地方安排好，医馆的事交给大夫，各做各擅长的。 | 建议共用：是呀。我这儿能让你住得舒坦，诊治的事还得听大夫的。 |

### 27．佟婉棠和方师傅：从尝菜的日常收尾

聊到夫妻如何说真话，不必最后升成一句“过日子”的总论。仍回到方师傅愿意认真试菜这件事。

| 位置 | 当前原句 | 建议 |
| --- | --- | --- |
| [tongwantang](../data/dialogues/tongwantang.json)<br>base.dialogue.tongwantang.visit.04 第13句 | 过日子嘛，各有各的脾气，能一起把事做好，比什么都强。 | 建议共用：他问我味道，我就照实说。他琢磨了半天，我总不能只回一句“都好”。 |

### 28．佟婉棠记得让路：让主角也懂得小事的分量

“连这种小事都记着”与此段要表达的体贴相反，“搭一点方便”也不顺口。

| 位置 | 当前原句 | 建议 |
| --- | --- | --- |
| [tongwantang](../data/dialogues/tongwantang.json)<br>base.dialogue.tongwantang.visit.07 第6句 | 您连这种小事都记着？ | 建议共用：忙的时候，有人让开这么一下，能省不少事吧？ |
| [tongwantang](../data/dialogues/tongwantang.json)<br>base.dialogue.tongwantang.visit.07 第7句 | 忙的时候，有人肯顺手搭一点方便，自己会知道。 | 建议共用：是啊。端着一盆热汤，最怕转身时撞着人。 |

### 29．主线一交药：连续两次道谢可以收一处

第7句刚谢过叶伯，第11句接收工钱与收篓即可，保留勤快熟悉的关系。

| 位置 | 当前原句 | 建议 |
| --- | --- | --- |
| [prologue_story](../data/quests/prologue_story.json)<br>scenes/returning/lines/第11句 | 谢谢叶伯。我把篓子收好就来。 | 建议共用：好，我把篓子收好就来。 |

### 30．主线二初见伤者：直接回应眼前的伤势

已经看见年轻人按着渗血处，不需要问“是你受伤了？”；惊讶应落在伤重与宗门身份上。

| 位置 | 当前原句 | 建议 |
| --- | --- | --- |
| [river_story](../data/quests/river_story.json)<br>scenes/injured/lines/第3句 | 是你受伤了？这身衣服……你是青岚宗的？ | 建议共用：伤得这么重……这身衣服，你是青岚宗的弟子？ |

### 31．主线四问信牌：不忘记前面已知的入门考核

主角刚向母亲和清禾说过要考核，却又问“拿牌子就能入宗”并被解释不是免考。改问后续安排，三种驻点分支同步。

| 位置 | 当前原句 | 建议 |
| --- | --- | --- |
| [qinglan_departure](../data/quests/qinglan_departure.json)<br>scenes/outpost_new/lines/第14句<br>scenes/outpost_known/lines/第13句<br>scenes/outpost_after_outing/lines/第13句 | 拿着它就能入宗了？ | 建议共用：拿着牌子见过沈师兄，接下来怎么安排？ |
| [qinglan_departure](../data/quests/qinglan_departure.json)<br>scenes/outpost_new/lines/第15句<br>scenes/outpost_known/lines/第14句<br>scenes/outpost_after_outing/lines/第14句 | 能去找他，可不是免考。先验明身份，再到考核台试一场。过了，才登记入门。 | 建议共用：还得过入门考核。验明身份、见过沈师兄后，就去考核台。考过了，再登记入门。 |

### 32．医馆备药交付：药已交过，不再让主角“交给我”

第3句交药，第5句清禾已收进药篮；收钱后再说“交给我吧”会让动作倒退。

| 位置 | 当前原句 | 建议 |
| --- | --- | --- |
| [clinic_herbs](../data/quests/clinic_herbs.json)<br>scenes/delivery/lines/第10句 | 好，药钱我收好了。 | 建议共用：好，那我收下了。 |
| [clinic_herbs](../data/quests/clinic_herbs.json)<br>scenes/delivery/lines/第11句 | 嗯，交给我吧。你有事就先去忙。 | 建议共用：这下药备够了。你有事就先去忙吧。 |

### 33．潮痕旧记：保留辨认原则，不预先责备主角会编造

主角前面一直认真描摹、请教，没有胡编的行为。许伯的提醒可以更像长辈鼓励。后句关于记朝向、核实旧路仍保留。

| 位置 | 当前原句 | 建议 |
| --- | --- | --- |
| [mountain_side_stories](../data/quests/mountain_side_stories.json)<br>quests/quest.prologue.chaohenjiuji/scenes/compile/lines/第7句 | 你以后要走的地方多，这本拿着。见到一处，记一处。认不出的先留着，别急着给它编个意思。 | 建议共用：你以后要走的地方多，这本拿着。见到一处，记一处。认不出的先留着，往后再慢慢打听。 |

### 34．半日清闲的入宗后分支：不默认只在山上住了几日

玩家可能较晚才来继续人物任务。“这几日”换为日常适应情况，不改变任务顺序或相处氛围。

| 位置 | 当前原句 | 建议 |
| --- | --- | --- |
| [character_outings](../data/quests/character_outings.json)<br>quests/quest.character.banriqingxian/scenes/tree/variants/returned/lines/第6句 | 山上这几日，还习惯吗？ | 建议共用：在山上住着，还习惯吗？ |

## 保留的段落与理由

- **苏清禾人物任务**：邀约时误以为取药、浅水里玩耍、捞药篓丢鞋、打水漂输了还想再扔一次、回馆约下次，已有动作和接话，整段保留；女主也可以有不服输和开玩笑的一面。只调整入宗后版本的一处时间措辞。
- **谢云舒人物任务与借来的仙名**：灵力敏锐、触树与闭眼许愿、想多许几个愿、主动让主角请点心、没钱时她先付并要求下次补上，都保留。引路人不能被改成虚构宗门关系的纯骗子，宗内交易真相仍未公开，陆行远误以为避开骗局的理解保持。
- **杜家父子**：“又不是非得穿宗门衣服才能进家门”、父亲带衣鞋干粮、儿子愧疚并说交代好工作就回家，情绪成立，不再加一句人生总结。
- **白沙村与叠翠峰小支线**：许伯取网时谈父亲打结、旧凳修好后还工具、鹿窝与藤灵的观察，已有具体生活经验，保留。小狐狸阿璃的救助与放归也保留；尚未有的女孩阿璃独立对白不假作已审内容。
- **主线母子与河湾救人**：母亲不舍、赠200灵石和储物袋教学、沈砚舟归还玉佩后的回应、清禾分工救人等核心信息保留。医生会说必要的安排，长辈会有叮嘱，不把所有解释和提醒都删掉。
- **其他闲聊**：清禾多泡的茶、听脚步认人；叶伯多留的粥；云舒木船、小猫、画错萝卜和师姐玩笑；韩师傅小招牌、锅盖、收火；钱掌柜凳子和“稍等”；佟姐夫妻尝菜、清石客栈命名等可保留，未列出的原句不因同主题而一起替换。
- **信件与弹窗**：叶松年写给母亲的两页信、序章末两封家书、乡里互济三张小条子语气适合各自关系，保留。地图景物与战斗提示是说明文字，不强行改成NPC聊天。

## 后续储备对白与旁白归属

天河材料调查等内容已经存入NPC对白库，但依赖`base.story.tianhe.material_inquiry_assigned`等后续剧情标记；当前任务脚本／任务配置未查到设置该标记的流程。本轮已经读过，不能把它们说成序章已能触发的对白。现文反复强调“确认／凭据／不能只凭猜测”，功能边界成立，具体情境仍偏抽象。建议正式开发该任务、材料与证据确定后再一起写实，不在本次凭空编一批材料、嫌疑人或调查结果。

审阅时另有纯动作括号旁白挂在NPC说话人上，例如杜明川打开布包、清禾收药等；组件不会仅凭括号自动换成主角。现已采用[旁白归属清单](sources/remaining-dialogue-narration-20261202.json)的116处调整，统一为主角观察口吻并明确动作主体，另同步2处继承说话人的备用文本。保留括号和句数，未拆混合对白，已读游标、换图和物品交接时点保持；逐字段变更见正式实施清单。

## 覆盖范围与接入边界

| 范围 | 本轮核对内容 |
| --- | --- |
| 8个人物库 | 母亲、苏清禾、叶松年、谢云舒、韩铁山、钱万顺、陆怀真、佟婉棠；包含问候、首次聊天、回访、男女句、条件变体、后续储备段 |
| 主线一至四 | 采药晨起／交药，河湾救人／旧祠／阿璃，归家／引气，入宗前母亲与镇上告别；宗内20场承接上一轮审阅与本轮接入 |
| 全部现存支线／委托／人物任务 | 医馆备药、商路惊魂、河湾除患、取网、旧凳、鹿窝，杜家托付、借来的仙名、潮痕旧记、半日清闲、古树寄愿 |
| 非默认分支 | 延后邀请、没灵石请客、未做取网时先认刻痕、迟做任务、已知姓名／入宗后返镇等；重复分支同步列入原句位置 |
| 弹窗与文书 | 非宗内地图事件108条描述、土地庙3张小条子、叶松年两页信；主线末两封信与七峰见闻沿上一轮完整核对 |

数字按实际存储记录计算，含变体的重复句，不能当作一次游玩的对白量。NPC文本统计：韩铁山 235条、陆怀真 322条、母亲 136条、钱万顺 224条、苏清禾 358条、佟婉棠 266条、谢云舒 358条、叶松年 262条，共2161条（含性别替换字段）。

原句、JSON pointer和来源SHA已留在[机器清单](sources/remaining-dialogue-review-20261202.json)。提取时另外检查`shortfall_lines`、`unmet_lines`、`defer_lines`等82条文本，避免只读默认`lines`漏掉分支；主线一实际剧情读取`prologue_story.json`，叶松年人物库旧兼容委托段也纳入阅读。未新造未来人物对白。

本稿现已正式采用，对应正文与生成源已同步。NPC男女差异使用现有`text_female`，任务场景使用现有`female_lines`，显示前判断性别，历史与续读一致；不为单句改写另造平行任务。6组新男女句均使用已有支持的NPC或归家主线路径。其余共用句不新增性别判断。所有建议保持物品数量、奖励、地图节点、触发条件和剧情结局。

审阅阶段仅做静态校验；批准接入后另完成585项专项检查，0失败，详见[正式实施记录](remaining-dialogue-integration-20261202.md)。青岚宗上一轮1673项属于其独立历史验证；两轮均未改真实存档。

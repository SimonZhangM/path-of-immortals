# 青禾原晒场通路标注（2026-11-25）

- annotation.png：用户提供的4红圆／1红线原图，保持原字节。
- registration.json：用8个既有节点将2885×1649底图映射到截图，比例1.10983755，平移约(-484.8576,-658.5340)，最大拟合残差1.24截图px。
- before-plan.json：接入前26点25线源快照，用于保留既有点位与曲线的检查。
- 现行源：[路线计划](../qingheyuan-route-plan-annotated-20261119.json)，[生成器](../build_qingheyuan_layout.py)。运行布局scenes/maps/qingheyuan_layout.tscn。

N27与N30在红圈范围内对齐原R22／R08曲线，用Bezier分割保持旧路几何。其余两点及新路中间控制点依据截图红线换算。4点均为普通节点，未附加事件。

重建：`python docs/sources/build_qingheyuan_layout.py`；可传`--output <路径>`输出比较副本。配置含显式handles时使用记录的入／出控制柄，否则沿原自动切线规则。

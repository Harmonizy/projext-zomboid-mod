"""HARMONIE - Mercenary Is Life: Fitness pixel poses (our own art data).
Side or front view, a 32 x 32 art box, y down, the floor at y = 30, the
figure faces right. Joints: hd head, nk neck/shoulders, hp hip, e1/h1 near
elbow/hand, e2/h2 far, k1/f1 near knee/foot, k2/f2 far; optional t1/t2 hand
tips, o1/o2 toes. `a` = start (top), `b` = the hard end of a rep; a hold has
a == b. `prop`: box_feet / box_hands / wall. `mark`: a corner symbol."""

def P(**j): return j

STAND = P(hd=(16,5), nk=(16,9), hp=(16,18), e1=(17,13), h1=(17,17), e2=(15,13), h2=(15,17),
          k1=(17,24), f1=(17,30), k2=(15,24), f2=(15,30), o1=(20,30), o2=(18,30))
def mod(base, **ch):
    d = dict(base); d.update(ch); return d
def shift(base, dx=0, dy=0, keys=None):
    return {k: ((v[0] + dx, v[1] + dy) if (keys is None or k in keys) else v) for k, v in base.items()}

# push-up plank (on the hands) and its low point
PU_TOP = P(hd=(26,16), nk=(22,19), hp=(13,23), e1=(22,24), h1=(22,29), e2=(21,24), h2=(21,29),
           k1=(8,25), f1=(3,27), k2=(8,25), f2=(3,27), o1=(3,29), o2=(3,29))
PU_LOW = P(hd=(26,24), nk=(22,26), hp=(13,27), e1=(18,25), h1=(22,29), e2=(17,25), h2=(21,29),
           k1=(8,28), f1=(3,28), k2=(8,28), f2=(3,28), o1=(3,30), o2=(3,30))
# floor-lying, face down (prone) and face up (supine), head on the right
PRONE = P(hd=(27,26), nk=(23,27), hp=(13,28), e1=(19,28), h1=(15,28), e2=(19,28), h2=(15,28),
          k1=(8,29), f1=(2,29), k2=(8,29), f2=(2,29), o1=(1,27), o2=(1,27))
SUP = P(hd=(27,26), nk=(23,28), hp=(13,28), e1=(19,28), h1=(15,28), e2=(19,28), h2=(15,28),
        k1=(9,22), f1=(5,29), k2=(10,22), f2=(6,29), o1=(7,30), o2=(8,30))
SIDE_LY = P(hd=(27,25), nk=(23,26), hp=(13,27), e1=(26,28), h1=(29,29), e2=(20,25), h2=(16,26),
            k1=(8,28), f1=(2,28), k2=(8,29), f2=(2,29), o1=(1,27), o2=(1,28))
# front view standing (arms are left / right)
FRONT = P(hd=(16,5), nk=(16,9), hp=(16,18), e1=(12,13), h1=(11,17), e2=(20,13), h2=(21,17),
          k1=(14,24), f1=(14,30), k2=(18,24), f2=(18,30), o1=(12,30), o2=(20,30))

POSES = {
 "PushUp": dict(a=PU_TOP, b=PU_LOW),
 "DeclinePushUp": dict(a=shift(PU_TOP, 0, 0) | {"hp": (13,21), "k1": (8,21), "f1": (3,20), "k2": (8,21), "f2": (3,20), "o1": (3,21), "o2": (3,21), "nk": (22,18), "hd": (26,15)},
                       b=PU_LOW | {"hp": (13,25), "k1": (8,23), "f1": (3,20), "k2": (8,23), "f2": (3,20), "o1": (3,21), "o2": (3,21)}, prop="box_feet"),
 "InclinePushUp": dict(a=PU_TOP | {"nk": (22,15), "hd": (26,12), "e1": (23,19), "h1": (23,23), "e2": (22,19), "h2": (22,23), "hp": (13,22)},
                       b=PU_LOW | {"nk": (21,20), "hd": (25,18), "e1": (18,21), "h1": (23,23), "e2": (17,21), "h2": (22,23), "hp": (12,25)}, prop="box_hands"),
 "WidePushUp": dict(a=PU_TOP, b=PU_LOW, mark="wide"),
 "DiamondPushUp": dict(a=PU_TOP, b=PU_LOW, mark="diamond"),
 "CloseGripPushUp": dict(a=PU_TOP, b=PU_LOW, mark="close"),
 "PikePushUp": dict(a=P(hd=(24,24), nk=(21,21), hp=(14,13), e1=(23,25), h1=(24,29), e2=(22,25), h2=(23,29), k1=(10,21), f1=(6,29), k2=(10,21), f2=(6,29), o1=(5,30), o2=(5,30)),
                    b=P(hd=(24,28), nk=(21,25), hp=(14,15), e1=(19,24), h1=(24,29), e2=(18,24), h2=(23,29), k1=(10,22), f1=(6,29), k2=(10,22), f2=(6,29), o1=(5,30), o2=(5,30))),
 "ScapularPushUp": dict(a=PU_TOP, b=shift(PU_TOP, 0, 1, keys=("nk", "hd"))),
 "LateralRaise": dict(a=FRONT, b=FRONT | {"e1": (10,10), "h1": (5,10), "e2": (22,10), "h2": (27,10)}, front=True),
 "Shrug": dict(a=FRONT, b=FRONT | {"nk": (16,7), "e1": (12,12), "h1": (11,16), "e2": (20,12), "h2": (21,16)}, front=True),
 "Pulldown": dict(a=FRONT | {"e1": (12,4), "h1": (13,0), "e2": (20,4), "h2": (19,0)}, b=FRONT | {"e1": (10,12), "h1": (12,7), "e2": (22,12), "h2": (20,7)}, front=True),
 "BicepsCurl": dict(a=STAND, b=STAND | {"h1": (21,10), "h2": (19,10)}),
 "HammerCurl": dict(a=STAND, b=STAND | {"h1": (21,10), "h2": (19,10)}, mark="hammer"),
 "ReverseCurl": dict(a=STAND, b=STAND | {"h1": (21,10), "h2": (19,10)}, mark="reverse"),
 "OverheadExtension": dict(a=STAND | {"e1": (18,2), "h1": (13,6), "e2": (17,2), "h2": (12,6)}, b=STAND | {"e1": (18,2), "h1": (19,-2), "e2": (17,2), "h2": (18,-2)}),
 "WristFlexion": dict(a=STAND | {"e1": (17,13), "h1": (22,13), "t1": (25,14)}, b=STAND | {"e1": (17,13), "h1": (22,13), "t1": (24,10)}),
 "WristExtension": dict(a=STAND | {"e1": (17,13), "h1": (22,13), "t1": (25,12)}, b=STAND | {"e1": (17,13), "h1": (22,13), "t1": (24,16)}),
 "ReverseFly": dict(a=PRONE, b=PRONE | {"e1": (21,24), "h1": (18,21), "e2": (21,24), "h2": (18,21)}),
 "YRaise": dict(a=PRONE | {"e1": (27,28), "h1": (31,28), "e2": (27,28), "h2": (31,28)}, b=PRONE | {"e1": (27,25), "h1": (31,23), "e2": (27,25), "h2": (31,23)}),
 "TRaise": dict(a=PRONE | {"e1": (23,29), "h1": (23,29)}, b=PRONE | {"e1": (23,25), "h1": (23,22), "e2": (23,25), "h2": (23,22)}),
 "WRaise": dict(a=PRONE | {"e1": (21,28), "h1": (25,28)}, b=PRONE | {"e1": (20,24), "h1": (24,22), "e2": (20,24), "h2": (24,22)}),
 "ReverseSnowAngel": dict(a=PRONE | {"e1": (18,26), "h1": (14,26)}, b=PRONE | {"e1": (27,25), "h1": (31,24), "e2": (27,25), "h2": (31,24)}),
 "SupermanHold": dict(a=PRONE | {"hd": (27,24), "nk": (23,26), "e1": (27,24), "h1": (31,22), "e2": (27,24), "h2": (31,22), "k1": (8,27), "f1": (2,25), "k2": (8,27), "f2": (2,25), "o1": (1,24), "o2": (1,24)}, hold=True),
 "Crunch": dict(a=SUP | {"e1": (25,25), "h1": (27,23)}, b=SUP | {"nk": (21,24), "hd": (24,21), "e1": (22,20), "h1": (25,19), "e2": (22,20), "h2": (25,19)}),
 "ReverseCrunch": dict(a=SUP, b=SUP | {"hp": (14,27), "k1": (17,19), "f1": (12,19), "k2": (17,19), "f2": (12,19), "o1": (11,18), "o2": (11,18)}),
 "LegRaise": dict(a=SUP | {"k1": (8,28), "f1": (2,28), "k2": (8,28), "f2": (2,28), "o1": (1,26), "o2": (1,26)}, b=SUP | {"k1": (12,22), "f1": (11,15), "k2": (12,22), "f2": (11,15), "o1": (9,14), "o2": (9,14)}),
 "BicycleCrunch": dict(a=SUP | {"nk": (22,25), "hd": (25,23), "k1": (16,20), "f1": (12,20), "k2": (8,26), "f2": (3,27)}, b=SUP | {"nk": (22,25), "hd": (25,23), "k2": (16,20), "f2": (12,20), "k1": (8,26), "f1": (3,27)}),
 "DeadBug": dict(a=SUP | {"e1": (23,24), "h1": (23,19), "e2": (23,24), "h2": (23,19), "k1": (14,21), "f1": (9,21), "k2": (14,21), "f2": (9,21)},
                 b=SUP | {"e1": (27,27), "h1": (31,27), "e2": (23,24), "h2": (23,19), "k1": (8,27), "f1": (3,27), "k2": (14,21), "f2": (9,21)}),
 "HollowHold": dict(a=SUP | {"hp": (16,28), "nk": (23,25), "hd": (26,23), "e1": (27,23), "h1": (31,21), "e2": (27,23), "h2": (31,21), "k1": (10,26), "f1": (4,23), "k2": (10,26), "f2": (4,23), "o1": (3,22), "o2": (3,22)}, hold=True),
 "Plank": dict(a=P(hd=(26,21), nk=(22,23), hp=(13,25), e1=(22,29), h1=(27,29), e2=(21,29), h2=(26,29), k1=(8,26), f1=(3,28), k2=(8,26), f2=(3,28), o1=(3,30), o2=(3,30)), hold=True),
 "SidePlank": dict(a=P(hd=(26,15), nk=(23,18), hp=(14,23), e1=(23,29), h1=(28,29), e2=(18,19), h2=(14,22), k1=(8,26), f1=(3,29), k2=(8,25), f2=(3,28), o1=(2,30), o2=(2,29)), hold=True),
 "AbdominalBracing": dict(a=STAND | {"e1": (19,13), "h1": (18,16), "e2": (13,13), "h2": (15,16)}, hold=True, mark="core"),
 "Squat": dict(a=STAND | {"e1": (20,11), "h1": (24,11), "e2": (19,11), "h2": (23,11)},
               b=P(hd=(20,12), nk=(18,15), hp=(11,23), e1=(22,16), h1=(27,16), e2=(21,16), h2=(26,16), k1=(19,23), f1=(17,30), k2=(18,23), f2=(16,30), o1=(20,30), o2=(19,30))),
 "NarrowSquat": dict(a=STAND | {"e1": (20,11), "h1": (24,11), "e2": (19,11), "h2": (23,11)},
                     b=P(hd=(20,12), nk=(18,15), hp=(11,23), e1=(22,16), h1=(27,16), e2=(21,16), h2=(26,16), k1=(19,23), f1=(17,30), k2=(18,23), f2=(16,30), o1=(20,30), o2=(19,30)), mark="close"),
 "SumoSquat": dict(a=FRONT | {"k1": (12,24), "f1": (10,30), "k2": (20,24), "f2": (22,30), "o1": (8,30), "o2": (24,30), "e1": (14,13), "h1": (16,15), "e2": (18,13), "h2": (16,15)},
                   b=FRONT | {"hp": (16,22), "nk": (16,13), "hd": (16,9), "k1": (9,23), "f1": (10,30), "k2": (23,23), "f2": (22,30), "o1": (8,30), "o2": (24,30), "e1": (14,17), "h1": (16,19), "e2": (18,17), "h2": (16,19)}, front=True),
 "ForwardLunge": dict(a=STAND, b=P(hd=(16,10), nk=(16,14), hp=(15,22), e1=(17,18), h1=(17,22), e2=(15,18), h2=(15,22), k1=(22,23), f1=(22,30), k2=(11,28), f2=(6,29), o1=(25,30), o2=(5,30))),
 "ReverseLunge": dict(a=STAND, b=P(hd=(16,10), nk=(16,14), hp=(15,22), e1=(17,18), h1=(17,22), e2=(15,18), h2=(15,22), k1=(22,23), f1=(22,30), k2=(11,28), f2=(6,29), o1=(25,30), o2=(5,30)), mark="back"),
 "GluteBridge": dict(a=SUP, b=SUP | {"hp": (14,22), "k1": (9,21), "k2": (10,21)}),
 "SideLegRaise": dict(a=SIDE_LY, b=SIDE_LY | {"k1": (8,23), "f1": (3,19), "o1": (2,18)}),
 "HipAdduction": dict(a=SIDE_LY | {"k1": (11,24), "f1": (9,29)}, b=SIDE_LY | {"k1": (11,24), "f1": (9,29), "k2": (8,26), "f2": (3,24), "o2": (2,23)}),
 "SingleLegBalance": dict(a=STAND | {"k1": (20,20), "f1": (19,25), "o1": (21,25), "e1": (21,11), "h1": (25,10), "e2": (12,11), "h2": (8,10)}, hold=True),
 "GoodMorning": dict(a=STAND | {"e1": (20,8), "h1": (16,6), "e2": (19,8), "h2": (15,6)},
                     b=P(hd=(28,15), nk=(24,17), hp=(14,18), e1=(26,13), h1=(25,15), e2=(25,13), h2=(24,15), k1=(16,24), f1=(16,30), k2=(15,24), f2=(15,30), o1=(19,30), o2=(18,30))),
 "SingleLegHinge": dict(a=STAND, b=P(hd=(27,16), nk=(23,18), hp=(14,18), e1=(23,22), h1=(23,26), e2=(22,22), h2=(22,26), k1=(15,24), f1=(15,30), k2=(8,18), f2=(2,18), o1=(18,30), o2=(1,16))),
 "CalfRaise": dict(a=STAND, b=shift(STAND, 0, -2, keys=("hd", "nk", "hp", "e1", "h1", "e2", "h2", "k1", "k2")) | {"o1": (20,30), "o2": (18,30), "f1": (17,28), "f2": (15,28)}),
 "BentKneeCalfRaise": dict(a=STAND | {"k1": (19,24), "k2": (18,24), "hp": (16,19)}, b=shift(STAND | {"k1": (19,24), "k2": (18,24), "hp": (16,19)}, 0, -2, keys=("hd", "nk", "hp", "e1", "h1", "e2", "h2", "k1", "k2")) | {"f1": (17,28), "f2": (15,28)}),
 "ToeRaise": dict(a=STAND, b=STAND | {"o1": (19,27), "o2": (17,27)}),
 "WallSit": dict(a=P(hd=(8,8), nk=(8,12), hp=(8,21), e1=(10,16), h1=(13,20), e2=(9,16), h2=(12,20), k1=(17,21), f1=(17,30), k2=(16,21), f2=(16,30), o1=(20,30), o2=(19,30)), hold=True, prop="wall"),
 "Burpee": dict(a=STAND | {"e1": (19,6), "h1": (20,1), "e2": (17,6), "h2": (18,1)}, b=PU_TOP),
}
# the plank pose for the prone holds is above; every exercise listed?

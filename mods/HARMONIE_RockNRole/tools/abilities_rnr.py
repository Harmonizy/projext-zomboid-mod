# HARMONIE - ROCK N ROLE: one pixel picture for each of the 190 abilities.
#   python3 tools/abilities_rnr.py          (needs Pillow and numpy)
# writes 42/media/textures/HARMONIE_RNR/a_<profession>_<1-5>.png (128 x 128) and
# its twins a_..._m.png (64 x 64, dot for dot) and a_..._s.png (36 x 36).
# Then run node tools/art_rnr.cjs: it puts them, dim, into the wheel.
# The drawing code: pixel_rnr.py, the things: things_rnr.py.
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from pixel_rnr import Pic, save, tile  # noqa: E402
from things_rnr import *  # noqa: E402,F401,F403
import things_rnr as T  # noqa: E402

OUT = os.path.join(HERE, '..', '42', 'media', 'textures', 'HARMONIE_RNR')


def rays(p, x, y, r0, r1, n=8, mat='P', w=2.2, a0=0, a1=360, turn_=0):
    for i in range(n):
        a = math.radians(a0 + turn_ + (a1 - a0) * i / n)
        p.line([(x + r0 * math.cos(a), y + r0 * math.sin(a)), (x + r1 * math.cos(a), y + r1 * math.sin(a))], w, mat, v='flat', add=.2, line=False)


def many(f, p, spots, **k):
    for q in spots:
        f(p, *q, **k)


def sparks(p, *spots, mat='P'):
    for x, y, r in spots:
        p.spark(x, y, r, mat)


def dots(p, pts, r=1.6, mat='P'):
    for x, y in pts:
        p.ell(x, y, r, r, mat, line=False, add=.2)


@thing
def tin_(p):
    p.rect(-6, -7, 12, 16, 'steel', b=2)
    p.ell(0, -7, 6, 2.4, 'dark', v='flat')
    p.line([(-6, 2), (6, 2)], 3, 'P', **T.FL)


@thing
def shirt_(p):
    p.poly([(-9, -19), (9, -19), (22, -9), (16, 1), (12, -3), (12, 20), (-12, 20), (-12, -3), (-16, 1), (-22, -9)], 'P', b=3)
    p.ell(0, -19, 6, 4, 'dark', v='flat')


@thing
def _helmet(p, mat='iron'):
    p.ell(0, -4, 17, 14, mat, v='round')
    p.rect(-21, 1, 42, 6, mat, b=2)
    p.poly([(-6, -14), (6, -14), (4, -2), (-4, -2)], 'gold', b=2)


def helmet_(p, mat='iron'):
    _helmet(p, 0, -5, 1.0, mat=mat)


PIC = {
    # 1 lumberjack
    'wood_sense': lambda p: (tree(p, -5, -1, .88), magnifier(p, 9, 8, .62)),
    'efficient_chop': lambda p: (axe(p, -3, 0, .92, 35), arrow(p, 15, 12, .42, 180)),
    'clean_cut': lambda p: (log(p, 0, 11, .95), log(p, 0, -7, .80, -14), plus(p, 14, -14, .42, mat='gold')),
    'timber_line': lambda p: (tree(p, -14, -4, .58), tree(p, 14, -4, .58), tree(p, 0, -5, .78), axe(p, 1, 9, .62, 62)),
    'timber_rush': lambda p: (rays(p, 0, -2, 15, 23, 10, 'gold', 1.8), axe(p, 9, -1, .90, 38), axe(p, -9, -1, .90, -38, -1), log(p, 0, 14, .56)),
    # 2 furniture maker
    'appraisal': lambda p: (chair(p, -5, -1, .86), magnifier(p, 9, 7, .60)),
    'careful_removal': lambda p: (cabinet(p, 0, -6, .68), palm(p, -4, 13, .80), palm(p, 6, 13, .80, 0, -1)),
    'interior_design': lambda p: (crate(p, 0, 3, .78), arrow(p, 0, -17, .40), arrow(p, -19, 3, .36, -90), arrow(p, 19, 3, .36, 90)),
    'restoration': lambda p: (chair(p, -2, 1, .84), hammer(p, 12, -4, .56, 40), sparks(p, (-15, -12, 4), (17, 14, 3.4))),
    'masterpiece': lambda p: (bed(p, 0, 6, .88), crown(p, 0, -13, .50)),
    # 3 security guard
    'alertness': lambda p: (eye(p, 0, 6, .88), bang(p, 0, -14, .42), bang(p, -11, -11, .30, -18), bang(p, 11, -11, .30, 18)),
    'brace': lambda p: (palm(p, -5, 2, .96), speed(p, 13, 3, .56, 180), arrow(p, 15, 13, .34, 180)),
    'intercept': lambda p: (baton(p, -9, 2, .86, 24), palm(p, 7, 4, .74, 0, -1), burst(p, 13, -11, .44)),
    'composure': lambda p: (zombie(p, -14, 5, .46), zombie(p, 14, 5, .46), person(p, 0, 6, .78), pulse(p, 0, -17, .52)),
    'hold_the_line': lambda p: (baton(p, -2, -3, 1.0, 45), baton(p, 2, -3, 1.0, -45), shield(p, 0, 5, .62)),
    # 4 assault
    'magazine_awareness': lambda p: (magazine(p, -6, 0, .86, -8), eye(p, 9, 10, .52)),
    'combat_reload': lambda p: (turn(p, 0, 0, 1.05, 0, a0=-60, a1=200), magazine(p, 0, 0, .66)),
    'tactical_movement': lambda p: (runner(p, 2, -1, .90), magazine(p, 13, 9, .50, 12), speed(p, -14, 9, .54)),
    'danger_zone': lambda p: (boot(p, -6, 9, .66), crosshair(p, 4, -6, .74, 0, mat='gold'), pistol(p, 7, 7, .50)),
    'breach_and_clear': lambda p: (door(p, -5, 0, .86, 0), burst(p, 7, 0, .66, mat='fire'), smg(p, 6, 13, .56)),
    # 5 gunner
    'ballistics_check': lambda p: (rifle(p, -2, 7, .88, -8), p.line([(-18, -9), (18, -9)], 2, 'P', line=False), [p.line([(x, -13), (x, -5)], 2, 'P', line=False) for x in (-18, -6, 6, 18)], bullet(p, 7, -11, .34, 90)),
    'steady_hands': lambda p: (crosshair(p, 0, -4, .98, 0, mat='gold'), hand(p, 0, 7, .72)),
    'recoil_control': lambda p: (pistol(p, 2, 5, .84, -14), turn(p, -5, -12, .50, 0, a0=170, a1=330)),
    'battle_hardened': lambda p: (helmet_(p), pistol(p, 6, 11, .60), check(p, -14, 11, .36, mat='gold')),
    'deadeye': lambda p: (crosshair(p, 0, 0, 1.02, 0, mat='gold'), eye(p, 0, 0, .74)),
    # 6 hunter
    'sign_reading': lambda p: (paw(p, -5, 3, .80), clock(p, 11, -9, .50), deer(p, 12, 12, .34)),
    'held_breath': lambda p: (deer(p, -6, -2, .62), rifle(p, 3, 12, .74, -14), crosshair(p, -6, -3, .70, mat='gold')),
    'vital_spot': lambda p: (deer(p, -2, 1, .90), heart(p, -1, 6, .30), crosshair(p, -1, 6, .52, 0, mat='gold')),
    'clean_kill': lambda p: (rifle(p, 0, -8, .88, -6), hide(p, -5, 11, .52), steak(p, 11, 11, .46)),
    'trophy_hunt': lambda p: (shield(p, 0, 5, .80, mat='wood', mark=False), deer(p, 0, -3, .84), star(p, 0, 17, .30)),
    # 7 tracker
    'footprint_reading': lambda p: (paw(p, -7, -8, .56, -16), paw(p, 4, 8, .56, 14), magnifier(p, 11, -5, .52)),
    'sharp_tracker': lambda p: (paw(p, 0, 1, .56), magnifier(p, 2, 2, 1.02), plus(p, 14, -14, .36, mat='gold')),
    'trail_analysis': lambda p: (snare(p, -5, -1, .84), bars(p, 11, 9, .48, mat='gold')),
    'wildlife_map': lambda p: (map_(p, 0, 1, .96, mark=False), paw(p, -7, 6, .32), paw(p, 1, 0, .32), paw(p, 9, -7, .32)),
    'hunting_ground': lambda p: (p.ell(0, 9, 22, 12, 'green', b=3), snare(p, -10, -3, .54), snare(p, 11, -3, .54, 0, -1), paw(p, 0, 9, .52, mat='gold')),
    # 8 trapmaker
    'trap_inspection': lambda p: (jaw(p, -2, 5, .90), magnifier(p, 9, -5, .58)),
    'knot_mastery': lambda p: (knot(p, 0, 0, .96),),
    'double_trigger': lambda p: (jaw(p, -7, -5, .60), jaw(p, 7, 9, .60), turn(p, 9, -10, .50, mat='gold')),
    'alarm_system': lambda p: (p.line([(-22, -9), (0, -4), (22, -9)], 1.8, 'hay'), many(tin_, p, [(-9, 3), (8, 4)]), waves(p, 0, 17, .44, -90), bang(p, 0, -15, .36)),
    'live_capture': lambda p: (rabbit(p, 0, 2, .66), [p.line([(x, -14), (x, 14)], 1.8, 'steel') for x in (-17, -8.5, 0, 8.5, 17)], p.rect(-20, 13, 40, 6, 'wood'), p.rect(-20, -18, 40, 6, 'P')),
    # 9 leatherworker
    'leather_grading': lambda p: (hide(p, -2, -1, .92), tag(p, 11, -12, .62), [star(p, x, 13, .24) for x in (-9, 0, 9)]),
    'careful_skinning': lambda p: (hide(p, -3, 2, .88), knife(p, 8, -5, .72, 40)),
    'fine_tanning': lambda p: (hide(p, 0, 0, .96, 0, mat='hay'), sparks(p, (-9, -8, 5), (9, 8, 4), mat='gold'), drop(p, 12, -10, .42)),
    'leather_lining': lambda p: (shirt_(p), hide(p, 0, 5, .50), needle(p, 12, 9, .54)),
    'masterwork_backpack': lambda p: (backpack(p, 0, 2, .92), star(p, 11, 11, .40)),
    # 10 livestock producer
    'meat_estimation': lambda p: (pig(p, -4, -3, .82), gauge(p, 9, 11, .48), tag(p, -12, -13, .52)),
    'swift_butchering': lambda p: (steak(p, -3, 8, .80), cleaver(p, 5, -5, .76, -18), speed(p, -13, -9, .56)),
    'special_cuts': lambda p: (steak(p, -9, -6, .54), meat(p, 9, -5, .56), fillet(p, 0, 11, .60), p.line([(-1, -15), (-1, 2)], 2.6, 'P'), p.line([(-15, 3), (15, 3)], 2.6, 'P')),
    'complete_harvest': lambda p: (hide(p, -7, -4, .66), bone(p, 8, -5, .66), meat(p, 1, 9, .56), p.line([(-14, -2), (0, -4)], 3, 'P'), p.line([(5, -4), (10, 0)], 3, 'P')),
    'premium_meat': lambda p: (plate(p, 0, 9, .92), steak(p, 0, 1, .74, -8), crown(p, 0, -15, .42)),
    # 11 rancher
    'farm_management': lambda p: (clipboard(p, -5, 0, .86), cow(p, 9, 8, .50), tag(p, 15, 13, .34)),
    'efficient_feeding': lambda p: (sack(p, -5, 1, .84), chicken(p, 10, 8, .48)),
    'farm_feed': lambda p: (pot(p, 0, 9, .74, inside='hay'), wheat(p, -9, -8, .62, -20), wheat(p, 9, -8, .62, 20), arrow(p, 0, -13, .36, mat='green')),
    'selective_breeding': lambda p: (cow(p, -10, -7, .54), cow(p, 10, -7, .54), heart(p, 0, 11, .44), p.line([(-10, 5), (-10, 11), (-6, 11)], 2, 'P'), p.line([(10, 5), (10, 11), (6, 11)], 2, 'P')),
    'pedigree_breeding': lambda p: (cow(p, 0, 1, .84), crown(p, 0, -17, .40), ribbon(p, 13, 12, .44)),
    # 12 garden chef
    'nutrition_insight': lambda p: (apple(p, -5, 0, .84), bars(p, 11, 9, .52)),
    'zero_waste': lambda p: (turn(p, 0, 0, 1.08, 0, mat='green', a0=-70, a1=215), carrot(p, 0, 0, .68, 20)),
    'diet_cooking': lambda p: (pan(p, 0, 7, .80), leaf(p, -10, -10, .48, -24, mat='green'), steak(p, 11, -9, .42)),
    'meal_planning': lambda p: (clipboard(p, -5, -1, .84), knifefork(p, 9, 7, .60)),
    'perfect_diet': lambda p: (plate(p, 0, 8, .96), apple(p, -8, -1, .48), carrot(p, 1, -3, .52, 16), steak(p, 9, 4, .42), heart(p, 0, -17, .34)),
    # 13 seafood chef
    'freshness_check': lambda p: (fish(p, -2, -4, .92), clock(p, 9, 10, .48)),
    'swift_prep': lambda p: (carrot(p, -6, 7, .72, 60), knife(p, 6, -5, .80, 40), speed(p, -14, -8, .54)),
    'signature_dish': lambda p: (cloche(p, 0, 4, .90), heart(p, 0, -14, .42), sparks(p, (-15, -11, 4), (15, -11, 4), mat='gold')),
    'pro_kitchen': lambda p: (pot(p, 0, 9, .92), chefhat(p, 0, -10, .64)),
    'ocean_feast': lambda p: (pot(p, 0, 9, .80, inside='water'), crab(p, 0, -8, .62), fish(p, -13, -4, .40, 50), fish(p, 13, -4, .40, -50, -1)),
    # 14 spearfisher
    'water_reading': lambda p: (ripples(p, 0, 9, .92), fish(p, -5, 8, .42), eye(p, 0, -9, .66)),
    'patient_fisher': lambda p: (ripples(p, 0, 13, .88), spear(p, -9, -2, .84, 24), hourglass(p, 9, -4, .62)),
    'spearfishing': lambda p: (fish(p, -1, 8, .84), spear(p, 5, -4, .90, 212), sparks(p, (-14, -10, 3.6))),
    'selective_catch': lambda p: (fish(p, 0, -8, .72), fish(p, -7, 9, .44), check(p, 13, 3, .40), ban(p, 9, 13, .34)),
    'river_monster': lambda p: (ripples(p, 0, 16, .96), river_beast(p, 0, -2, .96)),
    # 15 spear maker
    'spear_reach': lambda p: (spear(p, -4, 2, .90, 45), p.line([(-18, 19), (18, 19)], 2, 'gold', v='flat'), p.line([(-18, 15), (-18, 22)], 2, 'gold', v='flat'), p.line([(18, 15), (18, 22)], 2, 'gold', v='flat'),),
    'firm_grip': lambda p: (spear(p, 0, 0, 1.0, 45), fist(p, -2, 4, .62),),
    'counter_thrust': lambda p: (zombie(p, 11, 1, .74), spear(p, -8, 4, .80, 80), burst(p, 5, -2, .40),),
    'keep_distance': lambda p: (spear(p, -5, 5, .84, 62), crosshair(p, 13, -9, .52, mat='gold'),),
    'phalanx': lambda p: (rays(p, 0, 0, 14, 23, 12, 'gold', 1.8), spear(p, -9, 2, .82, 35), spear(p, 0, 0, .90, 35, head='gold'), spear(p, 9, 2, .82, 35), shield(p, 0, 11, .48),),
    # 16 toolmaker
    'tool_inspection': lambda p: (hammer(p, -5, 0, .88, -28), magnifier(p, 9, 8, .56)),
    'modification': lambda p: (chisel(p, -3, -3, .84, 40), p.rect(-20, 13, 40, 7, 'pale'), [p.line([(x, 13), (x, 16.5 if i % 2 else 18)], 1.3, 'dark', **T.FL) for i, x in enumerate(range(-17, 19, 4))]),
    'makeshift_tools': lambda p: (p.line([(0, 20), (0, -8)], 5, 'bark', v='round'), stone(p, 0, -10, .60), knot(p, 0, -3, .36), sparks(p, (-15, 6, 4), (15, 8, 4)),),
    'multi_tool': lambda p: (screwdriver(p, -10, -5, .62, -38), saw(p, 9, -7, .58, 30), p.rect(-7, 0, 14, 20, 'P', b=3), gear(p, 0, 10, .30),),
    'master_toolkit': lambda p: (hammer(p, -9, -7, .56, -24), wrench(p, 9, -7, .56, 24), screwdriver(p, 0, -9, .56), toolbox(p, 0, 9, .84)),
    # 17 stone knapper
    'stone_identification': lambda p: (stone(p, -5, 2, .86), tag(p, -13, -12, .50), magnifier(p, 9, 6, .60)),
    'stone_seeker': lambda p: (stone(p, -9, 9, .52), stone(p, 7, 11, .44, mat='copper'), magnifier(p, 3, -5, .78)),
    'stone_refinement': lambda p: (many(stone, p, [(-13, -9, .36), (-14, 3, .36), (-11, 14, .36)]), arrow(p, 0, 2, .36, 90, mat='gold'), shard(p, 13, 1, .70)),
    'precise_knapping': lambda p: (stone(p, -5, 7, .74), hammer(p, 6, -7, .62, 48, head='stone'), shard(p, 13, 11, .44, 20), plus(p, -14, -12, .36, mat='gold')),
    'geological_survey': lambda p: (map_(p, 0, 3, .98, mark=False), gem(p, -8, -5, .44), stone(p, 8, 4, .40, mat='copper'), compass(p, 11, -12, .42)),
    # 18 traditional healer
    'herbal_knowledge': lambda p: (book(p, 0, 9, .82), herb(p, 0, -5, .74)),
    'herb_keeping': lambda p: (jar(p, -4, 1, .92, fill='leaf'), leaf(p, -4, 2, .40, 14), hourglass(p, 12, 8, .52)),
    'herbal_formulation': lambda p: (mortar(p, 0, 3, .94), leaf(p, -9, -11, .40, -24)),
    'therapeutic_treatment': lambda p: (person(p, 0, 7, .74, 0, mat='cloth'), hand(p, -12, -5, .52, 150), hand(p, 12, -5, .52, -150, -1), sparks(p, (0, -20, 3.4))),
    'grandmaster_of_herbs': lambda p: (herb(p, -11, -6, .56, -24), herb(p, 11, -6, .56, 24), bottle(p, 0, 3, .86, 0, fill='leaf'), star(p, 0, 9, .30)),
    # 19 paramedic
    'emergency_sense': lambda p: (drop(p, -7, 0, .76, mat='blood'), magnifier(p, 7, 5, .64), pulse(p, 0, -15, .60)),
    'swift_aid': lambda p: (bandage(p, -3, 3, .90), cross(p, 12, -11, .44), speed(p, -14, -11, .54)),
    'pressure_bandage': lambda p: (bandage(p, 0, -5, .74), hand(p, 0, 9, .72), drop(p, 14, -10, .36, mat='blood')),
    'calm_medic': lambda p: (medkit(p, 0, 5, .90), pulse(p, 0, -14, .72)),
    'golden_minute': lambda p: (heart(p, 0, 1, .92), clock(p, 0, 1, .56, 0, h=-90, m=0), pulse(p, 0, 17, .64)),
    # 20 courier
    'route_memory': lambda p: (map_(p, 0, 0, .96), boot(p, -9, 9, .46)),
    'long_distance': lambda p: (runner(p, 0, -4, .84), p.line([(-20, 17), (20, 17)], 3, 'hay'), [p.line([(x, 14), (x, 20)], 2, 'P') for x in (-18, -6, 6, 18)]),
    'parcel_packing': lambda p: (parcel(p, 0, 2, .92), knot(p, 0, -11, .40)),
    'loaded_run': lambda p: (runner(p, 3, 0, .86), backpack(p, -9, -5, .52), arrow(p, 17, 13, .34, 90)),
    'second_wind': lambda p: (wing(p, -13, -6, .70), shoe(p, 2, 6, .86), bolt(p, 12, -11, .50)),
    # 21 scout
    'noise_awareness': lambda p: (ear(p, -7, 0, .90), waves(p, 0, -2, .88)),
    'soft_step': lambda p: (boot(p, -4, -3, .80), feather(p, 8, 10, .66)),
    'recon_report': lambda p: (map_(p, 0, 3, .94, mark=False), zombie(p, -8, 0, .36), zombie(p, 7, 5, .36), pin(p, 9, -11, .50)),
    'low_profile': lambda p: (bush(p, 0, 11, 1.0), mask(p, 0, -3, .72), bush(p, 0, 16, .96)),
    'ghost_route': lambda p: (ghost(p, 2, -1, .94), footprint(p, -14, 12, .34, 24), footprint(p, -8, 18, .30, 24)),
    # 22 assassin
    'blind_spot': lambda p: (zombie(p, 0, 3, .78), eye(p, 9, -11, .50), ban(p, 9, -11, .62)),
    'silent_blade': lambda p: (knife(p, -5, 0, .96, 38), note(p, 9, 9, .42, mat='cloth'), ban(p, 10, 9, .58)),
    'ambush': lambda p: (bush(p, 0, 14, .98), knife(p, 5, -6, .84, 205), bang(p, -10, -9, .50)),
    'quick_recovery': lambda p: (turn(p, 0, 0, 1.08, 0, a0=-70, a1=205), knife(p, 0, 0, .80, 30)),
    'chain_execution': lambda p: (skull(p, 0, -4, .78), knife(p, -11, 5, .70, 215), knife(p, 11, 5, .70, 145), knife(p, 0, 9, .60, 180)),
    # 23 blade instructor
    'blade_knowledge': lambda p: (book(p, 0, 8, .90), sword(p, 0, -4, .74, 42)),
    'wrist_control': lambda p: (fist(p, -3, 7, .72), sword(p, 5, -6, .74, 24)),
    'flowing_cuts': lambda p: (slash(p, -7, -6, .66), slash(p, 0, 0, .78), slash(p, 7, 7, .90), sword(p, -3, 3, .70, 40)),
    'blade_rhythm': lambda p: (katana(p, 0, -4, .90, 40), [p.ell(x, 17, 3, 3, 'P' if x < 12 else 'gold', b=1.4) for x in (-15, -5, 5, 15)], burst(p, 11, -12, .40)),
    'blade_dance': lambda p: (slash(p, -2, -2, .98), slash(p, 2, 3, .98, 180), sword(p, 0, 0, .86, 45), sword(p, 0, 0, .86, -45)),
    # 24 bladesmith
    'edge_inspection': lambda p: (sword(p, -4, 0, .90, 30), eye(p, 9, 9, .52), sparks(p, (13, -13, 3.6))),
    'edge_retention': lambda p: (sword(p, -4, 0, .92, 28), hourglass(p, 11, 7, .54)),
    'precision_sharpening': lambda p: (p.rect(-20, 9, 40, 10, 'stone', b=3), knife(p, 0, -1, .92, 68), sparks(p, (-13, 3, 4.6), (12, -11, 3.4), mat='gold')),
    'edge_angle': lambda p: (sword(p, -7, 0, .84, -20), sword(p, 7, 0, .84, 20, grip='P'), burst(p, -14, 13, .34, mat='red'), shield(p, 14, 13, .38)),
    'master_edge': lambda p: (rays(p, 2, -2, 15, 24, 10, 'gold', 1.8), katana(p, 0, 0, 1.02, 14), sparks(p, (13, -14, 5.4), (6, 2, 4), (-10, -8, 3.4))),
    # 25 weaponsmith
    'damage_analysis': lambda p: (axe(p, -5, 0, .86, 24), p.line([(4, -10), (8, -5), (5, -1), (10, 3)], 1.8, 'dark', v='flat', line=False), magnifier(p, 9, 8, .54)),
    'efficient_repair': lambda p: (hammer(p, -3, -2, .88, 36), ingot(p, 9, 13, .46), arrow(p, -13, 11, .36, 180)),
    'part_salvage': lambda p: (shard(p, -10, -9, .50, -20, mat='steel'), p.line([(-2, 14), (10, -2)], 5, 'wood', v='round'), gear(p, 11, 11, .44), hammer(p, 11, -10, .46, 40)),
    'weapon_balance': lambda p: (p.poly([(0, 6), (9, 21), (-9, 21)], 'P', b=3), sword(p, 0, 0, .90, 78), arrow(p, -14, -13, .34), arrow(p, 14, -13, .34, 180),),
    'reforge': lambda p: (flame(p, 0, -6, .82), anvil(p, 0, 10, .82), sword(p, 1, -6, .62, 90, blade='fire')),
    # 26 metalsmith
    'metal_identification': lambda p: (ingot(p, -4, 6, .86), ingot(p, -3, -7, .60, mat='copper'), tag(p, -12, -13, .50), magnifier(p, 10, 5, .58)),
    'heat_control': lambda p: (flame(p, -5, 0, .90), gauge(p, 9, 9, .56, 0, a=-70),),
    'advanced_alloy': lambda p: (crucible(p, 0, 2, .96), sparks(p, (-13, -13, 4), (12, -15, 4.4), mat='gold')),
    'reinforced_components': lambda p: (gear(p, -4, -3, .82), plating(p, 8, 9, .54)),
    'master_alloy': lambda p: (rays(p, 0, -2, 15, 23, 12, 'gold', 1.8), ingot(p, -8, 10, .56), ingot(p, 9, 10, .56), ingot(p, 0, -1, .78, mat='P'), crown(p, 0, -15, .36)),
    # 27 bodywork mechanic
    'vehicle_diagnosis': lambda p: (car(p, -1, -4, .94), magnifier(p, 9, 9, .56)),
    'quick_assembly': lambda p: (cardoor(p, -5, 0, .78), wrench(p, 8, -3, .62, 30), clock(p, 11, 12, .42),),
    'part_recovery': lambda p: (cardoor(p, -7, -5, .66), arrow(p, 7, 0, .36, 120), plating(p, 9, 11, .50),),
    'body_plates': lambda p: (carfront(p, 0, -1, .92), plating(p, 0, 9, .60), p.line([(-14, -14), (14, -14)], 2, 'steel'), p.line([(-15, -9), (15, -9)], 2, 'steel')),
    'overhaul': lambda p: (rays(p, 0, -4, 14, 23, 10, 'gold', 1.8), car(p, 0, 7, .90), wrench(p, -6, -9, .56, -40), hammer(p, 7, -9, .54, 40),),
    # 28 auto electrician
    'electrical_diagnosis': lambda p: (battery(p, -4, 1, .84), gauge(p, 9, 9, .54, 0, a=-120), sparks(p, (12, -14, 4), mat='gold')),
    'power_efficiency': lambda p: (bolt(p, -4, -1, .98), leaf(p, 10, 9, .52, 26, mat='green')),
    'auxiliary_battery': lambda p: (battery(p, -6, -6, .60, 0, fill='steel'), battery(p, 6, 7, .70), plus(p, 14, -12, .40, mat='gold')),
    'power_distribution': lambda p: (panel(p, 0, 0, .98),),
    'emergency_grid': lambda p: (car(p, -2, 9, .86), bolt(p, -2, -9, .60), p.curve((14, 10), (24, 4), (15, -6), 2.4, 'dark'), plug(p, 14, -11, .44)),
    # 29 lighting artisan
    'circuit_check': lambda p: (panel(p, -4, -2, .82), magnifier(p, 9, 8, .56),),
    'part_extraction': lambda p: (panel(p, -6, -5, .62), gear(p, 11, 9, .42), battery(p, -8, 14, .36), plus(p, 14, -12, .42, mat='gold'),),
    'sensor_assembly': lambda p: (p.rect(-9, 4, 18, 14, 'steel', b=3), eye(p, 0, 0, .66), waves(p, 0, -14, .50),),
    'automation': lambda p: (lamp(p, -4, 3, .82), clock(p, 10, -9, .50)),
    'surveillance_network': lambda p: (rays(p, 0, 0, 16, 23, 10, 'gold', 2), p.line([(0, 0), (-15, 13)], 2.4, 'P'), p.line([(0, 0), (15, 13)], 2.4, 'P'), p.line([(0, 0), (0, -17)], 2.4, 'P'), eye(p, 0, 0, .80), eye(p, -14, 13, .40), eye(p, 14, 13, .40), eye(p, 0, -16, .40),),
    # 30 vessel artisan
    'clay_check': lambda p: (jar(p, -5, 0, .86), magnifier(p, 9, 7, .58)),
    'shaping': lambda p: (vase(p, -4, -1, .90), arrow(p, 13, 11, .42, 180)),
    'sealed_container': lambda p: (jar(p, -3, -1, .92, fill='leaf'), lock(p, 11, 10, .48)),
    'glazing': lambda p: (vase(p, -3, 1, .92, mat='P'), drop(p, 12, -8, .52), sparks(p, (-14, -13, 4), mat='gold'),),
    'eternal_seal': lambda p: (snow(p, 0, 0, 1.04), jar(p, 0, 1, .82, fill='red'), clock(p, 11, 12, .42)),
    # 31 kiln builder
    'material_estimate': lambda p: (wall(p, -5, -3, .74), clipboard(p, 9, 7, .62),),
    'mortar_mixing': lambda p: (p.poly([(-17, -2), (17, -2), (12, 19), (-12, 19)], 'steel', b=4), p.ell(0, -2, 17, 5, 'stone', b=2), shovel(p, 5, -7, .74, 24),),
    'fire_bricks': lambda p: (flame(p, 0, -7, .74), p.rect(-19, 6, 18, 9, 'brick', b=2), p.rect(1, 6, 18, 9, 'P', b=2), p.rect(-9, -4, 18, 9, 'brick', b=2, add=.1),),
    'reinforced_wall': lambda p: (wall(p, 0, 0, .92), shield(p, 7, 6, .60),),
    'industrial_furnace': lambda p: (furnace(p, 0, 1, .92), gear(p, 13, 12, .42)),
    # 32 demolition worker
    'structural_inspection': lambda p: (wall(p, -2, 0, .90), magnifier(p, 9, 7, .58)),
    'efficient_demolition': lambda p: (wall(p, -4, 6, .78, crack=True), sledge(p, 6, -5, .78, 38)),
    'selective_demolition': lambda p: (wall(p, 0, 1, .92), p.rect(-8, -9, 15, 16, 'dark', v='flat'), p.rect(-6, -7, 11, 12, 'brick', b=2, add=.15), crosshair(p, 0, -1, .84, mat='gold')),
    'site_management': lambda p: (helmet_(p, 'P'), plank(p, 0, 15, .70, -8), clock(p, 14, -13, .40),),
    'controlled_demolition': lambda p: (rubble(p, 0, 9, .92), sledge(p, -3, -4, .86, 32), note(p, 14, 5, .44, mat='cloth'), ban(p, 15, 5, .56)),
    # 33 rescue specialist
    'fire_assessment': lambda p: (flame(p, -5, 0, .86), gauge(p, 10, 9, .56, 0, a=20)),
    'demolition': lambda p: (door(p, -5, 0, .86), sledge(p, 6, 1, .80, 30), burst(p, 1, -10, .40)),
    'firefighter_gear': lambda p: (helmet_(p, 'P'), flame(p, -13, 12, .44), flame(p, 13, 12, .44, 0, -1)),
    'escape_route': lambda p: (wall(p, 0, 2, .92, crack=True), runner(p, 2, 4, .74), arrow(p, 16, -13, .40, 90, mat='green')),
    'last_stand': lambda p: (flame(p, -13, 2, .66), flame(p, 13, 2, .66, 0, -1), person(p, 0, 5, .80), axe(p, 0, 9, .60, 60), sparks(p, (0, -20, 4), mat='gold')),
}


# ------------------------------------------------------------------ things only one picture needs
@thing
def tag(p):
    """a small label on a string"""
    p.curve((-14, -14), (-16, -4), (-6, -2), 2.4, 'paper')
    p.poly([(-12, -6), (-2, -12), (16, 6), (4, 18)], 'P', b=3)
    p.ell(-5, -4, 2.6, 2.6, 'dark', shadow=False)


@thing
def feather(p, mat='cloth'):
    p.poly([(-20, 16), (-12, 2), (0, -10), (14, -17), (22, -18), (19, -8), (10, 4), (-2, 12), (-13, 15)], mat, b=4)
    p.line([(-22, 19), (17, -14)], 1.8, 'P', **T.FL)


@thing
def wing(p, mat='cloth'):
    for i, (l, a) in enumerate(((22, -8), (20, 14), (16, 36))):
        with p.at(10, 6 - i, 1, a):
            p.poly([(0, -4), (-l, -9), (-l - 4, -4), (-l + 2, 1), (0, 4)], mat, b=3)


@thing
def bush(p, mat='leaf'):
    for x, y, r in ((-15, 2, 8), (15, 2, 8), (-6, -3, 9), (7, -4, 9), (0, 4, 9)):
        p.ell(x, y, r, r, mat, v='round')
    dots(p, [(-14, -1), (-4, -6), (8, -7), (14, 1), (1, 3)], 1.3, 'P')


@thing
def ghost(p):
    p.poly([(-15, 21), (-15, -6), (-9, -18), (0, -22), (9, -18), (15, -6), (15, 21), (9, 15), (4, 21), (0, 15), (-4, 21), (-9, 15)], 'P', v='round', add=.16)
    p.ell(-5, -6, 3, 4, 'dark', shadow=False)
    p.ell(5, -6, 3, 4, 'dark', shadow=False)
    p.ell(0, 4, 2.6, 3.4, 'dark', shadow=False)


@thing
def river_beast(p):
    """a big catfish with its mouth open"""
    p.poly([(-20, 14), (-23, -2), (-13, -16), (2, -20), (17, -14), (23, 0), (20, 15)], 'P', v='round', add=-.12)
    p.poly([(-13, 6), (0, 1), (14, 6), (11, 15), (-11, 15)], 'blood', b=3)
    for x in (-9, -4.5, 0, 4.5, 9):
        p.poly([(x - 2, 4), (x + 2, 4), (x, 9)], 'bone', add=.3, **T.FL)
    p.curve((-14, 5), (-24, 6), (-24, 17), 2.2, 'P')
    p.curve((15, 5), (24, 6), (24, 17), 2.2, 'P')
    for x in (-10, 10):
        p.ell(x, -7, 4, 4, 'gold', b=2)
        p.ell(x, -7, 1.6, 2.4, 'dark', **T.FL)


@thing
def swordsman(p):
    p.ell(-3, -14, 5.4, 6, 'skin', v='round')
    p.poly([(-9, -16), (-3, -21), (3, -16), (-3, -17)], 'dark', b=1.4)
    p.line([(-4, 6), (-13, 12), (-15, 22)], 5.6, 'dark', v='round')
    p.line([(-2, 6), (9, 10), (11, 22)], 5.6, 'dark', v='round')
    p.line([(-3, -6), (-3, 6)], 11, 'P', v='round')
    p.line([(-2, -6), (8, -4), (12, -8)], 4.6, 'P', v='round')
    p.poly([(11, -9), (14, -9), (24, -24), (20, -24)], 'steel', b=2)
    p.line([(9, -10), (16, -6)], 2.6, 'gold')


@thing
def crucible(p):
    p.poly([(-15, -6), (15, -6), (11, 17), (6, 21), (-6, 21), (-11, 17)], 'stone', b=5, add=-.1)
    p.ell(0, -6, 15, 5.4, 'stone', b=2)
    p.ell(0, -6, 11.6, 3.4, 'fire', v='flat', add=.25, shadow=False)
    p.poly([(11, -8), (20, -10), (22, 6), (18, 14), (16, 4), (13, -3)], 'fire', b=3, add=.1)
    p.line([(-13, 5), (12, 5)], 3, 'P', **T.FL)


# ------------------------------------------------------------------ the Lifestyle circle
@thing
def mic(p, grip='P'):
    p.line([(0, 0), (0, 21)], 6.5, grip, v='round')
    p.rect(-6, -4, 12, 5, 'gold', b=1.6)
    p.ell(0, -12, 9, 9.6, 'steel', v='round')
    p.line([(-7, -14), (7, -14)], 1.4, 'dark', **T.FL)
    p.line([(-7.5, -10), (7.5, -10)], 1.4, 'dark', **T.FL)


@thing
def guitar(p, body='wood'):
    p.line([(0, -4), (0, -21)], 4.4, 'bark')
    p.rect(-4, -25, 8, 6, 'dark', b=1.4)
    p.ell(0, 1, 9.5, 8, body, v='round')
    p.ell(0, 12, 13, 10.5, body, v='round')
    p.ell(0, 6, 4, 4, 'dark', v='flat')
    p.rect(-6, 14, 12, 3, 'P', **T.FL)
    p.line([(0, -20), (0, 15)], 1.2, 'cloth', **T.FL)


@thing
def lotus(p, mat='P'):
    for x, r in ((-15, -52), (15, 52), (-8, -26), (8, 26)):
        p.ell(x, 5, 6, 13, mat, v='round', rot=r)
    p.ell(0, 1, 6.6, 15, mat, v='round', add=.12)
    p.ell(0, 17, 19, 4, 'leaf', v='round')


@thing
def sitter(p, mat='P'):
    """somebody who sits cross-legged"""
    p.line([(-15, 17), (0, 13), (15, 17)], 8, 'dark', v='round')
    p.poly([(-9, 13), (-11, -3), (-5, -8), (5, -8), (11, -3), (9, 13)], mat, b=3)
    p.line([(-10, -2), (-16, 7), (-13, 14)], 4, 'skin', v='round')
    p.line([(10, -2), (16, 7), (13, 14)], 4, 'skin', v='round')
    p.ell(0, -15, 6.6, 7.4, 'skin', v='round')
    p.ell(0, -20, 6.4, 3.4, 'dark', v='flat')


@thing
def palette(p):
    p.ell(0, 0, 21, 16, 'pale', v='round')
    p.ell(9, 7, 4, 3.4, 'dark', v='flat')
    for x, y, m in ((-12, 2, 'red'), (-8, -7, 'gold'), (2, -10, 'green'), (12, -5, 'water'), (-4, 8, 'P')):
        p.ell(x, y, 3.8, 3.4, m, v='round')


@thing
def brush(p, tip='P'):
    p.line([(0, 20), (0, -6)], 3.8, 'wood', v='round')
    p.rect(-3, -10, 6, 6, 'steel', b=1.4)
    p.poly([(-4, -10), (4, -10), (3, -18), (0, -23), (-3, -18)], tip, b=2)


@thing
def canvas(p):
    p.line([(-9, 14), (-14, 23)], 3, 'wood')
    p.line([(9, 14), (14, 23)], 3, 'wood')
    p.rect(-17, -20, 34, 35, 'wood', b=2)
    p.rect(-14, -17, 28, 29, 'paper', b=1)
    p.ell(6, -9, 4.4, 4.4, 'gold', v='flat')
    p.poly([(-14, 12), (-14, 2), (-5, -6), (3, 3), (8, -1), (14, 6), (14, 12)], 'P', b=2)


@thing
def dancer(p, mat='P'):
    p.line([(0, 2), (-7, 11), (-5, 22)], 4.6, 'dark', v='round')
    p.line([(1, 2), (10, 5), (17, 13)], 4.6, 'dark', v='round')
    p.line([(-1, -8), (1, 3)], 9, mat, v='round')
    p.line([(-3, -9), (-12, -13), (-14, -22)], 3.8, 'skin', v='round')
    p.line([(3, -8), (12, -8), (18, -15)], 3.8, 'skin', v='round')
    p.ell(0, -17, 5.6, 6.2, 'skin', v='round')
    p.ell(-1, -21, 5.6, 3.2, 'dark', v='flat')


@thing
def bucket(p):
    p.ring(0, -6, 12, 2, 'steel', 180, 360)
    p.poly([(-13, -6), (13, -6), (9, 16), (-9, 16)], 'P', b=4)
    p.ell(0, -6, 13, 4, 'water', b=1.4)


@thing
def bubble(p, mat='cloth'):
    """somebody says something"""
    p.poly([(-4, 8), (6, 8), (-9, 19)], mat, b=2)
    p.ell(0, -2, 19, 13, mat, v='round')


@thing
def smile(p):
    p.ell(0, 0, 16, 16, 'gold', v='round')
    p.ell(-6, -4, 2.2, 3, 'dark', v='flat')
    p.ell(6, -4, 2.2, 3, 'dark', v='flat')
    p.ring(0, 1, 8.4, 2.6, 'dark', 20, 160, v='flat')


PIC.update({
    'joy_of_stage': lambda p: (mic(p, -7, 2, .86, -24), smile(p, 11, 7, .56), note(p, 11, -13, .44)),
    'light_feet': lambda p: (dancer(p, -3, 0, .92), speed(p, 14, 11, .44), note(p, 15, -10, .36)),
    'street_show': lambda p: (guitar(p, 0, -4, .82, 24), person(p, -14, 14, .42), person(p, 14, 14, .42, mat='gold')),
    'rally': lambda p: (rays(p, 0, 4, 17, 23, 9, 'gold', 2, 180, 380), fist(p, 0, 3, .84), arrow(p, 16, -10, .34)),
    'big_show': lambda p: (rays(p, 0, 0, 16, 25, 12, 'P', 2.4), star(p, 0, -3, .96), mic(p, 0, 5, .72)),
    'quick_broom': lambda p: (broom(p, -3, 0, .92, 24), speed(p, 14, 6, .56)),
    'easy_back': lambda p: (bucket(p, -7, 6, .74), broom(p, 6, -2, .80, -20), heart(p, 14, 12, .36)),
    'spotless_mood': lambda p: (bucket(p, -8, 8, .72), smile(p, 9, -5, .66), sparks(p, (-14, -13, 5), (16, 14, 4))),
    'hurry_up': lambda p: (clock(p, -5, -3, .84), palm(p, 9, 8, .72, 0, -1), speed(p, -14, 14, .40)),
    'cleaning_storm': lambda p: (turn(p, 0, 0, 1.12, 0, mat='water', a0=-160, a1=110), broom(p, 0, 0, .80, 30), drop(p, -14, 10, .36, mat='blood'), sparks(p, (14, -13, 5), (15, 12, 4))),
    'calm_sweeping': lambda p: (broom(p, -9, -1, .84, 16), lotus(p, 8, 9, .60)),
    'deep_breath': lambda p: (sitter(p, -4, 3, .88), waves(p, 9, -8, .52)),
    'even_temper': lambda p: (heart(p, 0, -5, .86, mat='P'), ripples(p, 0, 13, .74)),
    'composed_mind': lambda p: (sitter(p, 0, 6, .74), pulse(p, 0, -16, .60), check(p, 15, 13, .38, mat='gold')),
    'still_mind': lambda p: (rays(p, 0, -1, 17, 25, 12, 'gold', 2), lotus(p, 0, 10, .86), sitter(p, 0, -5, .66)),
    'read_mood': lambda p: (smile(p, -6, -4, .84), magnifier(p, 9, 7, .62)),
    'soothing_colors': lambda p: (palette(p, -2, 4, .90), brush(p, 9, -6, .74, 32)),
    'kind_words': lambda p: (person(p, -9, 8, .66), bubble(p, 7, -9, .74), heart(p, 7, -10, .40)),
    'quiet_circle': lambda p: (sitter(p, 0, -9, .56), sitter(p, -12, 8, .56, mat='gold'), sitter(p, 12, 8, .56, mat='water')),
    'group_session': lambda p: (person(p, -13, 8, .58, mat='water'), person(p, 13, 8, .58, mat='gold'), person(p, 0, 11, .68), heart(p, 0, -13, .62)),
    'joyful_work': lambda p: (palette(p, -3, 7, .74), guitar(p, 8, -5, .60, 28), smile(p, -11, -11, .46)),
    'inspiration': lambda p: (bulb(p, -4, 0, .92), note(p, 13, -8, .46), brush(p, 13, 11, .44, 30)),
    'finished_piece': lambda p: (canvas(p, -2, 0, .88), check(p, 12, 12, .48)),
    'lullaby': lambda p: (moon(p, -4, -2, .88), note(p, 11, 5, .58), sparks(p, (12, -14, 4), (-14, 14, 3.4))),
    'masterwork': lambda p: (rays(p, 0, 0, 17, 25, 12, 'gold', 2), guitar(p, 0, 2, .92, 22), crown(p, -10, -14, .42), note(p, 14, -9, .42)),
})

# 1.18.0: the ultimates to survive with, and what the therapist has instead of numbers
PIC.update({
    'felling_swing': lambda p: (turn(p, 0, 0, 1.14, 0, mat='gold', a0=-150, a1=40), axe(p, 0, 2, .98, 34), burst(p, 13, 11, .40)),
    'barricade_rush': lambda p: (window(p, 0, 0, .98), plank(p, 0, -6, .92, 14), plank(p, 0, 7, .92, -12), hammer(p, 13, 12, .52, 30)),
    'predator_instinct': lambda p: (rays(p, 0, 0, 17, 25, 12, 'red', 2), eye(p, 0, -3, 1.04), slash(p, 7, 9, .62)),
    'lost_trail': lambda p: (footprint(p, -11, 10, .50), footprint(p, -1, 1, .44), runner(p, 11, -7, .62), cross(p, -11, -10, .40)),
    'snare_field': lambda p: (ripples(p, 0, 8, 1.12), snare(p, 0, -3, .84), knot(p, -14, 11, .36), knot(p, 14, 11, .36)),
    'thick_hide': lambda p: (hide(p, 0, 0, 1.06), shield(p, 0, 1, .62)),
    'cleaver_frenzy': lambda p: (cleaver(p, -6, -2, .88, -22), cleaver(p, 9, 5, .66, 28), drop(p, 14, -12, .44, mat='blood'), drop(p, -13, 14, .34, mat='blood')),
    'stampede': lambda p: (cow(p, 2, -1, .96), speed(p, -15, 0, .52), smoke(p, -11, 13, .44)),
    'field_ration': lambda p: (sack(p, -5, 1, .90), apple(p, 10, -8, .48), carrot(p, 11, 9, .54, 20), plus(p, -14, -13, .34)),
    'hot_broth': lambda p: (pot(p, 0, 6, .90), smoke(p, -6, -12, .46), smoke(p, 7, -13, .46), flame(p, 0, 18, .40)),
    'harpoon': lambda p: (speed(p, -14, 10, .50), spear(p, 0, 0, 1.12, 45), skull(p, -7, -7, .44), skull(p, 8, 9, .40)),
    'quick_fix': lambda p: (gear(p, 0, 0, 1.02), wrench(p, 0, 0, .80, 36), bolt(p, 14, -12, .46)),
    'flint_shower': lambda p: (hand(p, -11, 10, .66), shard(p, 2, -2, .48), shard(p, 12, -10, .44), shard(p, 14, 4, .36), shard(p, 0, -15, .34)),
    'smelling_salts': lambda p: (bottle(p, -5, 4, .92), waves(p, 10, -8, .60), heart(p, 13, 11, .40)),
    'razor_edge': lambda p: (katana(p, 0, 0, 1.08, 40), skull(p, 10, 9, .52), sparks(p, (-12, -13, 6), (14, -13, 4))),
    'overdrive': lambda p: (rays(p, 0, 0, 16, 25, 14, 'fire', 2.2), fist(p, 0, 2, .92), bolt(p, 13, -12, .48)),
    'iron_body': lambda p: (rays(p, 0, 0, 18, 25, 8, 'steel', 2.4), person(p, 0, 1, .94, mat='steel'), anvil(p, 0, 15, .42)),
    'getaway': lambda p: (car(p, 3, 2, .98), speed(p, -15, 8, .52), bolt(p, 12, -13, .44)),
    'shock_wave': lambda p: (ripples(p, 0, 7, 1.10), bolt(p, 0, -4, 1.02), sparks(p, (-14, -4, 5), (14, -4, 5))),
    'blinding_flash': lambda p: (rays(p, 0, 0, 12, 25, 16, 'gold', 2.4), bulb(p, 0, 0, .84), slash(p, 11, 11, .40)),
    'smoke_pot': lambda p: (vase(p, 0, 10, .74), smoke(p, -9, -8, .72), smoke(p, 8, -10, .80)),
    'firebreak': lambda p: (wall(p, 0, 8, .88), flame(p, 0, -9, .72), ban(p, 0, -8, .82)),
    'ground_slam': lambda p: (burst(p, 0, 12, .74), sledge(p, 3, -5, .90, 18), stone(p, -14, 10, .36), stone(p, 14, 12, .32)),
    'clean_sweep': lambda p: (turn(p, 0, 0, 1.14, 0, mat='gold', a0=-120, a1=60), broom(p, -2, 1, .90, 36), zombie(p, 12, -8, .46)),
    'calm_storm': lambda p: (turn(p, 0, 0, 1.18, 0, mat='water', a0=-170, a1=-20), turn(p, 0, 0, 1.18, 0, mat='water', a0=10, a1=160), heart(p, 0, -4, .60), person(p, 0, 11, .46)),
    'anthem': lambda p: (rays(p, -3, 0, 15, 24, 11, 'gold', 2), mic(p, -4, 3, .84), note(p, 11, -9, .56), note(p, 13, 8, .44)),
    'steady_heart': lambda p: (heart(p, 0, 0, 1.06), check(p, 1, 0, .60, mat='pale')),
})


def draw():
    data = [p for f in ('rnr_data.json', 'rnr_life.json') for p in json.load(open(os.path.join(HERE, f), encoding='utf-8'))]
    done, seen = [], {}
    for pr in data:
        for n, a in enumerate(pr['abilities']):
            key = a['id'].split('.')[1]
            if key not in PIC:
                sys.exit('no picture for ' + a['id'])
            p = Pic(pr['hex'])
            PIC[key](p)
            arr = tile(p, n)
            h = arr.tobytes()
            if h in seen:
                sys.exit('%s looks exactly like %s' % (key, seen[h]))
            seen[h] = key
            done.append((pr['id'], n + 1, key, arr))
    return done


if __name__ == '__main__':
    done = draw()
    for job, n, key, arr in done:
        base = os.path.join(OUT, 'a_%s_%d' % (job, n))
        save(arr, base + '.png', base + '_m.png', base + '_s.png')
    size = sum(os.path.getsize(os.path.join(OUT, f)) for f in os.listdir(OUT) if f.startswith('a_'))
    print('ability pictures: %d x 3 sizes, %d KB' % (len(done), size // 1024))

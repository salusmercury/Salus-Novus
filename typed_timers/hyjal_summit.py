"""Hyjal Summit (20-man, map 2981): boss timers from TWO outside sources,
not mined from Alex's own combat logs.

SOURCE OF TRUTH: Fojji's WeakAuras pack "Fojji - Hyjal Raiding Pack
[Forever]" v1.0.2 (wago.io/FojjiHyjalRaidFVR/3), decoded 2026-12-10 from
the per-boss "Timeline Controller" tables (`script` = cast-START times from
the pull, `castRules`/`yell` = times relative to a cast or yell). Alex
(2026-12-10): "treat fojji as the source of truth". Fojji's spell IDs,
ability names and times win wherever he has them.

FILL-IN: a typed list Alex pasted the same day, read off "Vexillum"'s
Warcraft Logs report (one pull per boss). Used only where Fojji says
nothing, because Fojji's lists are openers on top of Blizzard's live
encounter timeline (C_EncounterTimeline), which Salus does not read:
  - repeats after Fojji's last listed cast (F = Fojji's times, then the
    fill-in's rhythm: `fv(F, step, end)`);
  - abilities Fojji doesn't list (marked "V");
  - Time-Lost Battalion and Sylvestris, which Fojji leaves wholly to the
    Blizzard timeline.
Fojji's event-relative timers (after Soul Tether, after Unstable Dream,
after the Wild King's yell) are placed at the pull times the fill-in's kill
saw those events.

Encounter IDs 3337-3349: the client's hotfix cache, and Fojji's tables agree.
spell=None: no ID known (encrypted in this build, not in Fojji) -- the bar
shows the name and a question-mark icon and the ability has no settings card.
Left out on purpose: auto-attacks and fast repeats (Shoot, Cosmic Wrath,
Phasic Rend, Putrid Strike, Rupture, Biting Chill, Shadow Vent, Fixate,
Glaive, Time-Lost Arrow, Fel Fire, Sunfire, Arcane Wrath, council
Moonfire/Rejuvenation), follow-on effects (Writhing Agony, Malady, Rootbound
Agony) and irregular ones (Rain of Arrows, Lunar Expulsion).
"""

MAP_ID = 2981
NAME = "Hyjal Summit"
SOURCE = "Fojji's Hyjal WeakAuras pack v1.0.2 (source of truth) + Vexillum's log (fill-in), 2026-12-10"


def ev(first, step, end):
    """first, first+step, ... while <= end (rounded to 0.1 s)."""
    out, t = [], float(first)
    while t <= end + 1e-6:
        out.append(round(t, 1))
        t += step
    return out


def cyc(times, period, n):
    """The same times repeated n cycles, period apart."""
    return [round(t + k * period, 1) for k in range(n) for t in times]


def fv(fojji, step, end):
    """Fojji's times, then every `step` after his last one, up to `end`."""
    return list(fojji) + ev(fojji[-1] + step, step, end)


def plus(times, dt):
    return [round(t + dt, 1) for t in times]


# Kathris: Soul Tether casts (fill-in kill); Fojji times Soul Rip +3.0,
# Soul Vigor +9.7 and her return +33.0 from each.
TETHER = [41, 90.5, 140]
# Wild King: the yell that starts Wild Form (Fojji: Wild Form 6.0 after it;
# the fill-in kill saw Wild Form at 204 -> yell at 198).
YELL = 198.0

# name, spell, source, cast (seconds; 0 = instant), times
BOSSES = [
    dict(encounter=3337, name="Bandalar, Summit Guardian", order=0, length=205,
         npcs=["Bandalar, Summit Guardian", "Treant"], abilities=[
        dict(name="Wild Slash", spell=None, source="Bandalar, Summit Guardian", cast=1, times=ev(15, 19.5, 205)),   # V
        dict(name="Force of Nature", spell=1250316, source="Bandalar, Summit Guardian", cast=0, times=[20.6, 81.2, 141.8, 202.4]),
        dict(name="Entangling Roots", spell=1250381, source="Bandalar, Summit Guardian", cast=3, times=[45.9, 106.6, 167.1]),
        dict(name="Heaven's Wrath", spell=1250387, source="Bandalar, Summit Guardian", cast=2, times=[49.5, 110.2, 170.8]),
    ]),
    dict(encounter=3338, name="Old Gloomlurker", order=1000, length=165,
         npcs=["Old Gloomlurker", "Mist-Forgotten Horror"], abilities=[
        dict(name="Gruesome Wail", spell=1271848, source="Old Gloomlurker", cast=0, times=ev(18, 18, 165)),        # V
        dict(name="Beseech the Mists", spell=1315307, source="Old Gloomlurker", cast=3, times=[30.3, 74.1, 117.8, 161.0]),
        dict(name="Mournful Blow", spell=1306438, source="Old Gloomlurker", cast=0, times=[35.2, 70.4, 105.6, 141.0]),
    ]),
    # Fojji: none (Blizzard timeline). All fill-in. Round 1: Vaelorian 0,
    # Basaltus ~45, Astraea ~108; round 2: ~197 / ~240 / ~280.
    dict(encounter=3339, name="Time-Lost Battalion", order=2000, length=329,
         npcs=["Vaelorian", "Basaltus", "Astraea", "Druid of the Claw", "Dryad"], abilities=[
        dict(name="Chaos Brand", spell=None, source="Vaelorian", cast=0, times=[7, 206]),
        dict(name="Fel Kindling", spell=None, source="Vaelorian", cast=1.5, times=[16, 199]),
        dict(name="Metamorphosis", spell=None, source="Vaelorian", cast=3, times=[38, 215]),
        dict(name="Curse of the Mountain", spell=1313152, source="Basaltus", cast=0,
             times=ev(47, 12.5, 105) + ev(242, 12.5, 274)),
        dict(name="Boulder Toss", spell=1291088, source="Basaltus", cast=2, times=[61, 80, 99, 256]),
        dict(name="Avalanche Wave", spell=1291107, source="Basaltus", cast=4, times=[69, 265]),
        dict(name="Bear Form", spell=1294092, source="Druid of the Claw", cast=0, times=[94]),
        dict(name="Arcane Bloom", spell=None, source="Astraea", cast=0, times=[119, 130, 176, 291, 302]),
        dict(name="Prismatic Aegis", spell=1291149, source="Astraea", cast=0, times=[140, 190, 312]),
        dict(name="Poison Spear", spell=1294189, source="Dryad", cast=2, times=[145, 165, 185]),
    ]),
    # Fojji: none (Blizzard timeline). All fill-in.
    dict(encounter=3340, name="Sylvestris and Stormwraith", order=3000, length=260,
         npcs=["Sylvestris Dusksong", "Stormwraith"], abilities=[
        dict(name="Ricochet", spell=1272758, source="Sylvestris Dusksong", cast=2,
             times=ev(13, 10.5, 56) + ev(139, 10.5, 260)),
        dict(name="Charged Shot", spell=1272771, source="Sylvestris Dusksong", cast=4,
             times=ev(17, 17, 56) + ev(143, 17, 260)),
        dict(name="Elune's Grace", spell=1272794, source="Sylvestris Dusksong", cast=0, times=[56]),
        dict(name="Ruination", spell=1272973, source="Stormwraith", cast=0, times=ev(68, 24, 260)),
        dict(name="Storm Leap", spell=1272959, source="Stormwraith", cast=0, times=ev(69, 15.4, 260)),
        dict(name="Lightning Aura", spell=1307007, source="Stormwraith", cast=0, times=[113]),
    ]),
    # Fixed 142.2 s cycle. Fojji lists cycle 1 (+ the start of cycle 2);
    # the rest of cycle 2 is his cycle-1 times + 142.2.
    dict(encounter=3341, name="Anara Chillwind", encounter_name="Priestess of the Eclipse", order=4000, length=284,
         npcs=["Anara Chillwind"], abilities=[
        dict(name="Lunar Mark", spell=1271351, source="Anara Chillwind", cast=1.5, times=[5.9, 27.8, 49.7, 148.0, 170.0, 191.9]),
        dict(name="Lunar Fire", spell=1270650, source="Anara Chillwind", cast=1.5, times=[10.7, 42.4, 152.8, 184.6]),
        dict(name="Lunar Venting", spell=1271100, source="Anara Chillwind", cast=0, times=cyc([16], 142.2, 2)),      # V
        dict(name="Starfall", spell=1286114, source="Anara Chillwind", cast=2.5, times=cyc([15.6, 33.9, 52.1], 142.2, 2)),
        dict(name="Astral Bulwark", spell=1271632, source="Anara Chillwind", cast=2, times=cyc([60.6], 142.2, 2)),
        dict(name="Lunar Cascade", spell=1288388, source="Anara Chillwind", cast=1, times=cyc([64.2], 142.2, 2)),
        dict(name="Umbral Mark", spell=1271352, source="Anara Chillwind", cast=1.5, times=cyc([81.2, 112.8], 142.2, 2)),
        dict(name="Umbral Fire", spell=1270651, source="Anara Chillwind", cast=1.5, times=cyc([90.9, 122.5], 142.2, 2)),
        dict(name="Umbral Venting", spell=1271047, source="Anara Chillwind", cast=0, times=cyc([97, 115], 142.2, 2)),  # V
        dict(name="Singularity", spell=1293989, source="Anara Chillwind", cast=2, times=cyc([139.4], 142.2, 2)),
    ]),
    dict(encounter=3342, name="Elder Minderel", encounter_name="The Restoration of Ala'ro", order=5000, length=285,
         npcs=["Elder Minderel", "Huntress Sylandris", "Huntress Aelandra", "Druid of the Talon", "Druid of the Claw"], abilities=[
        dict(name="Lucent Beam", spell=1288490, source="Elder Minderel", cast=0, times=[16.1]),
        dict(name="Lunar Rage", spell=1306794, source="Huntress Sylandris", cast=5, times=[30, 49]),           # V
        dict(name="Debilitate", spell=1286040, source="Druid of the Talon", cast=1.5, times=[37, 67, 97]),     # V
        dict(name="Berserk", spell=1287747, source="Druid of the Claw", cast=0, times=[76, 137]),              # V
        dict(name="Crystallize", spell=1286050, source="Elder Minderel", cast=0, times=ev(109, 43, 285)),      # V
        dict(name="Cyclone", spell=1286042, source="Elder Minderel", cast=2, times=ev(121, 23, 285)),          # V
        dict(name="Moonfire", spell=None, source="Elder Minderel", cast=0, times=ev(122, 23, 285)),            # V
        dict(name="Prismatic Affliction", spell=1286043, source="Elder Minderel", cast=2, times=[231, 279]),   # V
    ]),
    dict(encounter=3343, name="Tracker Stillwind", order=6000, length=250,
         npcs=["Tracker Stillwind"], abilities=[
        dict(name="Multi-Shot", spell=1293958, source="Tracker Stillwind", cast=0.5, times=[10.9, 31.5, 103.0, 123.7, 195.5, 216.1]),
        dict(name="Serrated Barb", spell=1287976, source="Tracker Stillwind", cast=0.5, times=ev(16, 23.5, 250)),  # V
        dict(name="Frosted Armaments", spell=1294274, source="Tracker Stillwind", cast=0, times=[46.0, 138.1, 230.6]),
        dict(name="Freezing Arrow", spell=1288845, source="Tracker Stillwind", cast=1, times=[55, 73, 91, 147, 165, 183]),  # V
        dict(name="Howling Wind", spell=1285990, source="Tracker Stillwind", cast=3, times=[56.9, 86.0, 149.0, 178.2, 241.6]),
        dict(name="Pierce Armor", spell=1288908, source="Tracker Stillwind", cast=0, times=[61.7, 154.0, 246.5]),
        dict(name="Fiery Armaments", spell=1294270, source="Tracker Stillwind", cast=0, times=[92.1, 184.4]),
        dict(name="Enrage", spell=1288972, source="Tracker Stillwind", cast=0, times=[183]),                    # V
    ]),
    dict(encounter=3344, name="Ancient of Decay", order=7000, length=232,
         npcs=["Ancient of Decay", "Fungus"], abilities=[
        dict(name="Mycosis", spell=None, source="Ancient of Decay", cast=0, times=ev(11, 12.5, 232)),          # V
        dict(name="Rotting Breath", spell=1258572, source="Ancient of Decay", cast=0, times=fv([15.7, 34.0], 18.5, 232)),
        dict(name="Spore Explosion", spell=1315458, source="Fungus", cast=5, times=[25.8, 76.8, 125.8, 178.8]),
    ]),
    # The husk died at 53 in the fill-in kill; its casts stop there.
    dict(encounter=3345, name="Gharalis the Abyssal", order=8000, length=93,
         npcs=["Gharalis the Abyssal", "Kathris"], abilities=[
        dict(name="Rotting Spit", spell=1263726, source="Gharalis the Abyssal", cast=3, times=[8.3, 27.8, 47.3]),
        dict(name="Boiling Scream", spell=1263086, source="Gharalis the Abyssal", cast=2, times=[11.9, 44.9]),
        dict(name="Reeking Miasma", spell=1298627, source="Gharalis the Abyssal", cast=0, times=[14.3, 33.8]),
        dict(name="Vicious Bite", spell=1263129, source="Gharalis the Abyssal", cast=0, times=[20.7, 41.1]),
        dict(name="Piercing Wail", spell=1287735, source="Kathris", cast=0, times=[83.5]),                     # V
    ]),
    dict(encounter=3346, name="Kathris", encounter_name="Kathris the Haunted", order=9000, length=165,
         npcs=["Kathris", "Fragmented Soul"], abilities=[
        dict(name="Shrouding Bolt", spell=1269404, source="Kathris", cast=1.5, times=fv([5.0], 33, 165)),
        dict(name="Shriek", spell=1269546, source="Kathris", cast=2, times=[7.3, 17.3, 27.3, 73.3, 119.3]),
        dict(name="Tortured Mind", spell=1289435, source="Kathris", cast=0, times=[19.7, 80.7, 141.7]),        # V
        dict(name="Haunt", spell=1269554, source="Kathris", cast=1.5, times=[22.4, 75.0, 127.6]),              # V
        dict(name="Soul Tether", spell=1270498, source="Kathris", cast=3, times=TETHER),
        dict(name="Soul Rip", spell=1269555, source="Kathris", cast=0, times=plus(TETHER, 3.0)),
        dict(name="Soul Vigor", spell=1270187, source="Kathris", cast=0, times=plus(TETHER, 9.7)),
        dict(name="Kathris Returns", spell=None, source="Kathris", cast=0, times=[t for t in plus(TETHER, 33.0) if t <= 165]),
    ]),
    dict(encounter=3347, name="Council of Thorns", order=10000, length=323,
         npcs=["Elder Sendariel", "Lady Starsong", "Baelin Ashleaf", "Mave Whisperwind", "Treant"], abilities=[
        dict(name="Dire Cat Form", spell=1289136, source="Baelin Ashleaf", cast=0, times=fv([6.0, 76.5, 146.9, 217.4], 70.5, 323)),
        dict(name="Barkskin", spell=1289128, source="Elder Sendariel", cast=0,
             times=fv([10.9, 34.0, 54.6, 75.3, 95.9, 116.6, 137.2, 157.8, 178.5, 199.1], 20.6, 323)),
        dict(name="Force of Nature", spell=1281765, source="Elder Sendariel", cast=0, times=ev(16, 31, 323)),    # V
        dict(name="Tranquility", spell=1280634, source="Mave Whisperwind", cast=0, times=fv([20.6, 42.5], 21.3, 323)),
        dict(name="Starsurge", spell=1280472, source="Lady Starsong", cast=3, times=ev(21, 24, 323)),           # V
        dict(name="Hurricane", spell=1289129, source="Elder Sendariel", cast=3,
             times=fv([30.4, 64.3, 98.3, 132.3, 166.3, 200.3, 234.4], 34, 323)),
        dict(name="Dire Bear Form", spell=1289137, source="Baelin Ashleaf", cast=0, times=fv([36.1, 106.5, 176.9], 70.5, 323)),
        dict(name="Mass Insect Swarm", spell=1289133, source="Lady Starsong", cast=0, times=fv([46.1, 93.3], 46, 323)),
        dict(name="Empowering Roar", spell=1289145, source="Baelin Ashleaf", cast=0, times=fv([61.9, 132.3, 202.7], 70.5, 323)),
        dict(name="Stun", spell=1289143, source="Baelin Ashleaf", cast=0, times=ev(65, 70.6, 323)),             # V
    ]),
    # Fojji: Dreamless Waking 35 s after the Unstable Dream cast starts; the
    # fill-in kill's Dream started ~51 (Waking seen at 86).
    dict(encounter=3348, name="Nythus the Dreambound", order=11000, length=250,
         npcs=["Nythus the Dreambound", "Crushing Bramble"], abilities=[
        dict(name="Emerald Lightning", spell=1296416, source="Nythus the Dreambound", cast=2, times=fv([9.6], 17.4, 250)),
        dict(name="Breath of Decay", spell=1315237, source="Nythus the Dreambound", cast=3, times=fv([13.7], 18.3, 250)),
        dict(name="Crushing Embrace", spell=1334278, source="Nythus the Dreambound", cast=0, times=[30.5, 81.5, 134.5, 184.5, 237.5]),
        dict(name="Unstable Dream", spell=1270643, source="Nythus the Dreambound", cast=5, times=[51]),          # V
        dict(name="Dreamless Waking", spell=1270648, source="Nythus the Dreambound", cast=0, times=[86]),
    ]),
    # Fojji: form changes 20.6 / 58.2 / 103.2 / 140.8 / 185.6 (his 222.0 is
    # cancelled by the Wild Form yell); after the yell: Wild Form +6.0,
    # Dreadful Screech and Assimilation +21.8, Dire Laceration +23.0/+41.7,
    # Chain Lightning +34.3/+47.9. Which form each change is: the fill-in kill.
    dict(encounter=3349, name="Valdrus Blackthorne", encounter_name="The Wild King", order=12000, length=402,
         npcs=["Valdrus Blackthorne"], abilities=[
        dict(name="Spider Form", spell=1268815, source="Valdrus Blackthorne", cast=3, times=[20.6, 103.2]),
        dict(name="Malignancy", spell=1269624, source="Valdrus Blackthorne", cast=0,
             times=[35, 44, 117, 128] + ev(211, 21, 402)),                                                       # V
        dict(name="Dreamfall", spell=1269045, source="Valdrus Blackthorne", cast=3, times=[54.6]),
        dict(name="Thunder Lizard Form", spell=1268826, source="Valdrus Blackthorne", cast=3, times=[58.2]),
        dict(name="Chain Lightning", spell=1269904, source="Valdrus Blackthorne", cast=0,
             times=[69, 78, 89] + fv(plus([34.3, 47.9], YELL), 12.5, 402)),
        dict(name="Savage Slam", spell=1269868, source="Valdrus Blackthorne", cast=3, times=[77, 87.7]),          # V
        dict(name="Convoke the Spirits", spell=1269047, source="Valdrus Blackthorne", cast=3, times=[137.2]),
        dict(name="Dread Raven Form", spell=1268774, source="Valdrus Blackthorne", cast=3, times=[140.8]),
        dict(name="Dreadful Screech", spell=1269585, source="Valdrus Blackthorne", cast=0, times=[160] + plus([21.8], YELL)),
        dict(name="Form Change", spell=None, source="Valdrus Blackthorne", cast=3, times=[185.6]),
        dict(name="Wild Form", spell=1269150, source="Valdrus Blackthorne", cast=15, times=plus([6.0], YELL)),
        dict(name="Assimilation", spell=1269048, source="Valdrus Blackthorne", cast=0, times=plus([21.8], YELL)),
        dict(name="Dire Laceration", spell=1269603, source="Valdrus Blackthorne", cast=0,
             times=fv(plus([23.0, 41.7], YELL), 19, 402)),
    ]),
]

#!/usr/bin/env python3
"""Synthesise every Beltbreaker sound effect and music stem from scratch.

All audio is original: generated here with numpy oscillators, noise and
envelopes. Run `python3 tools/audio.py` (needs numpy and ffmpeg with
libvorbis). Writes godot/assets/sfx/*.wav, godot/assets/music/*.ogg and
godot/assets/ambience/*.ogg. The music itself is composed in tools/score.py
(v0.80); music() and music25() below are the older short loops, kept for
reference. `--v025` writes only the v0.25 sound pass.
"""
import os, subprocess, wave
import numpy as np

SR = 22050
ROOT = os.path.join(os.path.dirname(__file__), "..", "godot", "assets")
rng = np.random.default_rng(1234)

def t(d):
    return np.arange(int(SR * d)) / SR

def env(n, a=0.005, d=0.1, s=0.0, r=0.1, total=None):
    total = total or n / SR
    x = np.zeros(n)
    ts = np.arange(n) / SR
    x = np.where(ts < a, ts / max(a, 1e-6), np.exp(-(ts - a) / max(d, 1e-6)) * (1 - s) + s)
    rel = np.clip((total - ts) / max(r, 1e-6), 0, 1)
    return x * rel

def noise(n):
    return rng.uniform(-1, 1, n)

def lowpass(x, cutoff):
    a = np.exp(-2 * np.pi * cutoff / SR)
    y = np.zeros_like(x)
    acc = 0.0
    for i in range(len(x)):
        acc = (1 - a) * x[i] + a * acc
        y[i] = acc
    return y

def lp_fast(x, cutoff, passes=1):
    # vectorised one-pole via scipy-free recursive filter using cumulative trick
    a = np.exp(-2 * np.pi * cutoff / SR)
    for _ in range(passes):
        y = np.empty_like(x)
        acc = 0.0
        # chunked python loop is fine for the short clips we make
        for i, v in enumerate(x):
            acc = (1 - a) * v + a * acc
            y[i] = acc
        x = y
    return x

def highpass(x, cutoff):
    return x - lp_fast(x, cutoff)

def sine(f, d, phase=0.0):
    tt = t(d)
    if np.isscalar(f):
        return np.sin(2 * np.pi * f * tt + phase)
    return np.sin(2 * np.pi * np.cumsum(f) / SR + phase)

def saw(f, d):
    tt = t(d)
    ph = (np.cumsum(np.full(len(tt), f) if np.isscalar(f) else f) / SR) % 1.0
    return 2 * ph - 1

def square(f, d, duty=0.5):
    tt = t(d)
    ph = (np.cumsum(np.full(len(tt), f) if np.isscalar(f) else f) / SR) % 1.0
    return np.where(ph < duty, 1.0, -1.0)

def norm(x, peak=0.85):
    m = np.max(np.abs(x)) or 1
    return x / m * peak

# Made from real recordings since the sound revamp (tools/sound_out.py): the
# versions in here are no longer written.
REPLACED = set("""ab_arc ab_broadside ab_charge ab_cloak ab_combo ab_dash ab_decoy ab_deny ab_drones ab_emp ab_flak ab_flak_pop
ab_gravity ab_hook ab_implode ab_ion ab_lance ab_lance_charge ab_mine ab_mine_blast ab_multi ab_nova ab_overdrive
ab_paint ab_ram ab_ram_hit ab_ready ab_repair ab_rockets ab_seismic ab_shield ab_thermal ab_torp_hit ab_torpedo
ab_wing achievement acid_splash alert beast_bite beast_growl beast_hurt beast_roar bolt break break_big brood_call
brood_fill brood_hiss brood_spine brood_spit build burrow case_0 case_1 case_2 case_3 case_search clamp claw_swipe
clear collect contract crunch dax_arc dax_beep dax_blow dax_charge dax_dash dax_down dax_edge dax_fuse dax_hold
dax_jet dax_rail dax_snap dax_step dax_swish dax_vent deliver discover discover_big dry engine_atlas engine_corvane
engine_helix engine_loop engine_optimus engine_umbra engine_wartech equip explode foe_dmr foe_light foe_rifle
foe_shotgun foe_smg foot_hit foot_hurt foot_kill foot_land foot_ricochet foot_roll foot_squelch foot_wall foot_ward
foot_whizz fracture giant_bite giant_burst giant_crack giant_death giant_far giant_growl giant_gulp giant_hurt
giant_inhale giant_lash giant_roar giant_rumble giant_sand giant_slam giant_spit giant_stone giant_tell giant_tired
giant_wave green_buzz green_click green_crouch green_gun green_hiss green_hook green_land green_leap green_lure
green_pass green_pop green_rattle green_scream green_swish green_wings gun_battle gun_bone gun_bow gun_catch
gun_clang gun_coil gun_curse gun_dmr gun_dragon gun_drum gun_duel gun_echo gun_fade gun_flame gun_frost gun_gavel
gun_grub gun_gulp gun_heavy gun_hex gun_hush gun_ice gun_ironclad gun_jade gun_jar gun_king gun_kings gun_knuckle
gun_lever gun_light gun_lmg gun_lucky gun_mark gun_maw gun_nail gun_needle gun_night gun_odds gun_patter gun_plasma
gun_pop gun_prism gun_rail gun_ram gun_rifle gun_rivet gun_rockets gun_royal gun_sapper gun_saw gun_sawn gun_shotgun
gun_siege gun_slab gun_smg gun_spit gun_thump gun_verdict gun_volt gun_warhound gun_weld gun_wind hangar_door
hangar_klaxon hangar_seal hill_call hill_crash hill_death hill_groan hill_horn hill_hurt hill_rise hill_roar
hill_snort hill_step hill_tree hit_hull hit_shield hit_take holt_door holt_draw holt_gun holt_klaxon holt_light
holt_lock holt_order holt_ring holt_slam holt_step holt_swish holt_whistle hull_alarm ivy_breath ivy_dig ivy_hum
ivy_knock ivy_latch ivy_laugh ivy_rasp ivy_scream ivy_shovel ivy_snap ivy_spill ivy_swish keep_bell keep_chain
keep_cough keep_creak keep_fall keep_groan keep_grunt keep_lever keep_rumble keep_shot keep_sigh keep_slam keep_soul
keep_swing kell_burst kell_chain kell_claw kell_door kell_down kell_hammer kell_horn kell_ingot kell_jet kell_ladle
kell_pour kell_servo kell_stamp kell_steam kell_step kell_swing king_burst king_crouch king_eclipse king_grunt
king_heave king_horn king_horns king_pull king_roar king_slam king_step king_swing king_vent king_void krak_burst
krak_crack krak_cut krak_death krak_drip krak_groan krak_hurt krak_rise krak_roar krak_sing krak_slam krak_spit
krak_splash krak_whoosh laser_loop laser_spool launch light_on loot_0 loot_1 loot_2 loot_3 loot_search machine_loop
mag_in mag_out malo_catch malo_charge malo_crash malo_grunt malo_hoof malo_hurt malo_load malo_pant malo_rev
malo_rip malo_roar malo_slam malo_snort malo_step malo_tear malo_throw marsh_break marsh_charge marsh_chime
marsh_prism marsh_rack marsh_rail marsh_ring marsh_rise marsh_salute marsh_sight marsh_step marsh_swish nest_beat
nest_door notify or_bell or_crack or_hum or_ring overheat panel place pulse pump purchase radio_crackle ray_breath
ray_call ray_charge ray_clap ray_crash ray_cut ray_feed ray_hurt ray_lash ray_nova ray_orb ray_pass ray_scream
ray_strike ray_tell ray_tired ray_wing research rock_alarm rock_clean rock_creak ship_break skin slam sw_cannon
sw_click sw_crack sw_crash sw_creak sw_distort sw_drop sw_enemy sw_fell sw_grab sw_hurt sw_laser sw_rail sw_raise
sw_roar sw_roots sw_scatter sw_snap sw_spear sw_step sw_sweep sw_tell sw_tired sw_wake swoop thorn_burst thorn_creak
thorn_crouch thorn_growl thorn_gulp thorn_hiss thorn_hound thorn_howl thorn_hurt thorn_land thorn_leap thorn_pant
thorn_rake thorn_rustle thorn_spit thorn_splash thorn_step thorn_whistle tick tin_boom tin_clang tin_cock tin_creak
tin_drag tin_fall tin_flame tin_heave tin_roar tin_scrape tin_slam tin_steam tin_step tin_swing tin_vent tin_whistle
ui_close ui_open ult_charge ult_lance ult_ready upgrade vale_breath vale_burst vale_cock vale_coin vale_count
vale_draw vale_guns vale_heel vale_hurt vale_hush vale_laugh vale_smoke vale_snap vale_stick vale_swish vale_tut
vc_bomb vc_boom vc_burn vc_click vc_crack vc_crash vc_dive vc_grab vc_groan vc_hurt vc_raise vc_roar vc_rumble
vc_scuttle vc_smash vc_snip vc_splash vc_spray vc_step vc_surge vc_sweep vc_tell vc_tired vc_wake ves_beat ves_boom
ves_bounce ves_breath ves_crouch ves_cry ves_dash ves_hurt ves_lamp ves_land ves_line ves_pack ves_pass ves_shot
ves_sight ves_step ves_stick ves_swish ves_whistle ward_beat ward_bite ward_breath ward_click ward_fill ward_gag
ward_grunt ward_hatch ward_heave ward_hum ward_rattle ward_scream ward_slam ward_spit ward_splat ward_step
ward_swing warp wash_clunk wash_done wash_loop wash_tick wing""".split())


def write_wav(name, x):
    if name in REPLACED:
        return
    os.makedirs(os.path.join(ROOT, "sfx"), exist_ok=True)
    x = np.clip(x, -1, 1)
    data = (x * 32767).astype("<i2").tobytes()
    with wave.open(os.path.join(ROOT, "sfx", name + ".wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes(data)

def write_ogg(name, x, sub="music", q=3):
    os.makedirs(os.path.join(ROOT, sub), exist_ok=True)
    tmp = os.path.join(ROOT, sub, name + ".tmp.wav")
    x = np.clip(x, -1, 1)
    with wave.open(tmp, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((x * 32767).astype("<i2").tobytes())
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", tmp, "-c:a", "libvorbis", "-q:a", str(q), os.path.join(ROOT, sub, name + ".ogg")], check=True)
    os.remove(tmp)

def midi(n):
    return 440.0 * 2 ** ((n - 69) / 12)

# ------------------------------------------------------------------ SFX
def sfx():
    # Loops (integer number of cycles so they wrap cleanly)
    d = 1.0
    f = 110.0
    # mining beam hum: a heavy sub under a detuned saw pair and a buzzing
    # upper partial, throbbing at 6 Hz (8 Hz on the crackle) like a beam under load
    x = 0.45 * saw(f, d) + 0.3 * saw(111.0, d) + 0.25 * square(f * 2, d, 0.3) + 0.15 * sine(f * 4, d)
    x += 0.55 * sine(f / 2, d)
    x *= 0.75 + 0.25 * sine(6.0, d)
    x += 0.12 * noise(len(x)) * (0.6 + 0.4 * sine(8.0, d))
    write_wav("laser_loop", norm(lp_fast(x, 2600), 0.7))
    x = 0.6 * sine(55.0, d) + 0.25 * sine(110.0, d) + 0.5 * lp_fast(noise(int(SR * d)), 300)
    write_wav("engine_loop", norm(x, 0.6))
    x = 0.4 * sine(50.0, 2.0) + 0.2 * sine(100.0, 2.0)
    clank = np.zeros(int(SR * 2.0))
    for k in range(4):
        s = int(SR * (0.1 + k * 0.5))
        n = int(SR * 0.12)
        clank[s:s + n] += highpass(noise(n), 1500) * env(n, 0.001, 0.03) * 0.5
    write_wav("machine_loop", norm(x + clank + 0.15 * lp_fast(noise(int(SR * 2)), 200), 0.5))

    def zap(f0, f1, d, wave_fn=square):
        fr = np.linspace(f0, f1, int(SR * d))
        return wave_fn(fr, d) * env(len(fr), 0.002, d / 3)
    write_wav("pulse", norm(zap(1800, 500, 0.09) + 0.3 * noise(int(SR * 0.09)) * env(int(SR * 0.09), 0.001, 0.02), 0.5))
    n = int(SR * 0.4)
    write_wav("launch", norm(sine(np.linspace(160, 50, n), 0.4) * env(n, 0.002, 0.12) + highpass(noise(n), 800) * env(n, 0.05, 0.15) * 0.4))
    n = int(SR * 0.9)
    write_wav("explode", norm(lp_fast(noise(n), 900) * env(n, 0.002, 0.25) + sine(np.linspace(90, 30, n), 0.9) * env(n, 0.002, 0.2), 0.9))
    n = int(SR * 0.35)
    rock = lp_fast(noise(n), 2200) * env(n, 0.001, 0.07)
    for k in range(5):
        s = int(SR * rng.uniform(0.0, 0.2)); m = int(SR * 0.04)
        rock[s:s + m] += highpass(noise(m), 1200) * env(m, 0.001, 0.01) * 0.6
    write_wav("break", norm(rock + sine(np.linspace(120, 60, n), 0.35) * env(n, 0.001, 0.06) * 0.7, 0.8))
    n = int(SR * 0.9)
    big = lp_fast(noise(n), 1400) * env(n, 0.002, 0.25)
    for k in range(10):
        s = int(SR * rng.uniform(0.0, 0.5)); m = int(SR * 0.06)
        big[s:s + m] += highpass(noise(m), 900) * env(m, 0.001, 0.02) * 0.5
    write_wav("break_big", norm(big + sine(np.linspace(80, 35, n), 0.9) * env(n, 0.002, 0.3), 0.9))
    n = int(SR * 0.12)
    write_wav("collect", norm(sine(np.linspace(880, 1320, n), 0.12) * env(n, 0.002, 0.04) + 0.3 * sine(1760, 0.12) * env(n, 0.002, 0.02), 0.45))
    def notes(seq, step, dur, wave_fn=sine, decay=0.15, harm=0.3):
        total = step * (len(seq) - 1) + dur
        out = np.zeros(int(SR * total))
        for i, m in enumerate(seq):
            s = int(SR * step * i); nn = int(SR * dur)
            v = wave_fn(midi(m), dur) + harm * sine(midi(m) * 2, dur)
            out[s:s + nn] += v * env(nn, 0.003, decay)
        return out
    write_wav("deliver", norm(notes([84, 91], 0.07, 0.3, decay=0.12), 0.5))
    write_wav("upgrade", norm(notes([72, 76, 79, 84], 0.06, 0.3, wave_fn=lambda f, d: square(f, d, 0.25) * 0.5, decay=0.1), 0.5))
    n = int(SR * 0.3)
    servo = sine(np.linspace(300, 600, n), 0.3) * env(n, 0.02, 0.1) * 0.3
    servo[:int(SR * 0.05)] += highpass(noise(int(SR * 0.05)), 1000) * env(int(SR * 0.05), 0.001, 0.01)
    write_wav("equip", norm(servo, 0.5))
    n = int(SR * 0.6)
    b = np.zeros(n)
    for k in range(3):
        s = int(SR * k * 0.15); m = int(SR * 0.08)
        b[s:s + m] += (highpass(noise(m), 700) * 0.7 + sine(180, 0.08) * 0.5) * env(m, 0.001, 0.025)
    write_wav("build", norm(b, 0.6))
    write_wav("research", norm(notes([69, 73, 76, 81], 0.0, 1.0, decay=0.5) * 0.5, 0.45))
    bell = lambda f, d: sine(f, d) + 0.5 * sine(f * 2.76, d) + 0.25 * sine(f * 5.4, d)
    write_wav("discover", norm(notes([88, 93, 100], 0.08, 0.7, wave_fn=bell, decay=0.3), 0.5))
    big = notes([76, 83, 88, 95, 100], 0.09, 1.4, wave_fn=bell, decay=0.6)
    pad = sum(sine(midi(m), len(big) / SR) for m in [64, 71, 76]) * env(len(big), 0.3, 1.5) * 0.25
    write_wav("discover_big", norm(big + pad, 0.6))
    write_wav("clear", norm(notes([67, 72, 76, 79, 84], 0.12, 0.6, wave_fn=lambda f, d: saw(f, d) * 0.4, decay=0.3), 0.6))
    write_wav("contract", norm(notes([79, 86], 0.1, 0.4, decay=0.2), 0.5))
    write_wav("achievement", norm(notes([84, 88, 91, 96], 0.07, 0.5, wave_fn=bell, decay=0.25), 0.5))
    # interface click: a soft glassy tap (two sines), not a harsh square blip
    n = int(SR * 0.04)
    write_wav("tick", norm((sine(1450, 0.04) + 0.45 * sine(2900, 0.04)) * env(n, 0.001, 0.009), 0.22))
    n = int(SR * 1.0)
    write_wav("warp", norm(highpass(noise(n), 400) * env(n, 0.4, 0.3) * 0.5 + sine(np.linspace(100, 1200, n), 1.0) * env(n, 0.5, 0.3) * 0.4, 0.6))
    n = int(SR * 0.6)
    alarm = np.zeros(n)
    for k in range(2):
        s = int(SR * k * 0.2); m = int(SR * 0.12)
        alarm[s:s + m] += square(990, 0.12) * env(m, 0.002, 0.08) * 0.4
    alarm += highpass(noise(n), 2500) * env(n, 0.05, 0.25) * 0.3
    write_wav("overheat", norm(alarm, 0.5))
    n = int(SR * 0.15)
    write_wav("clamp", norm((highpass(noise(n), 1500) * 0.6 + sine(320, 0.15) * 0.6) * env(n, 0.001, 0.03), 0.5))
    n = int(SR * 0.5)
    grind = lp_fast(noise(n), 700) * (0.6 + 0.4 * square(18, 0.5)) * env(n, 0.01, 0.2)
    write_wav("crunch", norm(grind, 0.6))
    ui_sounds()

def ui_sounds():
    """Neon interface set: window open/close, toasts, alerts, title swoop."""
    # window open: quick rising filtered sweep with a soft two-note chime
    n = int(SR * 0.22)
    sweep = sine(np.linspace(500, 1300, n), 0.22) * env(n, 0.004, 0.05) * 0.5
    chime = (sine(midi(88), 0.22) + 0.4 * sine(midi(95), 0.22)) * env(n, 0.03, 0.06) * 0.35
    write_wav("ui_open", norm(sweep + chime + highpass(noise(n), 3000) * env(n, 0.001, 0.02) * 0.15, 0.35))
    # window close: the same sweep falling
    n = int(SR * 0.16)
    write_wav("ui_close", norm(sine(np.linspace(1100, 420, n), 0.16) * env(n, 0.003, 0.04) * 0.6 + highpass(noise(n), 2500) * env(n, 0.001, 0.015) * 0.12, 0.3))
    # notification: soft glassy blip, a fifth apart
    n = int(SR * 0.2)
    b = np.zeros(n)
    for k, m in enumerate([86, 93]):
        s0 = int(SR * k * 0.05); nn = n - s0
        b[s0:] += (sine(midi(m), nn / SR) + 0.3 * sine(midi(m) * 2.76, nn / SR)) * env(nn, 0.002, 0.05)
    write_wav("notify", norm(b, 0.3))
    # alert: low two-tone klaxon blip for bad news
    n = int(SR * 0.34)
    a = np.zeros(n)
    for k, f in enumerate([660, 520]):
        s0 = int(SR * k * 0.14); m = int(SR * 0.16)
        a[s0:s0 + m] += (square(f, 0.16, 0.4) * 0.35 + sine(f, 0.16)) * env(m, 0.003, 0.06)
    write_wav("alert", norm(lp_fast(a, 2600), 0.4))
    # title swoop: airy whoosh falling from orbit, with a low thrust swell
    n = int(SR * 1.6)
    air = highpass(lp_fast(noise(n), 2200), 300) * env(n, 0.5, 0.5, total=1.6)
    rumble = sine(np.linspace(70, 45, n), 1.6) * env(n, 0.6, 0.6, total=1.6)
    write_wav("swoop", norm(air * 0.7 + rumble * 0.5, 0.6))

# ----------------------------------------------------------------- music
BPM = 96
BEAT = 60 / BPM
BARS = 16
LOOP = BARS * 4 * BEAT  # 40 s

def stem_pad():
    out = np.zeros(int(SR * LOOP))
    chords = [[57, 64, 67, 71, 74], [53, 60, 64, 69, 72], [48, 55, 59, 64, 67], [55, 62, 66, 69, 74]]
    seg = LOOP / 4
    for ci, ch in enumerate(chords):
        s = int(SR * ci * seg); n = int(SR * (seg + 1.5))
        v = np.zeros(n)
        for m in ch:
            f = midi(m)
            v += 0.5 * saw(f * 1.003, n / SR) + 0.5 * saw(f * 0.997, n / SR)
        v = lp_fast(v, 900)
        e = env(n, 1.5, 999, 1.0, 1.5)
        end = min(len(out), s + n)
        out[s:end] += (v * e)[: end - s]
        if s + n > len(out):  # wrap the tail for a seamless loop
            out[: s + n - len(out)] += (v * e)[end - s:]
    wind = lp_fast(noise(len(out)), 500) * (0.5 + 0.5 * np.sin(2 * np.pi * np.arange(len(out)) / len(out) * 2))
    return norm(out + wind * 0.6, 0.55)

def stem_arp():
    out = np.zeros(int(SR * LOOP))
    chords = [[69, 72, 76, 79], [65, 69, 72, 77], [67, 71, 74, 79], [67, 71, 74, 78]]
    step = BEAT / 4
    nsteps = int(LOOP / step)
    for i in range(nsteps):
        ch = chords[int(i * step / (LOOP / 4)) % 4]
        m = ch[[0, 1, 2, 3, 2, 1, 3, 2][i % 8]] + (12 if i % 16 >= 12 else 0)
        s = int(SR * i * step); n = int(SR * 0.25)
        v = (square(midi(m), 0.25, 0.3) * 0.4 + sine(midi(m), 0.25)) * env(n, 0.002, 0.07)
        for k, gain in [(0, 1.0), (int(SR * BEAT * 0.75), 0.35), (int(SR * BEAT * 1.5), 0.15)]:
            a = (s + k) % len(out)
            end = min(len(out), a + n)
            out[a:end] += (v * gain)[: end - a]
    return norm(lp_fast(out, 3000), 0.45)

def stem_bass():
    out = np.zeros(int(SR * LOOP))
    roots = [45, 41, 36, 43]
    step = BEAT / 2
    for i in range(int(LOOP / step)):
        r = roots[int(i * step / (LOOP / 4)) % 4]
        m = r + (12 if i % 4 == 3 else 0)
        s = int(SR * i * step); n = int(SR * step * 0.95)
        v = (sine(midi(m), n / SR) + 0.4 * saw(midi(m), n / SR)) * env(n, 0.005, 0.18)
        out[s:s + n] += v[: len(out) - s]
    return norm(lp_fast(out, 500), 0.6)

def stem_drums():
    out = np.zeros(int(SR * LOOP))
    step = BEAT / 4
    for i in range(int(LOOP / step)):
        s = int(SR * i * step)
        if i % 4 == 0:
            n = int(SR * 0.3)
            k = sine(np.linspace(120, 40, n), 0.3) * env(n, 0.001, 0.09)
            out[s:s + n] += k[: len(out) - s] * 0.9
        if i % 8 == 4:
            n = int(SR * 0.25)
            c = (highpass(noise(n), 900) * 0.6 + sine(210, 0.25) * 0.3) * env(n, 0.001, 0.06)
            out[s:s + n] += c[: len(out) - s] * 0.6
        if i % 2 == 1:
            n = int(SR * 0.05)
            h = highpass(noise(n), 5000) * env(n, 0.001, 0.012) * (0.5 if i % 4 == 3 else 0.3)
            out[s:s + n] += h[: len(out) - s]
        if i % 16 == 14:
            n = int(SR * 0.18)
            m = highpass(noise(n), 2000) * square(700, 0.18) * env(n, 0.001, 0.05) * 0.3
            out[s:s + n] += m[: len(out) - s]
    return norm(out, 0.6)

def music():
    for name, fn in [("pad", stem_pad), ("arp", stem_arp), ("bass", stem_bass), ("drums", stem_drums)]:
        write_ogg(name, fn())
        print("music", name)

def mining_sfx():
    """Mining laser set: spool-up charge and the fracture boom (own random
    stream, so the other sounds stay exactly as they were)."""
    r = np.random.default_rng(77)
    nz = lambda n: r.uniform(-1, 1, n)
    # spool-up: a rising capacitor whine over a swelling low thrum, ending in a click
    d = 0.45
    n = int(SR * d)
    fr = np.geomspace(180, 1400, n)
    whine = sine(fr, d) * 0.5 + square(fr * 0.5, d, 0.25) * 0.2
    thrum = sine(np.linspace(40, 75, n), d) * 0.6
    sw = np.linspace(0, 1, n) ** 1.6
    x = (whine + thrum) * sw + lp_fast(nz(n), 1200) * 0.15 * sw
    click = int(SR * 0.012)
    x[-click:] += highpass(nz(click), 2000) * 0.8
    write_wav("laser_spool", norm(x * env(n, 0.02, 10, r=0.02), 0.6))
    # fracture: a sharp crack, a deep sub drop and a scatter of falling grit
    d = 1.2
    n = int(SR * d)
    crack = highpass(nz(n), 1500) * env(n, 0.0005, 0.025)
    sub = sine(np.geomspace(95, 28, n), d) * env(n, 0.003, 0.45)
    body = lp_fast(nz(n), 700) * env(n, 0.002, 0.3) * 0.8
    grit = np.zeros(n)
    for k in range(18):
        s0 = int(SR * r.uniform(0.08, 0.9)); m = int(SR * 0.03)
        grit[s0:s0 + m] += highpass(nz(m), 2500) * env(m, 0.001, 0.008) * r.uniform(0.15, 0.4)
    write_wav("fracture", norm(crack * 0.9 + sub * 1.1 + body + grit, 0.95))

def rock_sfx():
    """Breaking a big rock by hand (own random stream): the stone groaning
    before it surges, the warning that it is too hot, and a clean break."""
    r = np.random.default_rng(1224)
    nz = lambda n: r.uniform(-1, 1, n)
    # the groan: a low bend with stick and slip in it, and small cracks on top
    d = 0.7
    n = int(SR * d)
    slip = 0.55 + 0.45 * np.sign(sine(np.linspace(34, 19, n), d))
    x = sine(np.geomspace(150, 82, n), d) * slip * 0.7 + lp_fast(nz(n), 480) * slip * 1.4
    for k in range(5):
        s0 = int(SR * r.uniform(0.02, 0.6)); m = int(SR * 0.02)
        x[s0:s0 + m] += highpass(nz(m), 1800) * env(m, 0.0005, 0.005) * r.uniform(0.4, 0.9)
    write_wav("rock_creak", norm(x * env(n, 0.03, 0.3), 0.7))
    # too hot: a short two-tone pip, soft at the edges
    d = 0.11
    n = int(SR * d)
    x = sine(880.0, d) * 0.6 + sine(1318.0, d) * 0.4 + square(440.0, d, 0.3) * 0.12
    write_wav("rock_alarm", norm(x * env(n, 0.004, 0.045), 0.5))
    # a clean break: one hard knock, then the pieces ring like struck glass
    d = 1.5
    n = int(SR * d)
    x = highpass(nz(n), 1200) * env(n, 0.0005, 0.02) * 0.8 + sine(np.geomspace(120, 40, n), d) * env(n, 0.002, 0.22) * 0.9
    for i, f in enumerate([523.25, 783.99, 1046.5, 1567.98, 2093.0]):
        s0 = int(SR * (0.03 + 0.055 * i)); m = n - s0
        tone = sine(f, m / SR)[:m] + 0.35 * sine(f * 2.76, m / SR)[:m]
        x[s0:s0 + len(tone)] += tone * env(len(tone), 0.002, 0.42 - 0.04 * i) * (0.34 - 0.035 * i)
    write_wav("rock_clean", norm(x, 0.85))

def wash_sfx():
    """The salvage laser (own random stream): a pressure washer's roar, the
    note of a clean patch, a part coming loose and a hull washed bare."""
    r = np.random.default_rng(491)
    nz = lambda n: r.uniform(-1, 1, n)
    # the roar: noise that loops, its ends crossfaded, over a low motor
    d = 2.0
    n = int(SR * d)
    f = int(SR * 0.25)
    x = highpass(lp_fast(nz(n + f), 5200), 500) + lp_fast(nz(n + f), 420) * 1.6
    k = np.linspace(0, 1, f)
    x[:f] = x[:f] * np.sqrt(k) + x[n:] * np.sqrt(1 - k)
    x = x[:n] * (0.88 + 0.12 * sine(11.0, d)) + sine(55.0, d) * 0.22 + sine(110.0, d) * 0.12
    write_wav("wash_loop", norm(x, 0.6))
    # a clean patch: a small bright chime with a knock under it
    d = 0.22
    n = int(SR * d)
    x = sine(784.0, d) * env(n, 0.002, 0.06) + sine(1568.0, d) * env(n, 0.001, 0.035) * 0.45
    x += lp_fast(nz(n), 900) * env(n, 0.0005, 0.012) * 0.9
    write_wav("wash_tick", norm(x, 0.5))
    # a part comes loose: a heavy ring of plate
    d = 0.7
    n = int(SR * d)
    x = sum(sine(q, d) * env(n, 0.001, dc) * a for q, dc, a in ((92, 0.22, 1.0), (211, 0.16, 0.6), (347, 0.12, 0.4), (589, 0.07, 0.3)))
    x += lp_fast(nz(n), 1800) * env(n, 0.0005, 0.03)
    write_wav("wash_clunk", norm(x, 0.75))
    # washed bare: the patch chime run up to a held chord
    d = 1.5
    n = int(SR * d)
    x = np.zeros(n)
    for i, q in enumerate((392.0, 523.25, 659.25, 784.0, 1046.5)):
        s0 = int(SR * 0.07 * i)
        m = n - s0
        x[s0:] += sine(q, m / SR)[:m] * env(m, 0.003, 0.4) + sine(q * 2, m / SR)[:m] * env(m, 0.002, 0.18) * 0.3
    write_wav("wash_done", norm(x * np.clip((n - np.arange(n)) / (SR * 0.1), 0, 1), 0.6))

# ------------------------------------------------- v0.25 sound pass (#103)
# Own random stream again so every older file regenerates byte-for-byte.
# Ambience beds are filtered noise with slow, loop-periodic movement: no
# held drone tones anywhere, and every bed is mixed low in the game.

R25 = np.random.default_rng(2503)

def nz25(n):
    return R25.uniform(-1, 1, n)

def lp_var(x, cut):
    """One-pole lowpass whose cutoff (Hz, per sample array) moves over time."""
    a = np.exp(-2 * np.pi * np.asarray(cut) / SR)
    y = np.empty_like(x)
    acc = 0.0
    for i, v in enumerate(x):
        acc = (1 - a[i]) * v + a[i] * acc
        y[i] = acc
    return y

def band(x, lo, hi, passes=2):
    return highpass(lp_fast(x, hi, passes), lo)

def loopify(x, n, xf):
    """x holds n + xf samples: fold the tail over the head so it loops clean."""
    out = x[:n].copy()
    w = np.linspace(0, 1, xf)
    out[:xf] = out[:xf] * np.sqrt(w) + x[n:n + xf] * np.sqrt(1 - w)
    return out

def slow(n, cycles, r=None):
    """A smooth 0..1 curve built from whole cycles over n samples (loops)."""
    r = r or R25
    ph = np.arange(n) / n
    c = sum(r.uniform(0.5, 1.0) * np.sin(2 * np.pi * k * ph + r.uniform(0, 6.28)) for k in cycles)
    c = c - c.min()
    return c / (c.max() or 1)

def verb(x, taps=((0.031, 0.5), (0.047, 0.42), (0.071, 0.33), (0.113, 0.25), (0.167, 0.17), (0.241, 0.1)), tail=1.0):
    """A cheap room: a few decaying echoes, lowpassed, after the dry sound."""
    out = np.concatenate([x, np.zeros(int(SR * tail))])
    wet = np.zeros_like(out)
    for d, g0 in taps:
        k = int(SR * d)
        wet[k:k + len(x)] += x * g0
    return out + lp_fast(wet, 2500)

def put(buf, x, at, gain=1.0):
    """Mix x into buf at sample at, wrapping round the end (for loops)."""
    end = at + len(x)
    if end <= len(buf):
        buf[at:end] += x * gain
    else:
        k = len(buf) - at
        buf[at:] += x[:k] * gain
        buf[:len(x) - k] += x[k:] * gain

def amb_concourse():
    """A very quiet crowd: babble from many band-limited voices, no words."""
    L, X = 24.0, 1.5
    n = int(SR * (L + X))
    out = np.zeros(n)
    for v in range(7):
        lo = R25.uniform(250, 420); hi = R25.uniform(800, 1400)
        voice = band(nz25(n), lo, hi)
        # syllables: soft bursts at 3-5 a second, gathered into phrases
        syl = np.zeros(n)
        tt = R25.uniform(0, 0.3)
        while tt < L + X:
            m = int(SR * R25.uniform(0.09, 0.2)); s0 = int(SR * tt)
            if s0 + m < n:
                syl[s0:s0 + m] += np.hanning(m) * R25.uniform(0.4, 1.0)
            tt += R25.uniform(0.18, 0.32)
        phrase = slow(n, [1, 2, 3, 5]) ** 2
        out += voice * lp_fast(syl, 18) * phrase * R25.uniform(0.5, 1.0)
    room = lp_fast(nz25(n), 220) * 0.6
    x = lp_fast(out, 1600) * 3.0 + room
    return norm(loopify(x, int(SR * L), int(SR * X)), 0.5)

def amb_chime():
    """A distant announcement chime: three soft bell notes, no speech."""
    d = 1.6
    x = np.zeros(int(SR * 1.9))
    for k, m in enumerate([76, 72, 79]):
        f = midi(m)
        nn = int(SR * d)
        tone = (sine(f, d) + 0.25 * sine(f * 2.0, d) + 0.08 * sine(f * 3.01, d)) * env(nn, 0.012, 0.45)
        s0 = int(SR * k * 0.16)
        x[s0:s0 + nn] += tone[: len(x) - s0]
    return norm(lp_fast(verb(x, tail=1.2), 2400), 0.45)

def amb_steps():
    """Gentle footsteps crossing the hall: soft heel-toe pairs, far off."""
    n = int(SR * 3.2)
    x = np.zeros(n)
    tt = 0.05
    for k in range(6):
        g0 = R25.uniform(0.55, 1.0) * (0.6 + 0.4 * np.sin(k / 5 * np.pi))
        for off, cut, amp in [(0.0, 380, 1.0), (0.05, 1800, 0.35)]:
            m = int(SR * 0.07); s0 = int(SR * (tt + off))
            x[s0:s0 + m] += lp_fast(nz25(m), cut) * env(m, 0.002, 0.018) * amp * g0
        tt += R25.uniform(0.46, 0.56)
    return norm(lp_fast(verb(x, tail=0.6), 1500), 0.4)

def clank_hit(r_f=1.0):
    d = 0.6
    nn = int(SR * d)
    x = np.zeros(nn)
    for f, a, dec in [(520, 1.0, 0.12), (1370, 0.6, 0.07), (2210, 0.35, 0.05), (3140, 0.2, 0.03)]:
        x += sine(f * r_f, d) * env(nn, 0.001, dec) * a
    x += band(nz25(nn), 600, 3000) * env(nn, 0.001, 0.02) * 0.8
    return x

def amb_hangar():
    """Soft machinery bed: a low moving rumble, a ventilation swell and a
    few distant clanks with long hall tails."""
    L, X = 24.0, 1.5
    n = int(SR * (L + X))
    rumble = lp_fast(nz25(n), 140, 2) * (0.6 + 0.4 * slow(n, [1, 2, 4]))
    vent = band(nz25(n), 350, 1100) * (0.15 + 0.35 * slow(n, [1, 3]))
    x = rumble * 2.2 + vent * 0.5
    for tt in [3.1, 9.7, 17.4]:
        h = verb(clank_hit(R25.uniform(0.8, 1.2)), tail=1.6)
        s0 = int(SR * tt)
        x[s0:s0 + len(h)] += lp_fast(h, 1500)[: n - s0] * 0.18
    return norm(loopify(highpass(x, 30), int(SR * L), int(SR * X)), 0.5)

def amb_clank():
    return norm(lp_fast(verb(clank_hit(R25.uniform(0.85, 1.1)) + 0.6 * np.concatenate([np.zeros(int(SR * 0.11)), clank_hit(0.74)])[: int(SR * 0.6)], tail=1.4), 2000), 0.4)

def amb_whir():
    """A loader robot's servo: a short filtered whir that rises and settles."""
    d = 1.1
    nn = int(SR * d)
    fr = np.concatenate([np.linspace(160, 300, nn // 2), np.linspace(300, 210, nn - nn // 2)])
    x = saw(fr, d) * 0.5 + square(fr * 0.5, d, 0.3) * 0.2 + band(nz25(nn), 800, 3000) * 0.3
    x = lp_fast(x, 1100) * env(nn, 0.12, 999, 1.0, 0.25)
    click = int(SR * 0.02)
    x[-click:] += highpass(nz25(click), 1500) * 0.3
    return norm(verb(x, tail=0.5), 0.4)

def amb_ship():
    """Faint life support: the air cycler breathes in a slow rhythm, with a
    soft valve tick at each turn. 16 s, four uneven cycles."""
    L, X = 16.0, 1.0
    n = int(SR * (L + X))
    hiss = band(nz25(n), 300, 1800) * 0.12
    air = np.zeros(n)
    for k, (t0, ln) in enumerate([(0.0, 4.2), (4.0, 3.8), (8.1, 4.1), (12.0, 4.0), (16.0, 4.2)]):
        m = int(SR * ln); s0 = int(SR * t0)
        e = np.sin(np.linspace(0, np.pi, m)) ** 2
        seg = lp_fast(nz25(m), 600 + 300 * (k % 2)) * e
        end = min(n, s0 + m)
        air[s0:end] += seg[: end - s0]
        tm = int(SR * 0.03)
        if s0 + tm < n:
            air[s0:s0 + tm] += band(nz25(tm), 1200, 4000) * env(tm, 0.001, 0.006) * 0.25
    x = air * 1.6 + hiss
    return norm(loopify(x, int(SR * L), int(SR * X)), 0.45)

def amb_space():
    """Deep space: near silence, a soft airy wash whose colour drifts."""
    L, X = 30.0, 2.0
    n = int(SR * (L + X))
    sw = slow(n, [1, 2])
    lowwash = lp_var(nz25(n), 160 + 420 * sw)
    lowwash = highpass(lowwash, 60)
    air = band(nz25(n), 1500, 4500) * (0.1 + 0.2 * slow(n, [1, 3]))
    x = lowwash * (0.5 + 0.5 * slow(n, [1, 2, 3])) * 2.0 + air * 0.25
    return norm(loopify(x, int(SR * L), int(SR * X)), 0.45)

# System beds (galaxy task 5.2): a system's ambience key (content_identity.py)
# picks a bed that plays under the deep-space wash while you fly there.
# 5.2 records the Concord's three: busy lanes, quiet ice, forge worlds;
# 5.3 adds the Rustbanner's rock storm, 5.4 the Vharr hive, 5.5 the wreck
# field of the Graveyard, 5.6 the void of uncharted space.

def amb_sys_busy():
    """Busy lanes: far engine passes, a low traffic hum and faint radio
    chatter (band-limited bursts, no words)."""
    L, X = 32.0, 2.0
    n = int(SR * (L + X))
    hum = lp_fast(nz25(n), 120, 2) * (0.6 + 0.4 * slow(n, [1, 2, 3]))
    x = hum * 1.6
    for tt in [1.5, 7.2, 13.9, 21.0, 27.4]:
        d = R25.uniform(3.5, 5.5)
        m = int(SR * d)
        w = np.sin(np.linspace(0, np.pi, m)) ** 2
        f0 = R25.uniform(90, 140)
        fr = np.linspace(f0 * 1.08, f0 * 0.92, m)
        ph = 2 * np.pi * np.cumsum(fr) / SR
        pas = (np.sin(ph) * 0.5 + band(nz25(m), 200, 900) * 0.6) * w
        put(x, pas * R25.uniform(0.35, 0.6), int(SR * tt))
    chat = np.zeros(n)
    tt = 0.8
    while tt < L:
        m = int(SR * R25.uniform(0.6, 1.4)); s0 = int(SR * tt)
        syl = np.zeros(m)
        k = 0
        while k < m:
            ln = int(SR * R25.uniform(0.05, 0.12))
            syl[k:k + ln] += np.hanning(len(syl[k:k + ln])) * R25.uniform(0.3, 1.0)
            k += ln + int(SR * R25.uniform(0.02, 0.07))
        burst = band(nz25(m), 600, 2400) * lp_fast(syl, 25)
        put(chat, burst, s0)
        tt += R25.uniform(2.5, 6.0)
    x = x + chat * 0.5
    return norm(loopify(highpass(x, 35), int(SR * L), int(SR * X)), 0.45)

def amb_sys_quiet():
    """Quiet ice: a cold high shimmer and slow low swells, mostly silence."""
    L, X = 32.0, 2.0
    n = int(SR * (L + X))
    sw = slow(n, [1, 2])
    low = lp_var(nz25(n), 90 + 160 * sw) * (0.4 + 0.6 * slow(n, [1, 3]))
    t = np.arange(n) / SR
    shimmer = np.zeros(n)
    for f, a in [(midi(84), 0.05), (midi(91), 0.03), (midi(88), 0.025)]:
        f = round(f * L) / L      # whole cycles over the loop
        shimmer += np.sin(2 * np.pi * f * t) * a * slow(n, [1, 2, 4])
    x = highpass(low, 40) * 1.4 + shimmer + band(nz25(n), 3000, 6000) * 0.04
    return norm(loopify(x, int(SR * L), int(SR * X)), 0.4)

def amb_sys_forge():
    """Forge worlds: a deep furnace rumble, slow metal groans and far hammer
    strikes ringing across the yards."""
    L, X = 32.0, 2.0
    n = int(SR * (L + X))
    rumble = lp_fast(nz25(n), 90, 3) * (0.7 + 0.3 * slow(n, [1, 2, 5]))
    x = rumble * 3.0
    for tt in [2.0, 2.9, 3.8, 11.5, 12.3, 19.6, 20.5, 21.4, 28.0]:
        h = verb(clank_hit(R25.uniform(0.45, 0.6)), tail=2.2)
        put(x, lp_fast(h, 900) * 0.22, int(SR * tt))
    for tt in [6.0, 24.0]:
        m = int(SR * 3.0)
        fr = np.linspace(55, 48, m)
        g0 = np.sin(np.linspace(0, np.pi, m)) ** 2
        put(x, saw(fr, 3.0)[:m] * g0 * 0.08, int(SR * tt))
    return norm(loopify(highpass(lp_fast(x, 1800), 28), int(SR * L), int(SR * X)), 0.5)

def amb_sys_storm():
    """Rock storms (galaxy 5.3, the Grinding Belts): a gritty low grind that
    swells and falls, far rock-on-rock thuds and the odd long hull scrape."""
    L, X = 32.0, 2.0
    n = int(SR * (L + X))
    sw = slow(n, [1, 2, 3])
    grind = lp_var(nz25(n), 70 + 260 * sw) * (0.45 + 0.55 * sw)
    grit = band(nz25(n), 300, 1400) * slow(n, [2, 3, 5]) * 0.08
    x = highpass(grind, 30) * 2.2 + grit
    for tt in [1.2, 4.7, 5.1, 9.8, 14.3, 16.0, 19.9, 23.5, 26.2, 29.7]:
        m = int(SR * 1.2)
        k = np.exp(-np.arange(m) / (SR * R25.uniform(0.12, 0.3)))
        thud = lp_fast(nz25(m), R25.uniform(90, 200), 2) * k
        put(x, verb(thud, tail=1.0) * R25.uniform(1.0, 1.8), int(SR * tt))
    for tt in [7.0, 21.5]:
        m = int(SR * 2.6)
        w = np.sin(np.linspace(0, np.pi, m)) ** 2
        scrape = band(nz25(m), 700, 2600) * w * (0.6 + 0.4 * np.sin(np.linspace(0, 40, m)))
        put(x, scrape * 0.12, int(SR * tt))
    return norm(loopify(highpass(lp_fast(x, 2200), 25), int(SR * L), int(SR * X)), 0.5)

def amb_sys_hive():
    """The Swarm (galaxy 5.4, the Crown Hive): a choir-like hum of many close
    voices beating against each other, a slow breath under it and bursts of
    far insect chitter, like a hive heard through the hull."""
    L, X = 32.0, 2.0
    n = int(SR * (L + X))
    r = np.random.default_rng(5404)
    t = np.arange(n) / SR
    breath = slow(n, [1, 2], r)
    hum = np.zeros(n)
    for base in [midi(38), midi(45), midi(50)]:
        for d in [-0.6, 0.0, 0.45, 0.9]:
            f = round((base + d) * L) / L      # whole cycles over the loop
            hum += np.sin(2 * np.pi * f * t + r.uniform(0, 6.28)) * (0.35 + 0.65 * slow(n, [1, 3], r))
    hum = lp_fast(hum / 12.0, 900) * (0.55 + 0.45 * breath)
    air = lp_var(nz25(n), 120 + 220 * breath) * 0.6
    x = hum * 1.6 + highpass(air, 35)
    for _ in range(14):
        tt = r.uniform(0, L)
        m = int(SR * r.uniform(0.4, 1.1))
        rate = r.uniform(28, 60)
        env = np.sin(np.linspace(0, np.pi, m)) ** 2
        clicks = (np.sin(2 * np.pi * rate * np.arange(m) / SR) > 0.85).astype(float)
        chit = band(r.uniform(-1, 1, m) * clicks, 1800, 5200) * env
        put(x, verb(chit, tail=0.6) * r.uniform(0.05, 0.11), int(SR * tt))
    return norm(loopify(highpass(lp_fast(x, 5500), 28), int(SR * L), int(SR * X)), 0.45)

def amb_sys_wreck():
    """The Graveyard (galaxy 5.5, the Dead Works): a dying generator's
    uneven hum, slow hull creaks and groans from drifting wrecks, far loose
    panels clanking and a lonely beacon pip that still answers nobody."""
    L, X = 32.0, 2.0
    n = int(SR * (L + X))
    r = np.random.default_rng(5505)
    t = np.arange(n) / SR
    sag = slow(n, [1, 2, 3], r)
    f = round(midi(31) * L) / L          # whole cycles over the loop
    hum = (np.sin(2 * np.pi * f * t) + 0.5 * np.sin(2 * np.pi * 2 * f * t + 1.0)
           + 0.25 * np.sin(2 * np.pi * 3 * f * t + 2.0)) * (0.35 + 0.65 * sag)
    hum += np.sin(2 * np.pi * round(120.0 * L) / L * t) * 0.06 * slow(n, [3, 5], r)
    air = lp_var(nz25(n), 60 + 120 * slow(n, [1, 2], r))
    x = lp_fast(hum, 400) * 0.5 + highpass(air, 30) * 1.4
    for tt in [3.0, 12.5, 22.0, 28.4]:
        m = int(SR * r.uniform(2.0, 3.5))
        fr = np.linspace(r.uniform(70, 110), r.uniform(45, 65), m)
        ph = 2 * np.pi * np.cumsum(fr) / SR
        w = np.sin(np.linspace(0, np.pi, m)) ** 3
        creak = (np.sign(np.sin(ph)) * 0.3 + band(r.uniform(-1, 1, m), 150, 700)) * w
        put(x, verb(lp_fast(creak, 900), tail=1.6) * 0.18, int(SR * tt))
    for tt in [1.4, 7.9, 8.3, 16.8, 25.1, 25.6]:
        h = verb(clank_hit(r.uniform(0.7, 1.0)), tail=2.5)
        put(x, lp_fast(h, 1400) * r.uniform(0.06, 0.12), int(SR * tt))
    pip = np.sin(2 * np.pi * 1760 * np.arange(int(SR * 0.09)) / SR) * np.hanning(int(SR * 0.09))
    for k in range(4):
        put(x, verb(pip, tail=1.2) * 0.035, int(SR * (5.0 + 8.0 * k)))
    return norm(loopify(highpass(lp_fast(x, 4000), 25), int(SR * L), int(SR * X)), 0.45)

def amb_sys_void():
    """Uncharted space (galaxy 5.6): almost nothing. A very low drone that
    breathes in and out, a faint detuned choir of high partials that never
    resolves, and now and then a far ping that comes back wrong, as if
    something answered."""
    L, X = 32.0, 2.0
    n = int(SR * (L + X))
    r = np.random.default_rng(5606)
    t = np.arange(n) / SR
    breath = slow(n, [1, 2], r)
    f = round(midi(26) * L) / L          # whole cycles over the loop
    drone = (np.sin(2 * np.pi * f * t) + 0.4 * np.sin(2 * np.pi * (f + 1.0 / L) * t + 0.7)) * (0.3 + 0.7 * breath)
    air = lp_var(nz25(n), 50 + 90 * slow(n, [1, 3], r))
    choir = np.zeros(n)
    for m, a in [(79, 0.02), (86, 0.015), (90, 0.012)]:
        fc = round(midi(m) * L) / L
        choir += (np.sin(2 * np.pi * fc * t) + np.sin(2 * np.pi * (fc + 2.0 / L) * t)) * a * slow(n, [1, 2, 3], r)
    x = lp_fast(drone, 200) * 0.6 + highpass(air, 25) * 1.2 + choir
    for k, tt in enumerate([6.0, 22.5]):
        m = int(SR * 0.12)
        ping = np.sin(2 * np.pi * 1320 * np.arange(m) / SR) * np.hanning(m)
        put(x, verb(ping, tail=2.4) * 0.05, int(SR * tt))
        # the reply: lower, later, slightly bent
        fr = np.linspace(1190, 1150, m)
        echo = np.sin(2 * np.pi * np.cumsum(fr) / SR) * np.hanning(m)
        put(x, verb(echo, tail=3.0) * 0.03, int(SR * (tt + r.uniform(2.6, 3.4))))
    return norm(loopify(highpass(lp_fast(x, 3500), 20), int(SR * L), int(SR * X)), 0.4)

ONLY_BED = ""

def system_beds():
    for name, fn in [("amb_sys_busy", amb_sys_busy), ("amb_sys_quiet", amb_sys_quiet), ("amb_sys_forge", amb_sys_forge),
            ("amb_sys_storm", amb_sys_storm), ("amb_sys_hive", amb_sys_hive),
            ("amb_sys_wreck", amb_sys_wreck), ("amb_sys_void", amb_sys_void)]:
        if ONLY_BED and name != ONLY_BED:
            continue
        write_ogg(name, fn(), sub="ambience", q=1)
        print("ambience", name)

def ambience():
    for name, fn in [("amb_concourse", amb_concourse), ("amb_hangar", amb_hangar), ("amb_ship", amb_ship), ("amb_space", amb_space),
            ("amb_chime", amb_chime), ("amb_steps", amb_steps), ("amb_clank", amb_clank), ("amb_whir", amb_whir)]:
        write_ogg(name, fn(), sub="ambience", q=1)
        print("ambience", name)

# Engines by maker. One-second loops: every tone a whole number of cycles a
# second, noise folded over its seam, so the loop never clicks.
def eng_loop(fn):
    n = SR
    x = fn(n + int(SR * 0.1))
    return loopify(x, n, int(SR * 0.1))

def engines():
    d = 1.1
    def optimus(n):
        # deep industrial rumble: heavy filtered noise, a sub and a rattle
        x = lp_fast(nz25(n), 110, 2) * 3.0 + 0.5 * sine(40.0, d) + 0.25 * lp_fast(square(80.0, d, 0.35), 400)
        return x * (0.85 + 0.15 * sine(11.0, d))
    def wartech(n):
        # aggressive turbine whine over a jet roar
        whine = 0.35 * saw(330.0, d) + 0.3 * sine(660.0, d) + 0.12 * sine(1320.0, d)
        roar = band(nz25(n), 700, 3200) * 1.2
        return lp_fast(whine, 3000) * (0.9 + 0.1 * sine(30.0, d)) + roar + 0.3 * sine(55.0, d)
    def helix(n):
        # clean high hum: nearly pure partials, a breath of air
        return sine(440.0, d) + 0.25 * sine(880.0, d) + 0.08 * sine(1320.0, d) + 0.12 * band(nz25(n), 2000, 6000)
    def atlas(n):
        # lumbering diesel throb: nine firings a second, alternate strong/weak
        x = np.zeros(n)
        for k in range(10):
            s0 = int(SR * k / 9.0); m = int(SR * 0.09)
            g0 = 1.0 if k % 2 == 0 else 0.6
            seg = (lp_fast(nz25(m), 260) * 2.0 + sine(50.0, (m + 0.5) / SR)) * env(m, 0.004, 0.035) * g0
            x[s0:s0 + m] += seg[: n - s0]
        return x + 0.35 * lp_fast(square(45.0, d, 0.4), 300)
    def corvane(n):
        # smooth layered tone: a slow-beating chord, softened
        x = sum(a * (sine(f, d) + sine(f + 1.0, d)) for f, a in [(110.0, 0.5), (165.0, 0.35), (220.0, 0.3), (330.0, 0.15)])
        return lp_fast(x, 1500) + 0.25 * lp_fast(nz25(n), 500)
    def umbra(n):
        # almost silent: a high hiss and the faintest low breath
        return highpass(nz25(n), 3500) * 0.6 + 0.12 * lp_fast(nz25(n), 120, 2) * 3.0
    for name, fn, pk in [("optimus", optimus, 0.6), ("wartech", wartech, 0.6), ("helix", helix, 0.5), ("atlas", atlas, 0.6),
            ("corvane", corvane, 0.55), ("umbra", umbra, 0.35)]:
        write_wav("engine_" + name, norm(eng_loop(fn), pk))
        print("engine", name)

# Combat and exploration music: A minor like the main soundtrack.
CBPM = 120
CBEAT = 60 / CBPM
CLOOP = 8 * 4 * CBEAT  # 16 s

def combat_pad():
    out = np.zeros(int(SR * CLOOP))
    chords = [[45, 52, 57, 60, 59], [41, 48, 53, 57, 59], [38, 45, 50, 53, 57], [40, 47, 52, 56, 59]]
    seg = CLOOP / 4
    for ci, ch in enumerate(chords):
        n = int(SR * (seg + 1.0))
        v = sum(0.5 * saw(midi(m) * 1.004, (n + 0.5) / SR) + 0.5 * saw(midi(m) * 0.996, (n + 0.5) / SR) for m in ch)
        sw = np.linspace(500, 1400, n)
        v = lp_var(v, sw) * env(n, 0.4, 999, 1.0, 1.0)
        put(out, v, int(SR * ci * seg))
    return norm(out, 0.5)

def combat_perc():
    out = np.zeros(int(SR * CLOOP))
    step = CBEAT / 4
    for i in range(int(CLOOP / step)):
        s0 = int(SR * i * step)
        bar16 = i % 16
        if bar16 in (0, 6, 8, 11):
            n = int(SR * 0.28)
            put(out, sine(np.linspace(110, 38, n), 0.28) * env(n, 0.001, 0.08) * 0.9, s0)
        if bar16 in (4, 12):
            n = int(SR * 0.22)
            put(out, (band(nz25(n), 900, 5000) * 0.7 + sine(190, 0.22) * 0.3) * env(n, 0.001, 0.05) * 0.6, s0)
        if i % 2 == 0 or bar16 in (13, 15):
            n = int(SR * 0.04)
            put(out, highpass(nz25(n), 6000) * env(n, 0.001, 0.01) * (0.35 if i % 4 == 2 else 0.2), s0)
        if i % 64 in (56, 58, 60, 61, 62):
            n = int(SR * 0.25)
            f = {56: 160, 58: 140, 60: 120, 61: 110, 62: 95}[i % 64]
            put(out, sine(np.linspace(f, f * 0.6, n), 0.25) * env(n, 0.002, 0.08) * 0.5, s0)
    return norm(out, 0.6)

def combat_bass():
    out = np.zeros(int(SR * CLOOP))
    roots = [33, 29, 26, 28]
    step = CBEAT / 2
    for i in range(int(CLOOP / step)):
        r = roots[int(i * step / (CLOOP / 4)) % 4]
        m = r + (12 if i % 8 == 7 else 0)
        n = int(SR * step * 0.9)
        v = (sine(midi(m), (n + 0.5) / SR) + 0.5 * saw(midi(m), (n + 0.5) / SR)) * env(n, 0.004, 0.12)
        put(out, v, int(SR * i * step))
    return norm(lp_fast(out, 420), 0.6)

def explore_stem():
    """Calm exploration layer: a soft high wash on the main soundtrack's
    chords (same 40 s loop, so it stays locked to them) with a few sparse
    bell notes drifting over the top."""
    out = np.zeros(int(SR * LOOP))
    chords = [[69, 76, 79], [65, 72, 76], [60, 67, 71], [67, 74, 78]]
    seg = LOOP / 4
    for ci, ch in enumerate(chords):
        n = int(SR * (seg + 2.0))
        v = sum(sine(midi(m), (n + 0.5) / SR) + 0.15 * sine(midi(m) * 2, (n + 0.5) / SR) for m in ch)
        v = v * env(n, 2.5, 999, 1.0, 2.0) * 0.12
        put(out, v, int(SR * ci * seg))
    scale = {0: [69, 72, 76, 79, 81], 1: [65, 69, 72, 77, 81], 2: [67, 72, 76, 79, 84], 3: [67, 71, 74, 79, 83]}
    r = np.random.default_rng(31)
    beat = 0
    while beat < BARS * 4:
        ci = int(beat * BEAT / seg) % 4
        m = int(r.choice(scale[ci])) + 12
        d = 2.4
        nn = int(SR * d)
        bell = (sine(midi(m), d) + 0.3 * sine(midi(m) * 2.0, d) + 0.1 * sine(midi(m) * 3.0, d)) * env(nn, 0.006, 0.7)
        put(out, verb(bell, tail=1.2) * r.uniform(0.25, 0.45), int(SR * beat * BEAT))
        beat += int(r.choice([3, 4, 5, 6, 7]))
    return norm(lp_fast(out, 3500), 0.4)

def music25():
    for name, fn, q in [("combat_pad", combat_pad, 1), ("combat_perc", combat_perc, 2), ("combat_bass", combat_bass, 1), ("explore", explore_stem, 1)]:
        write_ogg(name, fn(), q=q)
        print("music", name)

def ui25():
    """Interface additions: shop purchase, panel open, decor placement."""
    # purchase: a bright coin-register two-note with a tiny shimmer
    n = int(SR * 0.4)
    x = np.zeros(n)
    for k, m in enumerate([84, 91]):
        s0 = int(SR * k * 0.07); nn = n - s0
        x[s0:] += (sine(midi(m), (nn + 0.5) / SR) + 0.35 * sine(midi(m) * 2.76, (nn + 0.5) / SR)) * env(nn, 0.002, 0.09)
    x += highpass(nz25(n), 5000) * env(n, 0.001, 0.03) * 0.15
    write_wav("purchase", norm(x, 0.4))
    # panel: a soft slide-in whoosh with a low tap
    n = int(SR * 0.22)
    whoosh = band(nz25(n), 700, 3500) * np.sin(np.linspace(0, np.pi, n)) ** 2 * 0.6
    tap = sine(260, 0.22) * env(n, 0.002, 0.03) * 0.6
    write_wav("panel", norm(whoosh + tap, 0.3))
    # place: a soft settling thunk with a small click
    n = int(SR * 0.3)
    thunk = (lp_fast(nz25(n), 500) * 1.5 + sine(np.linspace(150, 90, n), 0.3)) * env(n, 0.002, 0.06)
    click = highpass(nz25(n), 2500) * env(n, 0.001, 0.008) * 0.4
    write_wav("place", norm(thunk + click, 0.45))

def hangar_door_sfx():
    """v0.62 hangar space door (godot/src/stations/bay_door.gd): the launch
    klaxon, the slat motors and the seal clunk."""
    # klaxon: two slow rotating-siren whoops with a hard-edged horn tone
    d = 1.5
    n = int(SR * d)
    sweep = 430 + 170 * (0.5 - 0.5 * np.cos(2 * np.pi * np.arange(n) / SR / 0.75))
    horn = 0.55 * square(sweep, d, 0.42) + 0.6 * sine(sweep, d) + 0.25 * sine(sweep * 2.0, d)
    trem = 0.75 + 0.25 * sine(9.0, d)
    x = lp_fast(horn * trem, 2200) * env(n, 0.04, 9.0, total=d)
    write_wav("hangar_klaxon", norm(verb(x, tail=0.4), 0.45))
    # door motors: heavy geared grind, a whine climbing as the slats speed up
    d = 2.6
    n = int(SR * d)
    whine_f = np.linspace(180, 340, n)
    whine = (sine(whine_f, d) * 0.4 + saw(whine_f / 2, d) * 0.25) * (0.8 + 0.2 * sine(23.0, d))
    grind = band(rng.uniform(-1, 1, n), 60, 420) * (0.7 + 0.3 * sine(11.0, d))
    rumble = sine(np.linspace(42, 55, n), d)
    x = lp_fast(whine, 1600) * 0.6 + grind * 1.6 + rumble * 0.7
    x *= env(n, 0.25, 9.0, r=0.6, total=d)
    x[:len(clank_hit(0.6))] += clank_hit(0.6) * 0.6
    write_wav("hangar_door", norm(highpass(x, 30), 0.5))
    # seal: a deep clunk, the latch ring and a short air hiss
    d = 0.9
    n = int(SR * d)
    thump = sine(np.linspace(95, 48, n), d) * env(n, 0.002, 0.12)
    hit = np.zeros(n)
    ch = clank_hit(0.45)
    hit[:len(ch)] += ch[:n]
    hiss = band(rng.uniform(-1, 1, n), 2500, 7000) * env(n, 0.05, 0.25) * 0.25
    write_wav("hangar_seal", norm(thump * 1.4 + hit * 0.5 + hiss, 0.5))

def score():
    """v0.80: the long composed soundtrack (tools/score.py) replaces the
    40 s stems from music() and the 16 s combat stems from music25()."""
    import score as sc
    sc.write_all()

def v025():
    ui25()
    engines()
    ambience()
    system_beds()
    # music25() wrote the 16 s combat stems and the explore stem; the v0.80
    # score (score()) writes their longer replacements

def _gun_kit(seed):
    """Noise and a gunshot builder on their own random stream, so the other
    sounds stay byte-identical."""
    r = np.random.default_rng(seed)

    def nz(n):
        return r.uniform(-1, 1, n)

    def shot(d, crack_hz, body_hz, body_f0, body_f1, crack=1.0, body=1.0, tail=0.0, tail_d=0.3, tail_lp=900, thump=0.0, slap=0.0, drive=1.6):
        """crack: the sharp edge; body: the blast; tail: it rolling away;
        thump: the shove you feel; slap: the first echo off the walls;
        drive: how hard it is pushed (soft clipping, for punch)."""
        n = int(SR * d)
        x = highpass(nz(n), crack_hz) * env(n, 0.0005, 0.012) * crack
        x += lp_fast(nz(n), body_hz) * env(n, 0.001, d * 0.25) * body
        x += sine(np.linspace(body_f0, body_f1, n), d) * env(n, 0.001, d * 0.22) * body
        if thump:
            x += sine(np.linspace(78, 38, n), d) * env(n, 0.002, 0.07) * thump
        if tail:
            x += lp_fast(nz(n), tail_lp) * env(n, 0.02, tail_d) * tail
        if slap:
            k = int(SR * 0.055)
            if k < n:
                x[k:] += lp_fast(x, 1500)[:n - k] * slap
        x = np.tanh(x / (np.abs(x).max() + 1e-9) * drive)
        fade = min(n, int(SR * 0.012))
        x[-fade:] *= np.linspace(1, 0, fade)
        return x
    return nz, shot


def gun_sfx():
    """Gun overhaul: one report per kind of gun, so a pistol, a shotgun and
    a marksman rifle sound as different as they look, plus the shotgun's
    pump."""
    nz, shot = _gun_kit(9090)
    write_wav("gun_light", norm(shot(0.24, 2500, 2200, 220, 90, 0.9, 0.7, 0.3, 0.1, thump=0.5, slap=0.25), 0.6))
    write_wav("gun_smg", norm(shot(0.13, 3000, 2600, 260, 120, 0.8, 0.6, thump=0.35, slap=0.2), 0.5))
    write_wav("gun_rifle", norm(shot(0.32, 2000, 1800, 180, 70, 1.0, 0.9, 0.4, 0.13, 1200, thump=0.8, slap=0.3, drive=2.0), 0.7))
    write_wav("gun_heavy", norm(shot(0.6, 1500, 1400, 140, 45, 1.0, 1.2, 0.7, 0.24, 800, thump=1.3, slap=0.35, drive=2.2), 0.85))
    write_wav("gun_shotgun", norm(shot(0.7, 1200, 1100, 110, 38, 0.8, 1.5, 0.9, 0.28, 700, thump=1.6, slap=0.35, drive=2.4), 0.9))
    write_wav("gun_lmg", norm(shot(0.18, 1800, 1500, 150, 70, 0.9, 1.0, 0.3, 0.06, thump=0.9, slap=0.2, drive=2.0), 0.6))
    dm = shot(0.9, 3500, 2400, 200, 60, 1.3, 0.8, 0.6, 0.36, 1600, thump=1.0, slap=0.4, drive=2.0)
    dm += sine(2600.0, 0.9) * env(int(SR * 0.9), 0.001, 0.05) * 0.15          # the ring of the crack
    write_wav("gun_dmr", norm(dm, 0.85))
    n = int(SR * 0.3)
    th = sine(np.linspace(140, 55, n), 0.3) * env(n, 0.002, 0.07) + lp_fast(nz(n), 600) * env(n, 0.001, 0.05) * 0.6
    write_wav("gun_thump", norm(th, 0.8))
    n = int(SR * 0.22)
    fr = np.linspace(1400, 260, n)
    pl = square(fr, 0.22, 0.35) * env(n, 0.001, 0.07) * 0.6 + sine(fr * 0.5, 0.22) * env(n, 0.001, 0.1)
    write_wav("gun_plasma", norm(lp_fast(pl, 4000), 0.55))
    n = int(SR * 0.3)
    pm = np.zeros(n)
    for at, f in ((0.0, 1800), (0.16, 1300)):
        s0 = int(SR * at)
        m = int(SR * 0.05)
        pm[s0:s0 + m] += highpass(nz(m), f) * env(m, 0.0005, 0.012)
        pm[s0:s0 + m] += sine(380.0, 0.05)[:m] * env(m, 0.0005, 0.01) * 0.5
    write_wav("pump", norm(pm, 0.55))


def gun_house_sfx():
    """The gun houses (onfoot/gun_data.gd): a report for each of their guns,
    and what the abilities do (onfoot/gun_tricks.gd). Own random stream."""
    nz, shot = _gun_kit(9292)

    def ring(parts, d, k):
        n = int(SR * d)
        return sum(sine(f, d) * env(n, 0.0005, k * q) * a for f, a, q in parts)

    def on(x, y, at=0.0):
        """y laid over x from `at` seconds in."""
        s0 = int(SR * at)
        m = min(len(y), len(x) - s0)
        x[s0:s0 + m] += y[:m]
        return x

    def clack(d, hz, f, k=0.01):
        n = int(SR * d)
        return highpass(nz(n), hz) * env(n, 0.0005, k) + sine(f, d) * env(n, 0.0005, k * 1.6) * 0.5

    def wet(d, lo, hi, k):
        n = int(SR * d)
        return band(nz(n), lo, hi) * env(n, 0.004, k) * (0.7 + 0.3 * sine(38.0, d))

    # Kessler: the lever thrown after the shot
    x = shot(0.62, 2200, 1700, 170, 55, 1.1, 1.0, 0.6, 0.2, 1000, thump=1.0, slap=0.35, drive=2.0)
    write_wav("gun_lever", norm(on(on(x, clack(0.05, 1500, 430) * 0.35, 0.3), clack(0.06, 1100, 300, 0.014) * 0.45, 0.42), 0.75))
    # Atlas: square, heavy and tidy
    write_wav("gun_slab", norm(shot(0.3, 2000, 1700, 190, 75, 0.9, 1.0, 0.35, 0.1, thump=0.8, slap=0.25, drive=2.0), 0.65))
    write_wav("gun_battle", norm(shot(0.34, 1700, 1500, 165, 60, 1.0, 1.1, 0.5, 0.15, 1000, thump=1.0, slap=0.35, drive=2.3), 0.72))
    n = int(SR * 0.9)
    f = np.linspace(3200, 500, n)
    x = shot(0.9, 3800, 2600, 210, 45, 1.4, 0.7, 0.6, 0.35, 1500, thump=1.2, slap=0.4, drive=2.0)
    x += sine(f, 0.9) * env(n, 0.001, 0.09) * 0.4 + saw(np.linspace(90, 60, n), 0.9) * env(n, 0.002, 0.16) * 0.25
    write_wav("gun_rail", norm(x, 0.85))
    write_wav("gun_drum", norm(shot(0.38, 1300, 1150, 120, 42, 0.8, 1.4, 0.6, 0.16, 750, thump=1.4, slap=0.25, drive=2.4), 0.78))
    x = shot(1.3, 900, 800, 90, 28, 0.6, 1.6, 1.3, 0.5, 480, thump=2.2, slap=0.4, drive=2.6)
    write_wav("gun_siege", norm(x, 0.95))
    # Rustbanner: loose, loud, bits rattling
    x = shot(0.6, 1500, 1000, 130, 40, 1.0, 1.5, 0.8, 0.24, 650, thump=1.5, slap=0.4, drive=3.0)
    write_wav("gun_sawn", norm(on(x, ring(((610, 0.2, 1.0), (870, 0.12, 0.7)), 0.4, 0.07), 0.04), 0.88))
    x = shot(0.14, 1800, 1200, 240, 130, 0.7, 0.7, thump=0.7)
    on(x, ring(((1480, 0.35, 1.0), (2210, 0.2, 0.6)), 0.12, 0.025), 0.012)
    n = len(x)
    x += highpass(nz(n), 3000) * env(n, 0.02, 0.03) * 0.3                   # the air letting go
    write_wav("gun_rivet", norm(x, 0.52))
    n = int(SR * 0.2)
    x = lp_fast(nz(n), 900) * np.sin(np.linspace(0, np.pi, n)) ** 0.7 * (0.75 + 0.25 * sine(27.0, 0.2)) + band(nz(n), 1200, 3200) * env(n, 0.02, 0.08) * 0.25
    write_wav("gun_flame", norm(x, 0.42))
    n = int(SR * 0.42)
    x = on(np.zeros(n), clack(0.08, 900, 210, 0.02) * 1.1)
    x += (sine(np.linspace(900, 2300, n), 0.42) + 0.6 * sine(np.linspace(1370, 3400, n), 0.42)) * env(n, 0.02, 0.12) * 0.35 * (0.6 + 0.4 * sine(46.0, 0.42))
    write_wav("gun_saw", norm(x, 0.6))
    # Vharr: throats, not barrels
    n = int(SR * 0.22)
    x = wet(0.22, 500, 1700, 0.05) * 1.4 + sine(np.linspace(240, 90, n), 0.22) * env(n, 0.003, 0.06)
    write_wav("gun_spit", norm(x, 0.55))
    n = int(SR * 0.12)
    x = highpass(nz(n), 2600) * env(n, 0.001, 0.014) * 0.6 + sine(np.linspace(1900, 760, n), 0.12) * env(n, 0.001, 0.022) * 0.7
    write_wav("gun_needle", norm(x, 0.42))
    x = shot(0.46, 1500, 800, 105, 40, 0.5, 1.3, 0.4, 0.14, 500, thump=1.2, drive=2.0)
    for i in range(4):
        on(x, clack(0.03, 1400, 640 - 70 * i, 0.007) * (0.6 - 0.1 * i), 0.01 + 0.022 * i)
    write_wav("gun_bone", norm(x, 0.78))
    n = int(SR * 0.5)
    x = wet(0.5, 260, 900, 0.12) * 1.5 + sine(np.linspace(110, 60, n), 0.5) * env(n, 0.01, 0.1)
    on(x, sine(np.linspace(900, 1500, int(SR * 0.16)), 0.16) * env(int(SR * 0.16), 0.02, 0.05) * 0.3 * (0.5 + 0.5 * sine(60.0, 0.16)), 0.18)
    write_wav("gun_grub", norm(x, 0.65))
    n = int(SR * 0.2)
    x = saw(np.linspace(130, 70, n), 0.2) * env(n, 0.004, 0.07) * 0.5 + wet(0.2, 300, 1100, 0.05) * 1.2 + sine(np.linspace(95, 50, n), 0.2) * env(n, 0.002, 0.06)
    write_wav("gun_maw", norm(lp_fast(x, 2600), 0.62))
    # the Gilded Barrel: every one of them rings
    x = shot(0.6, 2000, 1700, 170, 60, 1.0, 1.0, 0.5, 0.2, 1000, thump=1.0, slap=0.3, drive=2.0)
    write_wav("gun_royal", norm(on(x, ring(((1760, 0.2, 1.0), (2640, 0.12, 0.8)), 0.5, 0.11), 0.01), 0.75))
    write_wav("gun_king", norm(shot(0.22, 2200, 1800, 200, 85, 1.0, 0.9, 0.3, 0.08, thump=0.7, slap=0.2, drive=2.0), 0.6))
    x = np.zeros(int(SR * 0.9))
    for i in range(6):
        on(x, shot(0.7, 1700, 1300, 150 - 8 * i, 42, 1.0, 1.2, 0.8, 0.24, 800, thump=1.4, drive=2.2) * 0.6, 0.011 * i)
    write_wav("gun_kings", norm(np.tanh(x * 1.2), 0.95))
    x = shot(0.24, 2600, 2100, 210, 90, 0.9, 0.8, 0.25, 0.09, thump=0.6, slap=0.2)
    write_wav("gun_jade", norm(on(x, ring(((1175, 0.18, 1.0), (1762, 0.1, 0.8)), 0.2, 0.05), 0.005), 0.58))
    x = shot(0.95, 3200, 2200, 190, 55, 1.3, 0.8, 0.7, 0.4, 1400, thump=1.0, slap=0.45, drive=2.0)
    write_wav("gun_odds", norm(on(x, ring(((988, 0.14, 1.0), (1976, 0.1, 0.7)), 0.8, 0.2), 0.02), 0.82))
    n = int(SR * 1.0)
    x = shot(1.0, 1100, 1000, 100, 32, 0.8, 1.6, 1.0, 0.34, 600, thump=1.8, slap=0.35, drive=2.6)
    x += lp_fast(nz(n), 1300) * env(n, 0.05, 0.25) * 0.7 * (0.7 + 0.3 * sine(19.0, 1.0))
    write_wav("gun_dragon", norm(x, 0.92))
    # Umbra: you hear the gun work, not the shot
    n = int(SR * 0.16)
    x = lp_fast(nz(n), 1100) * env(n, 0.001, 0.022) + on(np.zeros(n), clack(0.04, 2200, 880, 0.006) * 0.35, 0.035)
    write_wav("gun_hush", norm(x, 0.36))
    n = int(SR * 0.09)
    x = lp_fast(nz(n), 1500) * env(n, 0.001, 0.014) + on(np.zeros(n), clack(0.03, 2500, 1040, 0.005) * 0.3, 0.022)
    write_wav("gun_patter", norm(x, 0.32))
    n = int(SR * 0.42)
    f = np.linspace(620, 150, n)
    x = (sine(f, 0.42) + 0.6 * sine(f * 1.414, 0.42)) * env(n, 0.002, 0.1) + lp_fast(nz(n), 1400) * env(n, 0.001, 0.03) * 0.8
    write_wav("gun_hex", norm(x, 0.58))
    n = int(SR * 0.34)
    x = sine(np.linspace(190, 120, n), 0.34) * env(n, 0.001, 0.05) * (0.7 + 0.3 * sine(52.0, 0.34)) + highpass(nz(n), 1800) * env(n, 0.0005, 0.008) * 0.8
    write_wav("gun_bow", norm(on(x, clack(0.05, 1300, 360, 0.01) * 0.5, 0.012), 0.45))
    n = int(SR * 0.5)
    x = lp_fast(nz(n), 700) * env(n, 0.002, 0.05) * 1.3 + sine(np.linspace(260, 40, n), 0.5) * env(n, 0.002, 0.11) + lp_fast(nz(n), 1600) * env(n, 0.09, 0.09) * 0.25
    write_wav("gun_night", norm(x, 0.6))
    # what the abilities do
    write_wav("gun_lucky", norm(ring(((1318, 0.6, 1.0), (1976, 0.5, 0.8), (2637, 0.25, 0.6)), 0.34, 0.09), 0.42))
    n = int(SR * 0.2)
    write_wav("gun_catch", norm(on(ring(((1900, 0.25, 1.0), (2850, 0.12, 0.6)), 0.2, 0.05), clack(0.06, 900, 260, 0.016)), 0.5))
    write_wav("gun_clang", norm(on(ring(((1240, 0.5, 1.0), (2110, 0.4, 0.7), (3170, 0.2, 0.4)), 0.36, 0.09), clack(0.03, 2400, 700, 0.005)), 0.45))
    x = np.zeros(int(SR * 0.18))
    for i, f in enumerate((1480.0, 1976.0)):
        m = int(SR * 0.05)
        on(x, square(f, 0.05, 0.3)[:m] * env(m, 0.002, 0.02), 0.06 * i)
    write_wav("gun_mark", norm(lp_fast(x, 4200), 0.3))
    n = int(SR * 0.22)
    write_wav("gun_nail", norm(on(sine(np.linspace(180, 70, n), 0.22) * env(n, 0.001, 0.04) * 1.3, clack(0.05, 800, 520, 0.012)), 0.6))
    n = int(SR * 0.3)
    write_wav("gun_pop", norm(sine(np.linspace(320, 60, n), 0.3) * env(n, 0.001, 0.05) + wet(0.3, 400, 1900, 0.05) * 1.6, 0.65))
    n = int(SR * 0.36)
    x = sine(np.linspace(150, 62, n), 0.36) * env(n, 0.03, 0.08) * (0.6 + 0.4 * sine(17.0, 0.36)) + wet(0.36, 220, 700, 0.08) * 1.3
    write_wav("gun_gulp", norm(x, 0.55))
    n = int(SR * 0.6)
    x = band(nz(n), 700, 3000) * np.sin(np.linspace(0, np.pi, n)) ** 2 * 0.5 + sine(np.linspace(520, 180, n), 0.6) * env(n, 0.08, 0.2) * 0.4
    write_wav("gun_fade", norm(x, 0.4))
    n = int(SR * 0.8)
    x = np.zeros(n)
    for f0 in (392.0, 466.0, 554.0):
        x += sine(np.linspace(f0, f0 * 0.42, n), 0.8) * env(n, 0.004, 0.22) * 0.5
    x += lp_fast(nz(n), 800) * env(n, 0.002, 0.08) * 1.2 + sine(np.linspace(100, 34, n), 0.8) * env(n, 0.002, 0.16)
    write_wav("gun_curse", norm(x, 0.7))


def gun_city_sfx():
    """The city gun houses, the same way, on a stream of their own."""
    nz, shot = _gun_kit(9393)

    def ring(parts, d, k):
        n = int(SR * d)
        return sum(sine(f, d) * env(n, 0.0005, k * q) * a for f, a, q in parts)

    def on(x, y, at=0.0):
        """y laid over x from `at` seconds in."""
        s0 = int(SR * at)
        m = min(len(y), len(x) - s0)
        x[s0:s0 + m] += y[:m]
        return x

    def clack(d, hz, f, k=0.01):
        n = int(SR * d)
        return highpass(nz(n), hz) * env(n, 0.0005, k) + sine(f, d) * env(n, 0.0005, k * 1.6) * 0.5

    def wet(d, lo, hi, k):
        n = int(SR * d)
        return band(nz(n), lo, hi) * env(n, 0.004, k) * (0.7 + 0.3 * sine(38.0, d))

    # WarTech: everything is too big for the room
    x = shot(0.4, 1500, 1200, 150, 45, 0.9, 1.4, 0.5, 0.14, 800, thump=1.7, slap=0.3, drive=2.6)
    write_wav("gun_knuckle", norm(x, 0.8))
    x = shot(0.26, 1500, 1250, 135, 55, 0.9, 1.2, 0.3, 0.08, thump=1.3, slap=0.25, drive=2.4)
    write_wav("gun_warhound", norm(on(x, clack(0.04, 1000, 310, 0.012) * 0.35, 0.09), 0.72))
    x = shot(0.75, 1100, 950, 100, 34, 0.7, 1.6, 0.9, 0.26, 600, thump=1.8, slap=0.35, drive=2.6)
    write_wav("gun_ironclad", norm(on(x, ring(((300, 0.3, 1.0), (455, 0.2, 0.7)), 0.5, 0.12), 0.02), 0.9))
    n = int(SR * 0.9)
    x = np.zeros(n)
    for i in range(3):
        m = int(SR * 0.6)
        w = band(nz(m), 300, 2400) * env(m, 0.03, 0.16) + sine(np.linspace(150, 60, m), 0.6) * env(m, 0.002, 0.07)
        on(x, w * (1.0 - 0.15 * i), 0.09 * i)
    write_wav("gun_rockets", norm(x, 0.85))
    # Optimus: workshop noises
    n = int(SR * 0.16)
    x = highpass(nz(n), 2400) * np.sin(np.linspace(0, np.pi, n)) ** 0.5 * (0.6 + 0.4 * square(100.0, 0.16)[:n]) * 0.6 + saw(100.0, 0.16)[:n] * np.sin(np.linspace(0, np.pi, n)) * 0.25
    write_wav("gun_weld", norm(x, 0.3))
    x = shot(0.6, 1300, 900, 95, 36, 0.8, 1.2, 0.4, 0.14, 600, thump=2.2, drive=2.6)
    write_wav("gun_ram", norm(on(x, ring(((410, 0.6, 1.0), (690, 0.4, 0.7), (1130, 0.2, 0.4)), 0.5, 0.11), 0.005), 0.9))
    n = int(SR * 0.6)
    x = np.zeros(n)
    for i in range(5):
        on(x, clack(0.05, 1300, 240 + 45 * i, 0.012), 0.11 * i)
    x += saw(np.linspace(60, 130, n), 0.6) * np.linspace(0, 1, n) ** 1.5 * 0.18
    write_wav("gun_wind", norm(lp_fast(x, 4200), 0.45))
    n = int(SR * 0.26)
    x = sine(np.linspace(210, 80, n), 0.26) * env(n, 0.002, 0.05) + lp_fast(nz(n), 900) * env(n, 0.001, 0.035)
    write_wav("gun_sapper", norm(on(x, clack(0.04, 1500, 520, 0.008) * 0.4, 0.07), 0.6))
    # Helix: clean and electric
    n = int(SR * 0.13)
    x = square(np.linspace(1900, 520, n), 0.13, 0.3) * env(n, 0.001, 0.03) * 0.6 + highpass(nz(n), 3500) * env(n, 0.0005, 0.012) * 0.5
    write_wav("gun_volt", norm(lp_fast(x, 5200), 0.42))
    x = np.zeros(int(SR * 0.3))
    for i, a in enumerate((1.0, 0.55)):
        m = int(SR * 0.16)
        on(x, (sine(np.linspace(760, 300, m), 0.16) + 0.4 * sine(np.linspace(1140, 450, m), 0.16)) * env(m, 0.002, 0.04) * a, 0.11 * i)
    write_wav("gun_echo", norm(x, 0.5))
    n = int(SR * 0.2)
    x = band(nz(n), 1500, 5200) * np.sin(np.linspace(0, np.pi, n)) ** 0.8 * 0.6 + sine(2093.0, 0.2) * np.sin(np.linspace(0, np.pi, n)) * 0.08
    write_wav("gun_frost", norm(x, 0.26))
    x = shot(0.6, 3600, 2600, 240, 90, 0.9, 0.5, 0.3, 0.2, 1800, thump=0.5, drive=1.6)
    write_wav("gun_prism", norm(on(x, ring(((1568, 0.35, 1.0), (2349, 0.3, 0.9), (3136, 0.2, 0.7)), 0.55, 0.13), 0.005), 0.62))
    n = int(SR * 0.17)
    r2 = np.repeat(nz(n // 60 + 1), 60)[:n]
    x = highpass(nz(n), 1800) * (r2 > 0.1) * 0.9 + square(90.0, 0.17, 0.3)[:n] * 0.3
    write_wav("gun_coil", norm(x * np.sin(np.linspace(0, np.pi, n)) ** 0.5, 0.42))
    # Corvane: crisp, with air round it
    x = shot(0.55, 3000, 2300, 230, 85, 1.2, 0.7, 0.4, 0.2, 1500, thump=0.7, slap=0.4)
    write_wav("gun_duel", norm(on(x, ring(((2093, 0.08, 1.0),), 0.4, 0.1), 0.004), 0.68))
    write_wav("gun_verdict", norm(shot(0.2, 2700, 2100, 215, 95, 1.0, 0.75, 0.25, 0.08, thump=0.6, slap=0.25, drive=1.9), 0.6))
    x = shot(0.8, 1700, 1300, 120, 40, 1.1, 1.4, 0.8, 0.28, 800, thump=1.8, slap=0.45, drive=2.4)
    write_wav("gun_gavel", norm(on(x, ring(((330, 0.3, 1.0), (495, 0.15, 0.7)), 0.3, 0.05), 0.0), 0.9))
    n = int(SR * 0.12)
    x = lp_fast(nz(n), 1300) * env(n, 0.001, 0.018) + band(nz(n), 1800, 4200) * env(n, 0.02, 0.03) * 0.25
    write_wav("gun_jar", norm(x, 0.34))
    n = int(SR * 0.5)
    x = ring(((2637, 0.4, 1.0), (3520, 0.3, 0.8), (4186, 0.2, 0.6)), 0.5, 0.1)
    for i in range(9):
        on(x, highpass(nz(int(SR * 0.02)), 3000) * env(int(SR * 0.02), 0.0005, 0.004) * 0.6, 0.02 + 0.03 * i)
    write_wav("gun_ice", norm(x, 0.45))


def foot_sfx():
    """On-foot fights (onfoot/gun_feel.gd): the other side's guns, heard from
    across the room; rounds landing; near misses; the parts of a reload."""
    nz, shot = _gun_kit(9191)

    def far(x, lp):
        return lp_fast(x, lp)

    write_wav("foe_light", norm(far(shot(0.2, 1800, 1500, 200, 90, 0.6, 0.8, 0.4, 0.1, slap=0.4), 2600), 0.5))
    write_wav("foe_smg", norm(far(shot(0.14, 2000, 1700, 230, 110, 0.6, 0.7, slap=0.35), 2800), 0.45))
    write_wav("foe_rifle", norm(far(shot(0.3, 1600, 1300, 160, 65, 0.7, 1.0, 0.5, 0.14, 900, slap=0.45), 2300), 0.6))
    write_wav("foe_shotgun", norm(far(shot(0.55, 1000, 900, 105, 38, 0.5, 1.5, 1.0, 0.24, 600, slap=0.45), 1700), 0.75))
    write_wav("foe_dmr", norm(far(shot(0.8, 2600, 1800, 190, 55, 1.2, 0.8, 0.8, 0.34, 1300, slap=0.5), 3400), 0.8))

    def tone(parts, d, k):
        n = int(SR * d)
        return sum(sine(f, d) * env(n, 0.0005, k * q) * a for f, a, q in parts)

    # a round on armour: a flat smack and a short plate ring
    n = int(SR * 0.16)
    x = lp_fast(nz(n), 1300) * env(n, 0.0005, 0.022) * 1.4 + highpass(nz(n), 3000) * env(n, 0.0005, 0.006) * 0.6
    x += tone(((740, 0.3, 1.0), (1290, 0.18, 0.7)), 0.16, 0.03) + sine(np.linspace(170, 90, n), 0.16) * env(n, 0.001, 0.03)
    write_wav("foot_hit", norm(x, 0.6))
    # on a husk: wet, no ring
    n = int(SR * 0.2)
    x = lp_fast(nz(n), 700) * env(n, 0.002, 0.04) * 1.6 + band(nz(n), 900, 1800) * env(n, 0.012, 0.03) * 0.5
    write_wav("foot_squelch", norm(x + sine(np.linspace(150, 60, n), 0.2) * env(n, 0.001, 0.04), 0.55))
    # they're down: a low double knock under a soft chime
    n = int(SR * 0.34)
    x = sine(np.linspace(130, 48, n), 0.34) * env(n, 0.001, 0.07) * 1.3 + lp_fast(nz(n), 900) * env(n, 0.001, 0.04)
    k = int(SR * 0.07)
    x[k:] += tone(((620, 0.35, 1.0), (930, 0.2, 0.8)), 0.34, 0.09)[:n - k]
    write_wav("foot_kill", norm(x, 0.6))
    # a shield takes it
    n = int(SR * 0.2)
    f = np.linspace(1500, 700, n)
    write_wav("foot_ward", norm(sine(f, 0.2) * env(n, 0.001, 0.05) + highpass(nz(n), 3500) * env(n, 0.001, 0.02) * 0.4 + sine(f * 1.51, 0.2) * env(n, 0.001, 0.035) * 0.4, 0.45))
    # you take one
    n = int(SR * 0.26)
    write_wav("foot_hurt", norm(sine(np.linspace(120, 45, n), 0.26) * env(n, 0.001, 0.07) * 1.5 + lp_fast(nz(n), 800) * env(n, 0.001, 0.05), 0.75))
    # a round in the wall: grit; now and then it sings off
    n = int(SR * 0.2)
    x = band(nz(n), 500, 2600) * env(n, 0.0005, 0.02) * 1.3
    for i in range(6):
        s0 = int(SR * (0.03 + 0.02 * i)); m = int(SR * 0.012)
        x[s0:s0 + m] += highpass(nz(m), 2200) * env(m, 0.0005, 0.003) * (0.4 - 0.05 * i)
    write_wav("foot_wall", norm(x, 0.45))
    n = int(SR * 0.42)
    f = np.linspace(3100, 1300, n) * (1.0 + 0.012 * sine(31.0, 0.42))
    x = sine(f, 0.42) * env(n, 0.002, 0.11) * 0.6
    x += highpass(nz(n), 2500) * env(n, 0.0005, 0.008)
    write_wav("foot_ricochet", norm(x, 0.35))
    # a near miss: the crack, then the air closing behind it
    n = int(SR * 0.16)
    x = highpass(nz(n), 2600) * env(n, 0.0005, 0.006) + band(nz(n), 900, 3800) * env(n, 0.012, 0.035) * 0.7
    write_wav("foot_whizz", norm(x, 0.45))

    # the gun's own parts
    def clack(d, hz, ring, k=0.01):
        n = int(SR * d)
        return highpass(nz(n), hz) * env(n, 0.0005, k) + sine(ring, d) * env(n, 0.0005, k * 1.6) * 0.5

    def parts(d, hits):
        x = np.zeros(int(SR * d))
        for at, a, c in hits:
            s0 = int(SR * at)
            x[s0:s0 + len(c)] += (c * a)[:len(x) - s0]
        return x

    n = int(SR * 0.1)
    slide = band(nz(n), 700, 2600) * np.sin(np.linspace(0, np.pi, n)) ** 2 * 0.5
    write_wav("mag_out", norm(parts(0.24, ((0.0, 0.7, clack(0.04, 1800, 520)), (0.03, 1.0, slide))), 0.45))
    write_wav("mag_in", norm(parts(0.26, ((0.0, 0.6, slide), (0.09, 1.2, clack(0.07, 900, 240, 0.018)))), 0.55))
    write_wav("bolt", norm(parts(0.26, ((0.0, 0.8, clack(0.05, 1500, 430)), (0.1, 1.2, clack(0.06, 1100, 300, 0.014)))), 0.55))
    write_wav("dry", norm(clack(0.06, 2200, 900, 0.006), 0.35))

    # the dodge roll (onfoot/rolls.gd): a boot shoves off, cloth and straps go
    # over; then all of you comes down, and the kit on you a beat after
    n = int(SR * 0.34)
    x = band(nz(n), 350, 1700) * np.sin(np.linspace(0, np.pi, n)) ** 1.5 * 0.55
    k = int(SR * 0.09)
    x[:k] += sine(np.linspace(130, 60, k), 0.09) * env(k, 0.001, 0.03) * 0.9 + lp_fast(nz(k), 1200) * env(k, 0.001, 0.015) * 0.7
    write_wav("foot_roll", norm(x, 0.5))
    n = int(SR * 0.4)
    x = sine(np.linspace(95, 34, n), 0.4) * env(n, 0.001, 0.08) * 1.6 + lp_fast(nz(n), 700) * env(n, 0.001, 0.05)
    for at, a in ((0.045, 0.35), (0.085, 0.22), (0.14, 0.12)):
        s0 = int(SR * at); c = clack(0.08, 1300, 340, 0.013)
        x[s0:s0 + len(c)] += c * a
    write_wav("foot_land", norm(x, 0.75))


def ship_sfx():
    """Space combat overhaul stage 1: ship gun reports and the hit feedback
    (shield ping, hull clang, your own ship taking a hit, a kill breaking a
    ship apart, the low-hull alarm). Own random stream so the other sounds
    stay byte-identical."""
    r = np.random.default_rng(7070)

    def nz(n):
        return r.uniform(-1, 1, n)

    # laser repeater: a short bright zap that falls, with a soft low thump
    n = int(SR * 0.14)
    fr = np.linspace(2400, 700, n)
    z = square(fr, 0.14, 0.3) * env(n, 0.001, 0.035) * 0.5 + sine(fr * 0.5, 0.14) * env(n, 0.001, 0.05)
    z += sine(np.linspace(160, 70, n), 0.14) * env(n, 0.001, 0.04) * 0.6
    write_wav("sw_laser", norm(lp_fast(z, 5000), 0.5))
    # enemy bolts: the same family, lower and rougher, so you hear them coming
    n = int(SR * 0.16)
    fr = np.linspace(1300, 380, n)
    z = saw(fr, 0.16) * env(n, 0.001, 0.04) * 0.5 + sine(fr * 0.5, 0.16) * env(n, 0.001, 0.06)
    write_wav("sw_enemy", norm(lp_fast(z, 3200), 0.45))
    # shield hit: a glassy shimmer ping
    n = int(SR * 0.25)
    sh = (sine(1900, 0.25) + 0.6 * sine(2870, 0.25) + 0.3 * sine(4100, 0.25)) * env(n, 0.001, 0.07)
    sh += highpass(nz(n), 3000) * env(n, 0.001, 0.03) * 0.4
    write_wav("hit_shield", norm(sh, 0.45))
    # hull hit: a metal clang with grit
    n = int(SR * 0.22)
    cl = (sine(520, 0.22) + 0.7 * sine(1370, 0.22) + 0.4 * sine(2210, 0.22)) * env(n, 0.0005, 0.05)
    cl += lp_fast(nz(n), 2500) * env(n, 0.0005, 0.03) * 0.8
    write_wav("hit_hull", norm(cl, 0.55))
    # your ship hit: a heavy thud through the hull
    n = int(SR * 0.35)
    th = sine(np.linspace(110, 40, n), 0.35) * env(n, 0.001, 0.1) + lp_fast(nz(n), 500) * env(n, 0.001, 0.07) * 0.8
    th += highpass(nz(n), 1800) * env(n, 0.0005, 0.015) * 0.4
    write_wav("hit_take", norm(th, 0.8))
    # a kill: a deep boom, a metal tear and falling debris crackle
    n = int(SR * 1.4)
    bm = lp_fast(nz(n), 700) * env(n, 0.002, 0.45) + sine(np.linspace(70, 25, n), 1.4) * env(n, 0.002, 0.4) * 1.1
    tear = highpass(nz(n), 1200) * env(n, 0.04, 0.12) * 0.35
    deb = np.zeros(n)
    for k in range(14):
        s0 = int(SR * r.uniform(0.15, 1.1)); m = int(SR * 0.03)
        deb[s0:s0 + m] += highpass(nz(m), 1500) * env(m, 0.0005, 0.01) * r.uniform(0.2, 0.5)
    write_wav("ship_break", norm(bm + tear + deb, 0.95))
    # low hull: a two-tone warning, softer than the overheat klaxon
    n = int(SR * 0.7)
    al = np.zeros(n)
    for k, f in enumerate((660, 520)):
        s0 = int(SR * k * 0.28); m = int(SR * 0.22)
        al[s0:s0 + m] += (sine(f, 0.22) + 0.3 * square(f, 0.22, 0.5)) * env(m, 0.01, 0.12) * 0.5
    write_wav("hull_alarm", norm(al, 0.45))
    # stage 2 gun types (ship_guns.gd). Ballistic cannon: a deep punch
    n = int(SR * 0.3)
    cn = sine(np.linspace(150, 45, n), 0.3) * env(n, 0.001, 0.08) + lp_fast(nz(n), 1400) * env(n, 0.0005, 0.03) * 0.9
    cn += highpass(nz(n), 2500) * env(n, 0.0005, 0.008) * 0.5
    write_wav("sw_cannon", norm(cn, 0.75))
    # scattergun: a ragged burst of several small cracks
    n = int(SR * 0.28)
    sc = np.zeros(n)
    for k in range(5):
        s0 = int(SR * r.uniform(0.0, 0.025)); m = int(SR * 0.08)
        sc[s0:s0 + m] += (lp_fast(nz(m), 3000) * 0.6 + highpass(nz(m), 2000) * 0.4) * env(m, 0.0005, 0.02)
    sc += sine(np.linspace(120, 60, n), 0.28) * env(n, 0.001, 0.05) * 0.6
    write_wav("sw_scatter", norm(sc, 0.7))
    # railgun: a rising whine, then a hard electric crack
    n0 = int(SR * 0.12); n1 = int(SR * 0.35)
    wh = sine(np.linspace(800, 3200, n0), 0.12) * np.linspace(0.0, 0.4, n0)
    ck = highpass(nz(n1), 1800) * env(n1, 0.0003, 0.02) + sine(np.linspace(2200, 300, n1), 0.35) * env(n1, 0.0005, 0.07) * 0.8
    ck += sine(np.linspace(90, 40, n1), 0.35) * env(n1, 0.001, 0.12) * 0.7
    write_wav("sw_rail", norm(np.concatenate([wh, ck]), 0.8))
    # distortion: a warbling electric fizz
    n = int(SR * 0.2)
    fr = 600 + 400 * sine(55.0, 0.2)
    ds = square(fr, 0.2, 0.5) * env(n, 0.002, 0.06) * 0.4 + lp_fast(nz(n), 4000) * env(n, 0.001, 0.04) * 0.3
    write_wav("sw_distort", norm(lp_fast(ds, 5000), 0.45))


def animal_sfx():
    """Hunting (hunting.gd): a hunter's growl, its roar as it springs, the
    bite, an animal hurt, and a hide coming off. Own random stream so the
    other sounds stay byte-identical."""
    r = np.random.default_rng(4242)

    def nz(n):
        return r.uniform(-1, 1, n)

    def throat(f0, f1, d, rasp, lp):
        # a low buzz broken up by a slow flutter: vocal folds, near enough
        n = int(SR * d)
        f = np.linspace(f0, f1, n) * (1 + 0.05 * sine(7.0, d)) + lp_fast(nz(n), 30) * f0 * 0.6
        x = saw(f, d) * 0.7 + saw(f * 1.51, d) * 0.3 + band(nz(n), 200, 1400) * rasp
        return lp_fast(x * (0.62 + 0.38 * square(rasp * 26.0 + 14.0, d, 0.6)), lp, 2)

    n = int(SR * 0.9)
    write_wav("beast_growl", norm(throat(74, 58, 0.9, 0.8, 760) * env(n, 0.12, 0.6, r=0.3), 0.55))
    n = int(SR * 0.6)
    write_wav("beast_roar", norm(throat(150, 82, 0.6, 1.3, 1500) * env(n, 0.03, 0.3, r=0.2), 0.8))
    n = int(SR * 0.2)
    bt = highpass(nz(n), 1600) * env(n, 0.0005, 0.012) + lp_fast(nz(n), 700) * env(n, 0.001, 0.05) * 1.3 + sine(np.linspace(130, 60, n), 0.2) * env(n, 0.001, 0.05)
    write_wav("beast_bite", norm(bt, 0.75))
    n = int(SR * 0.32)
    f = np.concatenate([np.linspace(420, 760, n // 3), np.linspace(760, 330, n - n // 3)])
    yp = (saw(f, 0.32)[:n] * 0.5 + sine(f, 0.32)[:n] * 0.7) * env(n, 0.01, 0.12, r=0.1)
    write_wav("beast_hurt", norm(lp_fast(yp, 1700), 0.45))
    n = int(SR * 0.7)
    sk = band(nz(n), 900, 4200) * (0.35 + 0.65 * np.clip(sine(6.5, 0.7), 0, 1)) * env(n, 0.03, 0.5, r=0.2)
    write_wav("skin", norm(sk, 0.4))


def brood_sfx():
    """The Vharr's own soldiers (brood.gd) and the animals that hunt you
    (beasts.gd): spines let go, a hiss, a throat filling, acid landing, the
    call, a blade through the air, a slab hitting the floor, the ground
    grinding, a wing. Own random stream."""
    r = np.random.default_rng(7171)

    def nz(n):
        return r.uniform(-1, 1, n)

    n = int(SR * 0.22)
    x = highpass(nz(n), 1500) * env(n, 0.0005, 0.014) + sine(np.linspace(520, 150, n), 0.22) * env(n, 0.001, 0.035) * 0.8
    x += band(nz(n), 300, 1500) * env(n, 0.004, 0.07) * 0.7
    write_wav("brood_spine", norm(x, 0.55))
    n = int(SR * 0.7)
    fl = 0.55 + 0.45 * square(34.0, 0.7, 0.5)
    x = band(nz(n), 1800, 6200) * env(n, 0.05, 0.4, r=0.2) * fl + saw(np.linspace(210, 120, n), 0.7) * env(n, 0.05, 0.3, r=0.2) * 0.25
    write_wav("brood_hiss", norm(x, 0.4))
    n = int(SR * 0.7)
    gl = np.clip(sine(np.linspace(9, 24, n), 0.7), 0, 1)
    x = lp_fast(nz(n), 900) * gl * np.linspace(0.3, 1.0, n) + sine(np.linspace(90, 210, n), 0.7) * gl * 0.6
    write_wav("brood_fill", norm(x * env(n, 0.03, 0.9, r=0.05), 0.5))
    n = int(SR * 0.3)
    x = lp_fast(nz(n), 1500) * env(n, 0.004, 0.07) * 1.2 + sine(np.linspace(260, 70, n), 0.3) * env(n, 0.003, 0.09)
    write_wav("brood_spit", norm(x, 0.65))
    n = int(SR * 0.9)
    x = lp_fast(nz(n), 1200) * env(n, 0.002, 0.08) * 1.3 + highpass(nz(n), 3200) * env(n, 0.03, 0.4, r=0.3) * 0.5
    write_wav("acid_splash", norm(x, 0.6))
    n = int(SR * 1.7)
    f = np.concatenate([np.linspace(180, 430, n // 4), np.linspace(430, 390, n // 4), np.linspace(390, 210, n - 2 * (n // 4))])
    f = f * (1 + 0.03 * sine(11.0, 1.7)[:n])
    x = saw(f, 1.7)[:n] * 0.5 + saw(f * 1.335, 1.7)[:n] * 0.35 + saw(f * 0.5, 1.7)[:n] * 0.5 + band(nz(n), 500, 2600) * 0.4
    write_wav("brood_call", norm(lp_fast(x * (0.7 + 0.3 * square(27.0, 1.7, 0.6)[:n]), 2600) * env(n, 0.12, 1.1, r=0.5), 0.75))
    n = int(SR * 0.24)
    x = band(nz(n), 700, 3800) * np.exp(-((np.linspace(0, 1, n) - 0.4) / 0.2) ** 2)
    write_wav("claw_swipe", norm(x, 0.4))
    n = int(SR * 0.6)
    x = sine(np.linspace(86, 32, n), 0.6) * env(n, 0.001, 0.16) * 1.4 + lp_fast(nz(n), 420) * env(n, 0.001, 0.1) + highpass(nz(n), 1300) * env(n, 0.01, 0.12) * 0.25
    write_wav("slam", norm(x, 0.85))
    n = int(SR * 1.3)
    x = lp_fast(nz(n), 150, 2) * 3.0 + band(nz(n), 200, 900) * (0.4 + 0.6 * np.clip(sine(13.0, 1.3)[:n], 0, 1)) * 0.6
    write_wav("burrow", norm(x * env(n, 0.3, 1.2, r=0.35), 0.7))
    n = int(SR * 0.42)
    x = lp_fast(nz(n), 700) * np.exp(-((np.linspace(0, 1, n) - 0.35) / 0.2) ** 2)
    write_wav("wing", norm(x, 0.45))


def nest_sfx():
    """A Vharr nest (vharr_nest.gd): its heart, two knocks through flesh, and a
    door of muscle pulling shut. Own random stream."""
    r = np.random.default_rng(7373)
    n = int(SR * 1.1)
    x = np.zeros(n)
    for at, f0, k in ((0.0, 74, 1.0), (0.27, 60, 0.7)):
        i = int(SR * at)
        m = n - i
        x[i:] += k * (sine(np.linspace(f0, 34, m), m / SR)[:m] * env(m, 0.012, 0.13) + lp_fast(r.uniform(-1, 1, m), 170) * env(m, 0.008, 0.09) * 1.6)
    write_wav("nest_beat", norm(x, 0.8))
    n = int(SR * 0.7)
    x = lp_fast(r.uniform(-1, 1, n), 700) * np.clip(sine(np.linspace(26, 9, n), 0.7)[:n], 0.1, 1) * env(n, 0.05, 0.3, r=0.2) * 1.3
    x += sine(np.linspace(120, 52, n), 0.7)[:n] * env(n, 0.03, 0.2) * 0.5
    write_wav("nest_door", norm(x, 0.55))


def tin_sfx():
    """The Tinman (godot/src/onfoot/duels/tinman.gd). Every attack has a
    wind-up you can tell by ear: iron that creaks (swing), a rising groan
    (overhead), a rack (gun), a boot on concrete (charge), steel dragged
    (slag), a kettle (steam), a furnace drawing breath (roar). Own random
    stream."""
    r = np.random.default_rng(9191)

    def nz(n):
        return r.uniform(-1, 1, n)

    def ring(f, d, dec, parts=((1.0, 1.0), (2.76, 0.6), (5.4, 0.35), (8.93, 0.2))):
        n = int(SR * d)
        return sum(sine(f * k, d)[:n] * env(n, 0.0005, dec / (0.6 + 0.4 * k)) * a for k, a in parts)

    n = int(SR * 0.42)
    fr = np.linspace(95, 190, n) * (1 + 0.12 * lp_fast(nz(n), 60, 2) * 4)
    x = band(saw(fr, 0.42)[:n], 300, 2600) * np.clip(np.linspace(0.2, 1.2, n), 0, 1)
    write_wav("tin_creak", norm(x * env(n, 0.02, 0.5, r=0.06), 0.55))
    n = int(SR * 1.15)
    fr = np.linspace(48, 118, n) ** 1.0
    x = lp_fast(saw(fr, 1.15)[:n] + saw(fr * 1.507, 1.15)[:n] * 0.6, 900) + band(nz(n), 200, 900) * 0.35
    write_wav("tin_heave", norm(x * np.linspace(0.25, 1.0, n) ** 1.4 * env(n, 0.05, 2.0, r=0.08), 0.75))
    n = int(SR * 0.45)
    x = np.zeros(n)
    for at, f in ((0.0, 900), (0.17, 620)):
        i = int(SR * at)
        m = n - i
        x[i:] += highpass(nz(m), 1400) * env(m, 0.0005, 0.02) + ring(f, m / SR, 0.05)[:m] * 0.5
    write_wav("tin_cock", norm(x, 0.6))
    n = int(SR * 0.4)
    x = band(nz(n), 500, 3600) * np.exp(-((np.linspace(0, 1, n) - 0.35) / 0.25) ** 2) * (0.6 + 0.4 * square(55.0, 0.4, 0.5)[:n])
    write_wav("tin_scrape", norm(x + lp_fast(nz(n), 260) * env(n, 0.05, 0.15) * 0.8, 0.6))
    n = int(SR * 0.6)
    x = band(nz(n), 1500, 6500) * (0.5 + 0.5 * lp_fast(np.abs(nz(n)), 30, 1) * 2) + ring(410, 0.6, 0.4)[:n] * 0.15
    write_wav("tin_drag", norm(x * env(n, 0.06, 0.8, r=0.12), 0.45))
    n = int(SR * 0.6)
    fr = np.linspace(900, 2300, n) * (1 + 0.01 * sine(28.0, 0.6)[:n])
    x = sine(fr, 0.6)[:n] * 0.5 + sine(fr * 1.02, 0.6)[:n] * 0.4 + highpass(nz(n), 4000) * 0.35
    write_wav("tin_whistle", norm(x * np.linspace(0.15, 1, n) * env(n, 0.02, 1.5, r=0.03), 0.5))
    n = int(SR * 1.7)
    fr = np.concatenate([np.linspace(52, 96, n // 3), np.linspace(96, 60, n - n // 3)]) * (1 + 0.03 * sine(17.0, 1.7)[:n])
    x = lp_fast(np.tanh((saw(fr, 1.7)[:n] + saw(fr * 1.335, 1.7)[:n] * 0.7) * 2.0), 1500) + band(nz(n), 250, 1600) * 0.6
    write_wav("tin_roar", norm(x * env(n, 0.12, 1.4, r=0.5), 0.85))
    n = int(SR * 0.3)
    x = band(nz(n), 260, 1700) * np.exp(-((np.linspace(0, 1, n) - 0.42) / 0.2) ** 2)
    write_wav("tin_swing", norm(x, 0.65))
    n = int(SR * 1.0)
    x = sine(np.linspace(74, 27, n), 1.0)[:n] * env(n, 0.001, 0.26) * 1.6 + lp_fast(nz(n), 600) * env(n, 0.0008, 0.09) * 1.4 + ring(236, 1.0, 0.45)[:n] * 0.30
    x += highpass(nz(n), 1600) * env(n, 0.02, 0.2) * 0.2
    write_wav("tin_slam", norm(np.tanh(x * 1.3), 0.95))
    n = int(SR * 0.8)
    x = lp_fast(nz(n), 2600) * env(n, 0.0005, 0.07) * 1.6 + sine(np.linspace(130, 34, n), 0.8)[:n] * env(n, 0.001, 0.15) * 1.4 + lp_fast(nz(n), 420) * env(n, 0.005, 0.28) * 0.7
    write_wav("tin_boom", norm(np.tanh(x * 1.6), 0.9))
    n = int(SR * 0.95)
    x = highpass(nz(n), 1700) * env(n, 0.006, 0.36, r=0.3) + lp_fast(nz(n), 300) * env(n, 0.002, 0.09) * 2.0
    write_wav("tin_steam", norm(x, 0.7))
    n = int(SR * 1.9)
    x = lp_fast(nz(n), 520, 2) * 3.2 * (0.75 + 0.5 * lp_fast(nz(n), 14, 2) * 5) + band(nz(n), 900, 4200) * 0.22
    write_wav("tin_flame", norm(np.tanh(x) * env(n, 0.08, 3.0, r=0.35), 0.85))
    write_wav("tin_clang", norm(ring(318, 0.9, 0.36) + np.pad(highpass(nz(1600), 1200) * env(1600, 0.0004, 0.01), (0, int(SR * 0.9) - 1600)) * 0.8, 0.7))
    n = int(SR * 1.2)
    x = highpass(nz(n), 2300) * env(n, 0.02, 0.5, r=0.5) * 0.7 + lp_fast(saw(np.linspace(92, 44, n), 1.2)[:n], 600) * env(n, 0.03, 0.6, r=0.3) * 0.6
    write_wav("tin_vent", norm(x, 0.6))
    n = int(SR * 2.4)
    x = np.zeros(n)
    for at, f, a in ((0.0, 210, 1.0), (0.28, 330, 0.6), (0.52, 160, 0.9), (0.9, 420, 0.4), (1.3, 120, 1.0)):
        i = int(SR * at)
        m = n - i
        x[i:] += (ring(f, m / SR, 0.5)[:m] + lp_fast(nz(m), 500) * env(m, 0.001, 0.12)) * a
    x += lp_fast(saw(np.linspace(80, 30, n), 2.4)[:n], 500) * env(n, 0.1, 1.2, r=0.8) * 0.5
    write_wav("tin_fall", norm(np.tanh(x), 0.85))
    n = int(SR * 0.3)
    x = sine(np.linspace(80, 40, n), 0.3)[:n] * env(n, 0.001, 0.07) + ring(520, 0.3, 0.05)[:n] * 0.25 + lp_fast(nz(n), 700) * env(n, 0.001, 0.03)
    write_wav("tin_step", norm(x, 0.6))


def boss_sfx():
    """Three more bosses to learn (godot/src/onfoot/duels/ivy.gd, dax.gd,
    keeper.gd). Ivy is steel on stone, a breath, a laugh and wet earth; Dax is
    all charge and pitch; the Gravekeeper is chain, wood and a great bell.
    Own random stream."""
    r = np.random.default_rng(6166)

    def nz(n):
        return r.uniform(-1, 1, n)

    def ring(f, d, dec, parts=((1.0, 1.0), (2.76, 0.6), (5.4, 0.35), (8.93, 0.2))):
        n = int(SR * d)
        return sum(sine(f * k, d)[:n] * env(n, 0.0005, dec / (0.6 + 0.4 * k)) * a for k, a in parts)

    def hump(n, at, w):
        return np.exp(-((np.linspace(0, 1, n) - at) / w) ** 2)

    def put(x, y, at):
        i = int(SR * at)
        m = min(len(x) - i, len(y))
        x[i:i + m] += y[:m]

    def voice(f, d, bright=1.0):
        """A throat: a buzz through three mouths."""
        n = int(SR * d)
        f = np.asarray(f)[:n] * (1 + 0.012 * sine(5.6, d)[:n])
        b = saw(f, d)[:n]
        return band(b, 420, 900) + band(b, 1100, 1700) * 0.7 * bright + band(b, 2500, 3400) * 0.35 * bright + band(nz(n), 900, 4000) * 0.10

    # ---- Ivy
    n = int(SR * 0.42)
    x = band(nz(n), 1800, 6800) * hump(n, 0.55, 0.3) * (0.7 + 0.3 * square(74.0, 0.42, 0.5)[:n]) + ring(1240, 0.42, 0.25)[:n] * np.linspace(0, 0.5, n)
    write_wav("ivy_rasp", norm(x, 0.55))
    n = int(SR * 0.6)
    write_wav("ivy_breath", norm(band(nz(n), 700, 3800) * hump(n, 0.62, 0.32) + band(nz(n), 260, 700) * hump(n, 0.7, 0.2) * 0.6, 0.5))
    n = int(SR * 1.0)
    x = np.zeros(n)
    for i, at in enumerate((0.0, 0.17, 0.33, 0.50, 0.68)):
        m = int(SR * 0.15)
        put(x, voice(np.linspace(430 - 34 * i, 340 - 34 * i, m), 0.15) * env(m, 0.012, 0.07, r=0.03) * (1 - 0.1 * i), at)
    put(x, x.copy() * 0.35, 0.13)
    write_wav("ivy_laugh", norm(x, 0.6))
    n = int(SR * 0.45)
    x = band(nz(n), 350, 2600) * hump(n, 0.3, 0.22) * (0.5 + 1.2 * np.abs(lp_fast(nz(n), 90, 1)) * 6) + ring(860, 0.45, 0.08)[:n] * 0.25
    write_wav("ivy_shovel", norm(x, 0.6))
    n = int(SR * 0.95)
    fr = np.linspace(70, 210, n)
    x = lp_fast(saw(fr, 0.95)[:n], 1300) * (0.6 + 0.4 * sine(np.linspace(6, 26, n), 0.95)[:n]) + sine(fr * 6, 0.95)[:n] * np.linspace(0, 0.3, n)
    write_wav("ivy_hum", norm(x * np.linspace(0.2, 1, n) * env(n, 0.05, 3.0, r=0.05), 0.55))
    n = int(SR * 0.24)
    write_wav("ivy_swish", norm(band(nz(n), 900, 5200) * hump(n, 0.4, 0.18), 0.55))
    n = int(SR * 0.7)
    x = lp_fast(nz(n), 700) * env(n, 0.001, 0.10) * 1.6 + sine(np.linspace(96, 38, n), 0.7)[:n] * env(n, 0.001, 0.13) * 1.2 + band(nz(n), 900, 4200) * env(n, 0.04, 0.16) * 0.35
    write_wav("ivy_dig", norm(np.tanh(x * 1.2), 0.85))
    n = int(SR * 0.6)
    x = lp_fast(nz(n), 900) * env(n, 0.001, 0.05) * 1.5 + lp_fast(saw(np.linspace(260, 120, n), 0.6)[:n], 1500) * env(n, 0.01, 0.25) * 0.7 + highpass(nz(n), 3000) * env(n, 0.002, 0.08) * 0.4
    write_wav("ivy_latch", norm(x, 0.75))
    n = int(SR * 0.35)
    write_wav("ivy_snap", norm(highpass(nz(n), 1500) * env(n, 0.0005, 0.03) + ring(620, 0.35, 0.1)[:n] * 0.4, 0.6))
    n = int(SR * 1.2)
    f = np.concatenate([np.linspace(420, 980, n // 4), np.linspace(980, 520, n - n // 4)])
    x = np.tanh((voice(f, 1.2, 1.4) + voice(f * 1.018, 1.2, 1.2)) * 3.0) + band(nz(n), 1500, 6000) * 0.4
    write_wav("ivy_scream", norm(x * env(n, 0.03, 0.8, r=0.45), 0.75))
    n = int(SR * 1.0)
    x = highpass(nz(n), 2600) * env(n, 0.001, 0.08) + ring(1900, 1.0, 0.16)[:n] * 0.3
    for i in range(9):
        m = int(SR * 0.09)
        put(x, sine(np.linspace(300 + 60 * (i % 4), 620 + 80 * (i % 3), m), 0.09) * env(m, 0.004, 0.03) * 0.5, 0.1 + 0.08 * i + 0.02 * (i % 3))
    write_wav("ivy_spill", norm(x + lp_fast(nz(n), 800) * env(n, 0.03, 0.3) * 0.8, 0.75))
    n = int(SR * 0.5)
    x = np.zeros(n)
    for at in (0.0, 0.13, 0.26):
        m = int(SR * 0.2)
        put(x, lp_fast(nz(m), 900) * env(m, 0.0005, 0.018) + sine(np.linspace(190, 120, m), 0.2)[:m] * env(m, 0.0005, 0.05), at)
    write_wav("ivy_knock", norm(x, 0.7))

    # ---- Dax
    def whine(f0, f1, d, curve=1.6):
        n = int(SR * d)
        f = f0 * (f1 / f0) ** (np.linspace(0, 1, n) ** curve)
        return (sine(f, d)[:n] * 0.6 + sine(f * 1.503, d)[:n] * 0.3 + lp_fast(saw(f * 0.5, d)[:n], 2600) * 0.35)

    n = int(SR * 0.42)
    write_wav("dax_edge", norm(whine(520, 1500, 0.42) * hump(n, 0.7, 0.4) + highpass(nz(n), 5000) * np.linspace(0, 0.4, n), 0.45))
    n = int(SR * 0.74)
    x = whine(180, 2400, 0.74, 1.2) * np.linspace(0.15, 1.0, n) * (0.75 + 0.25 * square(np.linspace(12, 46, n), 0.74)[:n])
    write_wav("dax_charge", norm(x * env(n, 0.01, 9.0, r=0.015), 0.55))
    n = int(SR * 0.44)
    x = np.zeros(n)
    for at in (0.0, 0.14, 0.28):
        m = int(SR * 0.07)
        put(x, sine(1480, 0.07)[:m] * env(m, 0.002, 0.04, r=0.01) + sine(2220, 0.07)[:m] * env(m, 0.002, 0.03) * 0.5, at)
    write_wav("dax_snap", norm(x, 0.5))
    n = int(SR * 1.3)
    x = lp_fast(saw(np.linspace(55, 220, n), 1.3)[:n], 1200) * 0.8 + whine(90, 700, 1.3, 2.2) * 0.8 + band(nz(n), 1200, 5000) * np.linspace(0, 0.4, n) ** 2
    write_wav("dax_hold", norm(x * np.linspace(0.2, 1, n) * env(n, 0.05, 9.0, r=0.03), 0.65))
    n = int(SR * 0.58)
    x = band(nz(n), 500, 5200) * np.linspace(0.1, 1.0, n) ** 1.6 + whine(120, 420, 0.58) * 0.4
    write_wav("dax_jet", norm(x * env(n, 0.02, 9.0, r=0.04), 0.6))
    n = int(SR * 0.6)
    x = highpass(nz(n), 1200) * env(n, 0.0005, 0.05) + lp_fast(nz(n), 700) * env(n, 0.001, 0.2) * 1.1 + sine(np.linspace(240, 60, n), 0.6)[:n] * env(n, 0.001, 0.12) * 0.6
    write_wav("dax_dash", norm(np.tanh(x), 0.8))
    n = int(SR * 0.9)
    x = highpass(nz(n), 900) * env(n, 0.0003, 0.035) * 1.6 + sine(3200 * np.exp(-np.linspace(0, 7, n)) + 60, 0.9)[:n] * env(n, 0.0005, 0.22) + sine(np.linspace(120, 36, n), 0.9)[:n] * env(n, 0.001, 0.16) * 1.3
    x += band(nz(n), 2500, 8000) * env(n, 0.03, 0.25) * 0.25
    write_wav("dax_rail", norm(np.tanh(x * 1.5), 0.95))
    n = int(SR * 0.22)
    write_wav("dax_swish", norm(band(nz(n), 1300, 6500) * hump(n, 0.4, 0.18) + sine(np.linspace(1500, 700, n), 0.22)[:n] * hump(n, 0.4, 0.2) * 0.5, 0.55))
    n = int(SR * 0.16)
    write_wav("dax_beep", norm(sine(1180, 0.16)[:n] * env(n, 0.002, 0.05) + ring(700, 0.16, 0.03)[:n] * 0.4, 0.45))
    n = int(SR * 0.8)
    x = highpass(nz(n), 1000) * env(n, 0.0005, 0.06) * 1.4 + lp_fast(nz(n), 500) * env(n, 0.001, 0.2) * 1.6 + sine(np.linspace(150, 40, n), 0.8)[:n] * env(n, 0.001, 0.2) * 1.3
    write_wav("dax_blow", norm(np.tanh(x * 1.5), 0.92))
    n = int(SR * 2.0)
    x = np.tanh((saw(118.0, 2.0)[:n] + saw(59.4, 2.0)[:n] + square(237.0, 2.0, 0.3)[:n] * 0.5) * 1.6) * (0.6 + 0.4 * np.clip(lp_fast(nz(n), 50, 1) * 9, -1, 1)) + highpass(nz(n), 3500) * 0.4
    write_wav("dax_arc", norm(lp_fast(x, 5200) * env(n, 0.04, 9.0, r=0.3), 0.7))
    n = int(SR * 1.1)
    x = highpass(nz(n), 2100) * env(n, 0.004, 0.4, r=0.4) * 0.8 + whine(1700, 130, 1.1, 0.5) * env(n, 0.01, 0.5, r=0.3) * 0.6
    write_wav("dax_vent", norm(x, 0.65))
    n = int(SR * 1.1)
    x = np.zeros(n)
    for i in range(14):
        m = int(SR * 0.12)
        put(x, highpass(nz(m), 1500) * env(m, 0.0004, 0.015) * (0.4 + r.random()), r.random() * 0.8)
    x += sine(np.linspace(260, 40, n), 1.1)[:n] * env(n, 0.001, 0.3) + lp_fast(nz(n), 400) * env(n, 0.001, 0.15) * 1.6
    write_wav("dax_fuse", norm(np.tanh(x * 1.4), 0.9))
    n = int(SR * 1.7)
    x = whine(900, 40, 1.7, 0.6) * env(n, 0.002, 1.0, r=0.6) + lp_fast(saw(np.linspace(120, 28, n), 1.7)[:n], 700) * env(n, 0.002, 0.9, r=0.6)
    put(x, ring(95, 0.8, 0.3) * 1.4, 0.0)
    write_wav("dax_down", norm(x, 0.8))
    n = int(SR * 0.18)
    write_wav("dax_step", norm(ring(1500, 0.18, 0.02)[:n] * 0.4 + lp_fast(nz(n), 1400) * env(n, 0.0005, 0.02) + sine(np.linspace(120, 70, n), 0.18)[:n] * env(n, 0.001, 0.03), 0.45))

    # ---- the Gravekeeper
    def links(d, many, up=False):
        n = int(SR * d)
        x = np.zeros(n)
        for i in range(many):
            m = int(SR * 0.14)
            u = i / many
            put(x, (ring(r.uniform(900, 2300), 0.14, 0.03)[:m] * 0.7 + highpass(nz(m), 2000) * env(m, 0.0004, 0.008)) * r.uniform(0.4, 1.0) * ((0.3 + u) if up else (1.2 - 0.6 * u)), u * d * 0.92 + r.uniform(0, 0.02))
        return x

    n = int(SR * 0.6)
    x = links(0.6, 14, True) + band(nz(n), 160, 900) * np.linspace(0.2, 1.0, n) * 0.8
    write_wav("keep_chain", norm(x, 0.6))
    n = int(SR * 0.55)
    x = links(0.55, 9) * 0.8 + band(saw(np.linspace(60, 130, n) * (1 + 0.4 * lp_fast(nz(n), 40, 2)), 0.55)[:n], 250, 1800) * hump(n, 0.6, 0.4) * 1.3
    write_wav("keep_creak", norm(x, 0.6))
    n = int(SR * 1.35)
    f = np.linspace(58, 104, n)
    x = lp_fast(np.tanh(saw(f, 1.35)[:n] + saw(f * 1.01, 1.35)[:n] + saw(f * 1.5, 1.35)[:n] * 0.5), 760) + band(nz(n), 300, 1200) * 0.25 + links(1.35, 12, True) * 0.4
    write_wav("keep_groan", norm(x * np.linspace(0.25, 1, n) * env(n, 0.08, 9.0, r=0.06), 0.8))
    n = int(SR * 0.4)
    x = lp_fast(saw(np.linspace(130, 78, n), 0.4)[:n], 900) * hump(n, 0.4, 0.3) + band(nz(n), 300, 1500) * hump(n, 0.4, 0.3) * 0.5
    write_wav("keep_grunt", norm(x, 0.65))
    n = int(SR * 0.5)
    x = np.zeros(n)
    for at, f in ((0.0, 1100), (0.16, 760)):
        m = int(SR * 0.3)
        put(x, highpass(nz(m), 1600) * env(m, 0.0004, 0.014) + ring(f, 0.3, 0.05)[:m] * 0.5, at)
    write_wav("keep_lever", norm(x, 0.65))
    n = int(SR * 1.0)
    x = band(nz(n), 180, 1500) * (0.55 + 0.45 * square(np.linspace(9, 30, n), 1.0)[:n]) * np.linspace(0.3, 1.0, n) + links(1.0, 18, True) * 0.5
    write_wav("keep_rumble", norm(x * env(n, 0.03, 9.0, r=0.1), 0.7))
    n = int(SR * 3.2)
    x = sum(sine(f, 3.2)[:n] * env(n, 0.001, dd, r=0.6) * a for f, dd, a in ((98, 1.8, 0.8), (196.6, 1.4, 1.0), (233, 1.1, 0.7), (294, 0.9, 0.6), (392.8, 0.7, 0.6), (524, 0.4, 0.4), (790, 0.22, 0.35), (1180, 0.12, 0.3)))
    x += lp_fast(nz(n), 1500) * env(n, 0.0005, 0.03) * 1.2
    write_wav("keep_bell", norm(x, 0.9))
    n = int(SR * 1.3)
    f = np.concatenate([np.linspace(240, 330, n // 2), np.linspace(330, 210, n - n // 2)])
    x = band(nz(n), 500, 2400) * 0.6 + voice(f, 1.3, 0.5) * 0.7 + voice(f * 1.26, 1.3, 0.5) * 0.4
    write_wav("keep_sigh", norm(lp_fast(x, 2600) * hump(n, 0.45, 0.35), 0.6))
    n = int(SR * 1.0)
    f = np.linspace(520, 340, n)
    write_wav("keep_soul", norm((voice(f, 1.0, 0.6) + band(nz(n), 900, 3000) * 0.4) * hump(n, 0.3, 0.3), 0.5))
    n = int(SR * 0.4)
    write_wav("keep_swing", norm(band(nz(n), 180, 1400) * hump(n, 0.42, 0.2) + links(0.4, 7) * 0.25, 0.7))
    n = int(SR * 1.1)
    x = sine(np.linspace(82, 28, n), 1.1)[:n] * env(n, 0.001, 0.24) * 1.6 + lp_fast(nz(n), 900) * env(n, 0.0006, 0.07) * 1.8
    for i in range(7):
        m = int(SR * 0.1)
        put(x, band(nz(m), 400, 2600) * env(m, 0.0005, 0.02) * r.uniform(0.3, 0.9), 0.02 + 0.05 * i + r.uniform(0, 0.03))
    write_wav("keep_slam", norm(np.tanh((x + links(1.1, 10) * 0.35) * 1.3), 0.95))
    n = int(SR * 0.9)
    x = highpass(nz(n), 700) * env(n, 0.0004, 0.05) * 1.5 + sine(np.linspace(170, 45, n), 0.9)[:n] * env(n, 0.001, 0.13) * 1.4 + lp_fast(nz(n), 700) * env(n, 0.01, 0.3) * 0.7
    write_wav("keep_shot", norm(np.tanh(x * 1.5), 0.9))
    n = int(SR * 1.2)
    x = np.zeros(n)
    for at, a in ((0.0, 1.0), (0.3, 0.8), (0.52, 0.6)):
        m = int(SR * 0.3)
        put(x, (lp_fast(saw(np.linspace(150, 90, m), 0.3)[:m], 1100) + band(nz(m), 400, 2200) * 0.8) * env(m, 0.01, 0.09, r=0.05) * a, at)
    write_wav("keep_cough", norm(x, 0.7))
    n = int(SR * 2.6)
    x = lp_fast(np.tanh(saw(np.linspace(96, 34, n), 2.6)[:n] * 2), 700) * env(n, 0.1, 1.6, r=0.8) + (voice(np.linspace(300, 120, n), 2.6, 0.4)) * env(n, 0.3, 1.4, r=0.8) * 0.5
    put(x, ring(98, 2.0, 0.9) * 1.2, 0.5)
    write_wav("keep_fall", norm(x, 0.85))


def boss2_sfx():
    """Four more bosses to learn (godot/src/onfoot/duels/vale.gd, greenwing.gd,
    marshal.gd, king.gd). Orrin Vale is paper, coin and good shoes; Greenwing is
    clicks, wings and something wet; the Glass Marshal rings; the Crownless King
    is a furnace with a throat. Own random stream."""
    r = np.random.default_rng(7177)

    def nz(n):
        return r.uniform(-1, 1, n)

    def ring(f, d, dec, parts=((1.0, 1.0), (2.76, 0.6), (5.4, 0.35), (8.93, 0.2))):
        n = int(SR * d)
        return sum(sine(f * k, d)[:n] * env(n, 0.0005, dec / (0.6 + 0.4 * k)) * a for k, a in parts)

    def hump(n, at, w):
        return np.exp(-((np.linspace(0, 1, n) - at) / w) ** 2)

    def put(x, y, at):
        i = int(SR * at)
        m = min(len(x) - i, len(y))
        x[i:i + m] += y[:m]

    def lin(a, b, d):
        return np.linspace(a, b, int(SR * d))

    def tone(a, b, d, dec, att=0.001):
        n = int(SR * d)
        return sine(np.linspace(a, b, n), d)[:n] * env(n, att, dec)

    def throat(f, d, low=1.0):
        """A buzz through three mouths."""
        n = int(SR * d)
        f = np.asarray(f)[:n] * (1 + 0.012 * sine(5.6, d)[:n])
        b = saw(f, d)[:n]
        return band(b, 240, 620) * low + band(b, 620, 1300) * 0.8 + band(b, 2200, 3200) * 0.3 + band(nz(n), 700, 3500) * 0.12

    def many(d, count, make, spread=0.8, first=0.0):
        """A handful of small things, falling."""
        x = np.zeros(int(SR * d))
        for i in range(count):
            y = make(i)
            put(x, y * (0.4 + 0.6 * r.random()), min(first + r.random() ** 1.4 * spread, d - 0.05))
        return x

    # ---- Orrin Vale
    n = int(SR * 0.38)
    x = band(nz(n), 2200, 7000) * hump(n, 0.45, 0.25) * 0.5 + ring(1850, 0.38, 0.22)[:n] * np.linspace(0.1, 0.6, n)
    write_wav("vale_draw", norm(x, 0.5))
    n = int(SR * 0.16)
    write_wav("vale_heel", norm(lp_fast(nz(n), 2400) * env(n, 0.0004, 0.010) + tone(320, 180, 0.16, 0.025)[:n], 0.5))
    n = int(SR * 0.46)
    x = np.zeros(n)
    for at in (0.0, 0.20):                                                   # tongue on teeth
        m = int(SR * 0.09)
        put(x, highpass(nz(m), 2800) * env(m, 0.0005, 0.012) + tone(900, 1500, 0.09, 0.018) * 0.7, at)
    write_wav("vale_tut", norm(x, 0.5))
    n = int(SR * 0.30)
    x = np.zeros(n)
    put(x, ring(1500, 0.12, 0.02) + highpass(nz(int(SR * 0.12)), 3000) * env(int(SR * 0.12), 0.0004, 0.01), 0.0)
    put(x, ring(980, 0.18, 0.03), 0.11)
    write_wav("vale_cock", norm(x, 0.55))
    write_wav("vale_coin", norm(many(0.9, 9, lambda i: ring(2300 + 260 * (i % 5), 0.3, 0.12, ((1.0, 1.0), (1.51, 0.7), (2.9, 0.3))), 0.55), 0.5))
    n = int(SR * 0.6)
    x = lp_fast(nz(n), 1500) * env(n, 0.01, 0.16) + band(nz(n), 2600, 7000) * env(n, 0.03, 0.12) * 0.4 + tone(150, 60, 0.6, 0.08)[:n] * 0.8
    write_wav("vale_smoke", norm(x, 0.7))
    n = int(SR * 0.9)
    x = np.zeros(n)
    for i, at in enumerate((0.0, 0.20, 0.38, 0.55)):
        m = int(SR * 0.16)
        put(x, throat(np.linspace(170 - 9 * i, 128 - 8 * i, m), 0.16) * env(m, 0.015, 0.07, r=0.03) * (1 - 0.13 * i), at)
    write_wav("vale_laugh", norm(x, 0.55))
    n = int(SR * 0.24)
    write_wav("vale_snap", norm(highpass(nz(n), 1800) * env(n, 0.0003, 0.012) + tone(1500, 900, 0.24, 0.02)[:n] * 0.9, 0.6))
    n = int(SR * 0.2)
    write_wav("vale_swish", norm(band(nz(n), 1500, 7000) * hump(n, 0.4, 0.17), 0.5))
    n = int(SR * 0.5)
    x = lp_fast(nz(n), 1000) * env(n, 0.0005, 0.05) * 1.4 + tone(220, 70, 0.5, 0.07)[:n] + ring(720, 0.5, 0.16)[:n] * 0.4
    write_wav("vale_stick", norm(np.tanh(x), 0.8))
    n = int(SR * 0.42)
    x = band(nz(n), 500, 2600) * env(n, 0.0006, 0.035) + tone(420, 120, 0.42, 0.05)[:n] * 0.8 + ring(2600, 0.42, 0.05)[:n] * 0.12
    write_wav("vale_hush", norm(x, 0.6))
    n = int(SR * 0.7)
    x = np.zeros(n)
    for at in (0.0, 0.03, 0.07, 0.10, 0.16):
        m = int(SR * 0.4)
        put(x, highpass(nz(m), 700) * env(m, 0.0004, 0.03) + tone(190, 50, 0.4, 0.08), at)
    write_wav("vale_guns", norm(np.tanh(x * 1.3), 0.85))
    n = int(SR * 0.5)
    x = highpass(nz(n), 1300) * env(n, 0.0004, 0.05) + tone(300, 60, 0.5, 0.09)[:n] + ring(2500, 0.5, 0.2)[:n] * 0.25
    write_wav("vale_burst", norm(np.tanh(x * 1.2), 0.8))
    n = int(SR * 0.6)
    write_wav("vale_hurt", norm(throat(np.concatenate([lin(190, 250, 0.12), lin(250, 120, 0.49)]), 0.6) * env(n, 0.01, 0.22, r=0.15), 0.65))
    n = int(SR * 0.9)
    write_wav("vale_breath", norm(band(nz(n), 600, 3000) * (hump(n, 0.2, 0.12) + 0.8 * hump(n, 0.7, 0.14)), 0.45))
    write_wav("vale_count", norm(many(0.4, 3, lambda i: ring(2500 + 300 * i, 0.2, 0.06, ((1.0, 1.0), (1.51, 0.7))), 0.18), 0.35))

    # ---- Greenwing
    def click(f, d=0.06):
        m = int(SR * d)
        return highpass(nz(m), 2000) * env(m, 0.0003, 0.006) + tone(f, f * 0.7, d, 0.012) * 0.9

    n = int(SR * 0.34)
    x = np.zeros(n)
    for i, at in enumerate((0.0, 0.05, 0.09, 0.12, 0.20)):
        put(x, click(1200 + 240 * i), at)
    write_wav("green_click", norm(x, 0.6))
    n = int(SR * 0.95)
    x = band(nz(n), 2600, 8000) * np.linspace(0.05, 1, n) ** 1.5 * (0.6 + 0.4 * square(lin(18, 44, 0.95), 0.95, 0.5)[:n])
    write_wav("green_hiss", norm(x * env(n, 0.02, 9.0, r=0.03), 0.5))
    n = int(SR * 0.45)
    x = band(nz(n), 200, 900) * hump(n, 0.4, 0.3)
    for i in range(6):
        put(x, click(620 + 40 * i) * 0.5, 0.03 + 0.055 * i)
    write_wav("green_crouch", norm(x, 0.6))
    n = int(SR * 0.42)
    x = lp_fast(nz(n), 1300) * env(n, 0.001, 0.06) + tone(120, 420, 0.42, 0.09)[:n] + band(nz(n), 1500, 6000) * hump(n, 0.4, 0.25) * 0.5
    write_wav("green_leap", norm(x, 0.7))
    n = int(SR * 0.6)
    x = lp_fast(nz(n), 700) * env(n, 0.0008, 0.09) * 1.6 + tone(140, 44, 0.6, 0.11)[:n] * 1.2
    for i in range(4):
        put(x, click(900 + 170 * i) * 0.5, 0.04 + 0.04 * i)
    write_wav("green_land", norm(np.tanh(x), 0.85))
    n = int(SR * 0.4)
    x = np.zeros(n)
    for i in range(5):
        m = int(SR * 0.12)
        put(x, band(nz(m), 1400, 6500) * env(m, 0.0005, 0.018) + tone(1600 - 120 * i, 500, 0.12, 0.02) * 0.6, 0.028 * i)
    write_wav("green_gun", norm(x, 0.65))

    def buzz(f0, f1, d):
        n = int(SR * d)
        f = np.linspace(f0, f1, n) * (1 + 0.05 * sine(9.0, d)[:n])
        return lp_fast(saw(f, d)[:n] * 0.7 + square(f * 1.012, d, 0.3)[:n] * 0.4, 2600) + band(nz(n), 900, 3800) * 0.35 * (0.5 + 0.5 * square(f, d, 0.5)[:n])

    n = int(SR * 0.6)
    write_wav("green_wings", norm(buzz(60, 190, 0.6)[:n] * np.linspace(0.1, 1, n) * env(n, 0.01, 9.0, r=0.03), 0.55))
    n = int(SR * 1.3)
    write_wav("green_buzz", norm(buzz(190, 170, 1.3)[:n] * env(n, 0.04, 9.0, r=0.5), 0.5))
    n = int(SR * 0.55)
    x = buzz(260, 120, 0.55)[:n] * hump(n, 0.35, 0.22) + band(nz(n), 700, 5500) * hump(n, 0.35, 0.18) * 1.2 + tone(110, 45, 0.55, 0.16)[:n] * 0.6
    write_wav("green_pass", norm(x, 0.8))
    n = int(SR * 0.22)
    write_wav("green_swish", norm(band(nz(n), 1800, 7600) * hump(n, 0.4, 0.15) + tone(2300, 1100, 0.22, 0.05)[:n] * 0.25, 0.55))
    n = int(SR * 0.5)
    x = highpass(nz(n), 1000) * env(n, 0.0005, 0.03) + tone(260, 70, 0.5, 0.06)[:n] * 1.2 + ring(540, 0.5, 0.12, ((1.0, 1.0), (1.9, 0.5), (3.3, 0.3)))[:n] * 0.5
    write_wav("green_hook", norm(np.tanh(x * 1.2), 0.8))
    n = int(SR * 0.9)
    x = np.zeros(n)
    for i in range(22):
        put(x, click(700 + 90 * (i % 6)) * (0.4 + 0.6 * abs(np.sin(i * 0.7))), 0.036 * i)
    write_wav("green_rattle", norm(x, 0.5))
    n = int(SR * 0.9)
    x = sine(lin(330, 520, 0.9), 0.9)[:n] * 0.6 + sine(lin(497, 782, 0.9), 0.9)[:n] * 0.35 + sine(lin(990, 1560, 0.9), 0.9)[:n] * 0.12
    write_wav("green_lure", norm(x * (0.7 + 0.3 * sine(7.0, 0.9)[:n]) * env(n, 0.2, 0.6, r=0.2), 0.45))
    n = int(SR * 0.45)
    x = lp_fast(nz(n), 1800) * env(n, 0.0008, 0.06) + tone(520, 90, 0.45, 0.06)[:n] + band(nz(n), 2500, 8000) * env(n, 0.02, 0.09) * 0.4
    write_wav("green_pop", norm(x, 0.7))
    n = int(SR * 1.1)
    f = np.concatenate([lin(900, 1900, 0.2), lin(1900, 1150, 0.91)])[:n]
    x = np.tanh((saw(f, 1.1)[:n] + square(f * 1.03, 1.1, 0.3)[:n] * 0.8) * 1.2)
    x = band(x, 900, 5200) * (0.55 + 0.45 * square(31.0, 1.1, 0.6)[:n]) + band(nz(n), 1800, 7000) * 0.35
    write_wav("green_scream", norm(x * env(n, 0.02, 0.6, r=0.4), 0.65))

    # ---- the Glass Marshal
    GL = ((1.0, 1.0), (2.32, 0.7), (4.25, 0.5), (6.63, 0.3), (9.38, 0.2))

    def shard(i):
        return ring(1700 + 330 * (i * 7 % 9), 0.35, 0.05 + 0.10 * r.random(), GL)

    n = int(SR * 0.5)
    write_wav("marsh_ring", norm(ring(1480, 0.5, 0.35, GL)[:n] * np.linspace(0.2, 1, n) ** 0.5 + band(nz(n), 3000, 8000) * hump(n, 0.3, 0.2) * 0.3, 0.45))
    n = int(SR * 0.2)
    write_wav("marsh_step", norm(lp_fast(nz(n), 1800) * env(n, 0.0005, 0.014) + tone(210, 110, 0.2, 0.03)[:n] + ring(2900, 0.2, 0.03, GL)[:n] * 0.2, 0.55))
    n = int(SR * 1.05)
    f = 260 * 5.2 ** (np.linspace(0, 1, n) ** 1.4)
    x = sine(f, 1.05)[:n] * 0.6 + sine(f * 2.32, 1.05)[:n] * 0.25 + ring(880, 1.05, 0.9, GL)[:n] * np.linspace(0.3, 0, n)
    write_wav("marsh_charge", norm(x * np.linspace(0.12, 1, n) * env(n, 0.02, 9.0, r=0.02), 0.5))
    n = int(SR * 0.18)
    write_wav("marsh_sight", norm(tone(1760, 1760, 0.18, 0.05, 0.002)[:n] + tone(2640, 2640, 0.18, 0.04, 0.002)[:n] * 0.5, 0.35))
    n = int(SR * 0.9)
    x = highpass(nz(n), 1500) * env(n, 0.0003, 0.03) * 1.5 + sine(3900 * np.exp(-np.linspace(0, 6, n)) + 80, 0.9)[:n] * env(n, 0.0005, 0.16) + tone(150, 42, 0.9, 0.13)[:n] * 1.2 + ring(1320, 0.9, 0.4, GL)[:n] * 0.35
    write_wav("marsh_rail", norm(np.tanh(x * 1.4), 0.9))
    n = int(SR * 0.22)
    write_wav("marsh_swish", norm(band(nz(n), 2200, 8500) * hump(n, 0.4, 0.15) + ring(2100, 0.22, 0.1, GL)[:n] * 0.2, 0.5))
    write_wav("marsh_chime", norm(many(1.0, 7, lambda i: ring((1318, 1568, 1976, 2637, 1760, 2349, 3136)[i], 0.7, 0.3, GL), 0.28), 0.5))
    n = int(SR * 0.8)
    x = ring(660, 0.8, 0.5, GL)[:n] * 0.7 + ring(990, 0.8, 0.4, GL)[:n] * 0.4
    write_wav("marsh_salute", norm(x + lp_fast(nz(n), 1200) * env(n, 0.0005, 0.02), 0.5))
    n = int(SR * 0.7)
    x = many(0.7, 12, shard, 0.35)
    x += lp_fast(nz(n), 700) * env(n, 0.001, 0.06) * 1.2 + band(nz(n), 2500, 8000) * hump(n, 0.2, 0.15) * 0.5
    write_wav("marsh_rise", norm(np.tanh(x), 0.7))
    n = int(SR * 1.2)
    x = many(1.2, 26, shard, 0.7) + highpass(nz(n), 2600) * env(n, 0.0004, 0.09) * 1.3
    write_wav("marsh_break", norm(np.tanh(x), 0.8))
    n = int(SR * 3.4)
    f = 220 * (1 + 0.004 * sine(3.1, 3.4)[:n])
    x = sum(sine(f * k, 3.4)[:n] * a for k, a in ((1, 0.7), (1.5, 0.5), (2.32, 0.4), (4.25, 0.3), (6.63, 0.16)))
    write_wav("marsh_prism", norm(x * (0.75 + 0.25 * sine(lin(4, 11, 3.4), 3.4)[:n]) * env(n, 0.3, 9.0, r=0.4), 0.55))
    n = int(SR * 0.8)
    x = np.zeros(n)
    put(x, ring(620, 0.2, 0.03) + highpass(nz(int(SR * 0.2)), 2500) * env(int(SR * 0.2), 0.0004, 0.012), 0.0)
    put(x, band(nz(int(SR * 0.25)), 1500, 5000) * hump(int(SR * 0.25), 0.5, 0.25) * 0.5, 0.18)
    put(x, ring(840, 0.25, 0.04) * 1.2, 0.48)
    write_wav("marsh_rack", norm(x, 0.55))

    # ---- the Crownless King
    n = int(SR * 0.62)
    x = throat(np.concatenate([lin(62, 84, 0.4), lin(84, 58, 0.23)]), 0.62, 1.8) + lp_fast(nz(n), 420) * 0.6
    write_wav("king_heave", norm(np.tanh(x * 2) * hump(n, 0.5, 0.35), 0.7))
    n = int(SR * 0.4)
    write_wav("king_grunt", norm(np.tanh(throat(lin(96, 60, 0.4), 0.4, 1.8) * 2) * env(n, 0.012, 0.12, r=0.08), 0.7))
    n = int(SR * 0.42)
    x = tone(82, 34, 0.42, 0.09)[:n] * 1.4 + lp_fast(nz(n), 800) * env(n, 0.0006, 0.03) + ring(310, 0.42, 0.07)[:n] * 0.3
    write_wav("king_step", norm(np.tanh(x * 1.3), 0.8))
    n = int(SR * 0.6)
    x = lp_fast(saw(lin(48, 70, 0.6), 0.6)[:n], 700) * hump(n, 0.5, 0.3) + band(nz(n), 300, 1500) * hump(n, 0.4, 0.3) * 0.5 + ring(250, 0.6, 0.2)[:n] * 0.3
    write_wav("king_crouch", norm(x, 0.7))
    n = int(SR * 0.42)
    write_wav("king_swing", norm(band(nz(n), 220, 1800) * hump(n, 0.42, 0.18) * 1.6 + band(nz(n), 1800, 5000) * hump(n, 0.45, 0.13) * 0.5 + tone(140, 70, 0.42, 0.2)[:n] * hump(n, 0.4, 0.2), 0.7))
    n = int(SR * 1.2)
    x = tone(105, 26, 1.2, 0.26)[:n] * 1.8 + lp_fast(nz(n), 600) * env(n, 0.0008, 0.16) * 1.8 + ring(180, 1.2, 0.4)[:n] * 0.5 + highpass(nz(n), 1500) * env(n, 0.0004, 0.03)
    write_wav("king_slam", norm(np.tanh(x * 1.4), 0.95))
    n = int(SR * 0.95)
    f = 48 * 3.0 ** (np.linspace(0, 1, n) ** 1.5)
    x = np.tanh(saw(f, 0.95)[:n] * 1.6) * 0.5 + sine(f * 3.02, 0.95)[:n] * 0.4 + band(nz(n), 300, 2400)[::-1] * np.linspace(0, 0.7, n) ** 2
    write_wav("king_void", norm(lp_fast(x, 2600) * np.linspace(0.15, 1, n) * env(n, 0.02, 9.0, r=0.03), 0.65))
    n = int(SR * 1.5)
    x = band(nz(n), 200, 1700) * (0.5 + 0.5 * sine(lin(5, 16, 1.5), 1.5)[:n]) + sine(lin(70, 160, 1.5), 1.5)[:n] * 0.8
    write_wav("king_pull", norm(x * np.linspace(0.3, 1, n) * env(n, 0.05, 9.0, r=0.06), 0.65))
    n = int(SR * 1.4)
    x = tone(170, 24, 1.4, 0.34)[:n] * 1.8 + lp_fast(nz(n), 900) * env(n, 0.0006, 0.24) * 1.6 + highpass(nz(n), 1100) * env(n, 0.0004, 0.05) * 1.2
    x += band(np.tanh(saw(lin(300, 40, 1.4), 1.4)[:n] * 2), 200, 1800) * env(n, 0.002, 0.25) * 0.6
    write_wav("king_burst", norm(np.tanh(x * 1.5), 0.97))
    n = int(SR * 0.8)
    x = np.zeros(n)
    for i in range(6):
        put(x, ring(430 + 70 * i, 0.4, 0.14, ((1.0, 1.0), (1.8, 0.5), (3.1, 0.3))), 0.06 * i)
    write_wav("king_horns", norm(x + band(nz(n), 400, 2200) * hump(n, 0.4, 0.3) * 0.3, 0.55))
    n = int(SR * 0.5)
    x = band(nz(n), 700, 5200) * env(n, 0.002, 0.07) + tone(620, 90, 0.5, 0.09)[:n] + tone(120, 45, 0.5, 0.08)[:n]
    write_wav("king_horn", norm(np.tanh(x * 1.2), 0.8))
    n = int(SR * 2.0)
    x = sum(saw(f * (1 + 0.003 * k), 2.0)[:n] for k, f in enumerate((55.0, 65.4, 82.4, 110.0)))
    x = lp_fast(x, 900) * 0.3 + band(nz(n), 200, 900) * 0.3 + sine(lin(220, 55, 2.0), 2.0)[:n] * 0.4
    write_wav("king_eclipse", norm(x * np.linspace(0.1, 1, n) ** 0.8 * env(n, 0.05, 9.0, r=0.08), 0.7))
    n = int(SR * 1.1)
    x = highpass(nz(n), 1400) * env(n, 0.01, 0.4, r=0.4) * 0.6 + lp_fast(nz(n), 500) * env(n, 0.02, 0.4, r=0.3) + throat(lin(66, 46, 1.1), 1.1, 1.5) * env(n, 0.1, 0.5, r=0.3)
    write_wav("king_vent", norm(x, 0.65))
    n = int(SR * 1.8)
    f = np.concatenate([lin(58, 112, 0.4), lin(112, 44, 1.41)])[:n]
    x = np.tanh((throat(f, 1.8, 2.0) + throat(f * 1.49, 1.8, 1.2) * 0.7 + lp_fast(nz(n), 700) * 0.6) * 3.0)
    write_wav("king_roar", norm(x * env(n, 0.06, 1.0, r=0.7), 0.85))


def kell_sfx():
    """Forgemistress Kell and her foundry (duels/kell.gd, dock_raid.gd): an old
    loading suit, a press hammer, and everything in the room that is hot. Own
    random stream."""
    r = np.random.default_rng(4406)

    def nz(n):
        return r.uniform(-1, 1, n)

    def tone(a, b, d, dec, att=0.001):
        n = int(SR * d)
        return sine(np.linspace(a, b, n), d)[:n] * env(n, att, dec)

    def ring(f, d, dec, parts=((1.0, 1.0), (2.31, 0.7), (3.87, 0.45), (6.2, 0.25))):
        n = int(SR * d)
        return sum(sine(f * k, d)[:n] * env(n, 0.0005, dec / (0.6 + 0.4 * k)) * a for k, a in parts)

    def hump(n, at, w):
        return np.exp(-((np.linspace(0, 1, n) - at) / w) ** 2)

    def put(x, y, at):
        i = int(SR * at)
        m = min(len(x) - i, len(y))
        x[i:i + m] += y[:m]

    n = int(SR * 0.42)                                            # a hydraulic arm taking the weight
    x = saw(np.linspace(82, 138, n), 0.42)[:n] * 0.4 + sine(np.linspace(410, 690, n), 0.42)[:n] * 0.16 + band(nz(n), 900, 3600) * 0.16
    write_wav("kell_servo", norm(lp_fast(x, 2600) * hump(n, 0.5, 0.42) * env(n, 0.02, 9.0, r=0.1), 0.42))
    n = int(SR * 0.4)
    write_wav("kell_claw", norm(ring(430, 0.4, 0.09)[:n] + band(nz(n), 1500, 6500) * env(n, 0.0004, 0.03) * 0.9 + tone(140, 60, 0.4, 0.06)[:n], 0.68))
    n = int(SR * 0.8)                                             # links over a drum
    x = np.zeros(n)
    for k in range(13):
        put(x, ring(620 + 90 * (k % 4), 0.14, 0.03)[: int(SR * 0.14)] * (0.5 + 0.5 * r.random()), 0.055 * k)
    write_wav("kell_chain", norm(x + band(nz(n), 1200, 4200) * 0.05 * hump(n, 0.5, 0.5), 0.5))
    n = int(SR * 0.95)                                            # two short notes of a yard horn
    x = np.zeros(n)
    for at, d in ((0.0, 0.26), (0.34, 0.56)):
        m = int(SR * d)
        put(x, np.tanh(sum(saw(np.full(m, f0), d)[:m] for f0 in (174.6, 220.0, 261.6)) * 0.8) * env(m, 0.015, 9.0, r=0.07), at)
    write_wav("kell_horn", norm(lp_fast(x, 1900), 0.55))
    n = int(SR * 0.9)
    write_wav("kell_steam", norm(band(nz(n), 1800, 9000) * env(n, 0.01, 0.3, r=0.2) + lp_fast(nz(n), 600) * env(n, 0.002, 0.08) * 0.6, 0.5))
    n = int(SR * 0.45)
    write_wav("kell_swing", norm(band(nz(n), 160, 1300) * hump(n, 0.45, 0.2) * 1.2 + tone(70, 120, 0.45, 9.0)[:n] * hump(n, 0.5, 0.25) * 0.5, 0.6))
    n = int(SR * 1.0)                                             # four tons, put down on purpose
    x = np.tanh((lp_fast(nz(n), 1000) * env(n, 0.0004, 0.07) * 1.8 + tone(112, 34, 1.0, 0.2)[:n] * 1.6 + ring(238, 1.0, 0.34)[:n] * 0.5) * 1.3)
    write_wav("kell_hammer", norm(x, 0.92))
    n = int(SR * 1.1)
    write_wav("kell_ladle", norm(lp_fast(saw(np.linspace(46, 58, n), 1.1)[:n], 700) * 0.4 * hump(n, 0.5, 0.45) + band(nz(n), 300, 1500) * 0.15 * hump(n, 0.5, 0.5) + ring(196, 1.1, 0.4)[:n] * 0.22, 0.48))
    n = int(SR * 0.7)
    write_wav("kell_door", norm(band(nz(n), 160, 1200) * hump(n, 0.35, 0.28) * 0.8 + ring(150, 0.7, 0.24)[:n] * 0.6 + tone(90, 45, 0.7, 0.12)[:n] * 0.7, 0.62))
    n = int(SR * 1.2)                                             # a furnace with its door open
    x = lp_fast(nz(n), 900) * 1.2 + band(nz(n), 900, 4200) * 0.35
    write_wav("kell_jet", norm(x * (1 + 0.25 * lp_fast(nz(n), 14) * 8) * env(n, 0.04, 9.0, r=0.35), 0.7))
    n = int(SR * 1.3)                                             # metal, falling in a rope
    x = lp_fast(nz(n), 420) * 1.6 + band(nz(n), 2500, 8000) * 0.28 * (nz(n) > 0.2)
    write_wav("kell_pour", norm(x * env(n, 0.08, 9.0, r=0.4), 0.6))
    n = int(SR * 0.85)
    write_wav("kell_stamp", norm(np.tanh((tone(140, 36, 0.85, 0.13)[:n] * 1.7 + ring(330, 0.85, 0.16)[:n] * 0.6 + band(nz(n), 1000, 5000) * env(n, 0.0003, 0.025) * 1.2) * 1.3), 0.88))
    n = int(SR * 0.5)
    write_wav("kell_ingot", norm(ring(510, 0.5, 0.12)[:n] + band(nz(n), 3000, 9000) * env(n, 0.002, 0.14) * 0.5 + tone(130, 70, 0.5, 0.05)[:n], 0.6))
    n = int(SR * 1.3)                                             # a water tower and a hot suit
    x = band(nz(n), 400, 7000) * env(n, 0.004, 0.42, r=0.3) + lp_fast(nz(n), 500) * env(n, 0.001, 0.16) * 1.6 + tone(120, 40, 1.3, 0.12)[:n]
    write_wav("kell_burst", norm(x, 0.8))
    n = int(SR * 2.2)                                             # she runs down
    x = lp_fast(saw(np.linspace(128, 22, n), 2.2)[:n], 900) * 0.5 * env(n, 0.01, 9.0, r=0.5) + band(nz(n), 1500, 7000) * 0.2 * env(n, 0.1, 0.8)
    put(x, np.tanh(tone(90, 30, 0.7, 0.18) * 2.0 + ring(210, 0.7, 0.25) * 0.5), 1.35)
    write_wav("kell_down", norm(x, 0.8))
    n = int(SR * 0.34)
    write_wav("kell_step", norm(tone(105, 44, 0.34, 0.07)[:n] * 1.4 + lp_fast(nz(n), 1100) * env(n, 0.0005, 0.03) + ring(270, 0.34, 0.05)[:n] * 0.35, 0.66))


def holt_sfx():
    """Fleet Admiral Holt and the Patient Light (duels/holt.gd, vault_raid.gd,
    war_finale.gd): a cutlass, a bosun's pipe, a ship that answers, and a lamp
    older than any of it. Own random stream."""
    r = np.random.default_rng(7291)

    def nz(n):
        return r.uniform(-1, 1, n)

    def tone(a, b, d, dec, att=0.001):
        n = int(SR * d)
        return sine(np.linspace(a, b, n), d)[:n] * env(n, att, dec)

    def ring(f, d, dec, parts=((1.0, 1.0), (2.76, 0.6), (5.4, 0.35), (8.93, 0.2))):
        n = int(SR * d)
        return sum(sine(f * k, d)[:n] * env(n, 0.0005, dec / (0.6 + 0.4 * k)) * a for k, a in parts)

    def hump(n, at, w):
        return np.exp(-((np.linspace(0, 1, n) - at) / w) ** 2)

    def put(x, y, at):
        i = int(SR * at)
        m = min(len(x) - i, len(y))
        x[i:i + m] += y[:m]

    n = int(SR * 0.42)
    write_wav("holt_draw", norm(band(nz(n), 2400, 7500) * hump(n, 0.4, 0.24) * 0.6 + ring(1420, 0.42, 0.24)[:n] * np.linspace(0.08, 0.6, n), 0.5))
    n = int(SR * 0.22)
    write_wav("holt_step", norm(lp_fast(nz(n), 1800) * env(n, 0.0005, 0.016) + tone(150, 70, 0.22, 0.04)[:n] + ring(900, 0.22, 0.03)[:n] * 0.2, 0.55))
    n = int(SR * 0.24)
    write_wav("holt_swish", norm(band(nz(n), 1300, 7500) * hump(n, 0.42, 0.16) + ring(1650, 0.24, 0.1)[:n] * hump(n, 0.5, 0.2) * 0.25, 0.55))
    n = int(SR * 0.9)
    write_wav("holt_ring", norm(ring(620, 0.9, 0.34) + lp_fast(nz(n), 1500) * env(n, 0.0004, 0.03) * 1.2, 0.7))
    n = int(SR * 0.62)                                            # a bosun's pipe: low, up, and held
    f = np.concatenate([np.full(int(n * 0.24), 1900.0), np.linspace(1900, 2850, int(n * 0.12)), np.full(n, 2850.0)])[:n] * (1 + 0.012 * sine(26, 0.62)[:n])
    write_wav("holt_order", norm((sine(f, 0.62)[:n] + sine(f * 2, 0.62)[:n] * 0.25 + band(nz(n), 2200, 5200) * 0.12) * env(n, 0.02, 9.0, r=0.07), 0.42))
    n = int(SR * 0.3)
    x = np.zeros(n)
    for at in (0.0, 0.11):
        put(x, tone(1320, 1320, 0.09, 0.05, 0.002) + tone(1980, 1980, 0.09, 0.04, 0.002) * 0.5, at)
    write_wav("holt_lock", norm(x, 0.4))
    n = int(SR * 0.9)
    write_wav("holt_whistle", norm((sine(np.linspace(1900, 620, n), 0.9)[:n] + band(nz(n), 700, 1900) * 0.35) * np.linspace(0.15, 1, n) * env(n, 0.05, 9.0, r=0.03), 0.4))
    n = int(SR * 0.8)
    x = np.tanh((lp_fast(nz(n), 1300) * env(n, 0.0004, 0.09) * 1.8 + tone(170, 38, 0.8, 0.14)[:n] * 1.4 + band(nz(n), 1800, 6000) * env(n, 0.0003, 0.02)) * 1.5)
    write_wav("holt_gun", norm(x + lp_fast(nz(n), 420) * env(n, 0.03, 0.26, r=0.2) * 0.4, 0.92))
    n = int(SR * 1.3)                                             # general quarters
    x = np.zeros(n)
    for i in range(3):
        m = int(SR * 0.36)
        f = np.linspace(392, 523, m)
        put(x, np.tanh((saw(f, 0.36)[:m] + saw(f * 1.5, 0.36)[:m] * 0.6) * 1.2) * env(m, 0.01, 9.0, r=0.05), 0.42 * i)
    write_wav("holt_klaxon", norm(lp_fast(x, 2600), 0.55))
    n = int(SR * 0.75)
    write_wav("holt_door", norm(band(nz(n), 180, 1500) * hump(n, 0.45, 0.34) + saw(np.linspace(48, 92, n), 0.75)[:n] * 0.3 * hump(n, 0.5, 0.35) + ring(260, 0.75, 0.3)[:n] * 0.12, 0.6))
    n = int(SR * 0.6)
    write_wav("holt_slam", norm(np.tanh(lp_fast(nz(n), 900) * env(n, 0.0004, 0.05) * 1.8 + tone(120, 42, 0.6, 0.12)[:n] * 1.3 + ring(310, 0.6, 0.2)[:n] * 0.5), 0.85))
    n = int(SR * 1.5)                                             # it wakes: a fifth, and the octave over it
    x = sum(sine(f0 * (1 + 0.002 * sine(3.1 + i, 1.5)[:n]), 1.5)[:n] * a * np.clip((np.linspace(0, 1, n) - 0.12 * i) * 3, 0, 1) for i, (f0, a) in enumerate(((293.7, 1.0), (440.0, 0.8), (587.3, 0.6), (1174.7, 0.3))))
    write_wav("holt_light", norm(x * np.linspace(0.15, 1, n) * env(n, 0.04, 9.0, r=0.12), 0.55))
    n = int(SR * 2.4)                                             # and opens
    x = sum(ring(f0, 2.4, 0.9, ((1.0, 1.0), (2.0, 0.4), (3.01, 0.2)))[:n] * a for f0, a in ((293.7, 1.0), (440.0, 0.8), (587.3, 0.7), (739.99, 0.6), (1174.7, 0.35)))
    x += lp_fast(nz(n), 700) * env(n, 0.05, 0.4, r=0.6) * 0.5 + tone(73.4, 73.4, 2.4, 0.8)[:n] * 1.2
    write_wav("light_on", norm(x * env(n, 0.01, 1.4, r=0.6), 0.8))


def boss3_sfx():
    """The last four bosses to learn (godot/src/onfoot/duels/malo.gd, vesna.gd,
    thorn.gd, warden.gd). Rask Malo is a bull with a saw; Vesna Kroll is feathers,
    steel and a hawk; Thornmother is a dog's throat and dry wood; the Brood
    Warden hums. Own random stream."""
    r = np.random.default_rng(9203)

    def nz(n):
        return r.uniform(-1, 1, n)

    def ring(f, d, dec, parts=((1.0, 1.0), (2.76, 0.6), (5.4, 0.35), (8.93, 0.2))):
        n = int(SR * d)
        return sum(sine(f * k, d)[:n] * env(n, 0.0005, dec / (0.6 + 0.4 * k)) * a for k, a in parts)

    def hump(n, at, w):
        return np.exp(-((np.linspace(0, 1, n) - at) / w) ** 2)

    def put(x, y, at):
        i = int(SR * at)
        m = min(len(x) - i, len(y))
        x[i:i + m] += y[:m]

    def lin(a, b, d):
        return np.linspace(a, b, int(SR * d))

    def tone(a, b, d, dec, att=0.001):
        n = int(SR * d)
        return sine(np.linspace(a, b, n), d)[:n] * env(n, att, dec)

    def curve(d, *pts):
        """A pitch through (when 0..1, Hz) points."""
        return np.interp(np.linspace(0, 1, int(SR * d)), [p[0] for p in pts], [p[1] for p in pts])

    def throat(f, d, low=1.0, rough=0.0):
        """A buzz through three mouths, torn at `rough` Hz."""
        n = int(SR * d)
        f = np.asarray(f)[:n] * (1 + 0.012 * sine(5.6, d)[:n])
        b = saw(f, d)[:n] + saw(f * 0.503, d)[:n] * 0.6
        x = band(b, 160, 520) * low + band(b, 520, 1200) * 0.8 + band(b, 2000, 3000) * 0.25 + band(nz(n), 500, 3000) * 0.18
        return x * (0.55 + 0.45 * square(rough, d, 0.5)[:n]) if rough else x

    def thud(d, f0, f1, dec, grit=900):
        n = int(SR * d)
        return lp_fast(nz(n), grit) * env(n, 0.0006, dec * 0.7) * 1.5 + tone(f0, f1, d, dec)[:n] * 1.2

    def knock(f, d=0.08):
        m = int(SR * d)
        return band(nz(m), f * 0.7, f * 2.4) * env(m, 0.0003, 0.010) + tone(f, f * 0.7, d, 0.016) * 0.8

    def motor(f, d, teeth=0.5):
        n = int(SR * d)
        f = np.asarray(f)[:n]
        return np.tanh(saw(f, d)[:n] * 0.8 + square(f * 2.01, d, 0.3)[:n] * 0.4 + band(nz(n), 1500, 6500) * teeth * (0.5 + 0.5 * square(f, d, 0.5)[:n]))

    def scatter(d, count, make, spread=0.8):
        x = np.zeros(int(SR * d))
        for i in range(count):
            put(x, make(i) * (0.4 + 0.6 * r.random()), min(r.random() ** 1.4 * spread, d - 0.05))
        return x

    def mix(*xs):
        """Sounds of different lengths, starting together."""
        out = np.zeros(max(len(x) for x in xs))
        for x in xs:
            out[:len(x)] += x
        return out

    # ---- Rask Malo
    n = int(SR * 0.55)
    write_wav("malo_snort", norm(band(nz(n), 250, 1900) * (hump(n, 0.2, 0.10) + hump(n, 0.62, 0.16)) + throat(curve(0.55, (0, 80), (1, 62)), 0.55) * hump(n, 0.62, 0.2) * 0.5, 0.65))
    n = int(SR * 0.6)
    write_wav("malo_grunt", norm(throat(curve(0.6, (0, 96), (0.3, 122), (1, 70)), 0.6) * env(n, 0.03, 0.3, r=0.15), 0.7))
    x = np.zeros(int(SR * 0.7))
    for at in (0.0, 0.34):
        put(x, thud(0.3, 120, 50, 0.05, 1400) + band(nz(int(SR * 0.3)), 900, 4000) * hump(int(SR * 0.3), 0.4, 0.25) * 0.5, at)
    write_wav("malo_hoof", norm(x, 0.75))
    n = int(SR * 0.75)
    write_wav("malo_rev", norm(lp_fast(motor(curve(0.75, (0, 40), (0.35, 210), (0.5, 150), (1, 260)), 0.75), 5200) * env(n, 0.02, 9.0, r=0.08), 0.55))
    n = int(SR * 0.42)
    write_wav("malo_rip", norm(lp_fast(motor(curve(0.42, (0, 250), (0.45, 420), (1, 180)), 0.42, 1.0), 6500) * hump(n, 0.4, 0.24), 0.65))
    write_wav("malo_slam", norm(np.tanh(thud(0.7, 130, 38, 0.13) + ring(210, 0.7, 0.12) * 0.3), 0.9))
    n = int(SR * 1.0)
    write_wav("malo_charge", norm(throat(curve(1.0, (0, 84), (0.4, 150), (1, 130)), 1.0, 1.0, 34) * env(n, 0.05, 0.9, r=0.2), 0.75))
    write_wav("malo_crash", norm(np.tanh(thud(0.95, 150, 34, 0.16, 1600) * 1.3 + scatter(0.95, 14, lambda i: ring(380 + 170 * (i % 6), 0.3, 0.08), 0.5) * 0.5), 0.92))
    n = int(SR * 1.0)
    x = scatter(1.0, 60, lambda i: highpass(nz(int(SR * 0.03)), 1500) * env(int(SR * 0.03), 0.0005, 0.007), 0.55) + band(nz(n), 700, 5000) * hump(n, 0.25, 0.2) * 0.5
    write_wav("malo_tear", norm(x, 0.7))
    n = int(SR * 1.5)
    write_wav("malo_roar", norm(np.tanh(throat(curve(1.5, (0, 78), (0.25, 142), (0.6, 128), (1, 60)), 1.5, 1.2, 27) * 1.5) * env(n, 0.07, 0.9, r=0.4), 0.85))
    n = int(SR * 0.5)
    write_wav("malo_throw", norm(thud(0.5, 260, 80, 0.06, 2600) + ring(1650, 0.5, 0.35)[:n] * 0.5 * (0.6 + 0.4 * sine(24.0, 0.5)[:n]), 0.7))
    n = int(SR * 0.4)
    write_wav("malo_catch", norm(ring(1240, 0.4, 0.09)[:n] + thud(0.4, 200, 90, 0.04, 2200) * 0.8, 0.65))
    x = np.zeros(int(SR * 0.9))
    for at, f in ((0.0, 640), (0.30, 900), (0.62, 520)):
        put(x, mix(ring(f, 0.28, 0.05), knock(f * 0.5)), at)
    write_wav("malo_load", norm(x, 0.55))
    n = int(SR * 1.1)
    write_wav("malo_pant", norm(band(nz(n), 350, 2100) * (hump(n, 0.15, 0.09) + 0.8 * hump(n, 0.45, 0.10) + 0.7 * hump(n, 0.8, 0.10)), 0.5))
    n = int(SR * 0.8)
    write_wav("malo_hurt", norm(throat(curve(0.8, (0, 130), (0.2, 180), (1, 74)), 0.8, 1.0, 30) * env(n, 0.01, 0.3, r=0.2), 0.75))
    write_wav("malo_step", norm(thud(0.28, 110, 48, 0.04, 1000) + ring(520, 0.28, 0.02) * 0.2, 0.55))

    # ---- Vesna Kroll
    def flap(d, f=300):
        n = int(SR * d)
        return band(nz(n), f, f * 5) * hump(n, 0.35, 0.2) + tone(90, 50, d, d * 0.3, 0.02)[:n] * 0.7

    n = int(SR * 0.22)
    write_wav("ves_swish", norm(band(nz(n), 2600, 9000) * hump(n, 0.4, 0.14) + ring(3100, 0.22, 0.12)[:n] * 0.16, 0.55))
    n = int(SR * 0.4)
    write_wav("ves_breath", norm(band(nz(n), 1100, 5200) * hump(n, 0.45, 0.22), 0.4))
    n = int(SR * 0.32)
    write_wav("ves_dash", norm(band(nz(n), 700, 6000) * hump(n, 0.25, 0.18) + tone(700, 1900, 0.32, 0.12)[:n] * 0.25, 0.6))
    x = np.zeros(int(SR * 0.4))
    for i in range(4):
        put(x, mix(tone(1500 + 260 * i, 1500 + 260 * i, 0.1, 0.03, 0.002), knock(2400, 0.05) * 0.4), 0.07 * i)
    write_wav("ves_sight", norm(x, 0.4))
    n = int(SR * 0.12)
    write_wav("ves_line", norm(tone(2300, 2900, 0.12, 0.04, 0.002)[:n], 0.3))
    n = int(SR * 0.45)
    write_wav("ves_shot", norm(np.tanh(highpass(nz(n), 1200) * env(n, 0.0003, 0.03) * 1.6 + tone(520, 70, 0.45, 0.06)[:n] * 1.2 + ring(1900, 0.45, 0.10)[:n] * 0.3), 0.8))
    n = int(SR * 0.5)
    write_wav("ves_bounce", norm(sine(curve(0.5, (0, 3400), (0.1, 2700), (1, 1500)), 0.5)[:n] * env(n, 0.0005, 0.12) + highpass(nz(n), 3000) * env(n, 0.0003, 0.012), 0.6))
    n = int(SR * 0.5)
    write_wav("ves_crouch", norm(band(nz(n), 400, 2400) * hump(n, 0.5, 0.25) * 0.6 + scatter(0.5, 7, lambda i: knock(1900 + 200 * i, 0.05), 0.35), 0.5))
    write_wav("ves_beat", norm(flap(0.55), 0.75))
    n = int(SR * 1.0)
    write_wav("ves_whistle", norm(sine(curve(1.0, (0, 2300), (1, 720)), 1.0)[:n] * np.linspace(0.15, 0.7, n) + band(nz(n), 1800, 7000) * np.linspace(0.05, 0.8, n) ** 2, 0.5))
    write_wav("ves_land", norm(np.tanh(thud(0.65, 170, 42, 0.11, 1500) + ring(1500, 0.65, 0.10) * 0.35), 0.88))
    n = int(SR * 0.5)
    write_wav("ves_pass", norm(np.tanh(band(nz(n), 300, 5200) * hump(n, 0.4, 0.2) * 1.4 + tone(320, 110, 0.5, 0.2, 0.05)[:n]), 0.85))
    x = np.zeros(int(SR * 0.75))
    for at, f in ((0.0, 1300), (0.26, 860), (0.5, 1750)):
        put(x, mix(ring(f, 0.22, 0.03), knock(f)), at)
    write_wav("ves_pack", norm(x, 0.55))
    write_wav("ves_stick", norm(thud(0.4, 260, 90, 0.05, 2000) + ring(1100, 0.4, 0.14) * 0.5, 0.7))
    write_wav("ves_boom", norm(np.tanh(thud(0.6, 200, 45, 0.10, 2600) * 1.4), 0.85))
    write_wav("ves_lamp", norm(mix(scatter(1.1, 28, lambda i: ring(1900 + 370 * (i * 5 % 9), 0.3, 0.07), 0.6), knock(700, 0.3) * 2.0), 0.75))
    n = int(SR * 1.15)
    f = curve(1.15, (0, 1900), (0.10, 2900), (0.35, 2500), (1, 1450))
    x = np.tanh((saw(f, 1.15)[:n] * 0.6 + sine(f * 2, 1.15)[:n] * 0.4 + band(nz(n), 2200, 7000) * 0.4) * 1.2) * (0.8 + 0.2 * square(46.0, 1.15, 0.5)[:n])
    write_wav("ves_cry", norm(band(x, 1000, 7000) * env(n, 0.015, 0.7, r=0.35), 0.55))
    n = int(SR * 0.5)
    write_wav("ves_hurt", norm(throat(curve(0.5, (0, 290), (0.2, 390), (1, 210)), 0.5, 0.7) * env(n, 0.008, 0.2, r=0.12), 0.6))
    write_wav("ves_step", norm(knock(1300, 0.12), 0.4))

    # ---- Thornmother
    def crackle(d, count, lo=600, hi=2400, spread=0.7):
        return scatter(d, count, lambda i: knock(lo + (hi - lo) * r.random(), 0.05), spread * d)

    n = int(SR * 0.6)
    write_wav("thorn_growl", norm(throat(curve(0.6, (0, 78), (0.5, 104), (1, 92)), 0.6, 1.0, 31) * env(n, 0.03, 0.5, r=0.12), 0.65))
    n = int(SR * 0.55)
    write_wav("thorn_hiss", norm(band(nz(n), 2400, 8000) * np.linspace(0.1, 1, n) ** 1.4 + throat(curve(0.55, (0, 120), (1, 170)), 0.55, 0.6, 44) * 0.3, 0.5))
    n = int(SR * 0.3)
    x = np.zeros(n)
    for i in range(4):
        m = int(SR * 0.16)
        put(x, band(nz(m), 1800, 7500) * hump(m, 0.4, 0.2), 0.022 * i)
    write_wav("thorn_rake", norm(x, 0.6))
    n = int(SR * 1.1)
    write_wav("thorn_crouch", norm(throat(curve(1.1, (0, 62), (1, 128)), 1.1, 1.0, 24)[:n] * np.linspace(0.15, 1, n) + crackle(1.1, 10) * 0.4, 0.6))
    n = int(SR * 0.5)
    write_wav("thorn_leap", norm(throat(curve(0.5, (0, 150), (0.3, 250), (1, 170)), 0.5, 0.9, 38) * env(n, 0.01, 0.2, r=0.1) + band(nz(n), 600, 3600) * hump(n, 0.4, 0.25), 0.75))
    write_wav("thorn_land", norm(np.tanh(thud(0.5, 140, 46, 0.09, 1300) + crackle(0.5, 14) * 0.6), 0.8))
    n = int(SR * 0.8)
    x = np.zeros(n)
    for i, at in enumerate((0.0, 0.2, 0.42)):
        put(x, tone(180 + 50 * i, 420 + 60 * i, 0.16, 0.05, 0.01) + band(nz(int(SR * 0.16)), 300, 1500) * hump(int(SR * 0.16), 0.5, 0.3) * 0.6, at)
    write_wav("thorn_gulp", norm(x, 0.55))
    n = int(SR * 0.4)
    write_wav("thorn_spit", norm(tone(620, 170, 0.4, 0.07)[:n] + band(nz(n), 900, 4200) * env(n, 0.002, 0.05), 0.65))
    n = int(SR * 0.9)
    write_wav("thorn_splash", norm(thud(0.9, 240, 90, 0.05, 2400) + band(nz(n), 3000, 9000) * env(n, 0.03, 0.35) * 0.5, 0.65))
    n = int(SR * 0.75)
    f = curve(0.75, (0, 1500), (0.32, 2650), (0.42, 1700), (0.55, 2100), (1, 3000))
    write_wav("thorn_whistle", norm(sine(f, 0.75)[:n] * env(n, 0.02, 1.5, r=0.06) * (1 - 0.95 * hump(n, 0.43, 0.03)) + band(nz(n), 2500, 6000) * 0.10, 0.5))
    x = np.zeros(int(SR * 0.7))
    for i, at in enumerate((0.0, 0.2, 0.38)):
        m = int(SR * 0.2)
        put(x, throat(curve(0.2, (0, 230 - 20 * i), (0.3, 330 - 20 * i), (1, 160)), 0.2, 1.0, 52) * env(m, 0.006, 0.07, r=0.03), at)
    write_wav("thorn_hound", norm(x, 0.65))
    write_wav("thorn_creak", norm(crackle(1.0, 26, 280, 1100, 0.9) + band(saw(curve(1.0, (0, 38), (1, 70)), 1.0), 200, 1200) * np.linspace(0.1, 0.5, int(SR * 1.0)), 0.65))
    write_wav("thorn_burst", norm(np.tanh(thud(0.6, 180, 50, 0.08, 2000) + crackle(0.6, 26, 500, 2800, 0.4)), 0.8))
    n = int(SR * 0.9)
    write_wav("thorn_rustle", norm(band(nz(n), 1500, 7000) * (0.3 + 0.7 * np.abs(sine(7.0, 0.9)[:n])) * hump(n, 0.5, 0.35) + crackle(0.9, 12) * 0.5, 0.5))
    n = int(SR * 1.7)
    f = curve(1.7, (0, 170), (0.22, 410), (0.62, 390), (1, 210))
    write_wav("thorn_howl", norm((throat(f, 1.7, 0.8) + sine(f, 1.7)[:n] * 0.5 + sine(f * 1.5, 1.7)[:n] * 0.2) * env(n, 0.12, 1.4, r=0.5), 0.65))
    n = int(SR * 0.5)
    write_wav("thorn_hurt", norm(throat(curve(0.5, (0, 420), (0.25, 610), (1, 260)), 0.5, 0.6) * env(n, 0.006, 0.18, r=0.12), 0.65))
    n = int(SR * 1.0)
    write_wav("thorn_pant", norm(band(nz(n), 700, 3600) * sum(hump(n, 0.1 + 0.2 * i, 0.05) for i in range(5)), 0.45))
    write_wav("thorn_step", norm(mix(crackle(0.2, 4, 500, 1500, 0.4), thud(0.15, 100, 60, 0.03) * 0.5), 0.4))

    # ---- the Brood Warden
    n = int(SR * 0.6)
    write_wav("ward_grunt", norm(throat(curve(0.6, (0, 58), (0.4, 82), (1, 50)), 0.6, 1.2, 41) * env(n, 0.03, 0.3, r=0.15) + scatter(0.6, 5, lambda i: knock(1500 + 200 * i, 0.05), 0.3) * 0.4, 0.7))
    x = np.zeros(int(SR * 0.4))
    for i, at in enumerate((0.0, 0.06, 0.10, 0.13, 0.15)):
        put(x, knock(1100 + 260 * i, 0.06), at)
    write_wav("ward_click", norm(x, 0.6))
    n = int(SR * 0.9)
    write_wav("ward_heave", norm(throat(curve(0.9, (0, 44), (1, 96)), 0.9, 1.2, 22)[:n] * np.linspace(0.2, 1, n) + scatter(0.9, 9, lambda i: knock(700, 0.06), 0.8) * 0.4, 0.7))
    n = int(SR * 0.42)
    write_wav("ward_swing", norm(band(nz(n), 260, 3000) * hump(n, 0.4, 0.2) + tone(170, 80, 0.42, 0.2, 0.05)[:n] * 0.4, 0.65))
    write_wav("ward_slam", norm(np.tanh(thud(0.85, 120, 32, 0.16, 1100) * 1.4 + scatter(0.85, 8, lambda i: knock(500 + 80 * i, 0.08), 0.4) * 0.6), 0.92))
    n = int(SR * 2.4)                                                        # a lullaby, if you were hatched
    x = np.zeros(n)
    for i, f in enumerate((131, 156, 147, 117)):
        m = int(SR * 0.9)
        y = (sine(f, 0.9)[:m] + sine(f * 1.5, 0.9)[:m] * 0.5 + sine(f * 2.01, 0.9)[:m] * 0.35 + sine(f * 3.02, 0.9)[:m] * 0.12) * (0.85 + 0.15 * sine(6.0, 0.9)[:m])
        put(x, y * hump(m, 0.42, 0.33), 0.5 * i)
    write_wav("ward_hum", norm(x, 0.6))
    n = int(SR * 0.8)
    write_wav("ward_beat", norm(np.tanh(thud(0.8, 110, 44, 0.16, 500) * 1.2 + (sine(131, 0.8)[:n] + sine(197, 0.8)[:n] * 0.5 + sine(263, 0.8)[:n] * 0.4) * env(n, 0.004, 0.24)), 0.85))
    write_wav("ward_rattle", norm(scatter(0.6, 24, lambda i: knock(800 + 70 * (i % 7), 0.05), 0.55) + throat(curve(0.6, (0, 60), (1, 110)), 0.6, 1.0, 36) * np.linspace(0.1, 0.8, int(SR * 0.6)), 0.65))
    x = np.zeros(int(SR * 0.55))
    put(x, thud(0.5, 210, 60, 0.08, 1700) * 1.2, 0.02)
    for i in range(5):
        put(x, knock(1500 - 160 * i, 0.07), 0.012 * i)
    write_wav("ward_bite", norm(np.tanh(x), 0.85))
    n = int(SR * 0.7)
    write_wav("ward_fill", norm(tone(90, 260, 0.7, 0.8, 0.1)[:n] * (0.6 + 0.4 * sine(11.0, 0.7)[:n]) + band(nz(n), 250, 1300) * np.linspace(0.1, 0.8, n) * (0.5 + 0.5 * sine(13.0, 0.7)[:n]), 0.55))
    n = int(SR * 0.45)
    write_wav("ward_spit", norm(tone(420, 90, 0.45, 0.09)[:n] * 1.2 + band(nz(n), 500, 2600) * env(n, 0.002, 0.06), 0.7))
    n = int(SR * 0.6)
    write_wav("ward_splat", norm(thud(0.6, 200, 70, 0.06, 1500) + band(nz(n), 700, 3500) * env(n, 0.01, 0.12) * 0.6, 0.7))
    n = int(SR * 0.7)
    x = thud(0.7, 230, 70, 0.07, 1900) + scatter(0.7, 12, lambda i: knock(1300 + 190 * (i % 5), 0.05), 0.5) * 0.7
    put(x, throat(curve(0.35, (0, 700), (0.3, 980), (1, 620)), 0.35, 0.4, 60) * env(int(SR * 0.35), 0.01, 0.12, r=0.05) * 0.5, 0.12)
    write_wav("ward_hatch", norm(np.tanh(x), 0.78))
    n = int(SR * 1.5)
    f = curve(1.5, (0, 240), (0.15, 620), (0.7, 560), (1, 230))
    x = np.tanh((saw(f, 1.5)[:n] + saw(f * 1.06, 1.5)[:n] * 0.8 + saw(f * 0.25, 1.5)[:n] * 0.8) * 1.1)
    x = band(x, 250, 4200) * (0.6 + 0.4 * square(29.0, 1.5, 0.6)[:n]) + band(nz(n), 1500, 6000) * 0.3
    write_wav("ward_scream", norm(x * env(n, 0.03, 1.0, r=0.45), 0.72))
    n = int(SR * 1.0)
    write_wav("ward_breath", norm(band(nz(n), 300, 2400) * np.linspace(0.1, 1, n) ** 1.5 * env(n, 0.05, 9.0, r=0.05) + throat(curve(1.0, (0, 50), (1, 78)), 1.0, 1.0, 19) * 0.3, 0.55))
    n = int(SR * 0.9)
    x = np.zeros(n)
    for i, at in enumerate((0.0, 0.22, 0.40, 0.62)):
        put(x, throat(curve(0.2, (0, 95), (0.5, 140), (1, 80)), 0.2, 1.0, 47) * env(int(SR * 0.2), 0.01, 0.08, r=0.04) + tone(300, 120, 0.2, 0.05)[:int(SR * 0.2)] * 0.6, at)
    write_wav("ward_gag", norm(x, 0.7))
    write_wav("ward_step", norm(mix(thud(0.32, 100, 40, 0.05, 800), knock(900, 0.08) * 0.4), 0.55))


def giant_sfx():
    """The giant beasts (planets/giants/): a voice far too big for a room, the
    ground giving way, stones, a breath drawn, a swallow, shell breaking. Own
    random stream."""
    r = np.random.default_rng(8412)

    def nz(n):
        return r.uniform(-1, 1, n)

    def hall(x, d=0.21, k=0.42, times=4):
        """Open country answers: the sound comes back later and duller."""
        m = int(SR * d)
        out = np.concatenate([x, np.zeros(m * times)])
        y = x
        for i in range(times):
            y = lp_fast(y, 1500 / (i + 1)) * k
            out[m * (i + 1):m * (i + 1) + len(y)] += y
        return out

    def voice(f0, f1, d, rough=1.0, lp=900.0, wob=5.0):
        """Several huge throats a little out of tune, broken up by a flutter."""
        n = int(SR * d)
        f = np.linspace(f0, f1, n) * (1 + 0.035 * sine(wob, d)[:n]) + lp_fast(nz(n), 14) * f0 * 0.5
        x = sum(saw(f * m, d)[:n] * a for m, a in [(1, 0.6), (1.013, 0.5), (0.5, 0.8), (1.498, 0.28), (2.51, 0.16)])
        x += band(nz(n), 160, 1300) * 0.9 * rough
        return lp_fast(x * (0.6 + 0.4 * np.clip(sine(23.0 + 9 * rough, d)[:n] * 1.6, -1, 1)), lp, 2)

    n = int(SR * 1.7)
    write_wav("giant_far", norm(hall(lp_fast(voice(52, 38, 1.7, 0.4, 420), 420) * env(n, 0.5, 1.3, r=0.5), 0.33, 0.5), 0.6))
    n = int(SR * 1.9)
    pitch = voice(92, 47, 1.9, 1.3, 1500) * env(n, 0.05, 1.2, r=0.5) + sine(np.linspace(61, 33, n), 1.9)[:n] * env(n, 0.04, 1.2, r=0.4) * 0.9
    write_wav("giant_roar", norm(hall(pitch, 0.19, 0.45), 0.95))
    n = int(SR * 0.95)
    write_wav("giant_growl", norm(voice(58, 49, 0.95, 0.9, 700, 8.0) * env(n, 0.12, 0.7, r=0.3), 0.7))
    n = int(SR * 1.1)
    f = np.concatenate([np.linspace(96, 172, n // 4), np.linspace(172, 60, n - n // 4)])
    x = (saw(f, 1.1)[:n] * 0.6 + saw(f * 1.42, 1.1)[:n] * 0.35 + band(nz(n), 300, 2200) * 0.7) * env(n, 0.02, 0.6, r=0.3)
    write_wav("giant_hurt", norm(hall(lp_fast(x, 1700), 0.17, 0.35, 3), 0.85))
    n = int(SR * 3.2)
    x = voice(84, 24, 3.2, 1.2, 1100, 3.0) * env(n, 0.05, 2.4, r=0.9) * (1 - 0.35 * np.clip(sine(2.2, 3.2)[:n], 0, 1))
    write_wav("giant_death", norm(hall(x, 0.26, 0.5), 0.9))
    n = int(SR * 1.5)
    x = lp_fast(nz(n), 95, 2) * 4.0 + band(nz(n), 160, 700) * (0.35 + 0.65 * np.clip(sine(9.0, 1.5)[:n], 0, 1)) * 0.55
    write_wav("giant_rumble", norm(x * np.linspace(0.25, 1.0, n) * env(n, 0.2, 2.5, r=0.2), 0.75))
    n = int(SR * 1.3)
    x = lp_fast(nz(n), 520) * env(n, 0.002, 0.26) * 1.4 + sine(np.linspace(74, 26, n), 1.3)[:n] * env(n, 0.002, 0.35) * 1.3
    x += band(nz(n), 1100, 5200) * env(n, 0.09, 0.7, r=0.4) * 0.5
    write_wav("giant_burst", norm(x, 0.95))
    n = int(SR * 2.4)
    x = band(nz(n), 500, 3800) * (0.7 + 0.3 * sine(1.7, 2.4)[:n]) + lp_fast(nz(n), 130, 2) * 1.6
    write_wav("giant_sand", norm(x * env(n, 0.5, 2.6, r=0.7), 0.55))
    n = int(SR * 0.42)
    x = highpass(nz(n), 1300) * env(n, 0.0005, 0.018) + sine(np.linspace(118, 44, n), 0.42)[:n] * env(n, 0.001, 0.13) * 1.4 + lp_fast(nz(n), 600) * env(n, 0.001, 0.09)
    k = int(SR * 0.05)
    x[k:] += (highpass(nz(n), 1900) * env(n, 0.0005, 0.012))[:n - k] * 0.7
    write_wav("giant_bite", norm(x, 0.9))
    n = int(SR * 0.6)
    x = lp_fast(nz(n), 950) * env(n, 0.006, 0.12) * 1.2 + saw(np.linspace(150, 52, n), 0.6)[:n] * env(n, 0.004, 0.16) * 0.7
    write_wav("giant_spit", norm(lp_fast(x, 1600), 0.85))
    n = int(SR * 0.6)
    x = lp_fast(nz(n), 780) * env(n, 0.001, 0.09) * 1.2 + sine(np.linspace(130, 48, n), 0.6)[:n] * env(n, 0.001, 0.12) + highpass(nz(n), 2300) * env(n, 0.004, 0.2) * 0.3
    write_wav("giant_stone", norm(x, 0.75))
    n = int(SR * 1.5)
    s = np.linspace(0, 1, n)
    x = band(nz(n), 240, 2100) * s ** 1.6 + voice(41, 66, 1.5, 0.3, 500) * 0.55 * s
    write_wav("giant_inhale", norm(x * env(n, 0.05, 4.0, r=0.1), 0.75))
    n = int(SR * 0.9)
    gl = np.clip(sine(np.linspace(11, 5, n), 0.9)[:n], 0, 1)
    x = lp_fast(nz(n), 480) * gl * 1.4 + sine(np.linspace(150, 44, n), 0.9)[:n] * gl
    write_wav("giant_gulp", norm(x * env(n, 0.01, 0.6, r=0.2), 0.8))
    n = int(SR * 1.5)
    x = sine(np.linspace(62, 22, n), 1.5)[:n] * env(n, 0.001, 0.45) * 1.6 + lp_fast(nz(n), 360) * env(n, 0.001, 0.22) * 1.2 + band(nz(n), 900, 3600) * env(n, 0.05, 0.6, r=0.4) * 0.35
    write_wav("giant_slam", norm(x, 0.98))
    n = int(SR * 0.9)
    x = np.zeros(n)
    for i in range(16):
        s0 = int(SR * r.uniform(0, 0.32) * (i / 16) ** 0.6); m = int(SR * 0.07)
        x[s0:s0 + m] += (highpass(nz(m), 900) * 0.7 + sine(np.linspace(r.uniform(500, 1300), 240, m), 0.07)[:m]) * env(m, 0.0005, 0.02) * r.uniform(0.4, 1)
    x += sine(np.linspace(96, 40, n), 0.9)[:n] * env(n, 0.001, 0.2) * 1.2
    write_wav("giant_crack", norm(x, 0.9))
    n = int(SR * 0.26)                                                     # two clacks of its jaws: the same before every blow
    x = np.zeros(n)
    for at, f in ((0.0, 620), (0.09, 940)):
        m = int(SR * 0.13); s0 = int(SR * at)
        x[s0:s0 + m] += (sine(np.linspace(f, f * 0.8, m), 0.13)[:m] + sine(np.linspace(f * 2.7, f * 2.3, m), 0.13)[:m] * 0.4 + highpass(nz(m), 1800) * 0.5) * env(m, 0.0005, 0.035)
    write_wav("giant_tell", norm(x, 0.75))
    n = int(SR * 1.9)                                                      # winded: the air goes out of it in heaves
    x = (band(nz(n), 180, 1300) * 0.9 + voice(74, 41, 1.9, 0.6, 620, 4.0) * 0.8) * (0.35 + 0.65 * np.clip(sine(1.6, 1.9)[:n], 0, 1)) * env(n, 0.08, 1.3, r=0.6)
    write_wav("giant_tired", norm(hall(x, 0.2, 0.3, 2), 0.8))
    n = int(SR * 0.85)                                                     # its neck comes round
    x = band(nz(n), 130, 1700) * np.interp(np.linspace(0, 1, n), [0, 0.4, 0.6, 1], [0, 0.8, 1, 0]) ** 2 + sine(np.linspace(58, 34, n), 0.85)[:n] * env(n, 0.2, 0.4, r=0.3) * 0.5
    write_wav("giant_lash", norm(x, 0.85))
    n = int(SR * 1.3)                                                      # a wave runs out through the sand
    x = band(nz(n), 350, 3000) * np.linspace(1, 0, n) ** 1.2 * (0.7 + 0.3 * sine(13.0, 1.3)[:n]) + lp_fast(nz(n), 120, 2) * 3.0 * env(n, 0.02, 0.7, r=0.3)
    write_wav("giant_wave", norm(x, 0.75))


def ray_sfx():
    """The Storm ray (planets/giants/storm_ray.gd). Everything it does is
    electric: a hum that climbs before a blow, a snap, and thunder that rolls
    off the hills after it. Its own voice is a long falling two-note call, far
    up and very big. Own random stream."""
    r = np.random.default_rng(8821)

    def nz(n):
        return r.uniform(-1, 1, n)

    def hills(x, d=0.23, k=0.42, times=5):
        """Thunder comes back off the ridges, lower every time."""
        m = int(SR * d)
        out = np.concatenate([x, np.zeros(m * times)])
        y = x
        for i in range(times):
            y = lp_fast(y, 1500 / (i + 1)) * k
            out[m * (i + 1):m * (i + 1) + len(y)] += y * (1.5 if i < 2 else 1.0)
        return out

    def put(x, at, y, k=1.0):
        a = int(SR * at)
        e = min(len(x), a + len(y))
        x[a:e] += y[:e - a] * k

    def bend(n, *pts):
        return np.interp(np.linspace(0, 1, n), [p[0] for p in pts], [p[1] for p in pts])

    def voice(f, d, air=0.2, lp=2200.0):
        n = int(SR * d)
        f = np.asarray(f) * (1 + 0.012 * sine(4.4, d)[:n])
        ph = 2 * np.pi * np.cumsum(f) / SR
        x = sum(np.sin(ph * m + i) * a for i, (m, a) in enumerate([(1, 1.0), (1.503, 0.42), (2, 0.5), (3.01, 0.26), (0.5, 0.6), (4.98, 0.1)]))
        return lp_fast(np.tanh(x * 0.8) + band(nz(n), 300, 1800) * air, lp, 2)

    def crackle(d, rate, k=1.0):
        n = int(SR * d)
        x = np.zeros(n)
        for _ in range(int(rate * d)):
            m = int(SR * r.uniform(0.003, 0.012))
            put(x, r.uniform(0, d), highpass(nz(m), 2200) * env(m, 0.0003, 0.003), r.uniform(0.2, 1.0) * k)
        return x

    def buzz(f, d, gate=50.0):
        n = int(SR * d)
        f = np.broadcast_to(np.asarray(f, float), (n,))
        ph = 2 * np.pi * np.cumsum(f) / SR
        x = np.sign(np.sin(ph)) * 0.5 + np.sin(ph * 2.01) * 0.4 + np.sin(ph * 5.02) * 0.2
        return lp_fast(x, 4200) * (0.75 + 0.25 * sine(gate, d)[:n])

    def strike(d=1.6, k=1.0):
        n = int(SR * d)
        x = highpass(nz(n), 1100) * env(n, 0.0003, 0.030) * 1.8 * k
        x += band(nz(n), 180, 2600) * env(n, 0.001, 0.11) * 1.2 + sine(np.linspace(110, 28, n), d)[:n] * env(n, 0.001, 0.24) * 1.5
        put(x, 0.0, crackle(0.4, 90), 0.9)
        return x

    n = int(SR * 3.4)                                                      # far up, two long notes
    x = voice(bend(n, (0, 150), (0.10, 196), (0.42, 188), (0.50, 131), (1, 98)), 3.4) * env(n, 0.35, 3.0, r=1.2)
    write_wav("ray_call", norm(hills(x, 0.29, 0.5, 5), 0.8))
    n = int(SR * 0.9)                                                      # a sail's worth of wing coming down
    x = lp_fast(nz(n), 420) * np.sin(np.pi * np.linspace(0, 1, n)) ** 2.4 * 1.8 + band(nz(n), 500, 1500) * np.sin(np.pi * np.linspace(0, 1, n)) ** 5 * 0.35
    write_wav("ray_wing", norm(x, 0.75))
    n = int(SR * 1.15)                                                     # the hum climbs
    x = buzz(bend(n, (0, 62), (1, 236)), 1.15) * np.linspace(0.15, 1, n) ** 1.6 * 0.6 + sine(bend(n, (0, 420), (1, 1900)), 1.15)[:n] * np.linspace(0, 1, n) ** 3 * 0.25
    x += crackle(1.15, 60) * np.linspace(0.1, 1, n)
    write_wav("ray_charge", norm(x * env(n, 0.03, 9.0, r=0.03), 0.75))
    write_wav("ray_strike", norm(hills(strike(), 0.21, 0.40, 5), 0.97))
    n = int(SR * 1.0)                                                      # it draws the wings up: a long breath in
    x = band(nz(n), 240, 1500) * np.linspace(0, 1, n) ** 1.8 * 0.8 + voice(bend(n, (0, 70), (1, 128)), 1.0, 0.1, 900) * np.linspace(0, 1, n) * 0.5
    write_wav("ray_breath", norm(x * env(n, 0.05, 9.0, r=0.05), 0.75))
    n = int(SR * 0.26)                                                     # now: two bright notes, the same before every blow
    x = np.zeros(n)
    for at, f in ((0.0, 1318), (0.075, 1976)):
        m = int(SR * 0.17)
        put(x, at, (sine(f, 0.17)[:m] + sine(f * 2.76, 0.17)[:m] * 0.35) * env(m, 0.001, 0.05))
    write_wav("ray_tell", norm(x + crackle(0.26, 60)[:n] * 0.3, 0.7))
    n = int(SR * 1.7)                                                      # the wings meet: thunder with no lightning
    x = sine(np.linspace(88, 22, n), 1.7)[:n] * env(n, 0.002, 0.42) * 2.2 + lp_fast(nz(n), 700) * env(n, 0.002, 0.24) * 2.0 + band(nz(n), 600, 3000) * env(n, 0.001, 0.05)
    write_wav("ray_clap", norm(hills(np.tanh(x), 0.26, 0.46, 5), 0.98))
    n = int(SR * 0.8)                                                      # the tail
    x = band(nz(n), 420, 3600) * np.interp(np.linspace(0, 1, n), [0, 0.45, 0.62, 1], [0, 0.6, 1, 0]) ** 2
    put(x, 0.44, highpass(nz(int(SR * 0.06)), 1500) * env(int(SR * 0.06), 0.0003, 0.011), 2.2)
    put(x, 0.44, crackle(0.3, 80), 0.6)
    write_wav("ray_lash", norm(x, 0.85))
    n = int(SR * 1.9)                                                      # it goes over with its lightning down
    k = np.interp(np.linspace(0, 1, n), [0, 0.3, 0.5, 1], [0.1, 1, 0.8, 0])
    x = (lp_fast(nz(n), 900) * 1.4 + buzz(bend(n, (0, 150), (0.35, 128), (1, 74)), 1.9) * 0.5 + crackle(1.9, 110) * 0.9) * k
    write_wav("ray_pass", norm(x, 0.9))
    n = int(SR * 2.2)                                                      # close to: the call, torn
    x = voice(bend(n, (0, 170), (0.12, 330), (0.5, 270), (1, 120)), 2.2, 0.5, 3600)
    x = np.tanh(x * 1.6) * (0.7 + 0.3 * np.sign(sine(31.0, 2.2)[:n])) * env(n, 0.04, 1.7, r=0.5)
    write_wav("ray_scream", norm(hills(x, 0.19, 0.34, 4), 0.95))
    n = int(SR * 0.6)                                                      # a ball of it let go
    x = buzz(bend(n, (0, 330), (0.3, 190), (1, 150)), 0.6, 31.0) * env(n, 0.01, 0.22) + crackle(0.6, 50) * 0.5
    write_wav("ray_orb", norm(x, 0.65))
    n = int(SR * 2.5)                                                      # everything it has, gathering
    x = buzz(bend(n, (0, 46), (0.8, 210), (1, 330)), 2.5) * np.linspace(0.1, 1, n) ** 2 * 0.6 + voice(bend(n, (0, 60), (1, 150)), 2.5, 0.1, 1200) * np.linspace(0.2, 1, n) * 0.5
    x += crackle(2.5, 100) * np.linspace(0.05, 1, n) ** 2 * 1.3 + sine(bend(n, (0, 300), (1, 2600)), 2.5)[:n] * np.linspace(0, 1, n) ** 4 * 0.25
    write_wav("ray_nova", norm(x * env(n, 0.05, 20.0, r=0.02), 0.85))
    n = int(SR * 1.8)                                                      # spent: the hum sags
    x = buzz(bend(n, (0, 150), (1, 41)), 1.8, 9.0) * 0.4 * env(n, 0.02, 1.0) + voice(bend(n, (0, 118), (0.3, 96), (1, 62)), 1.8, 0.5, 900) * env(n, 0.1, 1.0)
    write_wav("ray_tired", norm(x, 0.75))
    n = int(SR * 2.6)                                                      # it drinks
    x = buzz(np.full(n, 98.0), 2.6, 7.0) * 0.4 + crackle(2.6, 120) + voice(bend(n, (0, 82), (0.5, 90), (1, 76)), 2.6, 0.2, 700) * 0.7 * (0.6 + 0.4 * sine(3.1, 2.6)[:n])
    write_wav("ray_feed", norm(x * env(n, 0.15, 6.0, r=0.4), 0.7))
    n = int(SR * 1.2)
    x = voice(bend(n, (0, 420), (0.15, 300), (0.55, 230), (1, 100)), 1.2, 0.5, 3800) * env(n, 0.006, 0.6, r=0.3)
    write_wav("ray_hurt", norm(np.tanh(x * 1.5), 0.92))
    n = int(SR * 0.9)                                                      # a vein goes: a string snapping, and its light with it
    x = sum(sine(np.linspace(f, f * 0.42, n), 0.9)[:n] * a for f, a in ((880, 0.7), (1330, 0.4), (2210, 0.25))) * env(n, 0.0005, 0.16)
    put(x, 0.0, strike(0.5, 0.7), 0.6)
    put(x, 0.05, crackle(0.8, 70), 0.7)
    write_wav("ray_cut", norm(x, 0.9))
    n = int(SR * 2.0)                                                      # it comes down on the mountain
    x = sine(np.linspace(62, 19, n), 2.0)[:n] * env(n, 0.002, 0.50) * 2.4 + band(nz(n), 70, 700) * env(n, 0.002, 0.30) * 1.8
    for _ in range(26):                                                    # and the stones after it
        m = int(SR * 0.09)
        put(x, r.uniform(0.1, 1.6), band(nz(m), 300, r.uniform(900, 2600)) * env(m, 0.0006, 0.02), r.uniform(0.2, 0.8))
    write_wav("ray_crash", norm(hills(np.tanh(x), 0.24, 0.3, 3), 0.98))


def crab_sfx():
    """The Volcano crab (planets/giants/volcano_crab.gd): stone on stone, thick
    lava that blubs, steam, and a hollow body with a fire in it. Its voice is
    a vent opening. Own random stream."""
    r = np.random.default_rng(6151)

    def nz(n):
        return r.uniform(-1, 1, n)

    def put(x, at, y, k=1.0):
        a = int(SR * at)
        e = min(len(x), a + len(y))
        x[a:e] += y[:e - a] * k

    def bend(n, *pts):
        return np.interp(np.linspace(0, 1, n), [p[0] for p in pts], [p[1] for p in pts])

    def basin(x, d=0.13, k=0.3, times=4):
        """Rock walls a little way off."""
        m = int(SR * d)
        out = np.concatenate([x, np.zeros(m * times)])
        y = x
        for i in range(times):
            y = lp_fast(y, 1800 / (i + 1)) * k * 1.6
            out[m * (i + 1):m * (i + 1) + len(y)] += y
        return out

    def thump(d, f0, f1, t):
        n = int(SR * d)
        return sine(np.linspace(f0, f1, n), d)[:n] * env(n, 0.0015, t) * 1.7 + lp_fast(nz(n), 380) * env(n, 0.002, t * 0.6) * 1.9

    def stone(f=240.0, d=0.2):
        """A thick plate of shell, struck."""
        n = int(SR * d)
        x = sum(np.sin(2 * np.pi * f * m * np.arange(n) / SR) * a * env(n, 0.0005, t) for m, a, t in ((1, 1.0, 0.040), (1.73, 0.7, 0.026), (3.1, 0.45, 0.014), (5.2, 0.3, 0.007)))
        return x + band(nz(n), 900, 4200) * env(n, 0.0003, 0.008) * 0.9

    def blub(f=120.0, d=0.22):
        """A bubble in something thick: it swells, and the note goes up as it breaks."""
        n = int(SR * d)
        x = sine(np.linspace(f * 0.7, f * 1.9, n) , d)[:n] * env(n, d * 0.35, d * 0.25)
        put(x, d * 0.6, band(nz(int(SR * 0.05)), 500, 2400) * env(int(SR * 0.05), 0.001, 0.012), 0.35)
        return x

    def boil(d, rate, k=1.0):
        x = np.zeros(int(SR * d))
        for _ in range(int(rate * d)):
            put(x, r.uniform(0, d * 0.9), blub(r.uniform(60, 190), r.uniform(0.10, 0.28)), r.uniform(0.3, 1.0) * k)
        return x

    def rubble(d, rate, k=1.0):
        x = np.zeros(int(SR * d))
        for _ in range(int(rate * d)):
            m = int(SR * r.uniform(0.02, 0.07))
            put(x, d * r.uniform(0, 1) ** 1.7, band(nz(m), 260, r.uniform(900, 3600)) * env(m, 0.0004, 0.014), r.uniform(0.2, 1.0) * k)
        return x

    def steam(d, lo=1800):
        n = int(SR * d)
        return highpass(nz(n), lo) * np.interp(np.arange(n), np.linspace(0, n, 30), r.uniform(0.5, 1, 30))

    def voice(f, d, air=0.6, lp=1700.0):
        n = int(SR * d)
        f = np.asarray(f) * (1 + 0.03 * np.interp(np.arange(n), np.linspace(0, n, 30), r.uniform(-1, 1, 30)))
        a = 2 * np.pi * np.cumsum(f) / SR
        x = np.tanh(2.6 * np.sin(a) * (1 + 0.5 * np.sin(a * 0.25))) + np.tanh(2.0 * np.sin(a * 1.51)) * 0.45 + np.sin(a * 0.5) * 0.8
        return lp_fast(x * 0.5 + band(nz(n), 160, 1100) * air, lp, 2)

    n = int(SR * 0.7)                                                      # your boots in it
    write_wav("vc_burn", norm(steam(0.7) * env(n, 0.004, 0.22) + boil(0.7, 8) * 0.5, 0.8))
    n = int(SR * 3.0)                                                      # the hill, turning in its sleep
    x = voice(bend(n, (0, 30), (0.4, 44), (1, 26)), 3.0, 0.8, 520) * env(n, 0.5, 2.4, r=1.0) + rubble(3.0, 16) * 0.4 + boil(3.0, 5) * 0.4
    write_wav("vc_groan", norm(x, 0.85))
    x = thump(0.34, 96, 46, 0.07)                                          # a foot like a pile
    put(x, 0.0, stone(300, 0.12), 0.35)
    put(x, 0.03, rubble(0.25, 40), 0.35)
    write_wav("vc_step", norm(x, 0.8))
    n = int(SR * 0.95)                                                     # a claw goes up: shell grinding in its socket
    x = band(nz(n), 180, 900) * (0.6 + 0.4 * np.sign(np.sin(2 * np.pi * np.cumsum(np.linspace(14, 34, n)) / SR))) * np.linspace(0.3, 1, n) + lp_fast(nz(n), 300) * np.linspace(0, 1, n) * 1.4
    write_wav("vc_raise", norm(x * env(n, 0.05, 9.0, r=0.08), 0.65))
    x = np.zeros(int(SR * 0.27))                                           # now: two clacks, the same before every blow
    put(x, 0.0, stone(620, 0.12))
    put(x, 0.085, stone(930, 0.16), 1.1)
    write_wav("vc_tell", norm(x, 0.75))
    x = np.concatenate([thump(1.0, 130, 27, 0.18), np.zeros(int(SR * 0.3))])           # the claw comes down
    put(x, 0.0, stone(150, 0.4), 1.0)
    put(x, 0.02, rubble(0.8, 50), 0.7)
    write_wav("vc_smash", norm(basin(np.tanh(x * 1.1), 0.11), 0.97))
    n = int(SR * 0.95)                                                     # it goes round over the ground
    k = np.interp(np.linspace(0, 1, n), [0, 0.35, 0.65, 1], [0, 1, 0.8, 0])
    write_wav("vc_sweep", norm((lp_fast(nz(n), 620) * 2.0 + band(nz(n), 600, 2200) * 0.5 + rubble(0.95, 60) * 0.6) * k, 0.9))
    x = np.zeros(int(SR * 0.5))                                            # the long one, out and shut
    m = int(SR * 0.16)
    put(x, 0.0, band(nz(m), 500, 2600) * np.linspace(0, 1, m) ** 2, 1.1)
    put(x, 0.13, stone(410, 0.3), 1.6)
    put(x, 0.13, thump(0.3, 150, 70, 0.05), 0.8)
    write_wav("vc_snip", norm(np.tanh(x * 1.2), 0.92))
    x = np.zeros(int(SR * 1.3))                                            # eight feet, all at once
    for i in range(17):
        put(x, 0.066 * i + r.uniform(-0.01, 0.01), thump(0.2, 105, 60, 0.04), r.uniform(0.6, 1.0))
        put(x, 0.066 * i + 0.01, stone(r.uniform(250, 360), 0.08), 0.35)
    write_wav("vc_scuttle", norm(x + rubble(1.3, 40) * 0.4, 0.9))
    n = int(SR * 2.0)                                                      # pressure coming up
    x = lp_fast(nz(n), 120) * 3.0 * np.linspace(0.25, 1, n) + sine(np.linspace(28, 52, n), 2.0)[:n] * np.linspace(0.2, 1, n) + boil(2.0, 16) * np.linspace(0.2, 0.9, n) + steam(2.0, 2600) * np.linspace(0, 0.5, n) ** 2
    write_wav("vc_rumble", norm(x * env(n, 0.12, 30.0, r=0.05), 0.9))
    n = int(SR * 2.3)                                                      # and out
    x = sine(np.linspace(78, 17, n), 2.3)[:n] * env(n, 0.002, 0.55) * 2.6 + band(nz(n), 60, 900) * env(n, 0.002, 0.40) * 2.0 + steam(2.3, 1500) * env(n, 0.02, 0.5) * 0.35
    put(x, 0.12, rubble(2.0, 26), 0.6)
    write_wav("vc_boom", norm(basin(np.tanh(x), 0.21, 0.34), 0.98))
    n = int(SR * 0.6)                                                      # a lump of it, coughed up
    x = thump(0.6, 150, 62, 0.10) + band(nz(n), 200, 1500) * env(n, 0.004, 0.09) + steam(0.6) * env(n, 0.03, 0.15) * 0.25
    write_wav("vc_bomb", norm(x, 0.85))
    x = thump(0.9, 110, 44, 0.10)                                          # and landing: a slap, and it spits
    put(x, 0.0, band(nz(int(SR * 0.2)), 300, 1900) * env(int(SR * 0.2), 0.001, 0.05), 1.2)
    put(x, 0.08, boil(0.8, 14), 0.6)
    put(x, 0.05, steam(0.8) * env(int(SR * 0.8), 0.02, 0.2), 0.35)
    write_wav("vc_splash", norm(x, 0.88))
    n = int(SR * 1.5)                                                      # under it goes
    x = lp_fast(nz(n), 420) * env(n, 0.06, 0.5) * 2.0 + boil(1.5, 24) * np.linspace(0.5, 1, n) + thump(1.5, 70, 30, 0.3) * 0.7
    write_wav("vc_dive", norm(x * env(n, 0.01, 9.0, r=0.4), 0.9))
    n = int(SR * 2.4)                                                      # up, with the lake running off it
    x = np.concatenate([thump(1.6, 84, 24, 0.36), np.zeros(int(SR * 0.8))])[:n]
    put(x, 0.0, lp_fast(nz(int(SR * 1.4)), 900) * env(int(SR * 1.4), 0.03, 0.34), 1.8)
    put(x, 0.2, boil(2.0, 18), 0.7)
    put(x, 0.1, rubble(2.0, 22), 0.5)
    put(x, 0.15, steam(2.0) * env(int(SR * 2.0), 0.1, 0.6), 0.3)
    write_wav("vc_wake", norm(np.tanh(x), 0.96))
    n = int(SR * 2.4)                                                      # a wall of it coming
    x = (lp_fast(nz(n), 260) * 2.6 + boil(2.4, 26) * 0.7 + band(nz(n), 300, 1300) * 0.4) * np.interp(np.linspace(0, 1, n), [0, 0.08, 0.55, 1], [0.3, 1, 0.8, 0])
    write_wav("vc_surge", norm(x, 0.93))
    n = int(SR * 1.7)                                                      # a stream of it under pressure
    x = (band(nz(n), 240, 2100) * 1.3 + lp_fast(nz(n), 200) * 1.6 + steam(1.7) * 0.3) * (0.75 + 0.25 * sine(23.0, 1.7)[:n]) + boil(1.7, 14) * 0.4
    write_wav("vc_spray", norm(x * env(n, 0.03, 9.0, r=0.25), 0.9))
    x = thump(0.6, 170, 60, 0.07)                                          # shut
    put(x, 0.0, stone(230, 0.35), 1.7)
    put(x, 0.014, stone(330, 0.3), 1.2)
    write_wav("vc_grab", norm(np.tanh(x * 1.2), 0.94))
    x = np.zeros(int(SR * 0.42))                                           # mouth plates and pincers, tapping
    for i, at in enumerate((0.0, 0.06, 0.12, 0.22)):
        put(x, at, stone(700 + 110 * (i % 2), 0.1), 1.0 - 0.15 * i)
    write_wav("vc_click", norm(x, 0.68))
    x = np.zeros(int(SR * 2.2))                                            # all of it, on the ground
    put(x, 0.0, thump(2.0, 62, 17, 0.55), 1.7)
    put(x, 0.0, stone(96, 0.6), 1.0)
    put(x, 0.03, rubble(1.8, 60), 0.9)
    write_wav("vc_crash", norm(basin(np.tanh(x), 0.17), 0.98))
    n = int(SR * 1.2)
    x = voice(bend(n, (0, 230), (0.12, 170), (0.5, 120), (1, 52)), 1.2, 0.9, 2900) * env(n, 0.006, 0.5, r=0.3) + steam(1.2) * env(n, 0.05, 0.3) * 0.3
    write_wav("vc_hurt", norm(np.tanh(x * 1.8), 0.92))
    n = int(SR * 2.0)                                                      # letting off steam
    x = steam(2.0, 1300) * env(n, 0.06, 0.7) * 0.7 + voice(bend(n, (0, 74), (0.3, 58), (1, 30)), 2.0, 1.2, 760) * env(n, 0.08, 1.1)
    write_wav("vc_tired", norm(x, 0.78))
    x = np.zeros(int(SR * 1.0))                                            # shell going
    put(x, 0.0, stone(190, 0.5), 1.4)
    put(x, 0.0, thump(0.5, 150, 55, 0.07), 0.9)
    put(x, 0.02, rubble(0.8, 90), 1.2)
    write_wav("vc_crack", norm(np.tanh(x * 1.3), 0.94))
    n = int(SR * 2.9)                                                      # the voice
    x = voice(bend(n, (0, 44), (0.14, 104), (0.45, 88), (1, 34)), 2.9, 1.0, 2100) * env(n, 0.08, 2.4, r=0.9) * (0.7 + 0.3 * sine(17.0, 2.9)[:n]) + steam(2.9) * env(n, 0.2, 0.9) * 0.3
    write_wav("vc_roar", norm(basin(np.tanh(x * 1.7), 0.19, 0.36), 0.97))


def stilt_sfx():
    """The Stiltwalker (planets/giants/stiltwalker.gd). It is made of wood, and
    sounds it: long creaks, hollow knocks, trunks that split. Its voice is low
    air through a hollow tree, two reeds that don't agree. Own random stream."""
    r = np.random.default_rng(9317)

    def nz(n):
        return r.uniform(-1, 1, n)

    def put(x, at, y, k=1.0):
        a = int(SR * at)
        e = min(len(x), a + len(y))
        x[a:e] += y[:e - a] * k

    def bend(n, *pts):
        return np.interp(np.linspace(0, 1, n), [p[0] for p in pts], [p[1] for p in pts])

    def wood(x, d=0.09, k=0.32, times=4):
        """The trees give it back, soft and at once."""
        m = int(SR * d)
        out = np.concatenate([x, np.zeros(m * times)])
        y = x
        for i in range(times):
            y = lp_fast(y, 2200 / (i + 1)) * k * 1.5
            out[m * (i + 1):m * (i + 1) + len(y)] += y
        return out

    def knock(f=190.0, d=0.22, k=1.0):
        """A hollow log, hit."""
        n = int(SR * d)
        x = sum(np.sin(2 * np.pi * f * m * np.arange(n) / SR) * a * env(n, 0.0006, t) for m, a, t in ((1, 1.0, 0.055), (2.41, 0.5, 0.030), (4.3, 0.28, 0.015)))
        return (x + band(nz(n), 700, 3400) * env(n, 0.0004, 0.006) * 0.8) * k

    def creak(d, f0, f1, slip=0.4):
        """Wood under load: it holds and slips, faster as the load climbs."""
        n = int(SR * d)
        f = np.linspace(f0, f1, n) * (1 + slip * 0.25 * np.interp(np.arange(n), np.linspace(0, n, 14), r.uniform(-1, 1, 14)))
        ph = np.cumsum(f) / SR
        tick = np.diff(np.floor(ph), prepend=0.0) * r.uniform(0.4, 1.0, n)
        x = np.zeros(n)
        for q, a, t in ((310, 1.0, 0.012), (735, 0.7, 0.007), (1490, 0.4, 0.004), (2600, 0.2, 0.002)):
            m = int(SR * 0.05)
            ring = np.sin(2 * np.pi * q * np.arange(m) / SR) * np.exp(-np.arange(m) / (SR * t))
            x += np.convolve(tick, ring)[:n] * a
        return x

    def split(d, rate, k=1.0):
        n = int(SR * d)
        x = np.zeros(n)
        for _ in range(int(rate * d)):
            m = int(SR * r.uniform(0.006, 0.03))
            put(x, d * r.uniform(0, 1) ** 1.6, band(nz(m), 500, r.uniform(1800, 5200)) * env(m, 0.0003, 0.006), r.uniform(0.2, 1.0) * k)
        return x

    def leaves(d):
        n = int(SR * d)
        k = np.interp(np.arange(n), np.linspace(0, n, 40), r.uniform(0.1, 1, 40))
        return highpass(nz(n), 2600) * k

    def voice(f, d, air=0.5, lp=1500.0):
        n = int(SR * d)
        f = np.asarray(f) * (1 + 0.02 * np.interp(np.arange(n), np.linspace(0, n, 24), r.uniform(-1, 1, 24)))
        a = 2 * np.pi * np.cumsum(f) / SR
        x = np.tanh(2.2 * np.sin(a)) + np.tanh(2.2 * np.sin(a * 1.045 + 1)) * 0.8 + np.sin(a * 0.5) * 0.7
        return lp_fast(x * 0.5 + band(nz(n), 220, 1300) * air, lp, 2)

    def thump(d, f0, f1, t):
        n = int(SR * d)
        return sine(np.linspace(f0, f1, n), d)[:n] * env(n, 0.0015, t) * 1.6 + lp_fast(nz(n), 420) * env(n, 0.002, t * 0.6) * 1.8

    write_wav("sw_creak", norm(creak(1.5, 15, 46) * env(int(SR * 1.5), 0.15, 2.0, r=0.4), 0.7))
    n = int(SR * 0.42)                                                     # a foot
    x = thump(0.42, 82, 38, 0.09)
    put(x, 0.0, knock(128, 0.2), 0.45)
    write_wav("sw_step", norm(x, 0.8))
    n = int(SR * 1.0)                                                      # a leg goes up
    x = creak(1.0, 22, 90) * np.linspace(0.3, 1, n) + lp_fast(nz(n), 520) * np.linspace(0, 1, n) ** 2 * 1.1
    write_wav("sw_raise", norm(x * env(n, 0.04, 9.0, r=0.06), 0.7))
    n = int(SR * 0.27)                                                     # now: two knocks, the same before every blow
    x = np.zeros(n)
    put(x, 0.0, knock(520, 0.13))
    put(x, 0.085, knock(780, 0.17), 1.1)
    write_wav("sw_tell", norm(x, 0.75))
    x = np.concatenate([thump(0.9, 150, 34, 0.13), np.zeros(int(SR * 0.3))])           # and in it goes
    put(x, 0.0, knock(98, 0.4), 0.9)
    put(x, 0.02, split(0.25, 60), 0.8)
    put(x, 0.05, band(nz(int(SR * 0.8)), 260, 1500) * env(int(SR * 0.8), 0.01, 0.16), 0.5)
    write_wav("sw_spear", norm(np.tanh(x), 0.96))
    n = int(SR * 1.0)                                                      # a trunk's worth of leg along the ground
    k = np.interp(np.linspace(0, 1, n), [0, 0.35, 0.6, 1], [0, 1, 0.8, 0])
    x = (lp_fast(nz(n), 700) * 1.8 + band(nz(n), 700, 2600) * 0.5 + leaves(1.0) * 0.5) * k
    write_wav("sw_sweep", norm(x, 0.9))
    x = thump(1.7, 74, 20, 0.40) * 1.6                                     # all of it at once
    put(x, 0.02, split(0.7, 46), 0.6)
    put(x, 0.05, leaves(1.4) * env(int(SR * 1.4), 0.03, 0.5), 0.25)
    write_wav("sw_drop", norm(wood(np.tanh(x)), 0.98))
    n = int(SR * 0.5)                                                      # its jaws, tapping
    x = np.zeros(n)
    for i, at in enumerate((0.0, 0.07, 0.13, 0.26)):
        put(x, at, knock(640 + 70 * (i % 2), 0.12), 1.0 - 0.14 * i)
    write_wav("sw_click", norm(x, 0.7))
    x = thump(0.6, 160, 60, 0.07)                                          # and shutting
    put(x, 0.0, knock(300, 0.3), 1.6)
    put(x, 0.012, knock(410, 0.3), 1.2)
    write_wav("sw_grab", norm(np.tanh(x * 1.2), 0.94))
    n = int(SR * 2.9)                                                      # the voice
    x = voice(bend(n, (0, 52), (0.16, 96), (0.5, 84), (1, 40)), 2.9, 0.9, 1900) * env(n, 0.10, 2.4, r=0.9) * (0.75 + 0.25 * sine(11.0, 2.9)[:n])
    put(x, 0.1, creak(2.2, 60, 18), 0.35)
    write_wav("sw_roar", norm(wood(np.tanh(x * 1.7), 0.17, 0.36, 4), 0.96))
    n = int(SR * 3.6)                                                      # a tree that stands up
    x = creak(3.6, 9, 62) * np.linspace(0.4, 1, n) + leaves(3.6) * np.interp(np.linspace(0, 1, n), [0, 0.3, 0.7, 1], [0.1, 0.9, 0.7, 0]) * 0.6
    x += voice(bend(n, (0, 34), (1, 58)), 3.6, 0.4, 700) * np.linspace(0, 1, n) ** 1.5 * 0.7
    for i in range(6):
        put(x, 0.5 + 0.42 * i + r.uniform(-0.05, 0.05), thump(0.5, 90, 40, 0.10), 0.8)
    write_wav("sw_wake", norm(x * env(n, 0.05, 20.0, r=0.4), 0.92))
    n = int(SR * 1.3)
    x = voice(bend(n, (0, 190), (0.14, 150), (0.5, 116), (1, 58)), 1.3, 0.8, 2600) * env(n, 0.008, 0.6, r=0.3)
    write_wav("sw_hurt", norm(np.tanh(x * 1.8), 0.92))
    n = int(SR * 2.0)                                                      # worn out: air going out of it
    x = voice(bend(n, (0, 88), (0.3, 70), (1, 36)), 2.0, 1.3, 900) * env(n, 0.08, 1.1) + creak(2.0, 34, 9) * 0.3
    write_wav("sw_tired", norm(x, 0.75))
    x = np.zeros(int(SR * 0.9))                                            # a great tree split
    put(x, 0.0, thump(0.5, 130, 50, 0.08))
    put(x, 0.0, split(0.7, 90), 1.4)
    put(x, 0.0, knock(150, 0.4), 1.0)
    write_wav("sw_crack", norm(np.tanh(x * 1.2), 0.94))
    n = int(SR * 1.1)                                                      # one going over
    x = creak(1.1, 70, 26) * env(n, 0.01, 0.6) + split(1.1, 40) * 0.8 + (leaves(1.1) * 0.5 + lp_fast(nz(n), 600) * 1.2) * np.linspace(0, 1, n) ** 2
    write_wav("sw_fell", norm(x, 0.88))
    n = int(SR * 1.7)                                                      # roots, a long way, under you
    x = lp_fast(nz(n), 190) * 2.6 * np.linspace(0.3, 1, n) + creak(1.7, 24, 120) * 0.5 + split(1.7, 34) * 0.5 * np.linspace(0.1, 1, n)
    write_wav("sw_roots", norm(x * env(n, 0.1, 20.0, r=0.1), 0.85))
    x = np.zeros(int(SR * 1.5))                                            # a leg gone: it cracks, and then it lets go
    put(x, 0.0, split(0.16, 120), 1.5)
    put(x, 0.10, thump(0.7, 170, 40, 0.10), 1.3)
    put(x, 0.10, split(0.9, 70), 1.2)
    put(x, 0.10, knock(112, 0.5), 1.3)
    write_wav("sw_snap", norm(wood(np.tanh(x * 1.2)), 0.97))
    x = np.zeros(int(SR * 2.4))                                            # down, all of it
    put(x, 0.0, thump(2.0, 66, 18, 0.52), 1.6)
    put(x, 0.02, split(1.5, 60), 0.9)
    for i in range(9):
        put(x, r.uniform(0.15, 1.6), knock(r.uniform(110, 330), 0.3), r.uniform(0.2, 0.7))
    put(x, 0.1, leaves(2.0) * env(int(SR * 2.0), 0.05, 0.8), 0.3)
    write_wav("sw_crash", norm(wood(np.tanh(x)), 0.98))


def krak_sfx():
    """The Ice kraken (planets/giants/kraken.gd). Lake ice sings when it splits:
    a crack is a chirp that falls from high to low, over and over, far off and
    near. Its own voice is a whale's, with a rattle in it. Own random stream."""
    r = np.random.default_rng(6613)

    def nz(n):
        return r.uniform(-1, 1, n)

    def lake(x, d=0.17, k=0.45, times=5):
        """The far shore answers."""
        m = int(SR * d)
        out = np.concatenate([x, np.zeros(m * times)])
        y = x
        for i in range(times):
            y = lp_fast(y, 2600 / (i + 1)) * k
            out[m * (i + 1):m * (i + 1) + len(y)] += y
        return out

    def chirp(hi, lo, d, fall=0.10):
        n = int(SR * d)
        tt = np.arange(n) / SR
        return np.sin(2 * np.pi * np.cumsum(lo + (hi - lo) * np.exp(-tt / (d * fall))) / SR) * env(n, 0.0008, d * 0.30)

    def put(x, at, y, k=1.0):
        a = int(SR * at)
        e = min(len(x), a + len(y))
        x[a:e] += y[:e - a] * k

    def bend(n, *pts):
        tt = np.linspace(0, 1, n)
        return np.interp(tt, [p[0] for p in pts], [p[1] for p in pts])

    def voice(f, d, rattle=0.5, lp=1500.0):
        n = int(SR * d)
        f = np.asarray(f) * (1 + 0.02 * sine(5.2, d)[:n])
        ph = 2 * np.pi * np.cumsum(f) / SR
        x = sum(np.sin(ph * m + i * 0.7) * a for i, (m, a) in enumerate([(1, 1.0), (2, 0.6), (3, 0.28), (4.02, 0.2), (0.5, 0.5), (6.1, 0.1)]))
        gate = np.clip(np.sin(2 * np.pi * np.cumsum(np.full(n, 23.0)) / SR), 0, 1) ** 2
        x = x * (1 - 0.45 * rattle * gate) + band(nz(n), 260, 2600) * gate * rattle
        return lp_fast(np.tanh(x * 0.9), lp, 2)

    x = np.zeros(int(SR * 1.3))                                            # the ice splits
    for i, (at, hi, lo) in enumerate([(0.0, 5200, 240), (0.09, 3600, 180), (0.21, 6000, 300), (0.42, 2800, 140), (0.60, 4400, 210)]):
        put(x, at, chirp(hi, lo, 0.42), [1.0, 0.7, 0.5, 0.5, 0.3][i])
    put(x, 0.0, highpass(nz(int(SR * 0.05)), 1800) * env(int(SR * 0.05), 0.0005, 0.012), 1.2)
    write_wav("krak_crack", norm(lake(x), 0.85))
    n = int(SR * 3.0)                                                      # the whole sheet groans
    x = voice(bend(n, (0, 58), (0.3, 71), (0.6, 49), (1, 38)), 3.0, 0.2, 420) * env(n, 0.5, 2.6, r=1.0)
    for at in (0.3, 0.9, 1.05, 1.9):
        put(x, at, chirp(r.uniform(1400, 2600), 110, 0.7), 0.28)
    write_wav("krak_groan", norm(lake(x, 0.31, 0.5), 0.85))
    n = int(SR * 1.7)                                                      # up through it
    x = sine(np.linspace(96, 30, n), 1.7)[:n] * env(n, 0.001, 0.26) * 1.7 + highpass(nz(n), 900) * env(n, 0.0005, 0.05) * 1.5 + lp_fast(nz(n), 1500) * env(n, 0.004, 0.28) * 0.9
    for _ in range(24):                                                    # pieces coming down, each with its own ring
        f = r.uniform(900, 4200)
        m = int(SR * 0.10)
        put(x, r.uniform(0.15, 1.3), (sine(f, 0.10)[:m] * 0.7 + highpass(nz(m), 2200) * 0.6) * env(m, 0.0005, 0.018), r.uniform(0.15, 0.6))
    write_wav("krak_burst", norm(lake(x, 0.19, 0.28, 3), 0.97))
    n = int(SR * 1.4)                                                      # an arm comes down flat
    x = sine(np.linspace(74, 24, n), 1.4)[:n] * env(n, 0.001, 0.30) * 2.0 + band(nz(n), 90, 900) * env(n, 0.001, 0.13) * 1.6 + highpass(nz(n), 1500) * env(n, 0.0005, 0.03)
    put(x, 0.03, chirp(4600, 200, 0.5), 0.55)
    put(x, 0.12, chirp(3000, 150, 0.6), 0.4)
    write_wav("krak_slam", norm(lake(x, 0.21, 0.3, 3), 0.98))
    n = int(SR * 1.1)                                                      # water
    x = band(nz(n), 300, 3800) * env(n, 0.012, 0.26) * (0.7 + 0.3 * sine(17.0, 1.1)[:n]) + lp_fast(nz(n), 260) * env(n, 0.002, 0.14) * 2.2
    for _ in range(18):
        f = r.uniform(420, 1500)
        m = int(SR * r.uniform(0.03, 0.07))
        put(x, r.uniform(0.18, 0.95), sine(np.linspace(f, f * 1.7, m), m / SR)[:m] * env(m, 0.002, 0.018), r.uniform(0.15, 0.4))
    write_wav("krak_splash", norm(x, 0.8))
    x = np.zeros(int(SR * 0.6))                                            # out of it again, dripping
    for i in range(11):
        f = r.uniform(700, 2300)
        m = int(SR * 0.05)
        put(x, i * 0.045 + r.uniform(0, 0.03), sine(np.linspace(f, f * 1.8, m), 0.05)[:m] * env(m, 0.002, 0.012), r.uniform(0.3, 0.9))
    write_wav("krak_drip", norm(x + band(nz(len(x)), 600, 3000) * env(len(x), 0.02, 0.16) * 0.4, 0.55))
    n = int(SR * 0.9)                                                      # an arm drawn up, wet and heavy
    x = band(nz(n), 140, 1100) * (0.5 + 0.5 * np.clip(sine(13.0, 0.9)[:n], 0, 1)) * env(n, 0.2, 0.7, r=0.3) + voice(bend(n, (0, 52), (1, 96)), 0.9, 0.4, 700) * env(n, 0.15, 0.7, r=0.25) * 0.7
    write_wav("krak_rise", norm(x, 0.75))
    n = int(SR * 0.7)
    sw = bend(n, (0, 0.05), (0.45, 1.0), (1, 0.05)) ** 2
    write_wav("krak_whoosh", norm(band(nz(n), 160, 1300) * sw + lp_fast(nz(n), 120) * sw * 2.4, 0.85))
    n = int(SR * 1.5)                                                      # its song: it has seen where you're going
    x = voice(bend(n, (0, 210), (0.25, 460), (0.5, 390), (0.8, 690), (1, 620)), 1.5, 0.15, 2600) * env(n, 0.08, 1.2, r=0.4) + voice(bend(n, (0, 105), (0.5, 98), (1, 156)), 1.5, 0.3, 900) * env(n, 0.1, 1.2, r=0.4) * 0.7
    write_wav("krak_sing", norm(lake(x, 0.27, 0.5), 0.8))
    n = int(SR * 2.3)
    x = voice(bend(n, (0, 88), (0.1, 176), (0.45, 142), (1, 52)), 2.3, 1.2, 2300) * env(n, 0.05, 1.8, r=0.6)
    x += voice(bend(n, (0, 61), (0.12, 118), (0.5, 99), (1, 39)), 2.3, 0.8, 1100) * env(n, 0.04, 1.8, r=0.6)
    x += voice(bend(n, (0, 400), (0.15, 940), (0.5, 710), (1, 260)), 2.3, 0.7, 3600) * env(n, 0.09, 1.3, r=0.6) * 0.35
    write_wav("krak_roar", norm(lake(np.tanh(x * 1.3), 0.23, 0.42), 0.96))
    n = int(SR * 1.2)
    x = voice(bend(n, (0, 240), (0.1, 720), (0.4, 520), (1, 170)), 1.2, 0.9, 3000) * env(n, 0.01, 0.8, r=0.3) + voice(bend(n, (0, 80), (0.1, 150), (1, 58)), 1.2, 0.8, 1200) * env(n, 0.01, 0.8, r=0.3) * 0.8
    write_wav("krak_hurt", norm(lake(x, 0.2, 0.35, 3), 0.9))
    n = int(SR * 0.7)                                                      # an arm parts
    x = band(nz(n), 200, 2400) * env(n, 0.001, 0.10) * 1.4 + lp_fast(nz(n), 240) * env(n, 0.002, 0.16) * 2.4
    for i in range(7):
        put(x, 0.02 + i * 0.028, highpass(nz(int(SR * 0.03)), 1000) * env(int(SR * 0.03), 0.0005, 0.007), 0.9)
    write_wav("krak_cut", norm(x, 0.9))
    n = int(SR * 0.6)
    x = band(nz(n), 260, 2200) * env(n, 0.004, 0.13) * 1.3 + sine(np.linspace(190, 60, n), 0.6)[:n] * env(n, 0.003, 0.10)
    write_wav("krak_spit", norm(x, 0.8))
    n = int(SR * 4.2)
    x = voice(bend(n, (0, 140), (0.07, 310), (0.3, 190), (0.6, 92), (1, 30)), 4.2, 0.9, 2200) * env(n, 0.03, 3.4, r=1.4) + voice(bend(n, (0, 70), (0.1, 120), (0.6, 47), (1, 21)), 4.2, 0.6, 800) * env(n, 0.05, 3.6, r=1.4)
    write_wav("krak_death", norm(lake(x, 0.33, 0.5), 0.93))


def hill_sfx():
    """The Hillback (planets/giants/hillback.gd): a longer, woodier voice than
    the worm's, hoofbeats you feel, turf tearing, a tree going over. Own random
    stream."""
    r = np.random.default_rng(5521)

    def nz(n):
        return r.uniform(-1, 1, n)

    def hall(x, d=0.24, k=0.4, times=4):
        m = int(SR * d)
        out = np.concatenate([x, np.zeros(m * times)])
        y = x
        for i in range(times):
            y = lp_fast(y, 1400 / (i + 1)) * k
            out[m * (i + 1):m * (i + 1) + len(y)] += y
        return out

    def horn(f, d, breath=0.5, lp=1100.0):
        """A great hollow horn: odd harmonics, breath in it, a slow growl."""
        n = int(SR * d)
        f = np.asarray(f) * (1 + 0.012 * sine(4.6, d)[:n]) + lp_fast(nz(n), 9) * 2.0
        ph = 2 * np.pi * np.cumsum(f) / SR
        x = sum(np.sin(ph * m + i) * a for i, (m, a) in enumerate([(1, 1.0), (2, 0.42), (3, 0.5), (5, 0.24), (7, 0.12), (0.5, 0.55)]))
        x *= 0.72 + 0.28 * np.sin(ph * 0.25)
        x += band(nz(n), 180, 1500) * breath
        return lp_fast(np.tanh(x * 0.9), lp, 2)

    def bend(n, *pts):
        t = np.linspace(0, 1, n)
        return np.interp(t, [p[0] for p in pts], [p[1] for p in pts])

    n = int(SR * 2.0)                                                     # the bait: a rival's call out of a brass horn
    write_wav("hill_horn", norm(hall(horn(bend(n, (0, 104), (0.16, 138), (0.55, 142), (0.7, 171), (1, 150)), 2.0, 0.25, 1900) * env(n, 0.08, 1.8, r=0.4), 0.3, 0.42), 0.75))
    n = int(SR * 2.2)                                                     # its answer
    write_wav("hill_call", norm(hall(horn(bend(n, (0, 46), (0.2, 66), (0.6, 70), (0.78, 88), (1, 52)), 2.2, 0.6, 900) * env(n, 0.18, 2.0, r=0.5), 0.31, 0.5), 0.85))
    n = int(SR * 1.9)
    x = horn(bend(n, (0, 74), (0.1, 118), (0.5, 104), (1, 48)), 1.9, 1.5, 1900) * env(n, 0.04, 1.4, r=0.5)
    x += horn(bend(n, (0, 53), (0.1, 79), (0.5, 73), (1, 36)), 1.9, 0.6, 700) * env(n, 0.03, 1.4, r=0.5) * 0.9
    write_wav("hill_roar", norm(hall(np.tanh(x * 1.5), 0.2, 0.42), 0.95))
    n = int(SR * 0.7)                                                     # a snort, and a forefoot raking
    x = band(nz(n), 240, 2600) * (env(n, 0.01, 0.12) + np.roll(env(n, 0.02, 0.18), int(SR * 0.24))) * 1.3 + horn(bend(n, (0, 62), (1, 44)), 0.7, 0.2, 500) * env(n, 0.03, 0.4) * 0.6
    write_wav("hill_snort", norm(x, 0.75))
    n = int(SR * 0.45)
    x = sine(np.linspace(78, 30, n), 0.45)[:n] * env(n, 0.001, 0.13) * 1.7 + lp_fast(nz(n), 420) * env(n, 0.001, 0.07) * 1.2 + band(nz(n), 700, 2600) * env(n, 0.02, 0.12) * 0.25
    write_wav("hill_step", norm(x, 0.85))
    n = int(SR * 2.6)                                                     # turf and roots giving way over its back
    x = lp_fast(nz(n), 110, 2) * 4.5 + band(nz(n), 200, 900) * (0.4 + 0.6 * np.clip(sine(6.0, 2.6)[:n], 0, 1)) * 0.7
    for _ in range(26):
        s0 = int(SR * r.uniform(0.1, 2.3)); m = int(SR * r.uniform(0.02, 0.07))
        x[s0:s0 + m] += highpass(nz(m), 900) * env(m, 0.0005, 0.02) * r.uniform(0.4, 1.1)
    write_wav("hill_rise", norm(x * env(n, 0.25, 2.6, r=0.5), 0.85))
    n = int(SR * 1.5)                                                     # skull into rock
    x = sine(np.linspace(84, 26, n), 1.5)[:n] * env(n, 0.001, 0.34) * 1.7 + highpass(nz(n), 1100) * env(n, 0.0005, 0.03) * 1.3 + lp_fast(nz(n), 700) * env(n, 0.001, 0.16) * 1.3
    x += sine(311, 1.5)[:n] * env(n, 0.001, 0.09) * 0.5 + sine(467, 1.5)[:n] * env(n, 0.001, 0.05) * 0.4
    for _ in range(18):                                                   # and bits of it coming down
        s0 = int(SR * r.uniform(0.18, 1.2)); m = int(SR * 0.05)
        x[s0:s0 + m] += lp_fast(nz(m), r.uniform(700, 2400)) * env(m, 0.0005, 0.015) * r.uniform(0.3, 0.9)
    write_wav("hill_crash", norm(x, 0.98))
    n = int(SR * 1.2)
    write_wav("hill_hurt", norm(hall(horn(bend(n, (0, 92), (0.12, 168), (0.45, 140), (1, 62)), 1.2, 1.1, 1700) * env(n, 0.015, 0.8, r=0.35), 0.18, 0.35, 3), 0.88))
    n = int(SR * 1.8)
    write_wav("hill_groan", norm(horn(bend(n, (0, 44), (0.3, 54), (1, 33)), 1.8, 0.9, 620) * env(n, 0.25, 1.6, r=0.6), 0.7))
    n = int(SR * 3.6)
    x = horn(bend(n, (0, 88), (0.08, 132), (0.4, 78), (0.7, 48), (1, 24)), 3.6, 1.0, 1300) * env(n, 0.04, 2.9, r=1.2) * (1 - 0.3 * np.clip(sine(2.0, 3.6)[:n], 0, 1))
    write_wav("hill_death", norm(hall(x, 0.29, 0.5), 0.92))
    n = int(SR * 1.3)                                                     # a tree: fibres, then the crown
    x = np.zeros(n)
    for i in range(20):
        s0 = int(SR * 0.45 * (i / 20) ** 0.7 + SR * r.uniform(0, 0.03)); m = int(SR * 0.05)
        x[s0:s0 + m] += (highpass(nz(m), 700) + sine(np.linspace(r.uniform(300, 900), 180, m), 0.05)[:m]) * env(m, 0.0005, 0.014) * r.uniform(0.4, 1)
    k = int(SR * 0.62)
    y = band(nz(n - k), 500, 4200) * env(n - k, 0.02, 0.3) * 0.8 + sine(np.linspace(90, 38, n - k), 1.3)[:n - k] * env(n - k, 0.002, 0.16) * 1.3
    x[k:] += y
    write_wav("hill_tree", norm(x, 0.85))


def ability_sfx():
    """Ship special abilities (abilities.gd, v0.192): the wind-ups, each
    ability's release, the ready chime, the deny buzz and the multi-kill
    sting. Own random stream so the other sounds stay byte-identical."""
    r = np.random.default_rng(9191)

    def nz(n):
        return r.uniform(-1, 1, n)

    # wind-up: a rising electric swell
    n = int(SR * 0.4)
    fr = np.linspace(200, 900, n)
    ch = (saw(fr, 0.4) * 0.3 + sine(fr * 2, 0.4) * 0.4) * np.linspace(0.1, 1.0, n) ** 2
    ch += highpass(nz(n), 3000) * np.linspace(0.0, 0.3, n)
    write_wav("ab_charge", norm(lp_fast(ch, 4000), 0.5))
    # lance wind-up: a longer, higher whine that climbs
    n = int(SR * 1.1)
    fr = np.linspace(300, 2600, n)
    lc = sine(fr, 1.1) * 0.5 + sine(fr * 1.5, 1.1) * 0.25 + highpass(nz(n), 4000) * 0.1
    write_wav("ab_lance_charge", norm(lc * np.linspace(0.05, 1.0, n) ** 1.5, 0.5))
    # arc wave: a thunder crack with crackling tail
    n = int(SR * 1.0)
    ck = highpass(nz(n), 1500) * env(n, 0.0005, 0.05) * 1.2
    cr = np.zeros(n)
    for k in range(30):
        s0 = int(SR * r.uniform(0.0, 0.8)); m = int(SR * 0.012)
        cr[s0:s0 + m] += highpass(nz(m), 2500) * r.uniform(0.2, 0.7) * np.exp(-s0 / SR * 3)
    bm = sine(np.linspace(90, 35, n), 1.0) * env(n, 0.001, 0.35) * 1.1 + lp_fast(nz(n), 400) * env(n, 0.002, 0.3)
    write_wav("ab_arc", norm(ck + cr + bm, 0.95))
    # EMP: a deep warping thoom with a falling electric warble
    n = int(SR * 1.2)
    th = sine(np.linspace(140, 30, n), 1.2) * env(n, 0.002, 0.5) * 1.2
    wb = square(np.linspace(900, 120, n) + 80 * np.sin(np.arange(n) / SR * 2 * np.pi * 18), 1.2, 0.5) * env(n, 0.002, 0.25) * 0.25
    write_wav("ab_emp", norm(lp_fast(th + wb + lp_fast(nz(n), 600) * env(n, 0.002, 0.3) * 0.7, 3500), 0.95))
    # swarm rockets: a ripple of launches with a hiss
    n = int(SR * 0.6)
    rk = np.zeros(n)
    for k in range(8):
        s0 = int(SR * k * 0.035); m = int(SR * 0.25)
        seg = (lp_fast(nz(m), 2000) * 0.6 + sine(np.linspace(220, 90, m), 0.25) * 0.5) * env(m, 0.001, 0.07)
        rk[s0:s0 + m] += seg[: max(0, min(m, n - s0))]
    rk += highpass(nz(n), 3500) * env(n, 0.01, 0.25) * 0.25
    write_wav("ab_rockets", norm(rk, 0.85))
    # lance shot: a huge electric discharge and a deep punch
    n = int(SR * 1.3)
    ls = highpass(nz(n), 1200) * env(n, 0.0003, 0.08) * 1.3 + sine(np.linspace(3000, 200, n), 1.3) * env(n, 0.0005, 0.12) * 0.7
    ls += sine(np.linspace(80, 28, n), 1.3) * env(n, 0.001, 0.45) * 1.3 + lp_fast(nz(n), 500) * env(n, 0.002, 0.4) * 0.6
    write_wav("ab_lance", norm(ls, 0.98))
    # shield overcharge: a bright rising shimmer and a hum
    n = int(SR * 0.9)
    sh = (sine(np.linspace(600, 1200, n), 0.9) + 0.6 * sine(np.linspace(900, 1800, n), 0.9) + 0.3 * sine(np.linspace(1500, 3000, n), 0.9)) * env(n, 0.02, 0.4)
    sh += sine(110, 0.9) * env(n, 0.05, 0.6) * 0.5
    write_wav("ab_shield", norm(sh, 0.7))
    # vector dash: a sharp whoosh
    n = int(SR * 0.35)
    wh = lp_fast(nz(n), 1800) * np.sin(np.linspace(0, np.pi, n)) ** 2 + sine(np.linspace(400, 1400, n), 0.35) * env(n, 0.002, 0.1) * 0.3
    write_wav("ab_dash", norm(wh, 0.7))
    # ready: a two-note chime
    n = int(SR * 0.4)
    rd = np.zeros(n)
    for k, f in enumerate((880, 1320)):
        s0 = int(SR * k * 0.08); m = n - s0
        rd[s0:] += (sine(f, m / SR) + 0.4 * sine(f * 2, m / SR))[:m] * env(m, 0.002, 0.15) * 0.5
    write_wav("ab_ready", norm(rd, 0.45))
    # deny: a short low buzz
    n = int(SR * 0.18)
    write_wav("ab_deny", norm(square(180, 0.18, 0.4) * env(n, 0.002, 0.08) * 0.5 + square(140, 0.18, 0.5) * env(n, 0.002, 0.08) * 0.3, 0.4))
    # multi-kill: a punchy rising brass-like sting
    n = int(SR * 0.7)
    mk = np.zeros(n)
    for k, f in enumerate((392, 523, 784)):
        s0 = int(SR * k * 0.07); m = n - s0
        mk[s0:] += (saw(f, m / SR) * 0.4 + sine(f, m / SR) * 0.6)[:m] * env(m, 0.003, 0.25)
    mk += sine(np.linspace(100, 45, n), 0.7) * env(n, 0.001, 0.2) * 0.8
    write_wav("ab_multi", norm(lp_fast(mk, 5000), 0.8))


def ult_sfx():
    """War charge and ultimates (ultimates.gd): the long wind-up, the Spinal
    Lance and the full-charge call. Own random stream, as the others."""
    r = np.random.default_rng(9494)

    def nz(n):
        return r.uniform(-1, 1, n)

    # wind-up: the reactor climbing under everything, a whine on top
    d = 2.2; n = int(SR * d)
    up = np.linspace(0.0, 1.0, n)
    x = saw(np.linspace(38, 120, n), d) * 0.45 + sine(np.linspace(220, 1900, n) * (1 + 0.01 * np.sin(np.arange(n) / SR * 2 * np.pi * 9)), d) * 0.35 * up
    x += lp_fast(nz(n), 700) * 0.5 * up + highpass(nz(n), 4000) * 0.12 * up ** 2
    x *= 0.08 + 0.92 * up ** 1.7
    k = int(SR * 0.03)
    x[-k:] *= np.linspace(1, 0, k)
    write_wav("ult_charge", norm(lp_fast(x, 5000), 0.8))
    # the lance: a crack, a floor-shaking boom and a second of burning beam
    d = 2.8; n = int(SR * d)
    x = highpass(nz(n), 1000) * env(n, 0.0003, 0.09) * 1.2 + sine(np.linspace(3600, 140, n), d) * env(n, 0.0005, 0.16) * 0.6
    x += sine(np.linspace(64, 17, n), d) * env(n, 0.002, 1.0) * 1.6 + lp_fast(nz(n), 600) * env(n, 0.002, 0.8) * 0.9
    x += (saw(84, d) * 0.3 + lp_fast(nz(n), 2600) * 0.45) * env(n, 0.01, 0.55) * 0.8
    write_wav("ult_lance", norm(x, 0.99))
    # full charge: a rising three-note horn over a hit
    d = 1.3; n = int(SR * d)
    x = sine(np.linspace(110, 48, n), d) * env(n, 0.001, 0.25) * 0.9
    for i, f in enumerate((294, 440, 587)):
        s0 = int(SR * i * 0.11); m = n - s0
        x[s0:] += (saw(f, m / SR) * 0.35 + sine(f, m / SR) * 0.5 + sine(f * 2, m / SR) * 0.15)[:m] * env(m, 0.01, 0.4) * 0.6
    write_wav("ult_ready", norm(lp_fast(x, 4200), 0.75))


def entrance_sfx():
    """Big entrances (entrances.gd): the radio breaking in. The calls that
    follow are music (score_epic.py). Own random stream, as the others."""
    r = np.random.default_rng(9595)

    def nz(n):
        return r.uniform(-1, 1, n)

    # the radio: a squelch, then static in bursts that settles
    d = 0.75; n = int(SR * d)
    gate = np.repeat(r.choice([0.15, 0.5, 1.0], 30), n // 30 + 1)[:n]
    x = highpass(lp_fast(nz(n), 3400), 700) * gate * np.linspace(1, 0.1, n)
    x[: int(SR * 0.05)] += square(1150, 0.05, 0.5)[: int(SR * 0.05)] * 0.3
    write_wav("radio_crackle", norm(x, 0.5))


def attack_sfx():
    """Ship abilities stage 2, the attack pack (abilities.gd): torpedo,
    gravity well, thermal lance, ion net, shield ram, hunter drones, nova,
    broadside, overdrive, mines, seismic pulse and the combo sting. Own
    random stream so every other sound stays byte-identical."""
    r = np.random.default_rng(9292)

    def nz(n):
        return r.uniform(-1, 1, n)

    def tone(fr, d):
        return sine(fr, d)

    # plasma torpedo launch: a deep thump and a rising plasma hum
    d = 0.9; n = int(SR * d)
    x = tone(np.linspace(70, 40, n), d) * env(n, 0.001, 0.25) * 1.1 + tone(np.linspace(180, 420, n), d) * env(n, 0.05, 0.5) * 0.4
    x += lp_fast(nz(n), 900) * env(n, 0.001, 0.15) * 0.6
    write_wav("ab_torpedo", norm(x, 0.85))
    # torpedo impact: a big plasma bloom
    d = 1.4; n = int(SR * d)
    x = tone(np.linspace(90, 25, n), d) * env(n, 0.001, 0.5) * 1.3 + lp_fast(nz(n), 1400) * env(n, 0.001, 0.4)
    x += highpass(nz(n), 2500) * env(n, 0.0005, 0.06) * 0.8
    write_wav("ab_torp_hit", norm(x, 0.98))
    # gravity well: a warping, sucking drone that bends downward
    d = 1.2; n = int(SR * d)
    fr = 220 * np.exp(-np.linspace(0, 2.2, n)) + 30 + 20 * np.sin(np.arange(n) / SR * 2 * np.pi * 6)
    x = (tone(fr, d) * 0.8 + saw(fr * 0.5, d) * 0.2) * env(n, 0.05, 0.6, 0.3, 0.3)
    write_wav("ab_gravity", norm(lp_fast(x, 2000), 0.8))
    # implosion: a reversed swell then a crushing boom
    d = 1.5; n = int(SR * d)
    sw = lp_fast(nz(n), 1800) * np.linspace(0, 1, n) ** 3
    k = int(SR * 0.35)
    sw[-k:] *= np.linspace(1, 0, k)
    bm = np.zeros(n)
    m = int(SR * 1.0); s0 = n - m
    bm[s0:] = tone(np.linspace(80, 22, m), 1.0) * env(m, 0.001, 0.4) * 1.4 + lp_fast(nz(m), 700) * env(m, 0.001, 0.35)
    write_wav("ab_implode", norm(sw * 0.5 + bm, 0.98))
    # thermal lance: a 3 s roaring burn
    d = 3.0; n = int(SR * d)
    x = lp_fast(nz(n), 1100) * 0.9 + saw(95 + 8 * np.sin(np.arange(n) / SR * 2 * np.pi * 11), d) * 0.25 + highpass(nz(n), 5000) * 0.08
    x *= env(n, 0.06, 10.0, 1.0, 0.25)
    write_wav("ab_thermal", norm(x, 0.7))
    # ion net: an electric zap and a crackle
    d = 0.5; n = int(SR * d)
    x = square(np.linspace(1800, 300, n), d, 0.3) * env(n, 0.001, 0.08) * 0.4 + highpass(nz(n), 3000) * env(n, 0.001, 0.15) * 0.6
    write_wav("ab_ion", norm(x, 0.7))
    # shield ram: a whooshing charge
    d = 0.6; n = int(SR * d)
    x = lp_fast(nz(n), 2200) * np.sin(np.linspace(0, np.pi, n)) ** 2 + tone(np.linspace(300, 900, n), d) * env(n, 0.01, 0.3) * 0.35
    write_wav("ab_ram", norm(x, 0.75))
    # ram impact: a heavy metallic crunch
    d = 0.7; n = int(SR * d)
    x = tone(np.linspace(120, 45, n), d) * env(n, 0.001, 0.18) * 1.1 + lp_fast(nz(n), 2500) * env(n, 0.001, 0.12)
    x += tone(1250, d) * env(n, 0.001, 0.2) * 0.2 + tone(1790, d) * env(n, 0.001, 0.15) * 0.15
    write_wav("ab_ram_hit", norm(x, 0.95))
    # hunter drones: three quick launch chirps
    d = 0.6; n = int(SR * d)
    x = np.zeros(n)
    for k in range(3):
        s0 = int(SR * k * 0.08); m = int(SR * 0.25)
        x[s0:s0 + m] += (tone(np.linspace(600, 1400, m), 0.25) * 0.4 + lp_fast(nz(m), 3000) * 0.4) * env(m, 0.002, 0.07)
    write_wav("ab_drones", norm(x, 0.7))
    # nova burst: a huge, long detonation
    d = 2.6; n = int(SR * d)
    x = tone(np.linspace(70, 18, n), d) * env(n, 0.002, 0.9) * 1.4 + lp_fast(nz(n), 900) * env(n, 0.002, 0.8) * 1.0
    x += highpass(nz(n), 2000) * env(n, 0.0005, 0.1) * 0.9 + tone(np.linspace(2400, 300, n), d) * env(n, 0.001, 0.2) * 0.3
    write_wav("ab_nova", norm(x, 0.99))
    # broadside: a rolling wall of cannon reports
    d = 1.4; n = int(SR * d)
    x = np.zeros(n)
    for k in range(10):
        s0 = int(SR * (k * 0.014 + r.uniform(0, 0.01))); m = int(SR * 0.6)
        x[s0:s0 + m] += (tone(np.linspace(110, 40, m), 0.6) * 0.7 + lp_fast(nz(m), 1600) * 0.6) * env(m, 0.001, 0.15)
    x += lp_fast(nz(n), 400) * env(n, 0.01, 0.5) * 0.6
    write_wav("ab_broadside", norm(x, 0.98))
    # overdrive: a rising whine
    d = 0.8; n = int(SR * d)
    x = (saw(np.linspace(300, 1400, n), d) * 0.3 + tone(np.linspace(600, 2800, n), d) * 0.4) * env(n, 0.02, 0.5)
    write_wav("ab_overdrive", norm(lp_fast(x, 5000), 0.6))
    # mine drop: a heavy clunk and a beep
    d = 0.35; n = int(SR * d)
    x = tone(np.linspace(160, 80, n), d) * env(n, 0.001, 0.05) * 0.8 + lp_fast(nz(n), 1500) * env(n, 0.001, 0.03) * 0.5
    x[int(SR * 0.12):] += tone(1600, d - 0.12)[: n - int(SR * 0.12)] * env(n - int(SR * 0.12), 0.002, 0.05) * 0.25
    write_wav("ab_mine", norm(x, 0.6))
    # mine blast: a sharp shrapnel burst
    d = 0.9; n = int(SR * d)
    x = highpass(nz(n), 1500) * env(n, 0.0005, 0.08) * 1.1 + tone(np.linspace(100, 35, n), d) * env(n, 0.001, 0.25) + lp_fast(nz(n), 900) * env(n, 0.001, 0.2) * 0.6
    write_wav("ab_mine_blast", norm(x, 0.95))
    # seismic pulse: a low rumbling shockwave
    d = 1.4; n = int(SR * d)
    x = tone(np.linspace(55, 28, n), d) * env(n, 0.01, 0.6) * 1.2 + lp_fast(nz(n), 260) * env(n, 0.005, 0.5) * 1.2
    x *= 1.0 + 0.3 * np.sin(np.arange(n) / SR * 2 * np.pi * 9)
    write_wav("ab_seismic", norm(x, 0.95))
    # combo: a bright three-note arpeggio
    d = 0.6; n = int(SR * d)
    x = np.zeros(n)
    for k, f in enumerate((660, 990, 1320)):
        s0 = int(SR * k * 0.06); m = n - s0
        x[s0:] += (tone(f, m / SR) + 0.3 * tone(f * 2, m / SR))[:m] * env(m, 0.002, 0.18) * 0.5
    write_wav("ab_combo", norm(x, 0.55))


def support_sfx():
    """Ship abilities stage 3, defence and utility (abilities.gd): repair
    drones, flak screen, cloak, decoy holo, grav hook, drone wing and the
    target painter. Own random stream so every other sound stays the same."""
    r = np.random.default_rng(9393)

    def nz(n):
        return r.uniform(-1, 1, n)

    # repair drones: a whirr up and a run of welding crackles
    d = 1.0; n = int(SR * d)
    x = sine(np.linspace(300, 700, n), d) * env(n, 0.05, 0.3) * 0.3
    for k in range(14):
        s0 = int(SR * r.uniform(0.15, 0.9)); m = int(SR * 0.03)
        x[s0:s0 + m] += highpass(nz(m), 3000)[: max(0, min(m, n - s0))] * 0.5
    write_wav("ab_repair", norm(x, 0.6))
    # flak screen: a deploy thump and a scatter of pops
    d = 0.8; n = int(SR * d)
    x = sine(np.linspace(120, 50, n), d) * env(n, 0.001, 0.15) * 0.8
    for k in range(6):
        s0 = int(SR * (0.1 + k * 0.1)); m = int(SR * 0.08)
        x[s0:s0 + m] += lp_fast(nz(m), 2500)[: max(0, min(m, n - s0))] * env(m, 0.001, 0.02) * 0.7
    write_wav("ab_flak", norm(x, 0.8))
    d = 0.15; n = int(SR * d)
    write_wav("ab_flak_pop", norm(lp_fast(nz(n), 2200) * env(n, 0.001, 0.03), 0.5))
    # cloak: a falling shimmer that fades out
    d = 0.9; n = int(SR * d)
    x = (sine(np.linspace(1800, 300, n), d) + 0.5 * sine(np.linspace(2400, 500, n), d)) * env(n, 0.01, 0.35) * 0.5
    x += highpass(nz(n), 4000) * env(n, 0.01, 0.3) * 0.15
    write_wav("ab_cloak", norm(x, 0.55))
    # decoy holo: a digital warble and a split
    d = 0.6; n = int(SR * d)
    x = square(500 + 300 * np.sign(np.sin(np.arange(n) / SR * 2 * np.pi * 14)), d, 0.5) * env(n, 0.005, 0.25) * 0.3
    write_wav("ab_decoy", norm(lp_fast(x, 3500), 0.5))
    # grav hook: a whip crack and a reel-in hum
    d = 0.8; n = int(SR * d)
    x = highpass(nz(n), 2000) * env(n, 0.0005, 0.03) * 1.0 + sine(np.linspace(150, 420, n), d) * env(n, 0.05, 0.4) * 0.5
    write_wav("ab_hook", norm(x, 0.75))
    # drone wing: bay doors and a rising launch whoosh
    d = 1.0; n = int(SR * d)
    x = square(80, d, 0.5) * env(n, 0.001, 0.08) * 0.3 + lp_fast(nz(n), 1500) * np.sin(np.linspace(0, np.pi, n)) ** 2 * 0.7
    x += sine(np.linspace(400, 1200, n), d) * env(n, 0.1, 0.4) * 0.25
    write_wav("ab_wing", norm(x, 0.7))
    # target painter: a lock-on double beep
    d = 0.35; n = int(SR * d)
    x = np.zeros(n)
    for k in range(2):
        s0 = int(SR * k * 0.12); m = int(SR * 0.08)
        x[s0:s0 + m] += square(1400, 0.08, 0.5)[:m] * 0.3
    write_wav("ab_paint", norm(lp_fast(x, 6000), 0.45))


def loot_sfx():
    """Searching a crate: a hand through the packing, and a note per tier
    (ui/loot_reveal.gd), each brighter and longer than the last."""
    r = np.random.default_rng(77)
    n = int(SR * 0.34)
    x = np.zeros(n)
    for at, d in ((0.0, 0.05), (0.09, 0.07), (0.2, 0.06)):
        i, k = int(SR * at), int(SR * d)
        x[i:i + k] += band(r.uniform(-1, 1, k), 900, 4200) * np.hanning(k)
    write_wav("loot_search", norm(x, 0.3))

    def ring(seq, step, dur, decay, air):
        total = int(SR * (step * (len(seq) - 1) + dur))
        out = np.zeros(total)
        for i, m in enumerate(seq):
            s0, nn = int(SR * step * i), int(SR * dur)
            f = midi(m)
            v = sine(f, dur) + 0.35 * sine(f * 2.0, dur) + 0.16 * sine(f * 3.01, dur) + 0.08 * sine(f * 5.4, dur)
            out[s0:s0 + nn] += v[:nn] * env(nn, 0.004, decay)
        if air:
            sweep = band(r.uniform(-1, 1, total), 2500, 9000) * np.linspace(0, 1, total) ** 0.5 * np.exp(-np.arange(total) / SR / decay)
            out += air * sweep
        return out
    write_wav("loot_0", norm(ring([72], 0.05, 0.16, 0.05, 0.0), 0.35))
    write_wav("loot_1", norm(ring([76, 83], 0.07, 0.34, 0.12, 0.2), 0.45))
    write_wav("loot_2", norm(ring([69, 76, 81, 88], 0.07, 0.8, 0.28, 0.5), 0.55))
    big = ring([64, 71, 76, 83, 88, 95], 0.085, 1.5, 0.5, 0.7)
    k = int(SR * 0.9)
    big[:k] += 1.6 * np.sin(2 * np.pi * np.cumsum(np.linspace(110, 48, k)) / SR) * env(k, 0.004, 0.3)
    write_wav("loot_3", norm(big, 0.7))


def oruun_sfx():
    """The Oruun's work (careers/oruun_jobs.gd): a ship's hum, a glass bell,
    one cracking, and a lane chime come back to its note."""
    r = np.random.default_rng(404)

    def glass(f, d, k):
        n = int(SR * d)
        return sum(sine(f * m, d)[:n] * env(n, 0.001, k * q) * a for m, a, q in ((1.0, 1.0, 1.0), (2.01, 0.45, 0.7), (2.76, 0.3, 0.45), (5.4, 0.12, 0.2)))

    n = int(SR * 1.0)
    swell = np.sin(np.linspace(0, np.pi, n)) ** 1.5
    beat = 1 + 0.25 * sine(5.5, 1.0)[:n]
    x = sum(sine(f, 1.0)[:n] * a for f, a in ((174.6, 1.0), (175.9, 0.7), (261.6, 0.5), (349.2, 0.25)))
    write_wav("or_hum", norm(x * swell * beat, 0.6))
    write_wav("or_bell", norm(glass(1046.5, 1.4, 0.4), 0.5))
    n = int(SR * 0.6)
    x = glass(1420, 0.6, 0.06) + highpass(r.uniform(-1, 1, n), 3500) * env(n, 0.0004, 0.05) * 0.8
    for i in range(6):
        s0 = int(SR * (0.03 + 0.05 * i))
        y = glass(2200 + 640 * r.random(), 0.15, 0.03) * 0.4
        x[s0:s0 + len(y)] += y[:len(x) - s0]
    write_wav("or_crack", norm(x, 0.55))
    n = int(SR * 2.4)
    x = np.zeros(n)
    for i, f in enumerate((349.2, 523.3, 698.5, 880.0, 1046.5)):
        y = glass(f, 2.4 - 0.12 * i, 0.9)
        x[int(SR * 0.12 * i):][:len(y)] += y[:n - int(SR * 0.12 * i)] * (0.9 - 0.1 * i)
    write_wav("or_ring", norm(x * np.clip(np.linspace(6, 0, n), 0, 1), 0.65))

if __name__ == "__main__":
    import sys
    if "--mining" in sys.argv:
        mining_sfx()
        raise SystemExit
    if "--rock" in sys.argv:
        rock_sfx()
        raise SystemExit
    if "--hangar-door" in sys.argv:
        hangar_door_sfx()
        raise SystemExit
    if "--system-beds" in sys.argv:
        # --system-beds amb_sys_hive records just that bed
        i = sys.argv.index("--system-beds")
        ONLY_BED = sys.argv[i + 1] if i + 1 < len(sys.argv) else ""
        system_beds()
        raise SystemExit
    if "--guns" in sys.argv:
        gun_sfx()
        gun_house_sfx()
        gun_city_sfx()
        foot_sfx()
        raise SystemExit
    if "--ship-guns" in sys.argv:
        ship_sfx()
        raise SystemExit
    if "--abilities" in sys.argv:
        ability_sfx()
        attack_sfx()
        support_sfx()
        raise SystemExit
    if "--brood" in sys.argv:
        brood_sfx()
        raise SystemExit
    if "--nest" in sys.argv:
        nest_sfx()
        raise SystemExit
    if "--tinman" in sys.argv:
        tin_sfx()
        raise SystemExit
    if "--bosses" in sys.argv:
        boss_sfx()
        raise SystemExit
    if "--bosses2" in sys.argv:
        boss2_sfx()
        raise SystemExit
    if "--bosses3" in sys.argv:
        boss3_sfx()
        raise SystemExit
    if "--kell" in sys.argv:
        kell_sfx()
        sys.exit()
    if "--holt" in sys.argv:
        holt_sfx()
        raise SystemExit
    if "--giants" in sys.argv:
        giant_sfx()
        hill_sfx()
        krak_sfx()
        ray_sfx()
        crab_sfx()
        stilt_sfx()
        raise SystemExit
    if "--crab" in sys.argv:
        crab_sfx()
        raise SystemExit
    if "--stilt" in sys.argv:
        stilt_sfx()
        raise SystemExit
    if "--ray" in sys.argv:
        ray_sfx()
        raise SystemExit
    if "--animals" in sys.argv:
        animal_sfx()
        raise SystemExit
    if "--entrances" in sys.argv:
        entrance_sfx()
        raise SystemExit
    if "--ults" in sys.argv:
        ult_sfx()
        raise SystemExit
    if "--loot" in sys.argv:
        loot_sfx()
        raise SystemExit
    if "--wash" in sys.argv:
        wash_sfx()
        raise SystemExit
    if "--v025" in sys.argv:
        v025()
        raise SystemExit
    loot_sfx()
    mining_sfx()
    rock_sfx()
    sfx()
    print("sfx done")
    v025()
    score()
    hangar_door_sfx()
    gun_sfx()
    gun_house_sfx()
    gun_city_sfx()
    foot_sfx()
    ship_sfx()
    ability_sfx()
    attack_sfx()
    support_sfx()
    animal_sfx()
    brood_sfx()
    nest_sfx()
    tin_sfx()
    boss_sfx()
    boss2_sfx()
    boss3_sfx()
    holt_sfx()
    kell_sfx()
    giant_sfx()
    hill_sfx()
    krak_sfx()
    ray_sfx()
    crab_sfx()
    stilt_sfx()
    ult_sfx()
    entrance_sfx()
    wash_sfx()
    oruun_sfx()

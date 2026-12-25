#!/usr/bin/env python3
"""Bake the voices of the Allods campaign with a local Qwen3-TTS.

Every character has a designed voice: a written description, never a
recording of a real actor. No recording of the original games goes into any
model here, not as a reference, a prompt or training data. What does come from
them are plain numbers: how high, how fast, how lively and how rough a returning
character was played was measured, and the ranges in voices.json follow that.
Do not put a recording of an actor here: they never agreed to be copied.

`design` records candidates for every mood a character needs, in each
language. `choose` picks one take per mood, so that the moods differ but
sound like one person. `bake` speaks every line with the take of its mood
(voices.json, "directions"), checks each result with a speech recogniser and
keeps the best one. `finish` only repeats the last step, the treatment and
the loudness.

Needs a Python with qwen-tts, CUDA PyTorch, transformers, librosa, scipy and
soundfile, plus ffmpeg:

  python tools/allods_voices.py design --models DIR --whisper DIR
  python tools/allods_voices.py choose --models DIR --whisper DIR
  python tools/allods_voices.py bake --models DIR --whisper DIR --lang en
  python tools/allods_voices.py bake --models DIR --whisper DIR --lang ru --stress DIR

The plain model puts the stress of about one Russian word in fifteen on the
wrong syllable. tools/allods_stress.json holds every Russian line with its stress
written out; `--stress DIR` gives the add-on that follows those marks and the
ear that checks them:

  DIR/lora/adapter.safetensors, DIR/meter/head.pt  siriusfreak/qwen3-tts-12hz-1.7b-ru-stress-cf
  DIR/w2v                                          jonatasgrosman/wav2vec2-large-xlsr-53-russian

A changed Russian line needs its entry in allods_stress.json changed too.

The --models DIR holds the VoiceDesign and Base folders of Qwen3-TTS-12Hz-1.7B. The
work folder keeps every take, so a stopped run resumes. The finished clips are
mp3 data named .voice, so that the Godot editor leaves them alone.
"""
import argparse
from concurrent.futures import ProcessPoolExecutor
import hashlib
import json
import math
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import unicodedata

os.environ.setdefault("HF_HUB_OFFLINE", "1")
os.environ.setdefault("TRANSFORMERS_OFFLINE", "1")

ROOT = Path(__file__).resolve().parent.parent
CAMPAIGN = ROOT / "game/campaigns/allods"
STRESS = ROOT / "tools/allods_stress.json"
LANGUAGE = {"en": "English", "ru": "Russian"}
RATE = 24000
# Integrated loudness and true peak of the finished clips.
LOUDNESS, PEAK = -15.0, -1.5


def read(path):
    return json.loads(Path(path).read_text(encoding="utf-8"))


def words(text):
    text = unicodedata.normalize("NFKC", text).lower().replace("ё", "е")
    return re.findall(r"[^\W_]+", text.replace("'", "").replace("’", ""))


def distance(a, b):
    row = list(range(len(b) + 1))
    for i, x in enumerate(a, 1):
        last, row[0] = row[0], i
        for j, y in enumerate(b, 1):
            last, row[j] = row[j], min(row[j] + 1, row[j - 1] + 1, last + (x != y))
    return row[-1]


def mismatch(wanted, heard):
    """Character error rate over the plain words. Names the recogniser
    spells its own way cost a letter or two instead of a whole word."""
    a, b = "".join(words(wanted)), "".join(words(heard))
    return distance(a, b) / max(1, len(a))


class Studio:
    def __init__(self, args):
        import torch
        self.torch = torch
        self.args = args
        self._models = {}
        self._asr = None
        self._ear = None
        self.crew = ProcessPoolExecutor(args.workers)

    def model(self, name):
        if name not in self._models:
            from qwen_tts import Qwen3TTSModel
            self._models[name] = Qwen3TTSModel.from_pretrained(
                str(self.args.models / ("Base" if name == "Stressed" else name)), device_map=self.args.device, dtype=self.torch.bfloat16,
                attn_implementation="sdpa", local_files_only=True)
            if name == "Stressed": self.follow_stress(self._models[name])
            # Turning codes into sound takes far more memory than speaking: a few takes at a time.
            tokenizer = self._models[name].model.speech_tokenizer
            whole = tokenizer.decode

            def in_parts(items):
                clips, rate = [], RATE
                for at in range(0, len(items), 6):
                    part, rate = whole(items[at:at + 6])
                    clips += part
                    self.torch.cuda.empty_cache()
                return clips, rate
            tokenizer.decode = in_parts
        return self._models[name]

    def follow_stress(self, model):
        """Works the stress add-on into the model. At full strength it also makes
        every voice lower and faster; at half of it many vowels slide into й."""
        from safetensors.torch import load_file
        pairs = load_file(str(self.args.stress / "lora/adapter.safetensors"))
        with self.torch.no_grad():
            for key in pairs:
                if not key.endswith(".lora_A.weight"): continue
                weight = model.model.talker.model.get_submodule(key[:-len(".lora_A.weight")]).weight
                a, b = (pairs[k].to(weight.device).float() for k in (key, key.replace("lora_A", "lora_B")))
                weight.copy_((weight.float() + 2 * self.args.strength * (b @ a)).to(weight.dtype))

    def listen(self, clip, text):
        """The words of a Russian take that are stressed on the wrong syllable, and
        the share of letters a recogniser without a dictionary hears differently."""
        import librosa
        if self._ear is None:
            from russian_stress import Ear
            self._ear = Ear(self.args.stress / "w2v", self.args.stress / "meter/head.pt", self.args.device)
        clip = librosa.resample(clip, orig_sr=RATE, target_sr=16000)
        return self._ear.faults(clip, text), mismatch(text, self._ear.written(clip))

    def hear(self, clips, language):
        if self._asr is None:
            from transformers import pipeline
            self._asr = pipeline("automatic-speech-recognition", model=str(self.args.whisper),
                                 torch_dtype=self.torch.float16, device=self.args.device)
        import librosa
        # The recogniser takes half a minute; a longer take has run away and fails anyway.
        given = [{"raw": librosa.resample(c[:29 * RATE], orig_sr=RATE, target_sr=16000), "sampling_rate": 16000} for c in clips]
        rows = self._asr(given, batch_size=8, generate_kwargs={"language": LANGUAGE[language].lower(), "task": "transcribe"})
        return [row["text"].strip() for row in rows]

    def seed(self, *key):
        value = int(hashlib.sha256("|".join(map(str, key)).encode()).hexdigest()[:8], 16)
        self.torch.manual_seed(value)

    def embedding(self, clip):
        """The Base model's own idea of who is speaking."""
        import numpy as np
        prompt = self.model("Base").create_voice_clone_prompt(ref_audio=(clip, RATE), x_vector_only_mode=True)[0]
        v = prompt.ref_spk_embedding.float().cpu().numpy().ravel()
        return v / np.linalg.norm(v)


def measure(clip):
    """What can be told about the acting without knowing who speaks."""
    import librosa
    import numpy as np
    hop = 240
    f0, voiced, _ = librosa.pyin(clip, fmin=55, fmax=520, sr=RATE, frame_length=2048, hop_length=hop)
    level = librosa.feature.rms(y=clip, frame_length=1024, hop_length=hop)[0]
    count = min(len(f0), len(level))
    f0, voiced, level = f0[:count], voiced[:count], level[:count]
    loud = level > max(1e-4, level.max() * 0.03)
    active = float(loud.sum() * hop / RATE)
    gaps, run = 0.0, 0
    for on in loud[np.argmax(loud):len(loud) - np.argmax(loud[::-1])]:
        run = 0 if on else run + 1
        gaps = max(gaps, run * hop / RATE)
    # How loud the clip still is where it ends, against its loudest moment (dB).
    frame = RATE // 100
    count = len(clip) // frame
    energy = np.sqrt((clip[len(clip) - count * frame:].reshape(count, frame) ** 2).mean(1) + 1e-12)
    ending = float(20 * np.log10(energy[-6:-2].max() / energy.max())) if count > 6 else -80.0
    sung = voiced & loud
    found = f0[sung]
    pitch = float(np.median(found)) if len(found) > 8 else 0.0
    steps = 12 * np.log2(found / pitch) if pitch else np.zeros(1)
    # Harmonics against noise (dB): a clear voice has much, a hoarse one little.
    clear = []
    for at in np.flatnonzero(sung)[::4]:
        length = int(RATE / f0[at])
        part = clip[max(0, at * hop - 5 * length // 2):at * hop + 5 * length // 2]
        if len(part) < 4 * length: continue
        part = part - part.mean()
        best = max(float(part[:-q] @ part[q:] / (np.sqrt((part[:-q] @ part[:-q]) * (part[q:] @ part[q:])) + 1e-9))
                   for q in range(max(2, int(length * 0.95)), int(length * 1.05) + 2))
        best = min(max(best, 0.01), 0.999)
        clear.append(10 * math.log10(best / (1 - best)))
    return {"pitch": pitch, "melody": float(steps[abs(steps) < 11].std()), "clear": float(np.mean(clear)) if clear else 0.0,
            "voiced": float(sung.sum() / max(1, loud.sum())), "active": active, "gap": gaps, "ending": ending,
            "peak": float(abs(clip).max()), "clipped": float((abs(clip) > 0.995).mean())}


def trim(clip, lead=0.05, tail=0.18):
    import librosa
    import numpy as np
    _, (start, end) = librosa.effects.trim(clip, top_db=42, frame_length=1024, hop_length=128)
    clip = clip[max(0, start - int(lead * RATE)):min(len(clip), end + int(tail * RATE))].copy()
    edge = min(len(clip) // 4, int(0.02 * RATE))
    clip[:edge] *= np.linspace(0, 1, edge)
    clip[-edge:] *= np.linspace(1, 0, edge)
    return clip


def wanted(role, language, mood):
    """The ranges a take of this mood should fall into."""
    low, high = role["pitch"][language]
    # Heat lives in the upper half of a voice, grief in the lower one.
    if mood["pitch"] >= 1: low = math.sqrt(low * high)
    if mood["pitch"] < 0: high = math.sqrt(low * high) * 1.03
    lift = 2 ** (mood["pitch"] / 12)
    slow, fast = role["pace"][language]
    return {"pitch": (low * lift, high * lift), "pace": (slow * mood["pace"], fast * mood["pace"]),
            "melody": role["melody"][language] * mood["melody"], "clear": role["rough"], "breathy": mood["loud"] <= -3}


def outside(value, span):
    """How far a value lies outside a range, as a ratio's logarithm in semitones."""
    if not value: return 12.0
    low, high = span
    return 12 * max(0.0, math.log2(low / value), math.log2(value / high))


def grade(m, want):
    """How far a take is from its words and from the way the part is played. 0 is perfect."""
    away = outside(m["pitch"], want["pitch"])
    # A whisper has little pitch to measure.
    if want["breathy"]: away = 0.4 * min(away, 6)
    return (4 * m["cer"] + 2 * max(0, m["cer"] - 0.08) + 0.14 * away
            + 0.11 * outside(m["rate"], want["pace"])
            + 0.12 * max(0, want["melody"] - m["melody"]) + 0.05 * max(0, m["melody"] - 1.4 * want["melody"]) + 0.03 * max(0, m["clear"] - want["clear"] - 1)
            + (0.5 * max(0, m["voiced"] - 0.45) if want["breathy"] else 0)
            + 0.15 * max(0, m["gap"] - 1.1) + 30 * m["clipped"] + 0.03 * max(0, m["ending"] + 22))


def text_of(role, language):
    voice = role["voice"]
    text = voice if isinstance(voice, str) else voice[language]
    return text + (" " + role["accent"] if language == "en" and "accent" in role else "")


def candidates(args, cast):
    """Every (role, language, mood) with the folder its candidates are kept in."""
    for name, role in cast["roles"].items():
        if args.only and name not in args.only: continue
        for language in args.lang:
            for mood, line in role["reference"][language].items():
                own = role.get("play", {}).get(mood, "")
                if isinstance(own, dict): own = own.get(language, "")
                parts = [text_of(role, language), cast["moods"][mood]["say"], own, cast["recording"]]
                instruct = " ".join(p for p in parts if p)
                stamp = hashlib.sha256((instruct + line).encode()).hexdigest()[:12]
                yield name, role, language, mood, line, instruct, args.work / "candidates" / name / f"{language}-{mood}-{stamp}"


def design(args, studio):
    import numpy as np
    import soundfile as sf
    cast = read(args.cast)
    kept = lambda folder: read(folder / "takes.json") if (folder / "takes.json").exists() else []
    todo = [(c, args.candidates - len(kept(c[-1]))) for c in candidates(args, cast)]
    todo = [row for row in todo if row[1] > 0]
    # The model takes as long for forty short takes as for one: speak lines of one length together.
    todo.sort(key=lambda row: len(row[0][4]) / sum(row[0][1]["pace"][row[0][2]]))
    step = max(1, args.batch // args.candidates)
    for at in range(0, len(todo), step):
        group = [c for c, count in todo[at:at + step] for _ in range(count)]
        studio.seed("design", args.candidates, *[c[-1].name for c, _ in todo[at:at + step]])
        waves, rate = studio.model("VoiceDesign").generate_voice_design(
            text=[c[4] for c in group], language=[LANGUAGE[c[2]] for c in group], instruct=[c[5] for c in group],
            max_new_tokens=int(50 + max(25 * len(c[4]) / c[1]["pace"][c[2]][0] for c in group)), temperature=0.95)
        assert rate == RATE
        clips = [trim(w.astype("float32")) for w in waves]
        measured = list(studio.crew.map(measure, clips))
        start = 0
        for (name, role, language, mood, line, _, folder), count in todo[at:at + step]:
            part = slice(start, start + count)
            start += count
            folder.mkdir(parents=True, exist_ok=True)
            rows = kept(folder)
            for clip, text, m in zip(clips[part], studio.hear(clips[part], language), measured[part]):
                m.update(cer=mismatch(line, text), heard=text, rate=len("".join(words(line))) / max(0.1, m["active"]))
                sf.write(folder / f"{len(rows):02d}.wav", clip, RATE)
                np.save(folder / f"{len(rows):02d}.npy", studio.embedding(clip))
                rows.append(m)
            (folder / "takes.json").write_text(json.dumps(rows, ensure_ascii=False, indent=1), encoding="utf-8")
            want = wanted(role, language, cast["moods"][mood])
            best = min(rows, key=lambda m: grade(m, want))
            print(name, language, mood, "best %.2f, %d Hz" % (grade(best, want), best["pitch"]), flush=True)
        studio.torch.cuda.empty_cache()


def choose(args, studio):
    """One take per mood. All speaker vectors are nearly parallel, so they are
    compared after taking the average of the whole cast away."""
    import numpy as np
    cast = read(args.cast)
    pool = {}
    for name, role, language, mood, line, _, folder in candidates(args, cast):
        rows = read(folder / "takes.json")
        want = wanted(role, language, cast["moods"][mood])
        pool.setdefault((name, language), {})[mood] = [
            (grade(m, want), np.load(folder / f"{i:02d}.npy"), m, folder / f"{i:02d}.wav", line) for i, m in enumerate(rows)]
    middle_file = args.work / "refs/middle.npy"
    if args.only: middle = np.load(middle_file)
    else:
        middle = np.mean([t[1] for moods in pool.values() for takes in moods.values() for t in takes], axis=0)
        middle_file.parent.mkdir(parents=True, exist_ok=True)
        np.save(middle_file, middle)

    def alike(a, b):
        a, b = a - middle, b - middle
        return float(a @ b / (np.linalg.norm(a) * np.linalg.norm(b) + 1e-9))

    for (name, language), moods in pool.items():
        def cost(take, anchor):
            return take[0] + 0.8 * (1 - alike(take[1], anchor[1]))
        # The anchor is the take the other moods can best gather around.
        anchor = min((t for takes in moods.values() for t in takes),
                     key=lambda t: sum(min(cost(o, t) for o in takes) for takes in moods.values()))
        shown = []
        for mood, takes in moods.items():
            best = min(takes, key=lambda t: cost(t, anchor))
            target = args.work / "refs" / name / f"{language}-{mood}.wav"
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(best[3], target)
            note = dict(best[2], text=best[4], grade=best[0], like=alike(best[1], anchor[1]), take=str(best[3].relative_to(args.work)))
            target.with_suffix(".json").write_text(json.dumps(note, ensure_ascii=False, indent=1), encoding="utf-8")
            shown.append("%s %d Hz %.2f like %.2f" % (mood, note["pitch"], note["grade"], note["like"]))
        np.save(args.work / "refs" / name / f"{language}.npy", anchor[1])
        print(name, language, "|", "; ".join(shown))


def spoken(text, language, cast):
    """What the voice says for what the screen shows."""
    for source, sound in cast.get("say", {}).get(language, {}).items():
        text = re.sub(r"(?<!\w)" + re.escape(source) + r"(?!\w)", sound, text)
    text = re.sub(r"<[^>]*>", "", text).replace("\\n", " ").replace("\n", " ")
    return re.sub(r"\s+", " ", text).strip()


def stressed(line, marks):
    """The Russian line with its stress, after checking that the marks belong to this wording."""
    plain = lambda text: "".join(words(text.replace("\u0301", "").replace("Альфа Сто Эф", "Альфа-100Ф")))
    text = marks.get(line["key"], "")
    if plain(text) != plain(line.get("say_ru") or line["ru"]):
        raise SystemExit(f"{STRESS.name}: {line['key']} does not have the words of the line")
    return text


def treat(clip, role, room, key):
    """The part's own colour, then the place it is heard in. Both stay mild."""
    import numpy as np
    from scipy.signal import butter, fftconvolve, lfilter, sosfilt
    noise = np.random.default_rng(int(hashlib.sha256(key.encode()).hexdigest()[:8], 16))
    clip = np.concatenate([clip, np.zeros(int(0.05 * RATE), "float32")])
    grit, metal = role.get("grit", 0), role.get("metal", 0)
    if grit:
        # A growl: the level flutters 25 to 80 times a second, then soft clipping.
        flutter = sosfilt(butter(2, [25, 80], "band", fs=RATE, output="sos"), noise.standard_normal(len(clip)))
        clip = clip * (1 + 0.5 * grit * flutter / flutter.std()).clip(0.1, 2.5)
        drive = 1 + 3 * grit
        top = abs(clip).max() + 1e-9
        clip = np.tanh(clip / top * drive) / np.tanh(drive) * top
    if metal:
        # A short comb, as if the voice came out of a tin box, and a trace of a steady buzz.
        gap = int(0.0062 * RATE)
        comb = np.zeros(gap + 1)
        comb[0], comb[gap] = 1, -0.55 * metal
        clip = lfilter([1], comb, clip)
        clip = clip * (1 + 0.6 * metal * np.sign(np.sin(2 * np.pi * 52 * np.arange(len(clip)) / RATE)) * 0.5)
    if room:
        length = int(room["seconds"] * RATE)
        tail = noise.standard_normal(length) * 10 ** (-3 * np.arange(length) / length)
        tail = sosfilt(butter(1, [180, 3800], "band", fs=RATE, output="sos"), tail)
        tail = np.concatenate([np.zeros(int(0.022 * RATE)), tail])
        tail *= 10 ** (room["wet"] / 20) / np.sqrt((tail ** 2).sum())
        dry = np.concatenate([clip, np.zeros(int(0.6 * room["seconds"] * RATE))])
        clip = dry + fftconvolve(dry, tail)[:len(dry)]
        fade = int(0.15 * RATE)
        clip[-fade:] *= np.linspace(1, 0, fade)
    return clip.astype("float32")


def encode(source, target, ffmpeg, voice_filter, loudness):
    # The filters count on this rate: one that slows the sound down gives a deeper voice.
    chain = "aresample=44100," + (voice_filter + "," if voice_filter else "") + "highpass=f=60"
    probe = subprocess.run([ffmpeg, "-hide_banner", "-i", str(source), "-af", f"{chain},loudnorm=I={LOUDNESS}:TP={PEAK}:LRA=11:print_format=json",
                            "-f", "null", "-"], capture_output=True, text=True, encoding="utf-8", errors="replace").stderr
    found = json.loads(probe[probe.rindex("{"):probe.rindex("}") + 1])
    # Very short clips have no gated loudness. Bring those up by their peak.
    if found["input_i"] == "-inf": gain = 0.0
    else: gain = min(loudness - float(found["input_i"]), PEAK + 9 - float(found["input_tp"]))
    target.parent.mkdir(parents=True, exist_ok=True)
    subprocess.run([ffmpeg, "-hide_banner", "-loglevel", "error", "-y", "-i", str(source), "-af",
                    f"{chain},volume={gain:.2f}dB,alimiter=limit={10 ** (PEAK / 20):.3f}:level=disabled",
                    "-ac", "1", "-ar", "44100", "-c:a", "libmp3lame", "-b:a", "80k", "-map_metadata", "-1",
                    "-id3v2_version", "0", "-write_xing", "0", "-f", "mp3", str(target)], check=True)


def lines_of(args, cast, language):
    for line in read(args.lines):
        role = cast["roles"].get(line["speaker"])
        if role is None: raise SystemExit("No voice for " + line["speaker"])
        if args.only and line["speaker"] not in args.only and line["key"] not in args.only: continue
        mood = cast["directions"].get(line["key"], "talk")
        if mood not in role["reference"][language]: mood = next(iter(role["reference"][language]))
        yield line, role, mood, args.work / "takes" / language / f"{line['key']}.wav"


def finish_line(args, cast, language, line, role, mood, take):
    import soundfile as sf
    room = next((r for r in cast["rooms"].values() if any(line["key"].startswith("MV_" + s) for s in r["scenes"])), None)
    clip = treat(sf.read(take, dtype="float32")[0], role, room, line["key"])
    ready = take.with_name(take.stem + ".ready.wav")
    sf.write(ready, clip, RATE, subtype="FLOAT")
    colour = role.get("filter", "")
    if isinstance(colour, dict): colour = colour.get(language, "")
    # A whisper stays quieter than a shout.
    encode(ready, args.out / language / f"{line['key']}.voice", args.ffmpeg, colour, LOUDNESS + cast["moods"][mood]["loud"])
    ready.unlink()


def finish(args, studio):
    cast = read(args.cast)
    for language in args.lang:
        list(studio.crew.map(finish_line, *zip(*[(args, cast, language, *row) for row in lines_of(args, cast, language)])))


def bake(args, studio):
    import numpy as np
    import soundfile as sf
    from dataclasses import replace
    cast = read(args.cast)
    middle = np.load(args.work / "refs/middle.npy")
    marks = read(STRESS)
    for language in args.lang:
        marked = language == "ru"
        if marked and args.stress is None: raise SystemExit("Russian needs --stress: the plain model misplaces the stress")
        voice = "Stressed" if marked else "Base"
        prompts, jobs = {}, []
        for line, role, mood, take in lines_of(args, cast, language):
            say = spoken(stressed(line, marks) if marked else line.get("say_" + language) or line[language], language, cast)
            ref = args.work / "refs" / line["speaker"] / f"{language}-{mood}.wav"
            stamp = hashlib.sha256((say + ref.with_suffix(".json").read_text(encoding="utf-8")).encode()).hexdigest()[:16]
            note = take.with_suffix(".json")
            best = read(note) if note.exists() else {}
            want = wanted(role, language, cast["moods"][mood])
            # Lines keep near the take they are modelled on.
            pitch = read(ref.with_suffix(".json"))["pitch"]
            want["pitch"] = (min(want["pitch"][0], pitch * 0.94), max(want["pitch"][1], pitch * 1.06))
            # One or two words have no pace or melody of their own.
            if len("".join(words(say))) < 14: want.update(melody=0, pace=(want["pace"][0] * 0.5, want["pace"][1] * 1.3))
            jobs.append({"key": line["key"], "speaker": line["speaker"], "say": say, "ref": ref, "stamp": stamp, "take": take, "note": note,
                         "mood": mood, "want": want, "best": best if best.get("stamp") == stamp else None, "id": f"{line['speaker']}-{mood}"})
        print(language, len(jobs), "lines,", sum(j["best"] is None for j in jobs), "to speak", flush=True)
        for attempt in range(args.takes):
            # Everybody gets a few takes to choose from, a faulty line more.
            todo = [j for j in jobs if j["best"] is None or (j["best"]["takes"] <= attempt and (attempt < args.least or j["best"]["score"] > args.accept))]
            todo.sort(key=lambda j: len(j["say"]))
            for at in range(0, len(todo), args.batch):
                group = todo[at:at + args.batch]
                for j in group:
                    if j["id"] not in prompts:
                        clip = sf.read(j["ref"], dtype="float32")[0]
                        prompt = studio.model("Base").create_voice_clone_prompt(
                            ref_audio=(clip, RATE), ref_text=read(j["ref"].with_suffix(".json"))["text"])[0]
                        anchor = np.load(j["ref"].parent / f"{language}.npy")
                        # The mood comes from the reference, the person from the anchor.
                        old = prompt.ref_spk_embedding
                        vector = studio.torch.tensor(anchor * float(old.float().norm()), dtype=old.dtype, device=old.device).reshape(old.shape)
                        prompts[j["id"]] = replace(prompt, ref_spk_embedding=vector), anchor
                studio.seed(language, attempt, *[j["key"] for j in group])
                waves, rate = studio.model(voice).generate_voice_clone(
                    text=[j["say"] for j in group], language=[LANGUAGE[language]] * len(group),
                    voice_clone_prompt=[prompts[j["id"]][0] for j in group],
                    max_new_tokens=int(60 + 2.6 * max(len(j["say"]) for j in group)), temperature=0.9 if attempt < args.least else 0.7)
                assert rate == RATE
                clips = [trim(w.astype("float32")) for w in waves]
                heard = studio.hear(clips, language)
                for j, clip, text, m in zip(group, clips, heard, studio.crew.map(measure, clips)):
                    a, b = studio.embedding(clip) - middle, prompts[j["id"]][1] - middle
                    m.update(cer=mismatch(j["say"], text), rate=len("".join(words(j["say"]))) / max(0.1, m["active"]),
                             same=float(a @ b / (np.linalg.norm(a) * np.linalg.norm(b))))
                    score = grade(m, j["want"]) + 0.6 * max(0, 0.6 - m["same"])
                    if marked:
                        m["stress"], m["letters"] = studio.listen(clip, j["say"])
                        score += 1.5 * len(m["stress"]) + 4 * max(0, m["letters"] - 0.06)
                    takes = attempt + 1
                    if j["best"] is None or score < j["best"]["score"]:
                        j["take"].parent.mkdir(parents=True, exist_ok=True)
                        sf.write(j["take"], clip, RATE)
                        j["best"] = dict(stamp=j["stamp"], score=score, heard=text, say=j["say"], mood=j["mood"],
                                         seconds=len(clip) / RATE, speaker=j["speaker"], **m)
                    j["best"]["takes"] = takes
                    j["note"].write_text(json.dumps(j["best"], ensure_ascii=False, indent=1), encoding="utf-8")
            studio.torch.cuda.empty_cache()
            print(language, "take", attempt + 1, "spoke", len(todo), flush=True)
        bad = sorted((j for j in jobs if j["best"]["cer"] > 0.05), key=lambda j: -j["best"]["cer"])
        print(language, "words in doubt:", len(bad))
        for j in jobs:
            if j["best"].get("stress"): print("  wrong stress", j["key"], "; ".join(j["best"]["stress"]))
        for j in bad[:40]: print("  %.2f %s\n     want %s\n     got  %s" % (j["best"]["cer"], j["key"], j["say"], j["best"]["heard"]))
    finish(args, studio)


def main():
    sys.stdout.reconfigure(encoding="utf-8")
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("step", choices=["design", "choose", "bake", "finish"])
    p.add_argument("--models", type=Path, required=True)
    p.add_argument("--whisper", type=Path, required=True)
    p.add_argument("--stress", type=Path, help="folder of the Russian stress add-on and its ear")
    p.add_argument("--strength", type=float, default=0.7, help="how much of the add-on is worked in")
    p.add_argument("--cast", type=Path, default=CAMPAIGN / "voices.json")
    p.add_argument("--lines", type=Path, default=CAMPAIGN / "lines.json")
    p.add_argument("--work", type=Path, default=ROOT / "tmp/allods_dev/voices")
    p.add_argument("--out", type=Path, default=CAMPAIGN / "voices")
    p.add_argument("--lang", nargs="+", default=["en", "ru"], choices=list(LANGUAGE))
    p.add_argument("--device", default="cuda:0")
    p.add_argument("--candidates", type=int, default=16)
    p.add_argument("--takes", type=int, default=7)
    p.add_argument("--least", type=int, default=4, help="takes every line gets")
    p.add_argument("--batch", type=int, default=32)
    p.add_argument("--workers", type=int, default=8, help="processes that measure the takes")
    p.add_argument("--accept", type=float, default=0.3)
    p.add_argument("--only", nargs="+", help="speakers or line keys")
    p.add_argument("--ffmpeg", default=shutil.which("ffmpeg"))
    args = p.parse_args()
    {"design": design, "choose": choose, "bake": bake, "finish": finish}[args.step](args, Studio(args))


if __name__ == "__main__":
    main()

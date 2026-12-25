"""Tells from a recording and its text which syllable of every Russian word is stressed.

The way it listens and the small network that decides are meter2 from
siriusfreak/qwen3-tts-12hz-1.7b-ru-stress-cf (Apache 2.0): a speech recogniser
that writes letters (jonatasgrosman/wav2vec2-large-xlsr-53-russian, Apache 2.0)
finds where each letter is spoken, and the network compares the vowels of a word.
Used only while recording; nothing of it ships with the game.

The text carries its stress as U+0301 after the vowel; ё is stressed by itself.
"""
import json
import math
from pathlib import Path
import re

VOWELS = "аеёиоуыэюя"
MARK = "\u0301"
RATE = 16000
# Either way is good Russian, or the name is invented and nobody can say.
EITHER = {"следу", "следа", "досыта", "дожил", "продал", "раздали", "баньши", "тани", "харад", "эйлин", "торвальд"}


def words(text):
    """(word without marks, number of the stressed vowel or 0), hyphenated words in one list."""
    found = []
    for whole in re.findall("[А-Яа-яЁё\u0301]+(?:-[А-Яа-яЁё\u0301]+)*", text):
        parts = []
        for part in whole.lower().split("-"):
            plain = part.replace(MARK, "")
            count, stressed = 0, 0
            for at, letter in enumerate(part):
                if letter not in VOWELS: continue
                count += 1
                if part[at + 1:at + 2] == MARK or (letter == "ё" and MARK not in part): stressed = count
            parts.append((plain, stressed if count > 1 else 0))
        found.append(parts)
    return found


class Ear:
    def __init__(self, recogniser, head, device):
        import torch
        from transformers import Wav2Vec2ForCTC
        self.torch, self.device = torch, device
        self.letters = json.loads((Path(recogniser) / "vocab.json").read_text(encoding="utf-8"))
        self.net = Wav2Vec2ForCTC.from_pretrained(str(recogniser), local_files_only=True, weights_only=True,
                                                  use_safetensors=False).eval().to(device)
        kept = torch.load(head, map_location="cpu", weights_only=True)
        nn, size, hidden = torch.nn, kept["D"], kept["hidden"]
        self.norm = nn.LayerNorm(size)
        self.inner = nn.Linear(2 * size, hidden)
        self.context = None
        if kept["nctx"]:
            self.context = nn.TransformerEncoder(nn.TransformerEncoderLayer(hidden, 4, 2 * hidden, dropout=0.0, batch_first=True), kept["nctx"])
        self.outer = nn.Linear(hidden, 1)
        state = kept["state"]
        part = lambda name: {k[len(name) + 1:]: v for k, v in state.items() if k.startswith(name + ".")}
        self.norm.load_state_dict(part("norm"))
        self.inner.load_state_dict(part("proj.1"))
        self.outer.load_state_dict(part("out"))
        if self.context: self.context.load_state_dict(part("ctx"))
        for piece in (self.norm, self.inner, self.outer, self.context):
            if piece is not None: piece.eval().to(device)
        self.middle, self.spread = (torch.as_tensor(kept[k]).float().to(device) for k in ("mu", "sd"))
        self.layers = [layer for _, layer in kept["feats"]]

    def shares(self, clip, text):
        """[(word, stressed vowel by the text, share of the stress on each vowel or None)] of a 16 kHz clip."""
        import torchaudio.functional as F
        torch, spoken = self.torch, words(text)
        nothing = [(w, s, None) for parts in spoken for w, s in parts]
        ids, places = [], []
        for parts in spoken:
            if ids: ids.append(self.letters["|"])
            places.append([])
            for word, _ in parts:
                places[-1].append(range(len(ids), len(ids) + len(word)))
                ids += [self.letters.get(c, len(self.letters)) for c in word]
        with torch.inference_mode():
            clip = torch.as_tensor(clip, dtype=torch.float32)
            clip = (clip - clip.mean()) / torch.sqrt(clip.var(unbiased=False) + 1e-7)
            out = self.net(clip[None].to(self.device), output_hidden_states=True)
            odds = torch.log_softmax(out.logits[0].float(), -1).cpu()
            length = len(odds)
            if length < len(ids) + sum(a == b for a, b in zip(ids, ids[1:])): return nothing
            # One more column stands for "some letter", for what the recogniser cannot spell.
            odds = torch.cat([odds, torch.logsumexp(odds[:, 1:], -1, keepdim=True) - 1], 1)
            path, surety = F.forced_align(odds[None], torch.tensor([ids], dtype=torch.int32), blank=0)
            first, last, sums = [], [], []
            before = 0
            for t, (token, sure) in enumerate(zip(path[0].tolist(), surety[0].tolist())):
                if token and token != before:
                    first.append(t); last.append(t); sums.append([])
                if token:
                    last[-1] = t; sums[-1].append(sure)
                before = token
            sound = torch.cat([out.hidden_states[layer][0].float() for layer in self.layers], 1)
            result = []
            for parts, spots in zip(spoken, places):
                every = [p for spot in spots for p in spot]
                sure = sum(math.exp(sum(sums[p]) / len(sums[p])) for p in every) / len(every)
                rows = []
                for (word, _), spot in zip(parts, spots):
                    for letter, p in zip(word, spot):
                        if letter not in VOWELS: continue
                        end = first[p + 1] if p + 1 < len(first) else length
                        if p == every[-1]: end = min(end, last[p] + 7)
                        rows.append(sound[first[p]:max(end, first[p] + 1)].mean(0).half().float())
                share = None
                # Letters that are hardly there mean the word was said differently.
                if sure >= 0.5 and len(rows) > 1:
                    x = self.norm((torch.stack(rows)[None] - self.middle) / self.spread)
                    x = torch.nn.functional.gelu(self.inner(torch.cat([x, x - x.mean(1, keepdim=True)], -1)))
                    if self.context: x = self.context(x)
                    share = torch.softmax(self.outer(x)[0, :, 0], 0).tolist()
                at = 0
                for word, stressed in parts:
                    count = sum(c in VOWELS for c in word)
                    mine = share[at:at + count] if share and count > 1 else None
                    at += count
                    if mine and sum(mine) > 0.02: mine = [v / sum(mine) for v in mine]
                    else: mine = None
                    result.append((word, stressed, mine))
        return result

    def written(self, clip):
        """What the recogniser writes down. It knows no words, so it also writes
        sounds that do not belong, such as a vowel sliding into й."""
        torch = self.torch
        with torch.inference_mode():
            clip = torch.as_tensor(clip, dtype=torch.float32)
            clip = (clip - clip.mean()) / torch.sqrt(clip.var(unbiased=False) + 1e-7)
            best = self.net(clip[None].to(self.device)).logits[0].argmax(-1).tolist()
        names = {number: letter for letter, number in self.letters.items()}
        kept = [names[k] for at, k in enumerate(best) if k > 3 and (at == 0 or best[at - 1] != k)]
        return "".join(kept).replace("|", " ")

    def faults(self, clip, text):
        """Words stressed elsewhere than the text says, as "word: heard vowel, wanted vowel"."""
        wrong = []
        for word, stressed, share in self.shares(clip, text):
            if not stressed or not share or word in EITHER: continue
            heard = share.index(max(share)) + 1
            if heard != stressed: wrong.append(f"{word}: {heard}, not {stressed}")
        return wrong

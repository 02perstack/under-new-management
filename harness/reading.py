"""How hard a lesson is to read (#1686): long sentences, and a published formula for each language.

usage: python -m harness.reading [lesson id ...]     (without an id: every lesson, hardest first)
A formula counts words and syllables. It does not know whether a word is known: only readers can say that.
"""
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
MODULES = ROOT / 'Training/modules'
# The level of docs/METHOD_MODULES.md, "Plain language": longest sentence and mean sentence in words, then the formula.
LEVEL = {'en': (20, 12, 6.0), 'es': (24, 13, 65.0)}
# The lessons that are held to it. Add one after rewriting it; harness/tests/test_reading.py fails when one of them slips.
PLAIN = ('sa1-hierarchy-of-controls', 'sa24-machine-guarding', 'sa3-job-safety-analysis', 'sa7-energy-isolation', 'le2-eight-wastes',
         'fi4-break-even', 'su1-reorder-eoq', 'le16-oee', 'hp12-target-gaming', 'cm5-service-level')
KNOWN = {'MIT'}  # the name of a school, not a term


def texts(module):
    """Every text a learner or trainer can read in the lesson, without the sources: a citation keeps its own words."""
    found = []
    def walk(value):
        if isinstance(value, dict) and isinstance(value.get('en'), str): found.append(value)
        elif isinstance(value, dict): [walk(v) for k, v in value.items() if k != 'sources']
        elif isinstance(value, list): [walk(v) for v in value]
    walk(module)
    return found


def sentences(text):
    """Pieces between full stops, question marks, colons and line ends. 'p. 4', '0.5' and '29 CFR 1910.212' hold no end."""
    parts = re.split(r'(?<=[.!?:;])["\'”»)]*\s+(?=["\'“«(¿¡]*[A-ZÁÉÍÓÚÑ0-9])|\n+', text)
    return [part for part in parts if words(part)]


def words(text): return re.findall(r"[^\W\d_]+(?:['’-][^\W\d_]+)*", text)


def syllables(word, language):
    word = word.lower()
    if language == 'es':
        # Two weak vowels, or a weak and a strong one, are one syllable; an accent on the weak one parts them.
        return max(1, len(re.findall(r'[iuü]?[aeoáéó][iuüy]?(?![aeoáéóíú])|[iuü]?[aeoáéó]|[íú]|[iuüy]+', word)))
    count = len(re.findall(r'[aeiouy]+', re.sub(r'(?:[^laeiouy]es|[^dt]ed|[^l]e)$', lambda m: m[0][0], word)))
    return max(1, count)


def measure(module, language):
    """(longest sentence, words in it, mean words in a sentence, Flesch-Kincaid grade or Szigriszt-Pazos ease)"""
    parts = [s for text in texts(module) for s in sentences(text.get(language, ''))]
    counts = [len(words(s)) for s in parts]
    total, beats = sum(counts), sum(syllables(w, language) for s in parts for w in words(s))
    # A label of two words is no sentence: it would pull the mean down and hide long ones.
    whole = [n for n in counts if n > 4]
    mean = sum(whole) / max(1, len(whole))
    score = 0.39 * mean + 11.8 * beats / total - 15.59 if language == 'en' else 206.835 - 62.3 * beats / total - mean
    longest = max(parts, key=lambda s: len(words(s)))
    return longest, max(counts), mean, score


def faults(module):
    """What keeps a lesson from the level, in words; empty when it holds."""
    out = []
    for language, (most, average, bound) in LEVEL.items():
        for text in texts(module):
            for s in sentences(text.get(language, '')):
                if len(words(s)) > most: out.append(f'{language}: {len(words(s))} words: {s}')
        _, _, mean, score = measure(module, language)
        if mean > average: out.append(f'{language}: {mean:.1f} words in a sentence on average, more than {average}')
        if (score > bound) if language == 'en' else (score < bound): out.append(f'{language}: reading score {score:.1f}, the level is {bound}')
    return out


def unexplained(module):
    """Abbreviations in the cases that neither the word list nor the title spells out."""
    cases = {'scenarios': module['scenarios'] + [module['follow_up_case']], 'registers': module.get('registers', {})}
    out = {}
    for language in LEVEL:
        known = ' '.join(t[language] for t in texts([module.get('words', []), module['title']]))
        found = {a for t in texts(cases) for a in re.findall(r'\b[A-Z]{2,}\b', t.get(language, ''))}
        out[language] = sorted(a for a in found if a not in KNOWN and a not in known)
    return out


def load(name): return json.loads((MODULES / f'{name}.json').read_text(encoding='utf-8'))


def main(argv):
    if argv:
        for name in argv: print(name, *(faults(load(name)) or ['holds the level']), sep='\n  ')
        return
    rows = []
    for path in sorted(MODULES.glob('*.json')):
        module = load(path.stem)
        en, es = measure(module, 'en'), measure(module, 'es')
        rows.append((len(faults(module)), path.stem, en, es))
    for count, name, en, es in sorted(rows, reverse=True):
        print(f'{name:42} {count:3} faults | en {en[1]:2} max {en[2]:4.1f} mean grade {en[3]:4.1f} | es {es[1]:2} max {es[2]:4.1f} mean ease {es[3]:4.1f}')


if __name__ == '__main__':
    sys.stdout.reconfigure(encoding='utf-8')
    main(sys.argv[1:])

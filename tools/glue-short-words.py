"""Glue short words (a, the, by, in, with...) to the next word with &nbsp; inside <p> and <li>,
so no line of body copy ends on one of them. Safe to re-run: already glued words are skipped."""
import re, sys
SHORT = r'(a|an|the|by|in|at|to|of|on|or|and|for|is|as|it|be|no|its|was|but|via|so|if|all|with|from)'
rx = re.compile(r'(?<![\w&;-])' + SHORT + r' (?=[^\s<])', re.I)
for path in sys.argv[1:]:
    s = open(path).read()
    depth = 0; n = 0; out = []
    for seg in re.split(r'(<[^>]+>)', s):
        if seg.startswith('<'):
            t = re.match(r'</?\s*(\w+)', seg)
            if t and t.group(1).lower() in ('p', 'li') and not seg.endswith('/>'):
                depth += -1 if seg.startswith('</') else 1
            out.append(seg); continue
        if depth > 0:
            seg, k = rx.subn(lambda m: m.group(1) + '&nbsp;', seg); n += k
        out.append(seg)
    open(path, 'w').write(''.join(out)); print(path, n)

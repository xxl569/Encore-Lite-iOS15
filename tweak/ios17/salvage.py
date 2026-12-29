"""What of a group of shims fits a system: everything but what that system has and what does not compile there.

The shims were written for iOS 16 and mix what is new in iOS 17 and in iOS 18. Declarations go one by one: types the system has, functions
that stand for a name it has (@_silgen_name), and then whatever the compiler refuses without them, until the rest compiles. What went is
in the log, with the reason."""
import re
import subprocess
from collections import defaultdict

CONTINUES = re.compile(r'\s*(?:[{.)\]&|?:+]|where\b|->|else\b|in\b)')


def declarations(text, start=0, end=None):
    """(first, last) positions of the declarations between start and end that are not inside another; # lines are left out."""
    end = len(text) if end is None else end
    out, depth, i, first = [], 0, start, None
    attributes = True                   # only attributes and comments so far
    line = start
    while i < end:
        c = text[i]
        if text.startswith('//', i):
            if first is None: first = i
            i = text.find('\n', i)
            if i < 0 or i > end: i = end
            continue
        if text.startswith('/*', i):
            if first is None: first = i
            i = text.index('*/', i) + 2; continue
        if c == '#' and not depth and not text[line:i].strip() and re.match(r'#(?:if|else|elseif|endif)\b', text[i:i + 8]):
            if first is not None and not attributes: out.append((first, line))
            first, attributes = None, True
            i = text.find('\n', i); i = end if i < 0 else i; continue
        if c == '"':
            if first is None: first = i
            if text.startswith('"""', i): i = text.index('"""', i + 3) + 3; continue
            i += 1
            while text[i] != '"': i += 2 if text[i] == '\\' else 1
        elif c in '{([': depth += 1
        elif c in '})]': depth -= 1
        elif c == '\n':
            line = i + 1
            if not depth and first is not None and not attributes:
                rest = i + 1
                while rest < end and text[rest] in ' \n\t': rest += 1
                if not CONTINUES.match(text, rest) and text[i - 1] not in ',=':
                    out.append((first, i + 1)); first, attributes = None, True
            i += 1; continue
        if not c.isspace():
            if first is None: first = i
            if attributes and not depth and c != '@' and re.match(r'[A-Za-z_]', c):
                word = re.match(r'\w+', text[i:i + 60])[0]
                before = text[max(first, i - 1):i]
                if before == '@': i += len(word); continue
                attributes = False
        i += 1
    if first is not None and not attributes: out.append((first, end))
    return out


def body(text, span):
    """The inside of an extension, or None for another declaration."""
    m = re.compile(r'(?:(?://[^\n]*\n|@\S+(?:\([^)\n]*\))?|public|private|fileprivate|nonisolated)\s*)*extension\b').match(text, span[0])
    if not m: return None
    opening = text.index('{', m.end())
    closing = text.rindex('}', opening, span[1])
    return opening + 1, closing


def smallest(text, position):
    for span in declarations(text):
        if span[0] <= position < span[1]:
            inside = body(text, span)
            if inside:
                for member in declarations(text, *inside):
                    if member[0] <= position < member[1]: return member
            return span
    return None


def title(text, span):
    code = [l for l in text[span[0]:span[1]].split('\n') if l.strip() and not l.strip().startswith(('//', '@'))]
    return (code or ['?'])[0].strip()[:90]


def cut(text, spans):
    """Without the spans; as many lines as before, so that positions of errors stay right."""
    spans = {s for s in spans if not any(o != s and o[0] <= s[0] and s[1] <= o[1] for o in spans)}     # one inside another goes with it
    for a, b in sorted(set(spans), reverse=True): text = text[:a] + '\n' * text.count('\n', a, b) + text[b:]
    return text


TYPE = re.compile(r'(?:@[\w.]+(?:\([^)\n]*\))?\s+|//[^\n]*\n\s*|(?:nonisolated|final|indirect)\s+)*(?:public|open)\s+(?:(?:nonisolated|final|indirect)\s+)*'
                  r'(?:struct|protocol|enum|class|actor)\s+(\w+)')


def type_names(symbols):
    """The types with a descriptor among the symbols, as Module.Type.Inner. Mangled names repeat words by reference, so they cannot be searched."""
    chosen = sorted(s for s in symbols if s.endswith(('Mn', 'Mp')) and s.startswith('_$s'))
    text = subprocess.run(['xcrun', 'swift-demangle', '--compact'], input='\n'.join(chosen), capture_output=True, text=True, check=True).stdout
    names = set()
    for line in text.splitlines():
        m = re.match(r'(?:nominal type|protocol) descriptor for (.*)', line)
        if m: names.add(re.sub(r'\(extension in [\w.]+\):', '', m[1]))
    return names


def known(text, home, have, types):
    """Declarations the system has itself."""
    out = []
    inner = {'.'.join(parts[i:]) for parts in (t.split('.') for t in types) for i in range(len(parts) - 1)}
    for span in declarations(text):
        inside = body(text, span)
        extended = re.search(r'\bextension\s+([\w.]+)', text[span[0]:inside[0]])[1] if inside else None
        for member in declarations(text, *inside) if inside else [span]:
            code = text[member[0]:member[1]]
            names = re.findall(r'@_silgen_name\("([^"]+)"\)', code)
            if names and all('_' + n in have for n in names):
                if '{' in code: out.append(member)      # without a body it only says where another file's function is
                continue
            m = TYPE.match(code)
            if m and ('%s.%s' % (extended, m[1]) in inner if inside else '%s.%s' % (home, m[1]) in types): out.append(member)
    return out


def salvage(texts, module, home, have, types, compile_, turns=30):
    """texts: name -> source. compile_(texts) -> [(name, line, message)], [] when it compiles. Returns the texts and the log."""
    log = []
    def drop(name, spans, why):
        for s in spans: log.append('%s: %s | %s' % (name, title(texts[name], s), why))
        texts[name] = cut(texts[name], spans)
    for name in texts:
        drop(name, known(texts[name], home, have, types), 'in the system')
    # Module::Type tells our own type from the SDK's; where ours was left out, the SDK's is meant.
    ours = {m[1] for text in texts.values() for m in re.finditer(r'\b(?:struct|class|enum|protocol|typealias|actor)\s+(\w+)', text)}
    for name in texts:
        texts[name] = re.sub(r'\b%s::(\w+)' % module, lambda m: m[0] if m[1] in ours else m[1], texts[name])
    for _ in range(turns):
        errors = compile_(texts)
        if not errors: return texts, log
        found = defaultdict(dict)
        for name, line, message in errors:
            position = 0
            for _ in range(line - 1): position = texts[name].index('\n', position) + 1
            while texts[name][position] in ' \t': position += 1
            span = smallest(texts[name], position)
            if span: found[name].setdefault(span, message)
        if not found: raise SystemExit('salvage: %s: %s' % (module, errors[:3]))
        for name, spans in found.items():
            for s, why in spans.items(): log.append('%s: %s | %s' % (name, title(texts[name], s), why[:140]))
            texts[name] = cut(texts[name], spans)
    raise SystemExit('salvage: %s still does not compile' % module)

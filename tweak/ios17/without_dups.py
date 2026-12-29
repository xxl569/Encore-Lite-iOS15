"""A shim source without the types iOS 17.0 has already: their declarations and extensions go, and the SDK's take their place.

without_dups(text, module, home, names) -> text;  home: the module the types are in."""
import re


def _block_end(text, start):
    depth, i, n = 0, start, len(text)
    while i < n:
        c = text[i]
        if text.startswith('//', i): i = text.find('\n', i); i = n if i < 0 else i; continue
        if c == '"':
            if text.startswith('"""', i): i = text.index('"""', i + 3) + 3; continue
            i += 1
            while text[i] != '"': i += 2 if text[i] == '\\' else 1
        elif c == '{': depth += 1
        elif c == '}':
            depth -= 1
            if not depth: return i + 1
        i += 1
    raise ValueError('unbalanced')


def without_dups(text, module, home, names):
    for name in names:
        top = name.split('.')[0]
        while True:
            m = re.search(r'^(?:@[^\n]*\n|//[^\n]*\n)*(?:@\S+(?:\([^)]*\))? )*(?:public |final |indirect )*(?:struct|protocol|enum|class|extension) (?:%s::|%s\.)?%s\b[^{\n]*(?:\n[^{\n]*)?\{' % (module, home, re.escape(top)), text, re.M)
            if not m: break
            text = text[:m.start()] + text[_block_end(text, m.end() - 1):]
        text = re.sub(r'\b%s::%s\b' % (module, re.escape(top)), '%s.%s' % (home, top), text)
    return text

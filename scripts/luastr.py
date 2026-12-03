# Finds Lua short strings that contain a raw newline or an invalid escape (Lua 5.4 rejects both).
import sys, re
BS = chr(92)
ok_esc = set('abfnrtv"\'' + BS + '\nxzu0123456789')
for f in sys.argv[1:]:
    s = open(f, encoding='utf-8').read()
    i, n, line = 0, len(s), 1
    while i < n:
        c = s[i]
        if c == '\n': line += 1; i += 1; continue
        if s.startswith('--', i):
            m = re.match(r'--\[(=*)\[', s[i:])
            if m:
                end = s.find(']' + m.group(1) + ']', i); line += s.count('\n', i, end); i = end + 2; continue
            j = s.find('\n', i); i = n if j < 0 else j; continue
        m = re.match(r'\[(=*)\[', s[i:])
        if m:
            end = s.find(']' + m.group(1) + ']', i); line += s.count('\n', i, end); i = end + 2; continue
        if c in '"\'':
            j, start = i + 1, line
            while j < n and s[j] != c:
                if s[j] == '\n': print(f'{f}:{start}: raw newline in string'); break
                if s[j] == BS:
                    if s[j + 1] not in ok_esc: print(f'{f}:{line}: invalid escape {BS}{s[j+1]}')
                    j += 2; continue
                j += 1
            line += s.count('\n', i, j); i = j + 1; continue
        i += 1
print('checked')

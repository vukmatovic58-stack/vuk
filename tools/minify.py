import sys, re

def minify(src):
    out = []
    i, n = 0, len(src)
    pending_space = False
    def prev_char():
        for c in reversed(out):
            return c
        return ""
    while i < n:
        c = src[i]
        # long comment / long string
        if src.startswith("--", i):
            if src.startswith("--[[", i) or src.startswith("--[=", i):
                j = src.find("]]", i)
                m = re.match(r"--\[(=*)\[", src[i:])
                if m:
                    close = "]" + m.group(1) + "]"
                    j = src.find(close, i)
                    if j < 0: j = n
                    else: j += len(close)
                else:
                    j = src.find("\n", i)
                    if j < 0: j = n
                i = j
                pending_space = True
                continue
            j = src.find("\n", i)
            i = n if j < 0 else j
            pending_space = True
            continue
        if src.startswith("[[", i) or re.match(r"\[=+\[", src[i:]):
            m = re.match(r"\[(=*)\[", src[i:])
            close = "]" + m.group(1) + "]"
            j = src.find(close, i)
            j = n if j < 0 else j + len(close)
            out.append(src[i:j]); i = j; pending_space = False
            continue
        if c in "\"'":
            q = c; j = i + 1
            while j < n:
                if src[j] == "\\": j += 2; continue
                if src[j] == q: j += 1; break
                j += 1
            out.append(src[i:j]); i = j; pending_space = False
            continue
        if c in " \t\r\n":
            pending_space = True; i += 1; continue
        if pending_space:
            p = prev_char()
            if p and (p.isalnum() or p == "_") and (c.isalnum() or c == "_"):
                out.append(" ")
            elif p == "-" and c == "-":
                out.append(" ")
            elif p == "." and c == ".":
                out.append(" ")
            elif p in "0123456789" and c == ".":
                out.append(" ")
            pending_space = False
        out.append(c); i += 1
    return "".join(out)

if __name__ == "__main__":
    src = open(sys.argv[1]).read()
    m = minify(src)
    open(sys.argv[2], "w").write(m)
    print("in", len(src), "out", len(m), "saved %d%%" % (100 - 100 * len(m) // len(src)))

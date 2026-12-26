#!/usr/bin/env python3
"""Extrai o texto de um PDF marcando o que está riscado: [riscado: ...].

Usado por Invoke-XpzKbClosurePass.ps1 (Record -Kind extraction). O risco é um traço
horizontal fino desenhado sobre as letras, ou uma anotação StrikeOut; a posição dele é
comparada com a linha de base de cada letra, o que separa risco de sublinhado. Não usa imagem nem OCR: página escaneada sai sem texto e é
contada em pagesWithoutText.

Uso: python Read-XpzPdfText.py <arquivo.pdf>
Saída: JSON em UTF-8 com status, pages, pagesWithoutText, struckPages, runningLines
(cabeçalhos e rodapés repetidos; # no lugar do número que muda com a página) e text. Eles
saem das páginas e abrem o text uma vez só, para a comparação mostrar o que mudar neles.
  status: ok | no-text | no-library (falta pdfplumber) | unreadable (com detail, o motivo).
  Os dois últimos vêm sem os demais campos.
EXIT: 0 sempre que houver JSON; 2 em uso incorreto.
"""
import bisect
import collections
import json
import os
import re
import sys
from concurrent.futures import ProcessPoolExecutor


def shown_point(page, x, y):
    """Ponto do arquivo em (x, top) da página como ela é mostrada, onde estão as letras."""
    x0, y0, x1, y1 = page.page_obj.mediabox
    x, y = {90: (y - y0, x1 - x), 180: (x1 - x, y1 - y), 270: (y1 - y, x - x0)}.get(page.rotation, (x - x0, y - y0))
    return float(page.mediabox[0] + x), float(page.mediabox[1] + page.height - y)


def struck_marks(page):
    """Traços que podem riscar texto: (y, x0, x1) por altura, e (x0, x1, y0, y1) das anotações."""
    from pdfminer.pdftypes import resolve1

    marks = []
    for shape in page.lines + page.rects:
        if abs(shape["bottom"] - shape["top"]) <= 2 and shape["x1"] - shape["x0"] >= 2:
            middle = (shape["top"] + shape["bottom"]) / 2
            marks.append((middle, shape["x0"], shape["x1"]))
    marks.sort()
    notes = []
    # Direto da página: page.annots falha se qualquer anotação (um link, por exemplo) vier malformada.
    for note in resolve1(page.page_obj.annots) or []:
        note = resolve1(note) or {}
        if "StrikeOut" in str(note.get("Subtype", "")):
            # Cada quadrilátero é um trecho riscado; Rect envolve todos e pegaria texto em vigor.
            quads = [float(resolve1(v)) for v in resolve1(note.get("QuadPoints")) or []]
            if not quads or len(quads) % 8:
                x0, y0, x1, y1 = (float(resolve1(v)) for v in resolve1(note["Rect"]))
                quads = [x0, y0, x1, y0, x0, y1, x1, y1]
            for i in range(0, len(quads), 8):
                xs, tops = zip(*(shown_point(page, quads[j], quads[j + 1]) for j in range(i, i + 8, 2)))
                notes.append((min(xs), max(xs), min(tops), max(tops)))
    return marks, notes


def is_struck(char, marks, heights, notes):
    middle = (char["x0"] + char["x1"]) / 2
    # Pela linha de base: o risco passa acima dela (medido em 0,23 do corpo) e o sublinhado,
    # abaixo. A caixa da letra não serve, porque em algumas fontes ela inclui o sublinhado.
    base = char["bottom"] + char["y0"] - char["matrix"][5]
    first = bisect.bisect_left(heights, base - char["size"] * 0.5)
    last = bisect.bisect_right(heights, base - char["size"] * 0.1)
    if any(x0 - 0.5 <= middle <= x1 + 0.5 for _, x0, x1 in marks[first:last]):
        return True
    center = (char["top"] + char["bottom"]) / 2
    return any(x0 <= middle <= x1 and y0 <= center <= y1 for x0, x1, y0, y1 in notes)


def page_lines(page):
    """Linhas na ordem do arquivo, que mantém junto o texto de cada célula de tabela."""
    marks, notes = struck_marks(page)
    heights = [m[0] for m in marks]
    for char in page.chars:
        char["struck"] = is_struck(char, marks, heights, notes)
    words = page.extract_words(use_text_flow=True, extra_attrs=["struck"], x_tolerance_ratio=0.15)
    rows = []
    for word in words:
        last = rows[-1][-1] if rows else None
        same = last and abs(word["bottom"] - last["bottom"]) <= 3 and -1 <= word["x0"] - last["x1"] <= 12
        if same:
            rows[-1].append(word)
        else:
            rows.append([word])
    out = []
    for row in rows:
        text, open_mark = "", False
        for i, word in enumerate(row):
            gap = " " if i and word["x0"] - row[i - 1]["x1"] > 0.8 else ""
            if open_mark and not word["struck"]:
                text += "]"
                open_mark = False
            text += gap
            if word["struck"] and not open_mark:
                text += "[riscado: "
                open_mark = True
            text += word["text"]
        out.append((text + ("]" if open_mark else ""), row[0]["top"] / float(page.height)))
    return out


def read_pages(job):
    import pdfplumber

    path, start, stop = job
    result = []
    with pdfplumber.open(path) as document:
        for page in document.pages[start:stop]:
            result.append(page_lines(page))
            page.close()
    return result


def without_running_lines(pages):
    """Tira cabeçalho e rodapé repetidos: só mudam com a página e poluem a comparação.

    Cada número da linha precisa ser o mesmo na maioria das páginas ou acompanhar a
    numeração delas. O que fugir disso pode ser conteúdo e fica no texto.

    Limite aceito: não se diz em quais páginas cada um aparece. A lista mudaria sempre que
    o documento crescesse, e a comparação mostraria diferença onde não há.
    """
    def key(line):
        return re.sub(r"\d+", "#", line)

    def numbers(line):
        return [int(n) for n in re.findall(r"\d+", line)]

    def at_edge(at):
        return at < 0.12 or at > 0.88

    if len(pages) < 4:
        return pages, []
    seen = collections.Counter()
    for page in pages:
        seen.update({key(t) for t, at in page if at_edge(at)})
    running = {k for k, n in seen.items() if n > len(pages) / 2}
    fixed, moving = collections.Counter(), collections.Counter()
    for number, page in enumerate(pages, 1):
        lines = {t for t, at in page if at_edge(at) and key(t) in running}
        fixed.update({(key(t), i, n) for t in lines for i, n in enumerate(numbers(t))})
        moving.update({(key(t), i, n - number) for t in lines for i, n in enumerate(numbers(t))})
    kept, removed = [], set()
    for number, page in enumerate(pages, 1):
        rest, numbered = [], {}
        for place, (text, at) in enumerate(page):
            k = key(text)
            same = [fixed[k, i, n] > len(pages) / 2 for i, n in enumerate(numbers(text))]
            follows = [moving[k, i, n - number] > len(pages) / 2 for i, n in enumerate(numbers(text))]
            drop = at_edge(at) and k in running and all(a or b for a, b in zip(same, follows))
            if drop:
                fate = iter(same)
                removed.add(re.sub(r"\d+", lambda n: n.group() if next(fate) else "#", text))
            # O número da página sai uma vez só, o mais perto da borda: outro igual na mesma
            # página pode ser conteúdo.
            if drop and not all(same):
                drop = False
                if k not in numbered or abs(at - 0.5) > numbered[k][0]:
                    numbered[k] = (abs(at - 0.5), place)
            if not drop:
                rest.append((place, text, at))
        gone = {place for _, place in numbered.values()}
        kept.append([(text, at) for place, text, at in rest if place not in gone])
    return kept, sorted(removed)


def main():
    if len(sys.argv) != 2:
        print(__doc__, file=sys.stderr)
        return 2
    sys.stdout.reconfigure(encoding="utf-8", newline="\n")
    try:
        import pdfplumber
    except ImportError:
        print(json.dumps({"status": "no-library"}))
        return 0
    path = sys.argv[1]
    try:
        with pdfplumber.open(path) as document:
            total = len(document.pages)
        workers = min(4, os.cpu_count() or 1, max(1, total // 8))
        if workers == 1:
            pages = read_pages((path, 0, total))
        else:
            size = -(-total // (workers * 2))
            jobs = [(path, i, min(i + size, total)) for i in range(0, total, size)]
            with ProcessPoolExecutor(workers) as pool:
                pages = [page for block in pool.map(read_pages, jobs) for page in block]
    except Exception as error:  # PDF inválido, protegido ou fora do padrão
        print(json.dumps({"status": "unreadable", "detail": f"{type(error).__name__}: {error}"[:300]}, ensure_ascii=False))
        return 0
    blank = [n for n, page in enumerate(pages, 1) if not any(t.strip() for t, _ in page)]
    struck = [n for n, page in enumerate(pages, 1) if any("[riscado: " in t for t, _ in page)]
    pages, running = without_running_lines(pages)
    lines = [f"[cabeçalho ou rodapé: {t}]" for t in running] + [t for page in pages for t, _ in page]
    print(json.dumps({
        "status": "ok" if len(blank) < total else "no-text", "pages": total,
        "pagesWithoutText": blank, "struckPages": struck, "runningLines": running,
        "text": "\n".join(lines) + "\n",
    }, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    sys.exit(main())

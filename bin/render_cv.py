#!/usr/bin/env python3
"""Render the CV PDF from the site's own data.

Sources: _data/cv.yml (header, summary, sections), _bibliography/papers.bib
(publications), _data/socials.yml and _config.yml (header links, own name).
Layout: bin/cv.typ. Output: assets/pdf/cv.pdf, or the path given as argument.

    pip install -r bin/render_cv.requirements.txt
    python bin/render_cv.py
"""

import datetime
import json
import pathlib
import re
import sys

import bibtexparser
import rendercv_fonts
import typst
import yaml
from bibtexparser import middlewares

ROOT = pathlib.Path(__file__).resolve().parent.parent
GROUPS = {"inproceedings": "Conference Proceedings", "article": "Journal Articles"}
OTHER_GROUP = "Preprints & Manuscripts"
PUBLICATIONS_AFTER = "Research Experience"  # cv.yml section the publication list follows


def load(path):
    return yaml.safe_load((ROOT / path).read_text(encoding="utf-8"))


def clean(text):
    """Drop the BibTeX markup that shows up in titles, venues and page ranges."""
    text = re.sub(r"\\([&%_$#])", r"\1", text).replace("--", "–").replace("~", " ")
    return re.sub(r"[{}]", "", text).strip()


def publications(me):
    library = bibtexparser.parse_file(
        str(ROOT / "_bibliography/papers.bib"),
        append_middleware=[middlewares.SeparateCoAuthors(), middlewares.SplitNameParts()],
    )
    pubs = []
    for entry in library.entries:
        f = {key: field.value for key, field in entry.fields_dict.items()}

        authors = []
        for a in f.get("author", []):
            first, last = " ".join(a.first), " ".join(a.von + a.last)
            star = "*" in last  # as on the publications page: * marks equal contribution
            last = last.replace("*", "")
            is_me = last in me["last_name"] and first in me["first_name"]
            authors.append({"name": f"{first} {last}".strip(), "star": star, "me": is_me})

        year = str(f.get("year", ""))
        pages = clean(f.get("pages", "")).replace("–", "–\u2060")  # word joiner keeps a range on one line
        pp = f"pp.\u00a0{pages}" if pages else ""
        if entry.entry_type == "inproceedings":
            prefix, venue, details = "In ", clean(f.get("booktitle", "")), [year, pp]
        elif entry.entry_type == "article":
            volume = str(f.get("volume", "")) + (f"({f['number']})" if "number" in f else "")
            prefix, venue, details = "", clean(f.get("journal", "")), [f"{volume}:{pages}" if volume and pages else pp, year]
        else:
            prefix, venue, details = "", "", [clean(f.get("note", "")), year]

        # "Spotlight" + the parenthetical of "Selected as a Spotlight (top 2.2%) at ..."
        award = f.get("award_name") or f.get("award")
        aside = re.search(r"\(.*?\)", f.get("award", ""))
        if "award_name" in f and aside:
            award = f"{award} {aside.group()}"

        pubs.append(
            {
                "group": GROUPS.get(entry.entry_type, OTHER_GROUP),
                "authors": authors,
                "title": clean(f.get("title", "")),
                "prefix": prefix,
                "venue": venue,
                "details": [d for d in details if d],
                "award": award,
                "arxiv": f.get("arxiv"),
                "year": int(year or 0),
            }
        )
    pubs.sort(key=lambda p: -p["year"])  # stable: papers.bib order is kept within a year
    return [{"title": g, "items": [p for p in pubs if p["group"] == g]} for g in [*GROUPS.values(), OTHER_GROUP]]


def main():
    out = pathlib.Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "assets/pdf/cv.pdf"
    config, socials = load("_config.yml"), load("_data/socials.yml")

    links = [{"text": re.sub(r"^https?://", "", config["url"]), "url": config["url"]}]
    if socials.get("scholar_userid"):
        links.append({"text": "Google Scholar", "url": f"https://scholar.google.com/citations?user={socials['scholar_userid']}"})
    if socials.get("linkedin_username"):
        links.append({"text": "LinkedIn", "url": f"https://www.linkedin.com/in/{socials['linkedin_username']}"})

    data = {
        "cv": load("_data/cv.yml")["cv"],
        "links": links,
        "publications": publications(config["scholar"]),
        "publications_after": PUBLICATIONS_AFTER,
        "updated": datetime.date.today().strftime("%B %Y"),
    }
    out.parent.mkdir(parents=True, exist_ok=True)
    typst.compile(
        str(ROOT / "bin/cv.typ"),
        output=str(out),
        root=str(ROOT),
        font_paths=[str(p) for p in rendercv_fonts.paths_to_font_folders],
        ignore_system_fonts=True,
        sys_inputs={"data": json.dumps(data, default=str)},
    )
    print(f"Wrote {out}")


if __name__ == "__main__":
    main()

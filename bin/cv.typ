// Layout of the CV PDF. The data comes from bin/render_cv.py through sys.inputs.

#let data = json(bytes(sys.inputs.data))
#let cv = data.cv
#let accent = rgb("#12448a")
#let sep = [#h(0.4em)·#h(0.4em)]
#let get(e, key) = e.at(key, default: none)

// With top-edge 0.7em, a gap g before a line of size s puts its baseline g + 0.7s below the previous one.
#set document(title: cv.name + " – Curriculum Vitae", author: cv.name)
#set page(paper: "a4", margin: (x: 54pt, top: 49.8pt, bottom: 55.6pt))
#set text(font: ("XCharter", "Noto Sans KR"), size: 10pt, lang: "en", top-edge: 0.7em)
#set par(justify: true, leading: 5pt, spacing: 5pt)
#set list(marker: [•], indent: 3.1pt, body-indent: 4.9pt, spacing: 6.45pt)
#show link: set text(fill: accent)

// ---- building blocks -------------------------------------------------------

#let section(title) = block(above: 16.5pt, below: 12.2pt, sticky: true, {
  text(size: 12pt, smallcaps(title))
  v(13.1pt, weak: true)
  line(length: 100%, stroke: 0.4pt)
})

#let period(e) = {
  let (from, to) = (get(e, "start_date"), get(e, "end_date"))
  if from != none [#from – #if to != none [#to] else [Present]] else if get(e, "date") != none [#e.date]
}

// One cv.yml entry, drawn from whichever keys it has.
#let entry(e) = {
  if type(e) != dictionary { return par[#e] }
  if get(e, "bullet") != none { return list[#e.bullet] }
  if get(e, "label") != none { return par[*#e.label:* #get(e, "details")] }
  if get(e, "keywords") != none {
    let words = if type(e.keywords) == array { e.keywords.join(", ") } else { e.keywords }
    return par[*#get(e, "name"):* #words]
  }

  let title = ("institution", "company", "title", "name").map(k => get(e, k)).find(v => v != none)
  let degree = (get(e, "studyType"), get(e, "degree")).find(v => v != none)
  let study = if degree != none and get(e, "area") != none [#degree in #e.area] else if degree != none { degree } else { get(e, "area") }
  let lines = (study, get(e, "position"), get(e, "awarder"), get(e, "summary")).filter(v => v != none)
  let highlights = e.at("highlights", default: ())
  let bulleted = get(e, "institution") == none and get(e, "company") == none
  let when = period(e)

  block(above: 0pt, below: 15.9pt, breakable: false, {
    if title != none {
      block(below: 10.9pt, if when == none { strong[#title] } else { grid(columns: (1fr, auto), column-gutter: 1.5em, strong[#title], when) })
    }
    for l in lines { par[#l] }
    if highlights.len() > 0 {
      if bulleted { block(above: if lines.len() > 0 { 7.5pt } else { 13.9pt }, list(..highlights.map(h => [#h]))) } else { for h in highlights { par[#h] } }
    }
  })
}

#let people(authors) = {
  let names = authors.map(a => {
    let name = a.name + if a.star { "*" } else { "" }
    if a.me { strong(name) } else { name }
  })
  if names.len() < 3 { names.join(" and ") } else { names.slice(0, -1).join(", ") + [, and ] + names.last() }
}

#let arxiv(id) = link("https://arxiv.org/abs/" + id, "arXiv:" + id)

#let citation(p) = {
  let source = if p.venue != "" [#p.prefix#emph(p.venue)] else if p.arxiv != none { arxiv(p.arxiv) }
  let tail = ((source,) + p.details).filter(v => v != none)
  if p.authors.len() > 0 [#people(p.authors). ]
  [“#p.title.” ]
  if tail.len() > 0 [#tail.join(", "). ]
  if p.award != none [*#p.award*. ]
  if p.venue != "" and p.arxiv != none [#arxiv(p.arxiv).]
}

#let publications = context {
  let groups = data.publications.filter(g => g.items.len() > 0)
  let tag(g, i) = [\[#g.title.first()#(i + 1)\]]
  let widest = calc.max(..groups.map(g => measure(tag(g, g.items.len() - 1)).width))

  section("Publications")
  if groups.any(g => g.items.any(p => p.authors.any(a => a.star))) {
    v(-1.4pt)
    block(below: 22.3pt, text(size: 8pt)[\* denotes equal contribution.])
  }
  for g in groups {
    block(above: 19.45pt, below: 11.35pt, sticky: true, text(size: 12pt, weight: "bold", g.title))
    grid(
      columns: (widest, 1fr),
      column-gutter: 5pt,
      row-gutter: 8.45pt,
      align: (right, left),
      ..g.items.enumerate().map(((i, p)) => (tag(g, i), grid.cell(breakable: false, citation(p)))).flatten()
    )
  }
}

// ---- document --------------------------------------------------------------

#v(-3.1pt)
#align(center, {
  set par(leading: 7pt, justify: false)
  block(below: 10pt, text(size: 20.74pt, smallcaps(cv.name)))
  (get(cv, "label"), get(cv, "location")).filter(v => v != none).join(sep)
  if get(cv, "email") != none {
    linebreak()
    link("mailto:" + cv.email, cv.email)
    if get(cv, "permanent_email") != none [ (academic)#sep#link("mailto:" + cv.permanent_email, cv.permanent_email) (permanent)]
  }
  linebreak()
  data.links.map(l => link(l.url, l.text)).join(sep)
})

#if get(cv, "summary") != none {
  section("Summary")
  par(cv.summary.trim())
}

#let listed = false
#for (title, entries) in cv.sections {
  section(title)
  for e in entries { entry(e) }
  if title == data.publications_after {
    publications
    listed = true
  }
}
#if not listed { publications }

#v(1fr)
#align(center, text(size: 8pt, style: "italic")[Last updated: #data.updated])

// Layout for the CV; cv/cv.lua writes the calls to these functions.

#let ink = rgb("#1c1a17")
#let muted = rgb("#6d675f")
#let sans = "Open Sans"
#let serif = "Source Serif 4"

#let cv(name: "", contact: (), body) = {
  set document(title: name, author: "Jeffrey M. Girard", date: none)
  set page(
    paper: "us-letter",
    margin: (x: 0.85in, top: 0.9in, bottom: 0.9in),
    header: context if counter(page).get().first() > 1 {
      set text(font: sans, weight: "light", size: 8.5pt, fill: muted)
      [#name #h(1fr) Curriculum Vitae]
    },
    footer: context {
      set text(font: sans, weight: "light", size: 8.5pt, fill: muted)
      [Updated #datetime.today().display("[month repr:long] [year]")
        #h(1fr) Page #counter(page).display() of #counter(page).final().first()]
    },
  )
  set text(font: serif, size: 11pt, fill: ink, hyphenate: false)
  set par(leading: 0.55em, spacing: 0.55em)
  set strong(delta: 200)

  grid(
    columns: (1fr, auto),
    align: (left + horizon, right + horizon),
    text(font: sans, weight: "light", size: 28pt, name),
    text(font: sans, weight: "light", size: 9pt, fill: muted, contact.join(linebreak())),
  )
  body
}

#let section(title) = block(above: 1.8em, below: 1em, sticky: true, grid(
  columns: (auto, 1fr),
  column-gutter: 0.6em,
  align: horizon,
  text(font: sans, weight: "extrabold", size: 11pt, title),
  line(length: 100%, stroke: 0.75pt + ink),
))

#let note(body) = block(below: 1em, text(style: "italic", fill: muted, body))

#let group(title) = block(above: 1.1em, below: 0.6em, sticky: true, emph(title))

// The main line is semibold when detail lines follow it, so it reads as their heading.
// With `inline: true` the first detail line follows the main line after a dash.
#let entry(what, when: none, where: (), lines: (), inline: false) = {
  let detail(body) = if body != none { text(fill: muted, body) }
  let head = if inline and lines.len() > 0 {
    [#what #detail[– #lines.first()]]
  } else if lines.len() > 0 { text(weight: "semibold", what) } else { what }
  let rest = if inline { lines.slice(calc.min(1, lines.len())) } else { lines }
  block(above: if rest.len() > 0 { 0.8em } else { 0.55em }, breakable: false, grid(
    columns: (1fr, auto),
    column-gutter: 1.2em,
    align: (left, right),
    row-gutter: 0.45em,
    head, detail(when),
    ..rest.enumerate().map(((i, l)) => (
      pad(left: 1em, detail(l)), detail(where.at(i, default: none)),
    )).flatten(),
  ))
}

#let pubs(items) = {
  set enum(numbering: n => text(fill: muted)[#n.], indent: 0pt, body-indent: 0.7em, spacing: 0.75em)
  enum(..items)
}

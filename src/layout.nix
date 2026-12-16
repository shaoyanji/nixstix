{ dsl, home ? "/" }:
let
  inherit (dsl) el nav;
  repo = "https://github.com/shaoyanji/nixstix";
  shell = children:
    el "div" { class = "page-shell"; } [
      (el "a" { class = "skip"; href = "#main"; } "Skip to content")
      (el "header" { class = "site-header"; } [
        (el "a" { class = "brand"; href = home; } "nixstix")
        (nav { })
        (el "a" { class = "source"; href = repo; } "GitHub ↗")
      ])
      (el "main" { id = "main"; } children)
      (el "footer" { } [
        (el "span" { } "Built with nixstix")
        (el "a" { href = "${repo}/blob/master/LICENSE"; } "MIT License")
      ])
    ];
in
{
  inherit shell;
  article = { page, content, ... }:
    shell (el "article" { class = "content"; } [
      (el "h1" { } page.title)
      content
    ]);
}

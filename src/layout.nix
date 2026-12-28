{ dsl, home ? "/" }:
let
  inherit (dsl) nav;
  inherit (dsl.tags) a div footer h1 header main article span;
  repo = "https://github.com/shaoyanji/nixstix";
  shell = children:
    div { class = "page-shell"; } [
      (a { class = "skip"; href = "#main"; } "Skip to content")
      (header { class = "site-header"; } [
        (a { class = "brand"; href = home; } "nixstix")
        (nav { })
        (a { class = "source"; href = repo; } "GitHub ↗")
      ])
      (main { id = "main"; } children)
      (footer [
        (span "Built with nixstix")
        (a { href = "${repo}/blob/master/LICENSE"; } "MIT License")
      ])
    ];
in
{
  inherit shell;
  article = { page, content, ... }:
    shell (article { class = "content"; } [
      (h1 page.title)
      content
    ]);
}

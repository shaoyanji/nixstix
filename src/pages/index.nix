{ dsl }:
let
  inherit (dsl) el page stylesheet;
  layout = import ../layout.nix { inherit dsl; };
in
page {
  title = "Nixstix";
  navLabel = "Home";
  navOrder = 10;
  description = "Generate a static site from Markdown and Nix. Preview it locally and publish the same HTML anywhere.";
  head = [ (stylesheet "/assets/site.css") ];
  body = layout.shell [
    (el "section" { class = "hero"; } [
      (el "div" { } [
        (el "h1" { } [
          "Static sites,"
          (el "br" { } [])
          "built with "
          (el "em" { } "Nix.")
        ])
        (el "p" { } "Write pages in Markdown, compose layouts in Nix, and build a directory of plain HTML you can host anywhere.")
        (el "div" { class = "actions"; } [
          (el "a" { href = "/guide/"; class = "button"; } "Get started →")
          (el "a" { href = "/reference/"; } "Library reference")
        ])
      ])
      (el "img" {
        src = "/assets/press.webp";
        alt = "An orange printing press turning code into a web page.";
        width = 1280;
        height = 853;
      } [])
    ])
    (el "section" { class = "start"; } [
      (el "div" { } [
        (el "h2" { } "Quick start")
        (el "p" { } "With Nix flakes enabled, create a two-page site and preview it locally.")
      ])
      (el "pre" { } [
        (el "code" { } ''
          nix flake new -t github:shaoyanji/nixstix my-site
          cd my-site
          nix run
        '')
      ])
    ])
  ];
}

{ dsl }:
let
  inherit (dsl) page stylesheet;
  inherit (dsl.tags) a br code div em h1 h2 img p pre section;
  layout = import ../layout.nix { inherit dsl; };
in
page {
  title = "Nixstix";
  navLabel = "Home";
  navOrder = 10;
  description = "Generate a static site from Markdown and Nix. Preview it locally and publish the same HTML anywhere.";
  head = [ (stylesheet "/assets/site.css") ];
  body = layout.shell [
    (section { class = "hero"; } [
      (div [
        (h1 [
          "Static sites,"
          br
          "built with "
          (em "Nix.")
        ])
        (p "Write pages in Markdown, compose layouts in Nix, and build a directory of plain HTML you can host anywhere.")
        (div { class = "actions"; } [
          (a { href = "/guide/"; class = "button"; } "Get started →")
          (a { href = "/reference/"; } "Library reference")
        ])
      ])
      (img {
        src = "/assets/press.webp";
        alt = "An orange printing press turning code into a web page.";
        width = 1280;
        height = 853;
      })
    ])
    (section { class = "start"; } [
      (div [
        (h2 "Quick start")
        (p "With Nix flakes enabled, create a two-page site and preview it locally.")
      ])
      (pre [
        (code ''
          nix flake new -t github:shaoyanji/nixstix my-site
          cd my-site
          nix run
        '')
      ])
    ])
  ];
}

{ dsl, stylesheetHref ? "/assets/site.css", standalone ? false }:
let
  inherit (dsl) page stylesheet;
  inherit (dsl.tags) a article code details h1 h2 p pre summary;
  route = "experiments/htmlexpv1/index.html";
  layout = import ../layout.nix {
    inherit dsl;
    home = if standalone then "/${route}" else "/";
  };
  link = a { href = "https://nixos.org/"; } "Visit Nix";
in
page {
  title = "The Nix DSL";
  navLabel = "Nix DSL";
  navOrder = 40;
  inherit route;
  description = "Write a page in Nix and see how elements, text and attributes become HTML.";
  head = [ (stylesheet stylesheetHref) ];
  body = layout.shell (article { class = "content"; } [
    (h1 "The Nix DSL")
    (p [
      "Use a Nix module when you want to generate elements from data or share part of a layout. "
      "This page uses the same constructors as the example below."
    ])
    (h2 "Build a link")
    (pre (code ''
      dsl.el "a" { href = "https://nixos.org/"; } "Visit Nix"
    ''))
    (p [ "Rendered output · " link ])
    (h2 "Compose a page")
    (pre (code ''
      { dsl }:
      dsl.page {
        title = "Resources";
        route = "/resources/";
        body = [
          (dsl.nav { })
          (dsl.el "h1" { } "Resources")
          (dsl.el "a" { href = "https://nixos.org/"; } "Visit Nix")
        ];
      }
    ''))
    (p [
      "Save this as " (code "resources.nix") " beside your flake. Append "
      (code "++ [ (import ./resources.nix { inherit (lib) dsl; }) ]")
      " to the list returned by " (code "lib.content.pages") "."
    ])
    (h2 "Text and attributes")
    (p "Strings are escaped, so a literal <strong> stays visible. Set an attribute to true to include it by name, or false or null to omit it.")
    (details [
      (summary "When should I use raw HTML?")
      (p [
        "Use " (code "dsl.raw") " only for trusted snippets. It inserts your string verbatim."
      ])
    ])
  ]);
}

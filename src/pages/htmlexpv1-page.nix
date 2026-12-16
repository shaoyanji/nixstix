{ dsl, stylesheetHref ? "/assets/site.css", standalone ? false }:
let
  inherit (dsl) el page stylesheet;
  route = "experiments/htmlexpv1/index.html";
  layout = import ../layout.nix {
    inherit dsl;
    home = if standalone then "/${route}" else "/";
  };
  link = el "a" { href = "https://nixos.org/"; } "Visit Nix";
in
page {
  title = "The Nix DSL";
  navLabel = "Nix DSL";
  navOrder = 40;
  inherit route;
  description = "Write a page in Nix and see how elements, text and attributes become HTML.";
  head = [ (stylesheet stylesheetHref) ];
  body = layout.shell (el "article" { class = "content"; } [
    (el "h1" { } "The Nix DSL")
    (el "p" { } [
      "Use a Nix module when you want to generate elements from data or share part of a layout. "
      "This page uses the same constructors as the example below."
    ])
    (el "h2" { } "Build a link")
    (el "pre" { } (el "code" { } ''
      dsl.el "a" { href = "https://nixos.org/"; } "Visit Nix"
    ''))
    (el "p" { } [ "Rendered output · " link ])
    (el "h2" { } "Compose a page")
    (el "pre" { } (el "code" { } ''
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
    (el "p" { } [
      "Save this as " (el "code" { } "resources.nix") " beside your flake. Append "
      (el "code" { } "++ [ (import ./resources.nix { inherit (lib) dsl; }) ]")
      " to the list returned by " (el "code" { } "lib.content.pages") "."
    ])
    (el "h2" { } "Text and attributes")
    (el "p" { } "Strings are escaped, so a literal <strong> stays visible. Set an attribute to true to include it by name, or false or null to omit it.")
    (el "details" { } [
      (el "summary" { } "When should I use raw HTML?")
      (el "p" { } [
        "Use " (el "code" { } "dsl.raw") " only for trusted snippets. It inserts your string verbatim."
      ])
    ])
  ]);
}

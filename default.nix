{ pkgs ? import <nixpkgs> {} }:
let
  inherit (pkgs) lib;
  dsl = import ./lib/dsl.nix { inherit (pkgs) lib; };
  markdown = import ./lib/markdown.nix { inherit pkgs; };
  content = import ./lib/content.nix { inherit (pkgs) lib; inherit dsl markdown; };
  site = import ./lib/site.nix { inherit pkgs; };

  homePage = import ./src/pages/index.nix { inherit dsl; };
  reference = import ./src/readme.nix { inherit pkgs; standalone = false; };

  experimentPage = import ./src/pages/htmlexpv1-page.nix {
    inherit dsl;
    stylesheetHref = "/assets/site.css";
  };

  # Every markdown file under src/content is a page; nothing here names them.
  pages = lib.pipe {
    dir = ./src/content;
    layout = (import ./src/layout.nix { inherit dsl; }).article;
    site = { title = "nixstix"; };
    head = [ (dsl.stylesheet "/assets/site.css") ];
  } [
    content.pages
    (contentPages: [
      homePage
      reference
      experimentPage
    ] ++ contentPages)
  ];
in
site.buildSite {
  name = "nixstix";
  inherit pages;
  assets = [
    ./assets
  ];
}

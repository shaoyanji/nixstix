{ pkgs ? import <nixpkgs> {}, standalone ? true }:
let
  dsl = import ../lib/dsl.nix { inherit (pkgs) lib; };
  markdown = import ../lib/markdown.nix { inherit pkgs; };
  site = import ../lib/site.nix { inherit pkgs; };
  layout = import ./layout.nix { inherit dsl; };
  page = dsl.page {
    title = if standalone then "Nixstix" else "Library reference";
    route = if standalone then "/" else "/reference/";
    navLabel = "Reference";
    navOrder = 50;
    head = [ (dsl.stylesheet "/assets/site.css") ];
    body = layout.shell (dsl.el "article" { class = "content"; } [
      (dsl.markdown (markdown.fromFile ../README.md))
    ]);
  };
in
if standalone then site.buildSite {
  name = "nixstix-readme";
  pages = [ page ];
  assets = [ { source = ../assets/site.css; target = "assets/site.css"; } ];
} else page

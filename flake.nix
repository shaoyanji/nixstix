{
  description = "nixstix — build static sites with Markdown and Nix";
  # Pinned to a rev, not the `nixpkgs` registry alias: a registry alias resolves
  # through whatever channel the consumer's machine points at, so the same flake
  # input built a different tree per host.
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/9b008d60392981ad674e04016d25619281550a9d";
    flake-utils.url = "github:numtide/flake-utils";
  };

  outputs = { self, nixpkgs, flake-utils }:
    flake-utils.lib.eachDefaultSystem (system:
      let
        pkgs = import nixpkgs { inherit system; };

        dsl = import ./lib/dsl.nix { inherit (pkgs) lib; };
        markdown = import ./lib/markdown.nix { inherit pkgs; };
        site = import ./lib/site.nix { inherit pkgs; };
        content = import ./lib/content.nix { inherit (pkgs) lib; inherit dsl markdown; };

        defaultSite = import ./default.nix { inherit pkgs; };
        readmeSite = import ./src/readme.nix { inherit pkgs; };
        htmlExperiment = import ./src/htmlexpv1.nix { inherit pkgs; };

        # The surface another flake consumes: `nixstix.lib.${system}.*`.
        lib = {
          inherit content dsl markdown site;
          render = import ./lib/render.nix { inherit (pkgs) lib; };
          data = import ./lib/data.nix { };
        };
      in
      {
        inherit lib;

        packages = {
          default = defaultSite;
          readme = readmeSite;
          htmlexp = htmlExperiment;
        };

        apps.default = site.serve { } defaultSite;
        devShells.default = import ./shell.nix { inherit pkgs; };

        checks =
          {
            default-build = defaultSite;
            htmlexp = htmlExperiment;
            starter = ((import ./templates/default/flake.nix).outputs {
              nixstix = self;
            }).checks.${system}.links;
            multipage = pkgs.runCommand "nixstix-multipage-check" { } ''
              test -f ${defaultSite}/index.html
              test -f ${defaultSite}/experiments/htmlexpv1/index.html
              grep -q "<title>Nixstix</title>" ${defaultSite}/index.html
              grep -q 'href=/guide/>' ${defaultSite}/index.html
              grep -q '<h1>The Nix DSL</h1>' ${defaultSite}/experiments/htmlexpv1/index.html
              grep -q '<h1>nixstix</h1>' ${defaultSite}/reference/index.html
              touch $out
            '';
            readme = pkgs.runCommand "nixstix-readme-check" { } ''
              test -f ${readmeSite}/index.html
              grep -q "<title>Nixstix</title>" ${readmeSite}/index.html
              grep -q "small static site generator written in Nix" ${readmeSite}/index.html
              grep -q "/assets/site.css" ${readmeSite}/index.html
              touch $out
            '';
            default-links = site.checkLinks { name = "nixstix"; } defaultSite;
            readme-links = site.checkLinks { name = "readme"; } readmeSite;
            htmlexp-links = site.checkLinks { name = "htmlexp"; } htmlExperiment;
            # The nav is derived from the pages: order, labels and the current
            # page's marker all come from the index, not from the page text.
            default-nav = pkgs.runCommand "nixstix-default-nav" { } ''
              grep -Fq '<nav aria-label=Primary><a href=/ aria-current=page>Home</a><a href=/guide/>Guide</a><a href=/guide/content-directory/>Markdown</a><a href=/experiments/htmlexpv1/>Nix DSL</a><a href=/reference/>Reference</a><a href=/overview/>Publishing</a></nav>' ${defaultSite}/index.html
              grep -Fq '<a href=/overview/ aria-current=page>Publishing</a>' ${defaultSite}/overview/index.html
              touch $out
            '';
            # The content step: path -> route, frontmatter -> page facts, and the
            # frontmatter never reaches the output.
            content-routes = pkgs.runCommand "nixstix-content-routes" { } ''
              test -f ${defaultSite}/overview/index.html
              test -f ${defaultSite}/guide/content-directory/index.html
              test -f ${defaultSite}/guide/index.html
              grep -q '<title>Publishing</title>' ${defaultSite}/overview/index.html
              grep -q '<title>Content directory</title>' ${defaultSite}/guide/content-directory/index.html
              grep -q '<h1>Publishing</h1>' ${defaultSite}/overview/index.html
              if grep -q 'navOrder\|title: Publishing' ${defaultSite}/overview/index.html; then
                echo 'frontmatter leaked into the page' >&2
                exit 1
              fi
              # An underscore marks a partial: read as content, never routed.
              if [ -e ${defaultSite}/_partial/index.html ]; then
                echo 'a _ partial became a page' >&2
                exit 1
              fi
              touch $out
            '';
            # Every page rendered in a text browser at a phone width and a desk
            # width. This is a text render, not a pixel-layout measurement: it
            # proves the body parses and survives a narrow viewport, not that
            # the CSS reflows.
            pages-render = pkgs.runCommand "nixstix-pages-render" {
              nativeBuildInputs = [ pkgs.lynx ];
            } ''
              export HOME=$(mktemp -d)
              shopt -s globstar nullglob
              for f in ${defaultSite}/**/*.html; do
                page="''${f#${defaultSite}/}"
                test "$(grep -o '<h1>' "$f" | wc -l)" -eq 1
                heading=$(sed -n 's:.*<h1>\([^<]*\)</h1>.*:\1:p' "$f")
                grep -q '<title>' "$f" || {
                  echo "no title in $page" >&2
                  exit 1
                }
                # The viewport tag is what makes a narrow width narrow at all.
                grep -q 'name=viewport' "$f" || {
                  echo "no viewport meta in $page" >&2
                  exit 1
                }
                for width in 40 120; do
                  lynx -dump -nolist -force_html -width=$width "file://$f" > "dump-$width.txt"
                  test -s "dump-$width.txt" || {
                    echo "empty render at width $width in $page" >&2
                    exit 1
                  }
                  if [ -n "$heading" ]; then
                    grep -Fq "$heading" "dump-$width.txt" || {
                      echo "heading missing at width $width in $page" >&2
                      exit 1
                    }
                  fi
                done
              done
              touch $out
            '';
            # Route and frontmatter rules, pure: no build, no files.
            content-pure =
              assert content.routeOf "index.md" == "/";
              assert content.routeOf "overview.md" == "/overview/";
              assert content.routeOf "guide/intro.md" == "/guide/intro/";
              assert content.routeOf "guide/index.md" == "/guide/";
              assert (content.splitFrontmatter "---\ntitle: X\nnavOrder: 3\nshowInNav: false\n---\nbody").meta == {
                title = "X";
                navOrder = 3;
                showInNav = false;
              };
              assert (content.splitFrontmatter "---\ntitle: X\n---\nbody").body == "body";
              assert (content.splitFrontmatter "---\ntitle: 2026\n---\nbody").meta.title == "2026";
              assert !(builtins.tryEval (content.splitFrontmatter "---\ntitle: X\ntitle: Y\n---\nbody").meta).success;
              assert (content.splitFrontmatter "no frontmatter").meta == { };
              assert (content.splitFrontmatter "---\ntitle: unterminated\n").meta == null;
              pkgs.runCommand "nixstix-content-pure" { } ''
                echo "content routing and frontmatter hold" > $out
              '';
            # Generated tag constructors equal their `el` spellings.
            dsl-tags =
              let
                t = dsl.tags;
              in
              assert t.ul [ (t.li "a") ] == dsl.el "ul" {} [ (dsl.el "li" {} "a") ];
              assert t.p "x" == dsl.el "p" {} "x";
              assert t.a { href = "/x"; } "y" == dsl.el "a" { href = "/x"; } "y";
              assert t.div null [ "z" ] == dsl.el "div" {} [ "z" ];
              assert lib.render.renderNode (t.img { src = "/x.png"; }) == "<img src=/x.png>";
              assert lib.render.renderNode t.br == "<br>";
              pkgs.runCommand "nixstix-dsl-tags" { } ''
                echo "generated tags match el" > $out
              '';
            # Attribute and text escaping, on the pure renderer.
            render-escape =
              assert lib.render.renderNode (dsl.el "br" {} []) == "<br>";
              assert pkgs.lib.hasInfix ''href=/style.css'' (lib.render.renderPage (dsl.page {
                title = "Style";
                head = [ (dsl.stylesheet "/style.css") ];
                body = [];
              }));
              assert lib.render.escapeHtml "<a href=\"x\">&'" == "&lt;a href=&quot;x&quot;&gt;&amp;&#39;";
              assert lib.render.renderAttrs { disabled = true; hidden = false; title = "a&b"; } == " disabled title=\"a&amp;b\"";
              assert !(builtins.tryEval (lib.render.renderNode { type = "bogus"; })).success;
              # Attribute quoting: bare when HTML5 allows it, quoted otherwise.
              assert lib.render.renderAttrs { class = "box"; } == " class=box";
              assert lib.render.renderAttrs { title = "a b"; } == " title=\"a b\"";
              assert lib.render.renderAttrs { title = ""; } == " title=\"\"";
              assert lib.render.renderAttrs { href = "/x/"; } == " href=/x/";
              assert lib.render.renderNode (dsl.el "link" { href = "/x/"; } []) == "<link href=\"/x/\">";
              # Optional end tags: only where HTML5 implies them.
              assert lib.render.renderNode (dsl.tags.ul [ (dsl.tags.li "a") (dsl.tags.li "b") ])
                == "<ul><li>a<li>b</ul>";
              assert lib.render.renderNode (dsl.tags.div [ (dsl.tags.p "a") (dsl.tags.ul [ (dsl.tags.li "b") ]) ])
                == "<div><p>a<ul><li>b</ul></div>";
              assert lib.render.renderNode (dsl.tags.p "a") == "<p>a</p>";
              assert lib.render.renderNode (dsl.tags.a [ (dsl.tags.p "a") ]) == "<a><p>a</p></a>";
              assert lib.render.renderNode (dsl.tags.div [ (dsl.tags.p "a") (dsl.tags.span "b") ])
                == "<div><p>a</p><span>b</span></div>";
              assert (let html = lib.render.renderPage (dsl.page { title = "T"; body = [ "x" ]; });
                in html == "<!doctype html><html lang=en><meta charset=utf-8><meta name=viewport content=\"width=device-width, initial-scale=1\"><title>T</title><body>x");
              pkgs.runCommand "nixstix-render-escape" { } ''
                echo "escaping and attribute rendering hold" > $out
              '';
          } // import ./tests/publishing.nix { inherit pkgs lib; };
      }) // {
        templates.default = {
          path = ./templates/default;
          description = "Two Markdown pages, a stylesheet, local preview and link checks";
        };
      };
}

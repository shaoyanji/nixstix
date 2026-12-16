{ pkgs, lib }:
let
  inherit (lib) dsl markdown site;
  basePath = "/docs/manual/";
  siteUrl = "https://example.org";
  page = route: dsl.page {
    inherit route;
    title = "Test";
    body = [];
  };
  published = site.buildSite {
    inherit basePath siteUrl;
    pages = [
      (dsl.page {
        title = "Home";
        head = [ (dsl.stylesheet "/site.css") ];
        body = [
          (dsl.nav { })
          (dsl.el "a" { href = "/guide/?q=1#main"; } "Guide")
          (dsl.markdown (markdown.fromText ''
            [Guide](/guide/) [External](//example.org/) [Home](/)
            ![Image](/press.webp)
          ''))
        ];
      })
      (dsl.page {
        title = "Guide";
        route = "/guide/";
        showInNav = false;
        body = dsl.el "main" { id = "main"; } (dsl.el "a" { href = "../"; } "Home");
      })
      (page "space here")
    ];
    assets = [ { source = ../assets; target = "."; } ];
  };
  fails = args: !(builtins.tryEval (site.buildSite args)).success;
in
{
  publishing-links = site.checkLinks { inherit basePath; name = "publishing"; } published;

  content-headings =
    let
      document = route: text: dsl.page {
        inherit route;
        title = "Example";
        body = lib.content.defaultLayout {
          page.title = "Example";
          site = { };
          content = dsl.markdown (markdown.fromText text);
        };
      };
      output = site.buildSite {
        pages = [
          (document "/" "\n    # comment")
          (document "/heading/" "\n   # Heading")
        ];
      };
    in
    pkgs.runCommand "nixstix-content-headings" { } ''
      grep -Fq '<h1>Example</h1><pre><code># comment' ${output}/index.html
      grep -Fq '<h1>Heading</h1>' ${output}/heading/index.html
      test "$(grep -o '<h1>' ${output}/heading/index.html | wc -l)" -eq 1
      touch "$out"
    '';

  document-base = pkgs.runCommand "nixstix-document-base" { } ''
    mkdir -p site/guide site/assets
    touch site/assets/image.png
    echo '<base href="../assets/"><base href="/ignored/"><img src="image.png">' > site/guide/index.html
    ${pkgs.python3}/bin/python3 ${../lib/check-links.py} site /manual
    mv site/{assets,guide}/image.png
    if ${pkgs.python3}/bin/python3 ${../lib/check-links.py} site /manual 2> errors; then
      exit 1
    fi
    grep -Fq 'broken link: guide/index.html -> image.png' errors
    touch "$out"
  '';

  publishing = pkgs.runCommand "nixstix-publishing" { } ''
    cd ${published}
    grep -Fq 'href="/docs/manual/site.css"' index.html
    grep -Fq 'href="/docs/manual/guide/?q=1#main"' index.html
    grep -Fq 'href="/docs/manual/guide/"' index.html
    grep -Fq 'href="//example.org/"' index.html
    grep -Fq 'src="/docs/manual/press.webp"' index.html
    grep -Fq 'href="/docs/manual/space%20here/"' index.html
    grep -Fq '<link rel="canonical" href="https://example.org/docs/manual/guide/">' guide/index.html
    grep -Fq '<loc>https://example.org/docs/manual/guide/</loc>' sitemap.xml
    grep -Fxq 'Sitemap: https://example.org/docs/manual/sitemap.xml' robots.txt
    touch "$out"
  '';

  invalid-outputs =
    assert fails { pages = [ (page "/guide/") (page "guide/index.html") ]; };
    assert fails { pages = [ (page "../guide/") ]; };
    assert fails { pages = [ (page "/") ]; basePath = "/docs/../"; };
    assert fails { pages = [ (page "sitemap.xml") ]; inherit siteUrl; };
    pkgs.runCommand "nixstix-invalid-outputs" { } ''
      mkdir -p site/empty
      echo '<a href="empty/">empty</a><img src="missing.png"><a href="/outside/">outside</a>' > site/index.html
      if ${pkgs.python3}/bin/python3 ${../lib/check-links.py} site /manual 2> errors; then
        echo "link checker accepted missing targets" >&2
        exit 1
      fi
      grep -Fq 'broken link: index.html -> empty/' errors
      grep -Fq 'broken link: index.html -> missing.png' errors
      grep -Fq 'link outside /manual: index.html -> /outside/' errors
      touch "$out"
    '';
}

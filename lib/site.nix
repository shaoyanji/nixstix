{ pkgs }:
let
  lib = pkgs.lib;
  render = import ./render.nix { inherit lib; };
  markdown = import ./markdown.nix { inherit pkgs; };

  outputPath = path:
    if lib.any (part: builtins.elem part [ "" "." ".." ]) (lib.splitString "/" path)
      || builtins.match ".*[?#\\\\[:cntrl:]].*" path != null
    then throw "nixstix: invalid output path '${path}'"
    else path;

  normalizeRoute = route:
    let
      cleaned = lib.removePrefix "/" route;
    in
    outputPath (
      if cleaned == "" || lib.hasSuffix "/" cleaned then "${cleaned}index.html"
      else if builtins.match ".*\\.[^/]+" cleaned != null then cleaned
      else "${cleaned}/index.html"
    );

  normalizeBase = base:
    let path = lib.removeSuffix "/" base;
    in
    if path == "" then ""
    else if builtins.match "/[a-zA-Z0-9._~/-]+" path == null
    then throw "nixstix: basePath must be a root-relative path, got '${base}'"
    else "/" + outputPath (lib.removePrefix "/" path);

  hrefOf = route:
    let
      normalized = normalizeRoute route;
      pretty =
        if normalized == "index.html" then ""
        else if lib.hasSuffix "/index.html" normalized then lib.removeSuffix "index.html" normalized
        else normalized;
    in
    "/" + lib.concatMapStringsSep "/" lib.escapeURL (lib.splitString "/" pretty);

  navOf = pages:
    lib.pipe pages [
      (lib.filter (p: p.showInNav))
      (map (p: {
        href = hrefOf p.route;
        label = p.navLabel;
        order = p.navOrder;
      }))
      (lib.sort (a: b: a.order < b.order))
    ];

  writeSegment = segment:
    if segment ? file
    then "cat ${segment.file}"
    else "printf '%s' ${lib.escapeShellArg segment.str}";

  writePageCommand = { basePath, entries, canonical }: page:
    let
      segments = render.pageSegments {
        markdownHtml = markdown.toHtmlAt basePath;
        inherit basePath;
        canonical = canonical page;
        nav = {
          inherit entries;
          currentHref = hrefOf page.route;
        };
      } page;
    in
    ''
      target="$out/"${lib.escapeShellArg (normalizeRoute page.route)}
      mkdir -p "$(dirname "$target")"
      {
        ${lib.concatMapStringsSep "\n" writeSegment segments}
      } > "$target"
    '';

  copyAssetCommand = asset:
    let
      source = asset.source or asset;
      target = asset.target or (builtins.baseNameOf (toString source));
      dest = if target == "." || target == "" then "." else outputPath (lib.removeSuffix "/" target);
    in
    ''
      source=${lib.escapeShellArg "${source}"}
      target="$out/"${lib.escapeShellArg dest}
      if test -d "$source"; then
        mkdir -p "$target"
        cp -RL --update=none-fail "$source/." "$target/"
      else
        mkdir -p "$(dirname "$target")"
        cp -T --update=none-fail "$source" "$target"
      fi
    '';

  sitemap = canonical: pages: ''
    <?xml version="1.0" encoding="UTF-8"?>
    <urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">
    ${lib.concatMapStringsSep "\n" (page: "  <url><loc>${render.escapeHtml (canonical page)}</loc></url>") pages}
    </urlset>
  '';
in
{
  buildSite = {
    name ? "nixstix-site",
    pages,
    assets ? [],
    basePath ? "",
    siteUrl ? null,
  }:
    let
      base = normalizeBase basePath;
      origin = if siteUrl == null then null else lib.removeSuffix "/" siteUrl;
      canonical = page: if origin == null then null else origin + base + hrefOf page.route;
      paths = map (page: normalizeRoute page.route) pages
        ++ lib.optionals (origin != null) [ "sitemap.xml" "robots.txt" ];
      duplicates = lib.attrNames (lib.filterAttrs (_: group: builtins.length group > 1) (lib.groupBy lib.id paths));
      writePage = writePageCommand {
        inherit canonical;
        entries = navOf pages;
        basePath = base;
      };
    in
    assert builtins.seq base true;
    if origin != null && builtins.match "https?://[a-zA-Z0-9.-]+(:[0-9]+)?" origin == null
    then throw "nixstix: siteUrl must be an HTTP(S) origin. Set basePath for a subdirectory."
    else if duplicates != []
    then throw "nixstix: duplicate output paths: ${lib.concatStringsSep ", " duplicates}"
    else pkgs.runCommand name { } ''
      mkdir -p "$out"
      ${lib.concatMapStringsSep "\n" writePage pages}
      ${lib.optionalString (origin != null) ''
        printf '%s' ${lib.escapeShellArg (sitemap canonical pages)} > "$out/sitemap.xml"
        printf '%s\n' ${lib.escapeShellArg "Sitemap: ${origin}${base}/sitemap.xml"} > "$out/robots.txt"
      ''}
      ${lib.concatMapStringsSep "\n" copyAssetCommand assets}
    '';

  inherit (render) escapeHtml;
  routes = pages: map (p: normalizeRoute p.route) pages;
  nav = navOf;

  checkLinks = { name ? "site", basePath ? "" }: site:
    pkgs.runCommand "${name}-links" { } ''
      ${pkgs.python3}/bin/python3 ${./check-links.py} ${site} ${lib.escapeShellArg (normalizeBase basePath)}
      touch "$out"
    '';

  serve = { basePath ? "" }: site:
    let
      base = normalizeBase basePath;
      root = if base == "" then site else pkgs.linkFarm "nixstix-preview" [
        { name = lib.removePrefix "/" base; path = site; }
      ];
    in
    {
      type = "app";
      program = "${pkgs.writeShellScript "nixstix-serve" ''
        set -eu
        port="''${PORT:-8000}"
        echo "Serving http://127.0.0.1:$port${base}/"
        exec ${pkgs.python3}/bin/python3 -m http.server --bind 127.0.0.1 "$port" --directory ${root}
      ''}";
      meta.description = "Serve the built site on 127.0.0.1:8000 (PORT overrides)";
    };
}

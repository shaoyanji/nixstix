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
    lib.pipe route [
      normalizeRoute
      (path:
        if path == "index.html" then ""
        else if lib.hasSuffix "/index.html" path then lib.removeSuffix "index.html" path
        else path)
      (lib.splitString "/")
      (lib.concatMapStringsSep "/" lib.escapeURL)
      (path: "/" + path)
    ];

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

  # Adjacent string segments are joined so each run costs one printf; a file
  # segment ends the current run.
  mergeSegments = lib.foldl'
    (acc: segment:
      let
        last = if acc == [] then null else lib.last acc;
      in
      if segment ? str && last != null && last ? str
      then lib.init acc ++ [ { str = last.str + segment.str; } ]
      else acc ++ [ segment ])
    [];

  writeSegment = segment:
    if segment ? file
    then "cat ${segment.file}"
    else "printf '%s' ${lib.escapeShellArg segment.str}";

  pageSegmentsWith = { markdownHtml, basePath, entries, canonical }: page:
    render.pageSegments {
      inherit markdownHtml basePath;
      canonical = canonical page;
      nav = {
        inherit entries;
        currentHref = hrefOf page.route;
      };
    } page;

  writePageCommand = { markdownHtml, basePath, entries, canonical }: page:
    let
      segments = pageSegmentsWith { inherit markdownHtml basePath entries canonical; } page;
    in
    ''
      target="$out/"${lib.escapeShellArg (normalizeRoute page.route)}
      mkdir -p "$(dirname "$target")"
      {
        ${lib.concatMapStringsSep "\n" writeSegment (mergeSegments segments)}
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
      entries = navOf pages;
      segmentArgs = markdownHtml: {
        inherit canonical entries markdownHtml;
        basePath = base;
      };
      # Pass 1 renders with a collecting markdownHtml to find every markdown
      # source; pass 2 points each source at its file in one shared derivation.
      markdownSpecs = (
        lib.concatMap
          (page: lib.concatMap (segment: lib.optional (segment ? file) segment.file)
            (pageSegmentsWith (segmentArgs lib.id) page))
          pages);
      markdownBatch = markdown.toHtmlBatchAt base markdownSpecs;
      writePage = writePageCommand (segmentArgs (spec: "${markdownBatch}/${markdown.keyOf spec}.html"));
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

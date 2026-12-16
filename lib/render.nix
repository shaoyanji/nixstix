{ lib }:
let
  escapeHtml = value:
    lib.replaceStrings
    [ "&" "<" ">" "\"" "'" ]
    [ "&amp;" "&lt;" "&gt;" "&quot;" "&#39;" ]
    (builtins.toString value);

  renderAttrs = attrs:
    lib.concatStrings (
      lib.mapAttrsToList
        (name: value:
          if value == null || value == false then ""
          else if value == true then " ${name}"
          else " ${name}=\"${escapeHtml value}\"")
        attrs
    );

  voidElements = [
    "area" "base" "br" "col" "embed" "hr" "img" "input" "link" "meta"
    "param" "source" "track" "wbr"
  ];

  stringContext = {
    basePath = "";
    nav = null;
    markdownHtml = _: throw "nixstix.render: markdown requires site.buildSite";
  };

  asString = segments:
    lib.concatMapStrings
      (segment: segment.str or (throw "nixstix.render: markdown requires a build step"))
      segments;
in
rec {
  inherit escapeHtml renderAttrs;

  prefix = ctx: path:
    if lib.hasPrefix "/" path && !(lib.hasPrefix "//" path)
    then (ctx.basePath or "") + path
    else path;

  navSegments = ctx: node:
    let
      nav = ctx.nav;
      link = entry:
        "<a href=\"${escapeHtml (prefix ctx entry.href)}\""
        + lib.optionalString (entry.href == nav.currentHref) " aria-current=\"page\""
        + ">${escapeHtml entry.label}</a>";
    in
    if nav == null then []
    else [{
      str = "<nav aria-label=\"${escapeHtml (node.label or "Primary")}\">"
        + lib.concatMapStrings link nav.entries + "</nav>";
    }];

  # Keep markdown as file segments until the builder assembles the page.
  segmentsOf = ctx: node:
    if node == null then []
    else if node.type == "markdown" then [ { file = ctx.markdownHtml node.spec; } ]
    else if node.type == "nav" then navSegments ctx node
    else if node.type == "text" then [ { str = escapeHtml node.value; } ]
    else if node.type == "raw" then [ { str = node.value; } ]
    else if node.type == "stylesheet" then
      [ { str = "<link rel=\"stylesheet\" href=\"${escapeHtml (prefix ctx node.href)}\"${renderAttrs node.attrs}>"; } ]
    else if node.type == "script" then
      [ { str = "<script src=\"${escapeHtml (prefix ctx node.src)}\"${renderAttrs node.attrs}></script>"; } ]
    else if node.type == "fragment" then lib.concatMap (segmentsOf ctx) node.children
    else if node.type == "element" then
      let
        attrs = lib.mapAttrs
          (name: value:
            if builtins.isString value && builtins.elem name [ "href" "src" "action" "poster" ]
            then prefix ctx value
            else value)
          node.attrs;
        open = { str = "<${node.name}${renderAttrs attrs}>"; };
      in
      if builtins.elem (lib.toLower node.name) voidElements then
        if node.children == [] then [ open ]
        else throw "nixstix.render: <${node.name}> cannot contain children"
      else
        [ open ] ++ lib.concatMap (segmentsOf ctx) node.children ++ [ { str = "</${node.name}>"; } ]
    else throw "nixstix.render: unsupported node type ${node.type}";

  renderHead = ctx: page: ''
    <head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title>${escapeHtml page.title}</title>
    ${lib.optionalString (page.description != null) "<meta name=\"description\" content=\"${escapeHtml page.description}\">"}
    ${lib.optionalString (ctx.canonical or null != null) "<link rel=\"canonical\" href=\"${escapeHtml ctx.canonical}\">"}
    ${asString (lib.concatMap (segmentsOf ctx) (page.meta ++ page.head))}
    </head>
  '';

  pageSegments = ctx: page:
    [ { str = "<!doctype html>\n<html lang=\"${escapeHtml page.lang}\"${renderAttrs page.attrs}>\n"; } ]
    ++ [ { str = renderHead ctx page; } ]
    ++ [ { str = "\n<body>"; } ]
    ++ lib.concatMap (segmentsOf ctx) page.body
    ++ [ { str = "</body>\n</html>\n"; } ];

  renderNode = node:
    asString (segmentsOf (stringContext // {
      nav = throw "nixstix.render: a nav node needs a page index";
    }) node);
  renderPage = page: asString (pageSegments stringContext page);
}

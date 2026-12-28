{ lib }:
let
  compose = f: g: x: f (g x);

  escapeHtml = compose
    (lib.replaceStrings
      [ "&" "<" ">" "\"" "'" ]
      [ "&amp;" "&lt;" "&gt;" "&quot;" "&#39;" ])
    builtins.toString;

  # Unquoted only when HTML5 allows it: non-empty, no whitespace, quotes, `=`,
  # `<`, `>`, backtick, and nothing that escaping changed (`&`). A trailing `/`
  # is quoted on void elements, where `<br class=x/>` reads as self-closing.
  attrValue = isVoid: value:
    let escaped = escapeHtml value;
    in
    if builtins.match "[^[:space:]\"'=<>`&]+" escaped != null
      && !(isVoid && lib.hasSuffix "/" escaped)
    then escaped
    else "\"${escaped}\"";

  attrsFor = isVoid: attrs:
    lib.concatStrings (
      lib.mapAttrsToList
        (name: value:
          if value == null || value == false then ""
          else if value == true then " ${name}"
          else " ${name}=${attrValue isVoid value}")
        attrs
    );

  renderAttrs = attrsFor false;

  voidElements = [
    "area" "base" "br" "col" "embed" "hr" "img" "input" "link" "meta"
    "param" "source" "track" "wbr"
  ];

  stringContext = {
    basePath = "";
    nav = null;
    markdownHtml = _: throw "nixstix.render: markdown requires site.buildSite";
  };

  # End tags that HTML5 lets us omit, given what follows the element.
  pEnders = [
    "address" "article" "aside" "blockquote" "details" "div" "dl" "fieldset"
    "figcaption" "figure" "footer" "form" "h1" "h2" "h3" "h4" "h5" "h6"
    "header" "hgroup" "hr" "main" "menu" "nav" "ol" "p" "pre" "section"
    "table" "ul"
  ];
  pParents = [ "article" "div" "li" "main" "section" "td" "th" ];
  listParents = [ "ul" "ol" "menu" ];

  omitsClose = ctx: node:
    let
      after = ctx.after or null;
      name = lib.toLower node.name;
      nextIs = names: after.next != null && after.next.type == "element"
        && builtins.elem (lib.toLower after.next.name) names;
    in
    after != null && (
      if name == "li" then
        if after.next == null then builtins.elem after.parent listParents else nextIs [ "li" ]
      else if name == "p" then
        if after.next == null then builtins.elem after.parent pParents else nextIs pEnders
      else false
    );

  # Render siblings, telling each one what follows it. `last` is what follows
  # the final child: the parent's own position, or null when unknown.
  childSegments = segmentsOf: ctx: last: children:
    let n = builtins.length children;
    in
    lib.concatLists (lib.imap0
      (i: child: segmentsOf (ctx // {
        after = if i + 1 < n then {
          parent = "";
          next = builtins.elemAt children (i + 1);
        } else last;
      }) child)
      children);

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
        "<a href=${attrValue false (prefix ctx entry.href)}"
        + lib.optionalString (entry.href == nav.currentHref) " aria-current=page"
        + ">${escapeHtml entry.label}</a>";
    in
    if nav == null then []
    else [{
      str = "<nav aria-label=${attrValue false (node.label or "Primary")}>"
        + lib.concatMapStrings link nav.entries + "</nav>";
    }];

  # Keep markdown as file segments until the builder assembles the page.
  segmentsOf =
    let
      handlers = {
        markdown = ctx: node: [ { file = ctx.markdownHtml node.spec; } ];
        nav = navSegments;
        text = _: node: [ { str = escapeHtml node.value; } ];
        raw = _: node: [ { str = node.value; } ];
        stylesheet = ctx: node:
          [ { str = "<link rel=stylesheet href=${attrValue true (prefix ctx node.href)}${attrsFor true node.attrs}>"; } ];
        script = ctx: node:
          [ { str = "<script src=${attrValue false (prefix ctx node.src)}${renderAttrs node.attrs}></script>"; } ];
        fragment = ctx: node: childSegments segmentsOf ctx (ctx.after or null) node.children;
        element = ctx: node:
          let
            attrs = lib.mapAttrs
              (name: value:
                if builtins.isString value && builtins.elem name [ "href" "src" "action" "poster" ]
                then prefix ctx value
                else value)
              node.attrs;
            isVoid = builtins.elem (lib.toLower node.name) voidElements;
            open = { str = "<${node.name}${attrsFor isVoid attrs}>"; };
            inner = childSegments segmentsOf ctx { parent = lib.toLower node.name; next = null; } node.children;
          in
          if isVoid then
            if node.children == [] then [ open ]
            else throw "nixstix.render: <${node.name}> cannot contain children"
          else
            [ open ] ++ inner ++ lib.optional (!(omitsClose ctx node)) { str = "</${node.name}>"; };
      };
    in
    ctx: node:
      if node == null then []
      else handlers.${node.type} or (throw "nixstix.render: unsupported node type ${node.type}") ctx node;

  # `<head>`, `</head>`, `</body>` and `</html>` are implied by what follows
  # them. `<body>` stays: the first body node is not known to be one that
  # starts a body (text, script and link would not).
  renderHead = ctx: page:
    "<meta charset=utf-8><meta name=viewport content=\"width=device-width, initial-scale=1\">"
    + "<title>${escapeHtml page.title}</title>"
    + lib.optionalString (page.description != null) "<meta name=description content=${attrValue true page.description}>"
    + lib.optionalString (ctx.canonical or null != null) "<link rel=canonical href=${attrValue true ctx.canonical}>"
    + asString (lib.concatMap (segmentsOf ctx) (page.meta ++ page.head));

  pageSegments = ctx: page:
    [ { str = "<!doctype html><html lang=${attrValue false page.lang}${renderAttrs page.attrs}>"; } ]
    ++ [ { str = renderHead ctx page + "<body>"; } ]
    ++ lib.concatMap (segmentsOf ctx) page.body;

  renderNode = node:
    asString (segmentsOf (stringContext // {
      nav = throw "nixstix.render: a nav node needs a page index";
    }) node);
  renderPage = page: asString (pageSegments stringContext page);
}

{ lib }:
let
  isPrimitive = value:
    lib.isString value
    || lib.isInt value
    || lib.isFloat value
    || lib.isBool value;

  normalizeAttrs = value:
    if value == null then {}
    else if lib.isAttrs value then value
    else throw "nixstix.dsl.attrs expects an attribute set or null";

in
rec {
  normalizeNode = value:
    if value == null then fragment []
    else if lib.isList value then fragment value
    else if lib.isAttrs value && value ? type then value
    else if isPrimitive value then text value
    else throw "nixstix.dsl received an unsupported node value";

  normalizeChildren = children:
    builtins.map normalizeNode (lib.flatten [ children ]);

  attrs = normalizeAttrs;

  text = value: {
    type = "text";
    value = builtins.toString value;
  };

  raw = value: {
    type = "raw";
    value = builtins.toString value;
  };

  fragment = children: {
    type = "fragment";
    children = normalizeChildren children;
  };

  el = name: attributes: children: {
    type = "element";
    inherit name;
    attrs = normalizeAttrs attributes;
    children = normalizeChildren children;
  };

  # Generated tag constructors, reached as `dsl.tags.div` so they never shadow
  # `nav`, `page`, `text` and the other slot constructors:
  #
  #   inherit (dsl.tags) div p a ul li;
  #   div { class = "box"; } [ (p "text") ]   # attrs, then children
  #   ul [ (li "a") (li "b") ]                 # children only
  #
  # The first argument is children when it is a list, a string, a number or a
  # node (an attribute set with `type`). Any other attribute set, or null, is
  # attributes, which is why a literal `type` attribute needs `el`. Void tags
  # (br, img, ...) never take children: `img { src = "/x.png"; }` renders the
  # element, and bare `br` is already a finished node that is also callable.
  tags =
    let
      isChildren = value:
        lib.isList value
        || isPrimitive value
        || (lib.isAttrs value && value ? type);
      open = name: first:
        if isChildren first then el name {} first
        else children: el name first children;
      void = name: (el name {} []) // {
        __functor = _: attributes: el name attributes [];
      };
      voidNames = [ "area" "base" "br" "col" "embed" "hr" "img" "input" "link" "meta" "source" "track" "wbr" ];
      openNames = [
        "a" "article" "aside" "blockquote" "button" "code" "details" "div" "em"
        "figcaption" "figure" "footer" "form" "h1" "h2" "h3" "h4" "h5" "h6"
        "header" "label" "li" "main" "ol" "p" "pre" "section" "span" "strong"
        "summary" "table" "tbody" "td" "th" "thead" "tr" "ul"
      ];
    in
    lib.genAttrs openNames open // lib.genAttrs voidNames void;

  stylesheet = value:
    let
      spec =
        if lib.isAttrs value then value
        else {
          href = value;
          attrs = {};
        };
    in
    {
      type = "stylesheet";
      href = spec.href;
      attrs = normalizeAttrs (spec.attrs or {});
    };

  script = value:
    let
      spec =
        if lib.isAttrs value then value
        else {
          src = value;
          attrs = { defer = true; };
        };
    in
    {
      type = "script";
      src = spec.src;
      attrs = normalizeAttrs (spec.attrs or {});
    };

  markdown = spec: {
    type = "markdown";
    inherit spec;
  };

  # A slot, not a link list: the builder fills it from the pages that exist, so
  # a new page appears in every nav without anyone editing a page.
  nav = { label ? "Primary" }: {
    type = "nav";
    inherit label;
  };

  page = {
    title,
    body,
    route ? "index.html",
    lang ? "en",
    head ? [],
    meta ? [],
    attrs ? {},
    description ? null,
    showInNav ? true,
    navLabel ? title,
    navOrder ? 100,
  }: {
    type = "page";
    inherit title route lang description showInNav navLabel navOrder;
    head = normalizeChildren head;
    meta = normalizeChildren meta;
    body = normalizeChildren body;
    attrs = normalizeAttrs attrs;
  };
}

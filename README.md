# nixstix

`nixstix` is a small static site generator written in Nix. Write Markdown
pages, compose HTML in Nix, or use both in the same site. The build produces
a directory of HTML and assets ready to copy to a static host.

## Start a site

Install [Nix](https://nixos.org/download/) with `nix-command` and `flakes`
enabled. Create a project with two pages and a stylesheet.

```sh
nix flake new -t github:shaoyanji/nixstix my-site
cd my-site
nix run
```

Open the printed address. The preview serves the built site on loopback.
Stop it with Ctrl+C and restart after edits. Use `PORT=9000 nix run` to
change the port.

1. Set `site.title` in `flake.nix`.
2. Edit `content/index.md` and `assets/site.css`. Add a new Markdown file
   for each page.
3. If you use Git, stage new files so Nix can see them. Commit `flake.lock`
   to reproduce the build on another machine.
4. Run `nix flake check` and `nix build`. Publish the contents of `result/`
   to a host that serves directory indexes.

## Content and routing

| Source | URL |
| --- | --- |
| `content/index.md` | `/` |
| `content/guide/index.md` | `/guide/` |
| `content/guide/install.md` | `/guide/install/` |

Names starting with `_` or `.` are skipped, including entire directories.
A partial such as `_intro.md` can be included with `markdown.fromFile`.

A leading frontmatter block is optional. It accepts one scalar per line,
simple single or double quotes, blank lines and full-line comments.

```markdown
---
title: Install
description: Get a local build running.
navLabel: Installation
navOrder: 20
showInNav: true
---

Run `nix build` to build the site.
```

- `title` defaults to the first Markdown hash heading, then the file name
  with hyphens and underscores turned into spaces. The default layout
  supplies an H1 unless the body starts with one.
- `description` adds a description meta tag.
- `navLabel` defaults to the title. `navOrder` is an integer, default 100.
  Ties preserve page order. `showInNav: false` hides the entry while
  keeping the page public.
- `route` overrides the URL. Both `guide` and `/guide/` write
  `guide/index.html`. Explicit filenames such as `404.html` work too.
  Duplicate outputs fail the build.

## Use the library

Add `inputs.nixstix.url = "github:shaoyanji/nixstix";` to an existing flake
and accept `nixstix` in its outputs. The following example combines Markdown
and a hand-written Nix page. It assumes a content directory and assets like
the starter’s.

```nix
outputs = { nixstix, ... }:
  let
    system = "x86_64-linux";
    inherit (nixstix.lib.${system}) content dsl site;
    head = [ (dsl.stylesheet "/assets/site.css") ];
    basePath = "";
    pages = content.pages {
      dir = ./content;
      site.title = "Field notes";
      inherit head;
    };
    resources = dsl.page {
      title = "Resources";
      route = "/resources/";
      inherit head;
      body = [
        (dsl.nav { })
        (dsl.el "main" { } [
          (dsl.el "h1" { } "Resources")
          (dsl.el "a" { href = "https://nixos.org/"; } "Visit Nix")
        ])
      ];
    };
    output = site.buildSite {
      inherit basePath;
      name = "field-notes";
      pages = pages ++ [ resources ];
      assets = [ ./assets ];
    };
  in {
    packages.${system}.default = output;
    apps.${system}.default = site.serve { inherit basePath; } output;
    checks.${system}.links = site.checkLinks { inherit basePath; } output;
  };
```

### Layouts and nodes

`content.pages` accepts a `layout` function. It receives the page metadata,
the Markdown node and your `site` settings. Return the page body as a node
or a list of nodes.

```nix
layout = { page, content, site }: [
  (dsl.el "header" { } [ site.title (dsl.nav { }) ])
  (dsl.el "main" { } [
    (dsl.el "h1" { } page.title)
    content
  ])
];
```

- `dsl.page` takes `title`, `body` and optional routing and navigation
  settings. Use `head` and `meta` for head nodes, `attrs` for HTML
  attributes and `lang` for the document language.
- `dsl.el name attrs children` escapes strings and attribute values.
  `true` emits a bare attribute. `false` and `null` omit it. Void elements
  like `img` take an empty child list.
- `dsl.text`, `dsl.attrs` and `dsl.fragment` construct text, attribute sets
  and node groups. `dsl.raw` inserts trusted HTML verbatim.
- `dsl.nav { }` derives the menu from the site and marks the current page
  with `aria-current="page"`. `dsl.stylesheet` and `dsl.script` accept URLs.
- `dsl.markdown (markdown.fromFile ./intro.md)` embeds Markdown.
  `markdown.fromText` accepts a string. The builder runs cmark-gfm with table
  support and assembles its output with the Nix-rendered HTML at build time.
- `render.renderNode` and `render.renderPage` render static nodes and pages
  to strings. Use `site.buildSite` for navigation and Markdown.
- `data.fromJSONFile` and `data.fromTOMLFile` read structured data.
  `site.routes pages` lists output paths and `site.nav pages` returns menu entries.

## Publishing options

Set these in `site.buildSite`.

- `assets` accepts paths or mappings such as
  `{ source = ./logo.png; target = "images/logo.png"; }`. A path uses its
  basename. For a directory, `target = "."` copies its contents into the root.
- `basePath = "/manual";` publishes under a subdirectory. Pass the same value
  to `site.checkLinks` and `site.serve`. Write root-relative URLs without the
  prefix. The builder adds it to navigation, stylesheets, scripts, Markdown
  links and images, and DSL `href`, `src`, `action` and `poster` attributes.
  Write paths in raw HTML and CSS yourself.
- `siteUrl = "https://example.org";` sets the origin. The builder combines
  it with the base path to create canonical URLs, a sitemap and a robots
  file. A subdirectory deployment needs the sitemap advertised at the
  domain root.

`site.checkLinks` checks local HTML link and asset targets, resolves relative
paths and directory indexes, and reports links outside the base path.
It skips external URLs and checks the target file for URLs with a query or
fragment. It does not validate individual fragment IDs.

## Work on nixstix

From a checkout of [the repository](https://github.com/shaoyanji/nixstix),
use the pinned development shell and build the examples.

```sh
nix develop
nix build .#default
nix build .#readme
nix build .#htmlexp
nix flake check --print-build-logs
nix run .
```

The default site includes this reference, a Markdown guide and a Nix page.
The other packages build the README and Nix example independently. CI checks
the starter, links, navigation, routing, escaping and text rendering at 40
and 120 columns.

---
title: Content directory
description: One markdown file per route, and no page module to go with it.
navLabel: Markdown
navOrder: 30
---

Each Markdown file under your content directory becomes a page. The starter
uses `content/` and this documentation site uses `src/content/`. This page
gets the label “Markdown” in the navigation from its frontmatter.

## Path to route

| file                                    | route                       |
| :-------------------------------------- | :-------------------------- |
| `src/content/overview.md`               | `/overview/`                |
| `src/content/guide/content-directory.md` | `/guide/content-directory/` |
| `src/content/guide/index.md`            | `/guide/`                   |

A nested directory nests the route; a file called `index.md` is the directory's
own page. Files and directories starting with `.` or `_` are skipped.

## Frontmatter is the page declaration

```yaml
---
title: Content directory
description: One markdown file per route.
navOrder: 30
navLabel: Markdown
showInNav: true
---
```

- `title` — `<title>` and the visible heading. Falls back to the first heading in
  the body, then to a de-slugged file name, so a file with no frontmatter still
  has a name.
- `description` — the `<meta name="description">` tag, omitted when absent.
- `navOrder` — where the entry sits in the derived nav; lower first.
- `navLabel` — the nav text, defaulting to the title.
- `showInNav` — `false` publishes the page without a nav entry.
- `route` — overrides the path-derived route when a page needs somewhere else.

Only those keys are read for the page, and the block is stripped before the
markdown is rendered, so the keys never appear as prose. An unclosed `---` block
fails the build instead of publishing itself.

## Using it from another flake

```nix
content = nixstix.lib.${system}.content;
pages = content.pages {
  dir = ./content;
  site = { title = "my site"; };
};
```

`layout` wraps the rendered markdown in whatever document you want; the default
one is a page shell with the site title, the derived nav, and the page heading.

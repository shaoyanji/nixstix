---
title: Publishing
description: Build and check a site for a domain or a project subdirectory.
navOrder: 60
---

Run `nix flake check` and `nix build`. Upload the contents of
`result/` to a static host that serves `index.html` for directory URLs.
The result is a symlink into the Nix store. Copy its contents with
`cp -R result/. public/` into a fresh directory if your host expects a folder.

## Project subdirectories

For a site published at `https://example.org/manual/`, edit the starter’s
`flake.nix`. Set the shared `basePath` to `"/manual"` and enable
`siteUrl = "https://example.org";` in the build settings.

Write links like `[About](/about/)` in Markdown. The generator adds
`/manual` to root-relative links and image sources. Navigation and stylesheet
URLs follow the same rule. Use the full URL to link to a different site on
the same domain.

Run `nix run` again and open the printed address, including `/manual/`.
The directory you publish still starts with `index.html`.

## Search engines

Setting `siteUrl` adds a canonical URL to each page and builds
`sitemap.xml` and `robots.txt`. The sitemap includes pages hidden from
navigation. Crawlers look for `robots.txt` at the domain root, so for a
subdirectory site add its sitemap URL to the host’s root file.

See the [library reference](/reference/) for the build options.

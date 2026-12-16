---
description: Building and publishing this notebook.
navOrder: 20
---

# About

This site starts as Markdown. Nix builds each page and copies the stylesheet
from `assets/site.css`. Change the site title in `flake.nix`.

- Run `nix flake check` to check local links.
- Run `nix run` to preview the current build.
- Run `nix build` and publish the contents of `result/` to a static host.

[Back home](/)

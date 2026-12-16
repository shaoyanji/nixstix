---
title: Your first site
description: Create a project, add a page, and preview the result.
navLabel: Guide
navOrder: 20
---

Start with [Nix](https://nixos.org/download/) and enable the `nix-command`
and `flakes` experimental features. Run these commands in a directory where
you want to create a project.

```sh
nix flake new -t github:shaoyanji/nixstix my-site
cd my-site
nix run
```

Open the address printed by the command. You’ll see the two pages from the
starter. Press Ctrl+C to stop the preview.

## Make the site yours

Change `site.title` in `flake.nix`, edit the home page in
`content/index.md`, and pick your colors in `assets/site.css`.

Add a file called `content/projects.md` with this text.

```markdown
---
title: Projects
navOrder: 15
---

A collection of small experiments.

[Back home](/)
```

If your project is in Git, stage new files with `git add` so the flake
can see them. Commit the generated `flake.lock` to pin the generator and
its dependencies.

## Check the result

```sh
nix flake check
nix build
ls result/projects/
PORT=9000 nix run
```

The new page appears at `/projects/` between Home and About. Restart
the preview after editing to see a fresh build.

Read about [routes and navigation](/guide/content-directory/), try
[writing a page in Nix](/experiments/htmlexpv1/), or
[publish your build](/overview/).

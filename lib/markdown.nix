{ pkgs }:
let
  lib = pkgs.lib;

  # cmark emits double-quoted href and src attributes and escapes literal HTML
  # in code blocks. Only touch those two generated tags, never the source text.
  toHtmlAt = basePath: raw:
    let
      spec = if builtins.isAttrs raw then raw else { source = raw; };
      source = if spec ? text then pkgs.writeText "nixstix.md" spec.text else spec.source;
      rewrite = lib.escapeShellArg ''s@(<a href="|<img src=")/([^/])@\1${basePath}/\2@g'';
    in
    pkgs.runCommand "nixstix-markdown" { nativeBuildInputs = [ pkgs.cmark-gfm ]; } ''
      set -o pipefail
      cmark-gfm -e table -t html < ${lib.escapeShellArg "${source}"} \
        ${lib.optionalString (basePath != "") "| sed -E ${rewrite}"} > "$out"
    '';
in
{
  fromFile = source: { kind = "markdown"; inherit source; };
  fromText = text: { kind = "markdown"; inherit text; };
  inherit toHtmlAt;
  toHtml = toHtmlAt "";
}

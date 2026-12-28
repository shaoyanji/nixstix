{ pkgs }:
let
  lib = pkgs.lib;

  specOf = raw: if builtins.isAttrs raw then raw else { source = raw; };

  # Stable identity of a markdown source: its text, or its store path.
  keyOf = raw:
    let spec = specOf raw;
    in
    if spec ? text
    then "t-" + builtins.hashString "sha256" spec.text
    else "s-" + builtins.hashString "sha256" (builtins.unsafeDiscardStringContext "${spec.source}");

  # cmark emits double-quoted href and src attributes and escapes literal HTML
  # in code blocks. Only touch those two generated tags, never the source text.
  # `input` is a shell word that provides the markdown on stdin, `output` a
  # shell word naming the file to write.
  convertCommand = basePath: { input, output }:
    let
      rewrite = lib.escapeShellArg ''s@(<a href="|<img src=")/([^/])@\1${basePath}/\2@g'';
    in
    ''
      cmark-gfm -e table -t html ${input} \
        ${lib.optionalString (basePath != "") "| sed -E ${rewrite}"} > ${output}
    '';

  toHtmlAt = basePath: raw:
    let
      spec = specOf raw;
      source = if spec ? text then pkgs.writeText "nixstix.md" spec.text else spec.source;
    in
    pkgs.runCommand "nixstix-markdown" { nativeBuildInputs = [ pkgs.cmark-gfm ]; } ''
      set -o pipefail
      ${convertCommand basePath {
        input = "< ${lib.escapeShellArg "${source}"}";
        output = ''"$out"'';
      }}
    '';

  # One derivation for many sources: $out/<keyOf spec>.html for each spec.
  toHtmlBatchAt = basePath: specs:
    let
      byKey = lib.listToAttrs (map (raw: lib.nameValuePair (keyOf raw) (specOf raw)) specs);
      convert = key: spec:
        convertCommand basePath {
          input =
            if spec ? text
            then "< <(printf '%s' ${lib.escapeShellArg spec.text})"
            else "< ${lib.escapeShellArg "${spec.source}"}";
          output = "\"$out/${key}.html\"";
        };
    in
    pkgs.runCommand "nixstix-markdown" { nativeBuildInputs = [ pkgs.cmark-gfm ]; } ''
      set -o pipefail
      mkdir -p "$out"
      ${lib.concatStringsSep "\n" (lib.mapAttrsToList convert byKey)}
    '';
in
{
  fromFile = source: { kind = "markdown"; inherit source; };
  fromText = text: { kind = "markdown"; inherit text; };
  inherit toHtmlAt toHtmlBatchAt keyOf;
  toHtml = toHtmlAt "";
}

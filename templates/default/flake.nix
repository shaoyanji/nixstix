{
  description = "A static site built with nixstix";
  inputs.nixstix.url = "github:shaoyanji/nixstix";

  outputs = { nixstix, ... }:
    let
      basePath = "";
      sites = builtins.mapAttrs (_: lib:
        lib.site.buildSite {
          inherit basePath;
          # siteUrl = "https://example.org";
          pages = lib.content.pages {
            dir = ./content;
            site.title = "Field notes";
            head = [ (lib.dsl.stylesheet "/assets/site.css") ];
          };
          assets = [ ./assets ];
        }
      ) nixstix.lib;
    in
    {
      packages = builtins.mapAttrs (_: site: { default = site; }) sites;
      apps = builtins.mapAttrs (system: site: {
        default = nixstix.lib.${system}.site.serve { inherit basePath; } site;
      }) sites;
      checks = builtins.mapAttrs (system: site: {
        links = nixstix.lib.${system}.site.checkLinks { inherit basePath; } site;
      }) sites;
    };
}

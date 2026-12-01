# Smoke-test flake for setup-nix: no inputs, so it builds without fetching
# nixpkgs. `deps` stands in for a dependency-only build kept as a GC root.
{
  outputs =
    { self }:
    let
      build =
        name: text:
        derivation {
          inherit name;
          system = "x86_64-linux";
          builder = "/bin/sh";
          args = [
            "-c"
            "echo ${text} > $out"
          ];
        };
    in
    {
      packages.x86_64-linux = {
        deps = build "actions-test-deps" "deps";
        default = build "actions-test" "app";
      };
    };
}

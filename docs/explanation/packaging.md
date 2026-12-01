# Packaging notes

This page explains the build choices in the flake.

## The endpoint builds from source

The endpoint package builds TrustTunnel from source with Rust. The
package applies an upstream patch that moves boring from 4.22.0 to
boring 5 and quiche 0.30. boring 4.22.0 does not compile against the
boringssl in nixpkgs 26.05 and 26.11. The patch also makes boring-sys
and quiche link against the shared boringssl libraries.

## The client uses release binaries

The client package uses the upstream release binaries for Linux and
macOS. macOS uses one universal archive for both architectures.

The package also fetches the matching client source. The
`config-coverage` check compares the generated configuration keys with
that source. A client update without a matching source hash fails the
check.

## The flake pins two nixpkgs releases and tests unstable

The flake pins `nixos-26.11` in `nixpkgs` and `nixos-26.05` in
`nixpkgs-26-05`. Nixpkgs 26.11 and unstable dropped `x86_64-darwin`, so
the flake uses the 26.05 input on that system and the 26.11 input on
every other system. The `legacyPackages` output uses 26.05 on every
system.

CI also runs the modules and VM tests on unstable with an input
override. The override keeps `x86_64-darwin` on 26.05 and uses unstable
on every other system. The flake does not expose an unstable package
set, and the Cachix cache does not cover unstable.

The endpoint build depends on the boringssl and Rust versions in the
release. A different nixpkgs can break the build, so CI tests each
supported channel.

Set `inputs.nixpkgs.follows = "nixpkgs"` to keep one nixpkgs in your
configuration. The module builds the package with your nixpkgs, so the
package matches your release.

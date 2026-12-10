# Deskflow relative mouse motion

The patch applies to [Deskflow v1.27.0](https://github.com/deskflow/deskflow/releases/tag/v1.27.0)
at [commit `081f6478`](https://github.com/deskflow/deskflow/commit/081f6478e654a112168879e67a41ce7d7e4ae3af).
It makes the server forward relative mouse movement to the screen named by
`DESKFLOW_RELATIVE_MOVE_SCREEN`. Deskflow still tracks its own cursor position
for edge handoff. With the variable unset, the stock absolute-motion path runs.

Run `./scripts/build-deskflow.sh` from the repository root to create
`build/deskflow-core`. Use `--jobs N` to change build parallelism or
`--output PATH` to place the binary elsewhere. Pass CMake options after `--`
for a custom toolchain or Qt installation. The build verifies the upstream
archive's SHA-256 digest and builds the Wayland core locally.

The build needs a C++20 compiler and build tools, CMake 3.24+, pkg-config,
curl, GNU tar, patch and coreutils. Deskflow also needs Qt 6.7+ (base, DBus and
Linguist Tools), OpenSSL 3.0+, GLib, libportal 0.9.1+, libei 1.3+, and
libxkbcommon with xkbregistry. On Arch, the dependency packages are
`base-devel cmake curl qt6-base qt6-tools openssl glib2 libportal libei libxkbcommon`.
See [upstream's build guide](https://github.com/deskflow/deskflow/blob/v1.27.0/docs/dev/build.md)
for Deskflow's full dependency list.

The patch to Deskflow's `Server.cpp` is under GPL-2.0-only with the upstream
OpenSSL exception. The [license](Deskflow-GPL-2.0-only.txt) and
[exception](Deskflow-OpenSSL-Exception.txt) accompany the patch.

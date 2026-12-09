# Svarog Wider

Stereo widening plug-in built with [JUCE 8](https://juce.com).

![Svarog Wider plug-in interface](assets/svarog-wider-screen-1.png)

## Downloading builds

GitHub Actions builds the plug-ins automatically:

- Every push to `main` / every pull request: open the **Actions** tab, pick the
  latest *Build Plugins* run and download the `Svarog-Wider-macOS` (installer)
  and `Svarog-Wider-Windows` artifacts.
- Pushing a tag (e.g. `git tag v0.1.0 && git push origin v0.1.0`): the installer
  and the zip are attached to a GitHub **Release**.

| Platform | Formats | Download |
| -------- | ------- | -------- |
| macOS | VST3 + AU in one installer, universal (Apple Silicon + Intel) | `Svarog-Wider-macOS.pkg` |
| Windows | VST3, 64-bit | `Svarog-Wider-Windows-VST3.zip` |

### Installing

**macOS**: open `Svarog-Wider-macOS.pkg` and follow the Installer. The single
package installs both formats into the system plug-in folders, so there is
nothing to copy by hand:

| Format | Installed at |
| ------ | ------------ |
| VST3 | `/Library/Audio/Plug-Ins/VST3/Svarog Wider.vst3` |
| AU | `/Library/Audio/Plug-Ins/Components/Svarog Wider.component` |

Administrator rights are required. No restart is needed; rescan plug-ins in your
host afterwards.

**Windows**: unzip `Svarog-Wider-Windows-VST3.zip` and copy the
`Svarog Wider.vst3` folder to `C:\Program Files\Common Files\VST3`.

The macOS builds are not notarized. If macOS refuses to open the installer,
either Control-click the `.pkg` and choose **Open**, or clear the quarantine
flag first:

```sh
xattr -d com.apple.quarantine Svarog-Wider-macOS.pkg
```

## Building locally

JUCE is vendored in `lib/JUCE`, so no extra dependencies are needed besides
CMake 3.22+ and a C++17 compiler (Xcode on macOS, Visual Studio on Windows).

```sh
# macOS: AU + VST3 + Standalone
cmake -B build -DCMAKE_BUILD_TYPE=Release
cmake --build build --config Release --parallel

# macOS universal binary (arm64 + x86_64)
cmake -B build -DCMAKE_BUILD_TYPE=Release -DCMAKE_OSX_ARCHITECTURES="arm64;x86_64"

# Windows (Visual Studio generator)
cmake -B build -A x64
cmake --build build --config Release --parallel
```

Build output lands in `build/src/SvarogWider_artefacts/Release/`.

By default the plug-ins are also copied into your system plug-in folders after
building. Pass `-DSVAROG_WIDER_COPY_PLUGINS_AFTER_BUILD=OFF` to disable that
(this is what CI does, so the build tree stays self-contained).

### Building the macOS installer

`scripts/make-macos-installer.sh` turns a finished build into the same `.pkg`
that CI publishes (arguments: artefacts folder, version, output path):

```sh
./scripts/make-macos-installer.sh \
  "build/src/SvarogWider_artefacts/Release" \
  0.1.6 \
  dist/Svarog-Wider-macOS.pkg
```

The package is unsigned by default; set `SVAROG_WIDER_INSTALLER_SIGN_IDENTITY`
to a *Developer ID Installer* identity to sign it. CI derives the version from
the `project(... VERSION ...)` entry in `CMakeLists.txt`.

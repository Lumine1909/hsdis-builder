# Third-Party Licenses & Notices

This repository (`hsdis-builder`) contains build scripts and CI configurations licensed under the [MIT License](LICENSE).

When building `hsdis` artifacts, this project downloads and compiles upstream source code from the following third-party projects. Each built artifact includes the corresponding upstream license files.

---

## 1. OpenJDK (HotSpot Disassembler `hsdis` source & build system)

- **Repository:** https://github.com/openjdk/jdk25u (and https://github.com/openjdk/jdk)
- **License:** GNU General Public License, version 2, with the Classpath Exception (`GPL-2.0-only WITH Classpath-exception-2.0`)
- **Upstream License File:** `LICENSE` in the OpenJDK source tree (copied into `licenses/upstream/OPENJDK-LICENSE` during CI packaging)

---

## 2. Disassembler Backends

### GNU Binutils (`binutils`, supported)
- **Homepage:** https://www.gnu.org/software/binutils/
- **Source Archive:** `binutils-2.43.1.tar.xz`
- **License:** GNU General Public License, version 3 or later (`GPL-3.0-or-later`), plus GNU LGPL / GPLv2 for specific libraries (`libiberty`, `bfd`, `opcodes`).
- **Note:** Because GNU Binutils is licensed under GPLv3, `hsdis` binaries linked against GNU Binutils are subject to the terms of the GNU General Public License v3. For this reason, CI workflows in this repository only upload build artifacts for individual use and do not publish releases.
- **Upstream License Files:** `COPYING` and `COPYING3` in the Binutils source tree (copied into `licenses/upstream/BINUTILS-COPYING` and `licenses/upstream/BINUTILS-COPYING3` during CI packaging).

### Capstone (`capstone`, supported)
- **Homepage:** https://www.capstone-engine.org/
- **Repository:** https://github.com/capstone-engine/capstone (`5.0.5`)
- **License:** BSD 3-Clause License (`BSD-3-Clause`)
- **Upstream License Files:** `LICENSE.TXT` (and `LICENSE_LLVM.TXT` if present) in the Capstone source tree (copied into `licenses/CAPSTONE-LICENSE.TXT` during CI packaging).

### LLVM (`llvm`, WIP)
- **Homepage:** https://llvm.org/
- **License:** Apache License v2.0 with LLVM Exceptions (`Apache-2.0 WITH LLVM-exception`)

---

## 3. Build Toolchain / SDKs (CI Environment)

- **Eclipse Temurin Boot JDK:** `GPL-2.0-only WITH Classpath-exception-2.0` (used only as the boot JDK during OpenJDK `configure`).
- **Cygwin / MinGW-w64 / MSVC (Windows CI):** Various open-source / Microsoft SDK licenses; runtime `hsdis` DLLs are built for Windows x86_64.

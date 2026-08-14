# Flutter and Vue Developer Scripts

Reusable setup and maintenance scripts for Flutter and Vue front-end developers on macOS and Windows.

The repository keeps framework-specific tools separate:

```text
.
├── backup_settings.sh
├── backup_settings.ps1
├── flutter
│   ├── setup_flutter_fvm.sh
│   ├── setup_platforms_macos.sh
│   ├── setup_windows.ps1
│   ├── doctor.sh
│   ├── doctor.ps1
│   ├── update.sh
│   ├── update.ps1
│   ├── new_project.sh
│   ├── new_project.ps1
│   ├── clean.sh
│   └── clean.ps1
└── vue
    ├── setup_web_vue.sh
    ├── setup_windows.ps1
    ├── doctor.sh
    ├── doctor.ps1
    ├── update.sh
    ├── update.ps1
    ├── new_project.sh
    ├── new_project.ps1
    ├── clean.sh
    └── clean.ps1
```

## Safety principles

- Setup scripts can install software and update user-level `PATH` settings.
- Doctor scripts are read-only.
- Update scripts update workstation tools but never upgrade dependencies in an existing project automatically.
- Cleaners validate the project, reject broad directories, preserve lockfiles, and ask for confirmation.
- Backup scripts exclude SSH private keys, credentials, environment secrets, and tokens.

Review a script before running it on a work-managed computer.

## macOS quick start

The scripts support Apple Silicon and Intel Macs. Some installers can ask for an administrator password.

### Flutter

```bash
./flutter/setup_flutter_fvm.sh --with-apps
./flutter/setup_platforms_macos.sh
./flutter/doctor.sh
```

`setup_flutter_fvm.sh` installs Homebrew when needed, Git, CocoaPods, FVM, and Flutter stable. `--with-apps` also installs Android Studio, VS Code, and the Flutter editor extensions.

Full Xcode must be installed from the Mac App Store for iOS builds. Open Android Studio once and complete its Setup Wizard before accepting Android licenses:

```bash
./flutter/setup_platforms_macos.sh --accept-android-licenses
```

For Android Studio, select a Flutter SDK directory—not the `flutter` executable. The global path is normally:

```text
~/fvm/default
```

For a version-pinned project, use the absolute path to that project's `.fvm/flutter_sdk` directory.

### Vue

```bash
./vue/setup_web_vue.sh
./vue/doctor.sh
```

The default setup installs Homebrew, Git, Git LFS, fnm, Node.js LTS, npm, pnpm, command-line utilities, VS Code, Chrome, SourceTree, and recommended editor extensions.

Available setup options:

```bash
./vue/setup_web_vue.sh --cli-only
./vue/setup_web_vue.sh --with-docker
./vue/setup_web_vue.sh --upgrade
```

Vue, Vite, TypeScript, Router, Pinia, ESLint, Prettier, and testing libraries remain project-local instead of being installed globally.

## Windows quick start

Requirements:

- Windows 10 or 11
- PowerShell 5.1 or newer
- `winget` from Microsoft App Installer

Allow scripts only for the current PowerShell process:

```powershell
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
```

### Flutter

```powershell
.\flutter\setup_windows.ps1
.\flutter\doctor.ps1
```

The setup installs Git, VS Code, Chrome, Android Studio, SourceTree, standalone FVM, and Flutter stable. It verifies the downloaded FVM archive when GitHub publishes a SHA-256 digest.

Options:

```powershell
.\flutter\setup_windows.ps1 -SkipApps
.\flutter\setup_windows.ps1 -UpdateFvm
.\flutter\setup_windows.ps1 -SkipDoctor
```

Open Android Studio once to install its Android SDK. Windows can build Flutter applications for Android, web, and Windows, but iOS builds require macOS and Xcode.

### Vue

```powershell
.\vue\setup_windows.ps1
.\vue\doctor.ps1
```

The setup installs Git, Git LFS, fnm, Node.js LTS, pnpm, web utilities, VS Code, Chrome, SourceTree, and editor extensions.

Options:

```powershell
.\vue\setup_windows.ps1 -SkipApps
.\vue\setup_windows.ps1 -SkipExtensions
.\vue\setup_windows.ps1 -SkipDoctor
```

Open a new PowerShell window after setup so user-level `PATH` and profile changes are fully loaded.

## Create projects

### Flutter

macOS:

```bash
./flutter/new_project.sh --org com.example my_app
```

Windows:

```powershell
.\flutter\new_project.ps1 -Name my_app -Organization com.example -ParentDirectory C:\src
```

Both scripts configure FVM for the new project. Stable channels are pinned so a team uses a concrete SDK release through the committed `.fvmrc` file.

### Vue

macOS:

```bash
./vue/new_project.sh customer-portal
```

Windows:

```powershell
.\vue\new_project.ps1 -Name customer-portal -ParentDirectory C:\src
```

The official `create-vue` prompts let you select TypeScript, Router, Pinia, Vitest, end-to-end tests, ESLint, and Prettier. The scripts also record Node.js in `.node-version` for automatic fnm switching.

## Diagnose and update

Run a doctor after initial setup or whenever an IDE cannot locate an SDK:

```bash
./flutter/doctor.sh
./vue/doctor.sh
```

```powershell
.\flutter\doctor.ps1
.\vue\doctor.ps1
```

Update workstation-level tools:

```bash
./flutter/update.sh
./vue/update.sh
```

```powershell
.\flutter\update.ps1
.\vue\update.ps1
```

When run inside a project, an updater can report outdated dependencies, but it does not change `pubspec.yaml`, `package.json`, or lockfiles.

## Clean the current project

Run the matching cleaner from a project root. The filename is deliberately just `clean.sh` or `clean.ps1`.

Flutter:

```bash
./path/to/flutter/clean.sh
```

```powershell
C:\path\to\scripts\flutter\clean.ps1 -ProjectPath C:\src\my_app
```

Vue:

```bash
./path/to/vue/clean.sh
```

```powershell
C:\path\to\scripts\vue\clean.ps1 -ProjectPath C:\src\customer-portal
```

The Vue cleaner removes `node_modules`, `dist`, `coverage`, and `.vite`, while preserving `package.json` and every lockfile. The Flutter cleaner delegates removal of generated output to `flutter clean`.

Use `--yes` on macOS or `-Force` on Windows only in trusted automation.

## Back up development settings

macOS:

```bash
./backup_settings.sh
./backup_settings.sh /path/to/backup-folder
```

Windows:

```powershell
.\backup_settings.ps1
.\backup_settings.ps1 -Destination C:\backups\dev-settings
```

The backup is an inventory for rebuilding a workstation. It is not a secret backup and intentionally excludes private SSH keys and credentials.

## Authoritative references

- [Flutter installation](https://docs.flutter.dev/install)
- [Flutter command-line reference](https://docs.flutter.dev/reference/flutter-cli)
- [FVM installation](https://fvm.app/documentation/getting-started/installation)
- [FVM common workflows](https://fvm.app/documentation/guides/workflows)
- [Vue quick start](https://vuejs.org/guide/quick-start.html)
- [Vue tooling guide](https://vuejs.org/guide/scaling-up/tooling)
- [pnpm installation](https://pnpm.io/installation)

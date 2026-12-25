# SCCMAppHelper

Quickly create and publish Configuration Manager applications using PSADT - the ConfigMgr
counterpart to [IntuneWin32Helper](../IntuneWin32Helper).

```
definition (Apps.csv)  ->  package on the source share  ->  ConfigMgr application
                           PSADT + installer in Files\      + deployment type and detection
                                                            + content distribution
                                                            + collections and deployments
                                                            + supersedence
```

Three things exist per application, and the main window shows all three in one row: whether
there is a **definition**, whether there is a **package** on the share and what is in it,
and what the **site** has - published or not, by this tool or by hand, and whether the
package changed since it was published. Every action is taken from that list.

## Start

Double-click `start-SCCMAppHelper.cmd`, or from a prompt:

```powershell
.\start-SCCMAppHelper.ps1
```

Windows PowerShell 5.1 with the ConfigMgr console installed. The batch file starts it with
`-STA` and `-ExecutionPolicy Bypass` and keeps the window open if the tool ends with an error.

### From the ConfigMgr console

`Console\Install-ConsoleExtension.ps1` (elevated, then restart the console) adds
**SCCMAppHelper** to the right-click menu of the Applications node, its folders and every
application listed there. The tool starts in place from this folder - nothing is copied - with
the application that was right-clicked selected in the main window (`-Select "<Name> -
<Version>"` on `start-SCCMAppHelper.ps1`). `-Uninstall` removes the entry again.

### Installing and updating on a server without git

`update.ps1` is `git pull` for a machine that has neither git nor a way to copy
files onto it - a server reachable over RDP and nothing else. It downloads the current
`main` from GitHub, unpacks it over the folder it sits in, and leaves this installation's own
files alone: `Config\config.json`, `Apps.csv`, `Logs\` and `Config\winget-index\`. Nothing is
deleted, and the commit it came from is written to `DEPLOYED-VERSION.txt`.

The title bar of the main window shows the version of the build that is running, read from
`VERSION`; every commit raises its last number, so two installations can be compared at a
glance. The pre-commit hook that does this is activated once per working copy with
`sh .githooks/installieren.sh`.

Installing, in one line in the RDP session:

```powershell
Set-ExecutionPolicy -Scope Process Bypass -Force; [Net.ServicePointManager]::SecurityProtocol='Tls12'; mkdir C:\Tools\SCCMAppHelper -Force; cd C:\Tools\SCCMAppHelper; irm https://raw.githubusercontent.com/azitc-ac/SCCMAppHelper/main/update.ps1 -OutFile update.ps1; .\update.ps1
```

From then on, updating is:

```powershell
.\update.ps1
```

`-WhatIf` lists what would be replaced without touching anything, `-Branch` pulls another
branch, and `-Token` is for a private repository or fork.

### First run on a new server

Nothing has to be filled into `config.json` by hand. If no site is configured - or the
configured site server cannot be resolved, which is what happens after cloning the repo into
a different environment - the setup assistant starts and reads the site itself:

1. **Server**: prefilled with the FQDN of the local machine. Running the tool on the site
   server means clicking OK.
2. **Discovery**: site code and provider from `SMS_ProviderLocation`, SQL server and database
   from the site server registry (falling back to `CM_<SiteCode>`).
3. **Package share**: pick from the shares of the site server, including their first level of
   subfolders - that fills the UNC path and the local path in one step. If no share exists
   yet, the assistant asks for the paths and offers to create the folder.
4. **Distribution point** or distribution point group, and the limiting collection
   (read from `SMS00001`, whatever it is named locally).
5. **Check and save** into the `sites` array of `config.json`, followed by an end to end test.

The assistant is also available later under **Tools -> Add ConfigMgr site**, and
**Tools -> Check site configuration** re-runs the test at any time.

### The main window

One row per application, joined from three places - `Apps.csv`, the package folder
`<Name> - <Version>` on the source share, and the application in ConfigMgr - and five columns:
Application, Version, Publisher, **Status** and **Site**. The status says how far the row has
come and what is in the way, checked in this order:

| Status | Meaning | Next step |
| --- | --- | --- |
| `Legacy` | a folder without a PSADT script inside - the tool cannot read or write it | published: Retire > Remove; not published: Delete; or Add > From file with the installer out of that folder, then delete it |
| `Foreign` | an application of that name exists, but this tool did not create it, and the package carries none of the tool's blocks yet | Build / Import takes the package over (reads its script into the row); then `Imported, publish pending` |
| `Path too long` | a file in the package is past 259 characters once addressed over UNC; publishing would be refused | rename the folder, or shorten inside |
| `Published, no package` | published by this tool, the folder is gone | retire, or build again |
| `Published, changed` | the package folder differs from what the site last received | publish again |
| `Published` | all in step | |
| `No installer` | a package, but nothing in `Files\` | put the installer in |
| `Ready to publish` | a package with content, not on the site | publish |
| `Ready to import` | a package folder the list does not know, not on the site | Build / Import takes it over |
| `Ready to build` | a row without a package | Build / Import builds it |

`Published, changed` comes from the fingerprint of the content the deployment type remembers,
compared against the folder. The **Site** column carries the numbers: deployments, and where
the content is (`on 1 DP`, `in progress`, `content error`, `not distributed`).

Everything else about a row - definition, package path, PSADT generation, files, modified,
the exact site state - is in the row tooltip and at the top of the dialog a double click
opens, above the fields of the definition. A legacy folder opens the same dialog with the
facts only.

The share is read every time the window opens, and so is the site: three calls, one for the
applications, one for the deployments, one for the distribution status. On a large site that
takes a few seconds; if the site cannot be reached the list still shows, with the site column
at `Unknown`. **Refresh** reads both again.

The window is built again after every action, and the rows that were selected are selected
again when it comes back - under their new name if an edit renamed one, and on the new row
after **Add...** or **New version...**. A row that no longer exists, or that the current view
filters out, simply is not selected.

**Show** narrows the list to one of the three places: on the share, in the site, both, on
the share but not in the site (what is waiting to be published), in the site but not on the
share, changed since publishing, definition only, or without a definition. The text filter
next to it matches name, version, publisher and the state columns on top of that.

The buttons follow the state of the selected rows:

| Button | What it does |
| --- | --- |
| **Add...** | A new application, from **winget**, from an **installer file**, or as a **blank record** - see below |
| **New version...** | The selected application in a newer version: resolved from winget again, or from a file, with the detection somebody already worked out carried over |
| **Edit** | Opens the application: the facts on top, the definition below. A package that exists is rebuilt from the edited row, so the row stays the source of truth. Only for rows with a definition - a `Foreign` or `Ready to import` folder is imported first (Build / Import), which reads its script into a row |
| **Delete definition** | Deletes a version that is not published: the row in `Apps.csv` and the package folder on the share. A published version is left alone here - Retire > Remove deletes it in the right order |
| **Build / Import** | Only for the two cases Add and Edit do not cover: builds the package of a definition that has none, or takes over a package folder the list does not know |
| **Publish** | Creates or updates the ConfigMgr application: deployment type, detection, content, collections, deployments, supersedence. A row without a package is built first |
| **Retire...** | **Retire** stops deploying a version and keeps everything else; **Remove** deletes the version completely: application, collections, content, package folder, `Apps.csv` row. The list can be filtered to versions a newer one has replaced |
| **Open folder** | The package folder of the selected row, or the share |
| **Tools...** | Collection maintenance and site setup |

The gear icon opens the settings editor for `Config\config.json`.

### Adding an application

Adding is one step: the installer is fetched, the record is confirmed, the package is built
with the installer already in `Files\`. The row then shows up as `Ready` / `Not published`,
and publishing is a second, deliberate click.

* **From winget...** picks a package from the manifests of winget-pkgs, resolves the newest
  version, downloads and verifies the installer - see *winget as a source* below. The record
  comes out filled: publisher, name, version, detection and the silent install command.
* **From file...** takes an EXE or MSI that was downloaded separately and reads it: an MSI
  gives name, version, publisher and ProductCode and switches the detection to `MSI`; an EXE
  gives its version resource and an install command with `/S`, which is a guess and is
  marked as one.
* **Blank record** opens an empty editor. The package is built without an installer, and the
  folder and the script are opened for filling in by hand - that is what
  `openExplorerOnCreate` and `openEditorOnCreate` are for now.

A download waits in `<sourceRoot>\_DL\<Name> - <Version>\` until the record is confirmed,
and is moved into `Files\` when the package is built. Cancelling the editor leaves it there.

## The master list: Apps.csv

`Apps.csv` (semicolon separated) is the single source of truth for naming. `Name` and
`Version` form the application name `Name - Version`, which is also the folder name, the
deployment type name and the base for every collection name.

| Column | Meaning |
| --- | --- |
| `Publisher` | Manufacturer, ends up in the ConfigMgr application and in PSADT |
| `Name` | Product name, exactly as it appears in Programs and Features |
| `Version` | Product version |
| `DetectionMethod` | `Registry` (default), `MSI`, `File` or `Script` |
| `DetectionPattern` | `Registry`: uninstall key (empty = the ProductCode) - `File`: full path of the file to check |
| `ProductCode` | MSI ProductCode for `DetectionMethod = MSI` |
| `InstallCmd` | Optional PSADT code for the install section |
| `UninstallCmd` | Optional PSADT code for the uninstall section |
| `UninstallPrevious` | `true`: remove every older version before installing - see below |
| `Notes` | Free text, used as the application description |

Only `Publisher`, `Name` and `Version` are required - an older three column `apps.csv` is
upgraded automatically on first use.

The record editor - behind **Add...**, **New version...** and **Edit** - has three prefill
buttons:

* **From MSI...** reads ProductName, ProductVersion, Manufacturer and ProductCode from an
  MSI and switches the detection to `MSI`.
* **From EXE...** reads the version resource of a setup EXE.
* **From winget...** picks the file first - see below - and then reads it the same way.

A file picked through any of the three goes into `Files\` when the record is saved. That
keeps the naming unambiguous.

`InstallCmd` and `UninstallCmd` are written into the PSADT script inside a marked block:

```powershell
## <Perform Installation tasks here>
        # --- SCCMAppHelper Install begin - rewritten from Apps.csv on every build ---
        Start-ADTProcess -FilePath "setup.exe" -ArgumentList '--quiet --norestart --wait'
        # --- SCCMAppHelper Install end ---
```

The block is rewritten on every build, so correcting a row reaches the package. Without a
marked block the code could only be inserted once - inserting twice would produce the command
twice - and the package would quietly outrank the master list.

A package without the block is written into only when its section is still empty; a command
somebody put there by hand stays, and the difference is reported instead.

A GUID in braces is a script block to PowerShell, not a string, so
`-ProductCode {102DCD41-...}` fails on the client with a message about script blocks and no
input that says nothing about the missing quotes. The quotes are put back before the line is
written; quotes that are already there are left alone.

### Uninstalling previous versions

The checkbox **Explicitly uninstall all previous versions before installation**
(`UninstallPrevious`) writes a block into the *pre-installation* section that removes every
older version of the product before the new one goes on. It is for installers that leave the
old version behind instead of upgrading it - the second Notepad++ on a client, under its own
uninstall key, is what this is for.

The block is generated from the row, not stored in it:

```powershell
## <Perform Pre-Installation tasks here>
        # --- SCCMAppHelper PreInstall begin - rewritten from Apps.csv on every build ---
        $targetVersion = [version]'8.9.8'
        $ourInstallerIsMsi = $false
        $previousFilter = { ... $older -or $otherKind }

        $components = @(
            @{ Name = 'Notepad++' }
        )
        ... Uninstall-ADTApplication -Name $component.Name -ApplicationType MSI -FilterScript $previousFilter
        ... Uninstall-ADTApplication -Name $component.Name -ApplicationType EXE -FilterScript $previousFilter
        # --- SCCMAppHelper PreInstall end ---
```

Three things decide what it removes - two come from the row, one from the package:

* **the version** is the target - only installations that parse as a version *and* are lower
  are touched, so the same version and anything newer stay. A version that cannot be parsed
  as one (`19c`) means there is no "previous", and the block is skipped with a warning rather
  than falling back to uninstalling by name.
* **the name** is searched for with a wildcard on both sides, derived from `Name` by dropping
  a bracketed suffix and a trailing version: `Notepad++ (x64)` searches for `*Notepad++*`,
  `7-Zip 26.02 (x64 edition)` for `*7-Zip*`. The editor spells the result out under the
  checkbox before anything is saved - worth a look for a product whose name is a prefix of
  other products.

* **the kind of installer** this package holds - an MSI in `Files\` or not. An installation of
  the product made by the *other* kind is removed whatever its version. Two installers of one
  product share a folder - an EXE-installed 7-Zip 26.01 next to an MSI-installed 7-Zip 26.02,
  say: the version rule alone would keep the MSI, which then owns nothing but a registry entry.
  MSI entries go first (msiexec removes its files cleanly), EXE entries second.

Unticking the box removes the block again on the next build.

Two warnings at build time belong to the same family of mistakes: a row whose `ProductCode` is
set while `Files\` holds no MSI (a winget manifest that offers both installers) - a Registry or
MSI detection built from that code looks for a key this package never writes and reports
"installed" wherever the MSI is present by other means, so nothing ever runs; and an EXE
package without an `UninstallCmd` - its uninstall deployment type, and every supersedence that
relies on it, removes nothing.

For an EXE package the uninstall command is filled in rather than asked for:

```powershell
Uninstall-ADTApplication -Name '7-Zip' -ApplicationType EXE -AdditionalArgumentList '/S'
```

PSADT finds the product's uninstall key by name, runs its `UninstallString` (the
`QuietUninstallString` when there is one) and appends the silent switch. The switch depends on
the engine that built the installer, and the installer says which one it is - not in its
version resource, but in the strings of its stub: `Inno Setup`, `Nullsoft` (NSIS), `.wixburn`
(Burn), `InstallShield`, 7-Zip's own installer, a Visual Studio style bootstrapper. The tool
reads that from the file (`Get-InstallerEngine`) wherever it has one - From EXE in the editor,
an installer picked from disk, the file winget downloaded, and on Edit the installer in
`Files\` of an existing package whose uninstall field is empty - and fills both commands. An
installer of unknown type gets `/S` with a comment saying so; only then does the From EXE
warning appear.

| Engine | Install | Uninstall (`-AdditionalArgumentList`) |
| --- | --- | --- |
| Inno Setup | `/VERYSILENT /SUPPRESSMSGBOXES /NORESTART` | the same |
| NSIS, 7-Zip | `/S` | `/S` |
| Burn (WiX bundle) | `/quiet /norestart` | `/quiet /norestart` |
| InstallShield | `/s /v"/qn REBOOT=ReallySuppress"` | `/s` - check the vendor's notes |
| Visual Studio bootstrapper | `--quiet --norestart --wait` | the same |
| unknown | `/S` (guess, commented) | `/S` (guess, commented) |

`DetectionMethod` is a list rather than a free text field, and what `DetectionPattern` has to
contain depends on it - so the hint under the field follows the method, and the field is
disabled where nothing belongs in it:

| Method | `DetectionPattern` | Install commands |
| --- | --- | --- |
| `MSI` | nothing - the ProductCode column, or the single MSI in `.\Files` | empty, PSADT deploys the MSI itself |
| `Registry` | the uninstall key | yours |
| `File` | the full path of the installed file | yours |
| `Script` | nothing - `SupportFiles\detection.ps1` | yours |

Picking `File` puts `%ProgramFiles%\` into the empty field as a starting point, and takes it
back out if the method changes again. It is a stepping stone, not an answer: OK refuses a path
that is still only that, ends at a folder, or is empty, and says what is missing. Left as it
was, ConfigMgr would look for a file called `ProgramFiles` on every client and never find it.

## winget as a source

Behind **Add... -> From winget**, **New version...** and the **From winget...** button of the
record editor: where **From MSI...** and **From EXE...** read a file you picked, this one finds
the file first. Fetches the usual suspects without hunting for a download link. The source is the manifest
repository behind winget, [microsoft/winget-pkgs](https://github.com/microsoft/winget-pkgs),
read directly over HTTPS - the `winget` client itself is **not** used, because it is a per
user MSIX and is missing on Windows Server 2022.

### Finding a package

The search does what the winget client does: it does not ask GitHub. The client downloads a
prebuilt index from Microsoft's CDN - `source.msix`, holding an SQLite database with every
package id, name, moniker, version and publisher of the repository - and searches that. So
does the tool: the first search fetches it into `Config\winget-index\index.db` (a few dozen
MB), it is refreshed once a day or on **Update index**, and from then on a search is a local
query that answers in a moment, by id, name, moniker and publisher. Resolving the newest
version of a package costs no request either. Only the manifests and the installer are still
fetched, from `raw.githubusercontent.com` and the vendor, neither of which counts against the
GitHub API limit.

The database is read through `winsqlite3.dll`, which every Windows since 10 / Server 2016
ships in `System32` - nothing to install, no binary in the repository.

The dialog tries, in order:

1. The **curated list** in `Config\catalog.json` - your own front page, matched first.
2. The **index**, as above.
3. The **repository walk** over the GitHub contents API, only when the index cannot be
   fetched or read. This fallback has its limits: the repository is keyed by
   **publisher** - `manifests/<letter>/<Publisher>/<Package>` - so it cannot be searched by
   product name, and unauthenticated GitHub allows 60 requests an hour, of which one search
   spends up to fifteen. A full package id (anything containing a dot) is resolved directly.

Whatever is found can be kept: **Remember** writes it into `catalog.json`, so it
is found first next time. The list is meant to hold what you actually deploy.

### What the dialog then does

1. **Pick** from `Config\catalog.json`, or search the repository for anything else.
2. **Resolve** the newest version, and say which versions of it `Apps.csv` already holds.
3. **Confirm** - the dialog names the installer, the URL and the SHA256. Nothing is
   downloaded before this.
4. **Download** into `<sourceRoot>\_DL\<Name> - <Version>\`, checked against the hash in the
   manifest. A file that does not match is deleted.
5. **Read** the file the same way the **From MSI...** button does, and report its Authenticode
   signer.
6. **Fill in** the record - publisher, name, version, detection method, ProductCode and the
   install command - and leave the rest to `OK`. On OK the package is built with the
   installer in `Files\`.

Where a manifest offers several installers, an MSI wins over an EXE: it carries a ProductCode,
which means native detection and PSADT's zero-config MSI deployment, so nothing has to be
maintained by hand. For an EXE the uninstall key comes from `AppsAndFeaturesEntries` in the
manifest - for 7-Zip that is literally `7-Zip`, which is exactly what `DetectionPattern`
wants.

**New version...** on an existing row resolves the same package again without asking: the
`Notes` column remembers the package id, and failing that the curated list is matched by
name. The name, the publisher and a detection that was worked out by hand stay; version,
ProductCode and the commands follow the new installer. Publishing then wires the supersedence
to the older versions as usual.

Nothing that is downloaded is ever executed - the index is data, and so is the installer until
the client runs it.

## Package layout

```
<sourceRoot>\<Name> - <Version>\      <- PSADT v4 root, and the ConfigMgr content location
    Invoke-AppDeployToolkit.ps1
    Files\
    Config\config.psd1                <- log path patched to psadtLogPath
    SupportFiles\
        detection.ps1                 <- optional, only for DetectionMethod = Script
        logo.png                      <- optional, wins over Logos\
```
A package holds its PSADT content and nothing else. The application icon and,
where one is needed, the detection script are rendered into a temporary folder
at publish time and removed again afterwards - so a fix in the tool reaches
packages built with an earlier version without touching them.

That is why the content sits in the package folder itself rather than a `Content`
subfolder: a subfolder costs eight characters of path length, and large packages with deep
folder trees come close to the 260 character limit over UNC as it is. Past it, ConfigMgr
reports "Could not find file", which points nowhere near the cause.

`packageLayout = Subfolder` keeps the content in a `Content` subfolder. Either way the layout of an existing
package is read from the package itself, so both keep working and nothing has to be moved.

### Path length

Every package on the share is measured when the list is read - the longest path as the site
will address it, over UNC - and one past 259 characters shows as `Path too long`, with the
worst file and the number of characters to cut in the tooltip and in the dialog. The same
measurement runs when a package is built, so an application added from winget or from a file
says so in a message right away, while renaming is still cheap. Publishing stops before
anything is created when a file would still land past the limit, and names the files.

The local path is not what decides it - the site reaches the package through the content
share, so the **server name is part of every path**: a package that fits under a short server
name can be past the limit under a longer one, and then publishes on one site and not on the
other.

Without the check ConfigMgr reports `could not find file` for a file that is plainly there,
and it fails halfway: the application is created, the deployment type is not.

The shortest way out is usually a shorter package folder, and that name comes from the `Name`
and `Version` columns of the app list - `Microsoft SQL Server Management Studio - 22.9.2` is
48 characters, `SSMS - 22.9.2` is 14. Shortening `sourceRoot` works too, but it re-points
every package at a new location and every client then downloads all of them again.

### Where the logs are

Every package gets `LogPath` in its `Config\config.psd1` rewritten to `psadtLogPath`, which is
`C:\Windows\CCM\Logs\PSADT` by default. **Not** `C:\Windows\Logs\Software`, where PSADT would
put them and where you will otherwise look for them in vain. They sit next to the ConfigMgr
client logs on purpose - `AppEnforce.log`, `AppDiscovery.log` and the PSADT log of the same
run are then in one folder and one CMTrace window.

Packages built by hand keep whatever their own config says until the tool builds them.

### Importing existing packages

Every folder below `sourceRoot` named `<Name> - <Version>` with a PSADT structure inside
counts as a package - whatever built it, and whichever toolkit generation: PSADT 4
(`Invoke-AppDeployToolkit.ps1`, `$adtSession`, `Config\config.psd1`) and PSADT 3
(`Deploy-Application.ps1`, `$appVendor` and friends, `AppDeployToolkitConfig.xml`) are both
read and written, and a PSADT 3 package is published with `Deploy-Application.exe` in the
command line. A folder with neither script is listed as `Legacy`: it is there, and the tool
does not touch it - nothing can be read from it and nothing written into it, so it cannot be
edited, built or published. Add the application afresh, or put a PSADT structure into the
folder.

A package the master list does not know shows up with `Definition = -`; **Build / Import** or
**Publish** takes it over first:

* name and version come from the folder name (`<Name> - <Version>`, split at the last
  separator)
* publisher and detection settings come from `Apps.csv` if a row with that name and version
  exists, otherwise from `AppVendor` in the PSADT script - only if both are missing does the
  tool ask
* the install and uninstall commands are read out of the script as they stand and put into
  the row, and the script's sections are wrapped into the tool's marked block - same lines,
  only marked - so the row is the source of truth from then on and **Edit** works on it like
  on any other
* an existing `SupportFiles\logo.png` is reused as the application icon
* apps that were not in `Apps.csv` are appended to it, so the master list stays complete

### Where the metadata lives

There is no separate metadata file - a package describes itself:

| Value | Source |
| --- | --- |
| Name, version | the folder name `<Name> - <Version>` - the naming convention is the key |
| Publisher | `AppVendor` in the `$adtSession` block of `Invoke-AppDeployToolkit.ps1` |
| Author, date | `AppScriptAuthor` / `AppScriptDate` in the same block |
| Description | `Notes` of the matching `Apps.csv` row, otherwise the name |
| Detection | the `Apps.csv` row - rendered into clauses or a script at publish time |

**Phases.** Six columns of the row go into the package's PSADT script, each as a tagged
block at PSADT's own marker and rewritten on every build: `PreInstallCmd`, `InstallCmd`,
`PostInstallCmd`, `PreUninstallCmd`, `UninstallCmd`, `PostUninstallCmd`. An empty column removes
its block. The uninstall-previous block the tool generates sits in Pre-Install after the row's
own code. Importing a package reads what stands in those sections into the row and wraps it,
so a package built by hand or by an older tool is managed from then on.

**MSI packages**: the tool writes `Start-ADTMsiProcess -Action Install -FilePath '<the MSI>'`
into the Install block and the Uninstall counterpart into the Uninstall block; the row's
command fields are ignored (the editor greys them out). The ProductCode for the detection is
read from the MSI in `.\Files` at publish time, not from the row. PSADT's zero-config MSI
deployment is not relied on: it only fires while `AppName` is empty, and a package once built
with another detection method keeps its `AppName` - nothing would be installed and every
deployment would end in 0x87D00324.

`$adtSession` is read through the PowerShell AST, so reformatting or double quotes do not
break it.

## Detection

Detection is native wherever ConfigMgr can evaluate it itself - the client checks a clause
directly, with no script host, no execution context and no timeout involved.

| `DetectionMethod` | Clause | `DetectionPattern` holds |
| --- | --- | --- |
| `MSI` | Windows Installer, ProductCode, `ProductVersion >= Version` | nothing - the ProductCode column, or the single MSI in `.\Files` |
| `Registry` | `DisplayVersion >= Version` below the uninstall key | the uninstall key |
| `File` | file version `>= Version`, existence when the version is not comparable | the full path of the file |
| `Script` | a PowerShell script | nothing |

For `Registry`, a bare name is taken below
`SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall`, a value already starting with
`SOFTWARE\` is used as it is, and an empty pattern falls back to the ProductCode - which is
exactly the uninstall key of an MSI installed product. Both registry views are checked and
connected with **Or**, because a 32 bit product on a 64 bit client registers below
`Wow6432Node`.

For `File`, the pattern is the full path of the installed file, environment variables included
- `%ProgramFiles%\Notepad++\notepad++.exe`. A path holding a variable gets both views as well,
again connected with **Or**: the client resolves `%ProgramFiles%` and `%SystemRoot%\System32`
differently depending on which one the clause asks for, and the 32 bit view alone would look
in `Program Files (x86)` and never find an x64 application. A literal path gets a single
clause, because there is nothing left to redirect.

A version that does not parse as a `[version]` (`19c` and the like) turns the clause into an
existence check.

### When a clause is not enough

`DetectionMethod = Script` reads `SupportFiles\detection.ps1` from the package (below `Content\` only in the Subfolder layout, directly in the package root in the default Flat layout), so
hand written detection travels with the content. The tool copies it verbatim and only
prepends its signature. ConfigMgr script detection evaluates:

| Result | Meaning |
| --- | --- |
| exit code 0 + output on STDOUT | application **is** installed |
| exit code 0 + no output | application is **not** installed |
| exit code <> 0 | detection failed |

The templates in `Templates\` follow that contract - they only write to STDOUT when the
application really is detected, and they log every decision to `psadtLogPath`. `Custom` is
still accepted as the former name of this method.

### Changing the detection of a published application

Detection clauses can only be added, never replaced: a clause created together with the
deployment type cannot be removed again - `Set-CMScriptDeploymentType` reports it as "not
found" and leaves it in place. The tool therefore compares the detection first and only
touches it when it really differs, and verifies the result afterwards. If a deployment type
is left with more rules than it should have, the tool says so - correct it in the console.

## Configuration

`Config\config.json` has two parts: the `sites` array holds everything that differs between
ConfigMgr environments, all remaining keys are shared across sites.

### Sites

```json
"activeSite": "",
"sites": [
    { "name": "Production (P01)", "siteCode": "P01", "siteServer": "cm01.contoso.com", ... },
    { "name": "Test (T01)",       "siteCode": "T01", "siteServer": "cm02.contoso.com", ... }
]
```

| Key | Meaning |
| --- | --- |
| `name` | Display name in the site picker |
| `siteCode`, `siteServer` | ConfigMgr site - the site drive is created on demand |
| `sqlServer`, `database` | The main list reads the site's applications, deployment types and deployments from the database (a few tenths of a second; the provider path takes seconds and grows with every application) and falls back to the provider when the database is not reachable; also used by the outdated-apps report. Empty `database` means `CM_<siteCode>` |
| `sourceRoot` | UNC path of the package share - used as the content location |
| `sourceRootLocal` | Local path of the same share, used when the tool runs on the site server |
| `distributionPointName` / `distributionPointGroupName` | Distribution target (group wins if both are set) |
| `limitingCollectionName` | Limiting collection for new collections |
| `applicationFolderPath`, `collectionFolderPath` | Optional console folders for new applications and collections. `Apps` is enough - site code and root node are filled in (`<siteCode>:\Application\Apps` and `<siteCode>:\DeviceCollection\Apps`), and missing folders are created. Empty means the console root. |

With a single site nothing is asked. With several sites the tool asks once per session and
remembers the choice; **Tools -> Switch ConfigMgr site** changes it, and `activeSite`
(name or site code) pins a default so the question never appears. The active site is shown
in the title bar of the main window.

A config without a `sites` array still works - its top level keys are then treated as one
site.

### Shared keys

| Key | Meaning |
| --- | --- |
| `installCommand`, `uninstallCommand` | Deployment type command lines |
| `collections` | Collections created per application. Each entry has a `namePattern` where `{App}` becomes `Name - Version`, a `deployPurpose` (`Required` or `Available`), a `userNotification` and an optional `folderPath` - the console folder below `DeviceCollection` for that collection, so required and available collections can live apart. Empty falls back to `collectionFolderPath` of the site. The settings dialog edits these on their own **Collections** tab |
| `globalDeployments` | Deployments to existing collections, e.g. an "all apps" catalog collection. Each entry names its `collectionName` and its `deployPurpose` |
| `supersedeOlderVersions` | Wire the new application as superseding older versions of the same product |
| `supersedenceUninstall` | Uninstall the old version when superseding |
| `distributeContent`, `createDeployments` | Switch off to only create the application |
| `openExplorerOnCreate`, `openEditorOnCreate` | Interactive steps during packaging |
| `packageAuthor` | Author written into the PSADT script, empty = current user |
| `packageLayout` | `Flat` or `Subfolder` - see **Package layout** |
| `psadtLogPath` | Where the packages write their PSADT logs. Patched into every package's `Config\config.psd1` |
| `maximumRuntimeMins`, `estimatedRuntimeMins` | Runtime on the deployment type |
| `editor` | Program that **Edit script** opens the PSADT script with, empty = `notepad` |
| `removeExistingPackageDirOnEachRun` | Delete an existing package folder before rebuilding it. `false`, and it should stay that way unless you mean it |

Everything is idempotent: existing applications get their deployment type and detection
updated, existing collections and deployments are reused.

**The content is only sent to the distribution points when it really changed.** Publishing an
unchanged package prints `Content already distributed and unchanged - nothing to send`. That
is not laziness: `Update-CMDistributionPoint` creates a *new content object* on every call,
never a new version of the existing one, and every client then downloads the whole package
again. Repeated refreshes of a large package fill the client cache, and once it is full every
further distribution fails with `0x87D01201` **while the client goes on running the old content
without reporting anything**. The tool therefore keeps a fingerprint
of the content folder - file count, total bytes, newest write time - in the deployment type
comment and compares it before refreshing.

To force a refresh anyway, change something in the content folder, or update the content by
hand in the console.

## Tools

* **Update collections** - triggers a membership update for all patterns in `collectionUpdatePatterns`.
* **Rebuild outdated apps** - refills `outdatedAppsCollectionName` with clients running a
  version older than the one deployed as required (SQL based).
* **Role collection membership** - adds or removes a role collection (`rol-dev-*`) as an
  include rule of the application collections (`ins-*`).
* **Switch ConfigMgr site** - work against another site of the `sites` list.
* **Add ConfigMgr site** - the setup assistant described above.
* **Check site configuration** - tests provider, package share, console module, SQL and the
  collections of the active site and prints a report.
* **Move source root** - moves the package share to a shorter UNC root, for the 260 character
  path limit that counts `\\server\share\<package>\<file>` as the site reads it (see *Package
  layout*). Asks for the new folder on the site server and the new share, previews, then: the
  folders (one rename on the same volume; a copy across volumes, and it says so beforehand),
  the share (created on the site server with the old share's access list; elsewhere create it
  first), every deployment type on the site whose content location lies below the old root -
  spelled with any server name, also the ones not published by this tool - and finally
  `config.json`. A run that stops halfway is started again and continues. Every re-pointed
  deployment type gets a new content object, which the site distributes to the DPs by
  itself; clients download a package again the next time they repair, uninstall or re-install
  it, installed applications stay as they are.

## Logos

`Logos\<App>.png` becomes the icon of the ConfigMgr application, scaled down to 250x250 if
needed. A file named exactly like the `Name` column always wins; beyond that the tool falls
back in this order:

1. the name without a bracketed suffix or trailing version - `7-Zip.png` covers
   `7-Zip 26.02 (x64 edition)` and `Notepad++.png` covers `Notepad++ (x64)`
2. the longest logo name that is a prefix of the app name
3. the longest logo name that starts with the app name - `Oracle_Database_Client.png` covers
   `Oracle`

Only spaces and underscores count as a boundary, so `PDF` never picks up
`PDF-XChange Editor.png`. Without a match, `defaultlogo.png` is used.

## Tests

```powershell
powershell.exe -ExecutionPolicy Bypass -File .\Tests\Test-Dialogs.ps1
```

Starts the tool and operates it from a second process through UI Automation: checks the
main window and its buttons, opens the record editor through **Add... -> Blank record**, and
cancels back out. With the winget leg it really downloads an installer, confirms the record
and builds the package - that is what the feature does, and both are easy to undo. It does
need a reachable site, because the main window asks ConfigMgr for the site column.

```powershell
powershell.exe -ExecutionPolicy Bypass -File .\Tests\Test-RenamePackageFolder.ps1
```

Checks that the import renames a package folder all or nothing: with one file held open the
rename fails and every file stays under the old name; without a lock everything moves. Needs
no site. Folders are renamed with `[System.IO.Directory]::Move`, not `Move-Item`, which under
Windows PowerShell 5.1 moves a folder file by file and stops half way at an open file. Every
remaining `Move-Item` carries a `# file, not a folder` note at the end of its line.

Two constraints shaped the dialogs and are worth keeping in mind when adding one:

* **Address a window by its `AutomationId`, not its title.** WPF derives a window's automation
  name from its content, so a window whose content is a single control reports that control's
  name instead of the caption.
* **Use `Show-MessageDialog`, not `[System.Windows.MessageBox]`.** A Win32 control is driven by
  posting it a window message, and User Interface Privilege Isolation blocks that across
  processes - its buttons advertise the Invoke pattern and then throw when it is used. A
  MessageBox in the middle of a workflow makes that workflow impossible to test.

Author: alexander@zarenko.net - https://blog.zarenko.net

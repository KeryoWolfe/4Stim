<#
Packages a 4Stim build for testers: one mod-manager archive,

  4Stim-<version>.zip  a FOMOD installer (owner, 22 December 2026): the
                       framework (plugin, settings, data, HUD, icons,
                       sounds, scripts) always, and, ticked by default, the
                       test animation pack and the Equip Objects add-on
                       (strap-ons and tongues, Optional\4Stim Equip Objects
                       in this repository), and, unticked, the 4Affinity
                       example when it's packaged. -NoFomod writes the old
                       single mod (everything but 4Affinity, no installer).

and, when its script has been compiled, the API example mod,

  4Affinity-<version>.zip  examples\4Affinity (its plugin,
                       script and MCM page; FourAffinityQuest.pex from
                       -AffinityMod's Scripts folder or -ScriptDirs)

plus the testers' read-me beside it (docs\BETA.md for -Stage beta, the
default; docs\ALPHA.md for -Stage alpha), in .\release\.

What goes in follows SOURCE_AUDIT.md's provenance list (roadmap 3.4): OStim's
base animations without the vampire and tailjob ones (owner, 31 October
2026), no other pack, no test patch, nothing from Skyrim. The archives are
checked for those before they're written; anything that shouldn't be there
stops the packaging.

Run from anywhere, after building everything you want in it:
  xmake build -r                 (the plugin)
  Interface-src\build.bat        (the HUD and picker, if they changed)
  the Papyrus compiler           (the FourStim scripts)

  powershell -ExecutionPolicy Bypass -File tools\package.ps1 [-Stage alpha|beta]

The plugin, settings, data files and script sources come from this repository
(so testers get the default 4Stim.ini, not yours); the HUD movies, icons and
sounds from your 4Stim Core mod folder; the compiled scripts from the first of
-ScriptDirs that has them; the test animations and OStim's scene files from
your 4Stim Test Anims mod folder, with this repository's additions file. It
stops if anything is missing and warns about anything that looks older than
its source.
#>
param(
    [ValidateSet("alpha", "beta")]
    [string]   $Stage        = "beta",
    [string]   $CoreMod      = "D:\Naked Commonwealth\mods\4Stim Core",
    [string]   $TestAnimsMod = "D:\Naked Commonwealth\mods\4Stim Test Anims",
    [string]   $AffinityMod = "D:\Naked Commonwealth\mods\4Affinity",
    [string[]] $ScriptDirs   = @(
        "D:\Naked Commonwealth\overwrite\Scripts",
        "G:\SteamLibrary\steamapps\common\Fallout 4\Data\Scripts",
        "D:\Naked Commonwealth\mods\4Stim Core\Scripts"),
    [string]   $Out = "",
    [switch]   $NoFomod
)

$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem

$Repo = Split-Path -Parent $PSScriptRoot
if (-not $Out) { $Out = Join-Path $Repo "release" }

$version = (Select-String -Path (Join-Path $Repo "xmake.lua") -Pattern 'set_version\("([^"]+)"\)').Matches[0].Groups[1].Value
$tag = "$version-$Stage"
$Scripts = @("FourStim", "FourStimScene", "FourStimMenu", "FourStimUndress", "FourStimPhysics", "FourStimErection", "FourStimFurniture",
    "FourStimMCM", "FourStimOptions",
    # OStim's API scripts (docs\API.md)
    "FourThread", "FourThreadBuilder", "FourLibrary", "FourMetadata", "FourActor", "FourFurniture", "FourActorUtil", "FourSequence",
    "FourModEvents", "FourJSON", "FourStimFactions",
    # OStim's Papyrus-only API scripts (OData, OEvent, OUndress)
    "FourData", "FourEvent", "FourUndress")
# Content the owner has no permission to ship or that makes no sense in
# Fallout 4 (SOURCE_AUDIT.md, "Never packaged"): skipped from the test pack,
# and refused anywhere else.
$Excluded = '(?i)vampir|drained|tail'
$Forbidden = '(?i)futanari|raknar|OStim\.esp$|nemesis'
$skippedContent = @()
$problems = @()
$warnings = @()

function Need([string] $path, [string] $what) {
    if (-not (Test-Path -LiteralPath $path)) { $script:problems += "$what not found: $path" }
    return $path
}

# Entries are (source path, path in the archive) pairs, in typed lists (a
# plain PowerShell array would unroll a single pair into two strings).
function New-List { return , (New-Object 'System.Collections.Generic.List[object]') }

function Add-File($list, [string] $src, [string] $dst) {
    $list.Add(@($src, $dst))
}

# Every file under $dir (recursively), under $prefix in the archive.
function Add-Tree($list, [string] $dir, [string] $prefix, [string[]] $skip = @()) {
    if (-not (Test-Path -LiteralPath $dir)) { $script:problems += "folder not found: $dir"; return }
    $root = (Resolve-Path -LiteralPath $dir).Path.TrimEnd('\')
    foreach ($f in Get-ChildItem -LiteralPath $root -Recurse -File) {
        $name = $f.Name
        if ($name -like "*.bak" -or ($skip | Where-Object { $name -like $_ })) { continue }
        $rel = $f.FullName.Substring($root.Length + 1).Replace('\', '/')
        if (($prefix -like "*animations*" -or $prefix -like "*Scenes*") -and $rel -match $Excluded) {
            $script:skippedContent += $f.Name
            continue
        }
        $list.Add(@($f.FullName, ($prefix.TrimEnd('/') + '/' + $rel).TrimStart('/')))
    }
}

function Write-Zip([string] $zipPath, $entries) {
    if (Test-Path -LiteralPath $zipPath) { Remove-Item -LiteralPath $zipPath }
    $zip = [System.IO.Compression.ZipFile]::Open($zipPath, [System.IO.Compression.ZipArchiveMode]::Create)
    try {
        $seen = @{}
        foreach ($e in $entries) {
            if ($seen.ContainsKey($e[1])) { continue }  # first source wins
            $seen[$e[1]] = $true
            [void][System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, $e[0], $e[1], [System.IO.Compression.CompressionLevel]::Optimal)
        }
    } finally {
        $zip.Dispose()
    }
    "{0}: {1} files, {2:N1} MB" -f (Split-Path -Leaf $zipPath), $seen.Count, ((Get-Item -LiteralPath $zipPath).Length / 1MB)
}

# ---- 4Stim (the framework) ----
$core = New-List

# releasedbg is the default build mode (xmake.lua); an older "release" build is used if that's all there is.
$dllPath = Join-Path $Repo "build\windows\x64\releasedbg\4Stim.dll"
if (-not (Test-Path -LiteralPath $dllPath)) { $dllPath = Join-Path $Repo "build\windows\x64\release\4Stim.dll" }
$dll = Need $dllPath "the plugin (run xmake build -r)"
Add-File $core $dll "F4SE/Plugins/4Stim.dll"
if (Test-Path -LiteralPath $dll) {
    $built = (Get-Item -LiteralPath $dll).LastWriteTime
    $newer = @(Get-ChildItem -LiteralPath (Join-Path $Repo "src") -File) + @(Get-Item -LiteralPath (Join-Path $Repo "xmake.lua")) |
        Where-Object { $_.LastWriteTime -gt $built }
    if ($newer) { $warnings += "4Stim.dll is older than " + (($newer | ForEach-Object Name) -join ", ") + ": rebuild with xmake build -r?" }
}

Add-File $core (Need (Join-Path $Repo "Data\F4SE\Plugins\4Stim.ini") "the default 4Stim.ini") "F4SE/Plugins/4Stim.ini"
# OStim's API factions, form lists and keywords (tools\make-api-plugin.py).
Add-File $core (Need (Join-Path $Repo "Data\4Stim.esl") "4Stim.esl (python tools\make-api-plugin.py <OStim.esp> Data\4Stim.esl)") "4Stim.esl"
# Every data folder and file in Data\F4SE\Plugins\4Stim (actions, events,
# expressions, furniture, lights, physics, voice sets...), except the scene
# files: the test pack brings its own.
$dataRoot = Join-Path $Repo "Data\F4SE\Plugins\4Stim"
foreach ($d in Get-ChildItem -LiteralPath $dataRoot -Directory) {
    if ($d.Name -eq "Scenes") { continue }
    Add-Tree $core $d.FullName "F4SE/Plugins/4Stim/$($d.Name)"
}
foreach ($f in Get-ChildItem -LiteralPath $dataRoot -File) {
    Add-File $core $f.FullName "F4SE/Plugins/4Stim/$($f.Name)"
}
Add-Tree $core (Join-Path $Repo "Data\Interface\4Stim\Themes") "Interface/4Stim/Themes"
Add-Tree $core (Join-Path $Repo "Data\Interface\Translations") "Interface/Translations"
# The MCM page (docs\MCM.md): its config from here, its logo movie (built by
# Interface-src\build.bat) from the Core mod.
Add-Tree $core (Join-Path $Repo "Data\MCM\Config\4Stim") "MCM/Config/4Stim"
Add-File $core (Need (Join-Path $CoreMod "MCM\Config\4Stim\lib.swf") "the MCM logo movie lib.swf") "MCM/Config/4Stim/lib.swf"

foreach ($movie in "FourStimHUDMenu.swf", "FourStimPickerMenu.swf") {
    Add-File $core (Need (Join-Path $CoreMod "Interface\$movie") "the HUD movie $movie") "Interface/$movie"
}
Add-File $core (Need (Join-Path $CoreMod "Interface\4Stim\HUDLogo.swf") "the HUD logo") "Interface/4Stim/HUDLogo.swf"
Add-Tree $core (Join-Path $CoreMod "Interface\4Stim\Icons") "Interface/4Stim/Icons"
Add-Tree $core (Join-Path $CoreMod "Sound") "Sound"

foreach ($s in $Scripts) {
    $psc = Need (Join-Path $Repo "Data\Scripts\Source\User\$s.psc") "the script source $s.psc"
    Add-File $core $psc "Scripts/Source/User/$s.psc"
    $pex = $ScriptDirs | ForEach-Object { Join-Path $_ "$s.pex" } | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
    if (-not $pex) {
        $problems += "compiled script $s.pex not found in: " + ($ScriptDirs -join "; ") + " (compile it, or pass -ScriptDirs)"
        continue
    }
    Add-File $core $pex "Scripts/$s.pex"
    if ((Test-Path -LiteralPath $psc) -and (Get-Item -LiteralPath $pex).LastWriteTime -lt (Get-Item -LiteralPath $psc).LastWriteTime) {
        $warnings += "$s.pex ($pex) is older than its source: recompile it?"
    }
}

# ---- 4Stim Test Anims ----
$anims = New-List
Add-File $anims (Need (Join-Path $TestAnimsMod "4StimTestAnims.esp") "4StimTestAnims.esp") "4StimTestAnims.esp"
# The base scenes: OStim NG's own scene files, unmodified and under OStim's
# ids (so OStim add-on packs that hub onto them work), from the mod's
# "4Stim Test Anims" scene folder; and this repository's 4StimTestAnims.json,
# 4Stim's additions (redress scenes, undress steps, test sequences).
Add-Tree $anims (Join-Path $TestAnimsMod "F4SE\Plugins\4Stim\Scenes\4Stim Test Anims") "F4SE/Plugins/4Stim/Scenes/4Stim Test Anims" @("*.bak")
Add-File $anims (Need (Join-Path $Repo "Data\F4SE\Plugins\4Stim\Scenes\4StimTestAnims.json") "the test pack's additions file") "F4SE/Plugins/4Stim/Scenes/4StimTestAnims.json"
# Only the animations 4StimTestAnims.esp plays (meshes\...\animations\OStim);
# the folder also holds AnimBridge's reconverted test files, which go with the
# other plugin ("4Stim Test Anims.esp") and aren't part of the test pack.
Add-Tree $anims (Join-Path $TestAnimsMod "meshes\actors\character\animations\OStim") "meshes/actors/character/animations/OStim" @("*.bak")

# ---- 4Stim Equip Objects (optional add-on) ----
$equip = New-List
$equipRoot = Join-Path $Repo "Optional\4Stim Equip Objects"
Need (Join-Path $equipRoot "4Stim - Equip Objects.esp") "the Equip Objects plugin" | Out-Null
Add-Tree $equip $equipRoot "" @("*.bak", "CREDITS.txt")
# Its credits beside the framework's files, under a name of their own.
Add-File $equip (Join-Path $equipRoot "CREDITS.txt") "4Stim Equip Objects - CREDITS.txt"

# ---- 4Affinity (the API example mod, examples\4Affinity) ----
# Its own archive, packaged when its script has been compiled; skipped with a
# warning otherwise (it's not part of the framework).
$affinity = New-List
$affinityRoot = Join-Path $Repo "examples\4Affinity"
$affinityPex = @((Join-Path $AffinityMod "Scripts")) + $ScriptDirs | ForEach-Object { Join-Path $_ "FourAffinityQuest.pex" } |
    Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
if ($affinityPex) {
    Add-File $affinity (Join-Path $affinityRoot "4Affinity.esp") "4Affinity.esp"
    Add-File $affinity $affinityPex "Scripts/FourAffinityQuest.pex"
    Add-Tree $affinity (Join-Path $affinityRoot "Scripts\Source") "Scripts/Source"
    Add-Tree $affinity (Join-Path $affinityRoot "MCM") "MCM"
    Add-File $affinity (Join-Path $affinityRoot "README.md") "4Affinity - ReadMe.md"
} else {
    $warnings += "FourAffinityQuest.pex not found: the 4Affinity example isn't packaged (compile it to include it)"
}

# Provenance check: nothing forbidden in any archive.
foreach ($pair in @(@("4Stim", $core), @("TestAnims", $anims), @("EquipObjects", $equip), @("4Affinity", $affinity))) {
    foreach ($e in $pair[1]) {
        if ($e[1] -match $Forbidden) { $problems += "$($pair[0]): $($e[1]) is not allowed in a package (SOURCE_AUDIT.md)" }
        if ($pair[0] -ne "TestAnims" -and $e[1] -match '\.hkx$') { $problems += "$($pair[0]): animation $($e[1]) outside the test pack" }
    }
}

if ($problems) {
    Write-Host "Not packaged:" -ForegroundColor Red
    $problems | ForEach-Object { Write-Host "  $_" -ForegroundColor Red }
    exit 1
}

New-Item -ItemType Directory -Force -Path $Out | Out-Null
Write-Host "4Stim $tag"
# One archive (owner, 18 November 2026): the framework, the test pack and the
# Equip Objects add-on together, one mod to install. Their files don't
# overlap; were one to, the framework's would win.
$all = New-List
if ($NoFomod) {
    foreach ($list in $core, $anims, $equip) { foreach ($e in $list) { [void]$all.Add($e) } }
} else {
    # A FOMOD installer (MO2, Vortex): each part in its own folder, picked in
    # fomod\ModuleConfig.xml.
    $parts = @(@("00 4Stim", $core), @("10 Test Animations", $anims), @("20 Equip Objects", $equip))
    if ($affinity.Count) { $parts += , @("30 4Affinity", $affinity) }
    foreach ($part in $parts) { foreach ($e in $part[1]) { [void]$all.Add(@($e[0], ($part[0] + '/' + $e[1]))) } }
    $fomodDir = Join-Path ([System.IO.Path]::GetTempPath()) "4Stim-fomod-$tag"
    New-Item -ItemType Directory -Force -Path $fomodDir | Out-Null
    $info = @"
<?xml version="1.0" encoding="utf-8"?>
<fomod>
  <Name>4Stim</Name>
  <Author>KeryoWolfe</Author>
  <Version>$version</Version>
  <Description>A port of OStim NG to Fallout 4. Needs F4SE and MCM.</Description>
  <Website>https://github.com/KeryoWolfe/4Stim</Website>
  <Groups><element>Animation</element></Groups>
</fomod>
"@
    $affinityPlugin = ""
    if ($affinity.Count) {
        $affinityPlugin = @"
          <plugin name="4Affinity (example add-on)">
            <description>An example mod for 4Stim's Papyrus API: companions offer a scene when their affinity reaches a new level, after a passed romance check, and after sleeping (the higher the affinity, the likelier). It has its own MCM page. Optional; it can also be installed later from its own archive.</description>
            <files><folder source="30 4Affinity" destination="" priority="0" /></files>
            <typeDescriptor><type name="Optional" /></typeDescriptor>
          </plugin>
"@
    }
    $config = @"
<?xml version="1.0" encoding="utf-8"?>
<config xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="http://qconsulting.ca/fo3/ModConfig5.0.xsd">
  <moduleName>4Stim $version</moduleName>
  <requiredInstallFiles>
    <folder source="00 4Stim" destination="" priority="0" />
  </requiredInstallFiles>
  <installSteps order="Explicit">
    <installStep name="Options">
      <optionalFileGroups order="Explicit">
        <group name="Add-ons" type="SelectAny">
          <plugins order="Explicit">
            <plugin name="Test Animations">
              <description>OStim's base animations and scene files, converted for Fallout 4, and 4Stim's test scenes. Without them (or another scene pack) 4Stim has nothing to play.</description>
              <files><folder source="10 Test Animations" destination="" priority="0" /></files>
              <typeDescriptor><type name="Recommended" /></typeDescriptor>
            </plugin>
            <plugin name="Equip Objects">
              <description>Strap-ons and tongues for the scenes that use them (OStim's equip objects).</description>
              <files><folder source="20 Equip Objects" destination="" priority="0" /></files>
              <typeDescriptor><type name="Recommended" /></typeDescriptor>
            </plugin>
$affinityPlugin
          </plugins>
        </group>
      </optionalFileGroups>
    </installStep>
  </installSteps>
</config>
"@
    $utf8 = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllText((Join-Path $fomodDir "info.xml"), $info, $utf8)
    [System.IO.File]::WriteAllText((Join-Path $fomodDir "ModuleConfig.xml"), $config, $utf8)
    [void]$all.Add(@((Join-Path $fomodDir "info.xml"), "fomod/info.xml"))
    [void]$all.Add(@((Join-Path $fomodDir "ModuleConfig.xml"), "fomod/ModuleConfig.xml"))
}
Write-Zip (Join-Path $Out "4Stim-$tag.zip") $all
if ($affinity.Count) { Write-Zip (Join-Path $Out "4Affinity-$tag.zip") $affinity }
$readme = if ($Stage -eq "beta") { "docs\BETA.md" } else { "docs\ALPHA.md" }
Copy-Item -LiteralPath (Join-Path $Repo $readme) -Destination (Join-Path $Out "4Stim-$tag-ReadMe.md") -Force
if ($skippedContent) { Write-Host ("Left out (vampire / tailjob): {0} file(s)" -f $skippedContent.Count) }
Write-Host "Read-me: 4Stim-$tag-ReadMe.md"
Write-Host "In: $Out"
if ($warnings) {
    Write-Host ""
    $warnings | ForEach-Object { Write-Host "Warning: $_" -ForegroundColor Yellow }
}

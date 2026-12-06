$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$Root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
$Api = 'https://api.modrinth.com/v2'
$Game = '26.3'
$Loader = 'fabric'
$LoaderVersion = '0.20.1'
$PackVersion = (Get-Content (Join-Path $Root '.github/release-version.txt') -Raw).Trim()
if ($PackVersion -notmatch '^\d+\.\d+\.\d+(-?[0-9A-Za-z][0-9A-Za-z.-]*)?$') { throw "无效的发布版本号：$PackVersion" }
$Out = Join-Path $Root 'release'
$Stage = Join-Path $Root '.build_full_pack'
$GameRoot = Join-Path $Stage '.minecraft'
$ModsDir = Join-Path $GameRoot 'mods'
$ModNames = @{}
$IndexFiles = New-Object System.Collections.Generic.List[object]
$Resolved = @{}
$MetaCache = @{}
$Warnings = New-Object System.Collections.Generic.List[string]
$Utf8 = New-Object System.Text.UTF8Encoding($false)

function Get-Meta([string]$Project) {
    if ($MetaCache.ContainsKey($Project)) { return $MetaCache[$Project] }
    $Meta = Invoke-RestMethod "$Api/project/$Project" -TimeoutSec 45
    $MetaCache[$Project] = $Meta
    return $Meta
}
function Get-Version([string]$Project,[string[]]$Platforms) {
    # Prefer the project version-list endpoint. If Modrinth rejects that route
    # for a particular project, use the version IDs exposed by project metadata
    # and resolve each version individually instead of aborting dependency setup.
    $AllVersions = @()
    try {
        $AllVersions = @(Invoke-RestMethod "$Api/project/$Project/version" -TimeoutSec 60)
    } catch {
        $ListError = $_.Exception.Message
        Write-Host "[VERSION-LIST-FALLBACK] $Project list endpoint failed: $ListError" -ForegroundColor Yellow
        $ProjectMeta = Get-Meta $Project
        foreach ($VersionId in @($ProjectMeta.versions)) {
            if ([string]::IsNullOrWhiteSpace([string]$VersionId)) { continue }
            try {
                $Candidate = Invoke-RestMethod "$Api/version/$VersionId" -TimeoutSec 45
                if ($Candidate.project_id -eq $Project) { $AllVersions += $Candidate }
            } catch {
                Write-Host "[VERSION-READ-SKIP] $Project / $VersionId : $($_.Exception.Message)" -ForegroundColor DarkYellow
            }
        }
        if ($AllVersions.Count -eq 0) {
            throw "Modrinth version list failed for $Project and metadata fallback found no readable versions. List error: $ListError"
        }
    }
    # Strict release gate: the Modrinth version must target ONLY Minecraft 26.3
    # and ONLY the Fabric loader. Mixed-version or multi-loader releases are rejected.
    $IsDatapack = $Platforms -contains 'datapack'
    $Versions = @($AllVersions | Where-Object {
        @($_.game_versions).Count -eq 1 -and
        $_.game_versions[0] -eq $Game -and
        if ($IsDatapack) { @($_.loaders).Count -eq 1 -and $_.loaders[0] -eq 'datapack' }
        else { @($_.loaders).Count -eq 1 -and $_.loaders[0] -eq $Loader }
    })
    if ($Versions.Count -eq 0) {
        $Available = @($AllVersions | ForEach-Object {
            "$($_.version_number) [game=$(@($_.game_versions) -join ',') ; loaders=$(@($_.loaders) -join ',')]"
        } | Select-Object -First 8)
        Write-Host "[VERSION-NONE] ${Project}: no $Game / $($Platforms -join ',') version. Recent versions: $($Available -join ' | ')" -ForegroundColor Red
        return $null
    }
    if ($Project -eq '3vGajyPr') {
        $Selected = Invoke-RestMethod "$Api/version/Cot6K42R" -TimeoutSec 45
        if ($Selected.project_id -ne '3vGajyPr' -or $Selected.version_number -ne '7.5.1+26.3' -or
            -not ($Selected.game_versions -contains $Game) -or -not ($Selected.loaders -contains $Loader)) {
            throw 'Pinned MenuKit version Cot6K42R failed project/version/game/loader validation.'
        }
        return ,$Selected
    }
    $Sorted = @($Versions | Sort-Object @{Expression={switch ($_.version_type) {'release'{0} 'beta'{1} 'alpha'{2} default{3}}}},@{Expression={$_.date_published};Descending=$true})
    if ($Sorted.Count -eq 0) { return $null }
    # Select-Object -First 1 forces a single version object even when the
    # REST response contains hundreds of versions and PowerShell enumerates arrays.
    $SelectedVersion = $Sorted | Select-Object -First 1
    if ($SelectedVersion.id -and $SelectedVersion.project_id -eq $Project -and
        ($SelectedVersion.game_versions -contains $Game) -and ($SelectedVersion.loaders -contains $Loader)) {
        return ,$SelectedVersion
    }
    throw "Selected Modrinth version failed strict validation for $Project"
}
function Get-File($Version,[string]$Extension) {
    $File = $Version.files | Where-Object { $_.primary -eq $true -and $_.filename.ToLower().EndsWith($Extension) } | Select-Object -First 1
    if ($null -eq $File) { $File = $Version.files | Where-Object { $_.filename.ToLower().EndsWith($Extension) } | Select-Object -First 1 }
    if ($null -eq $File) { throw "版本 $($Version.version_number) 没有 $Extension 文件" }
    return $File
}
function Download-Verified($File,[string]$Path) {
    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $Path) | Out-Null
    Invoke-WebRequest -Uri $File.url -OutFile $Path -TimeoutSec 180
    if ($File.hashes.sha512) {
        $Hash = (Get-FileHash $Path -Algorithm SHA512).Hash.ToLower()
        if ($Hash -ne $File.hashes.sha512.ToLower()) { throw "SHA-512 校验失败：$($File.filename)" }
    } elseif ($File.hashes.sha1) {
        $Hash = (Get-FileHash $Path -Algorithm SHA1).Hash.ToLower()
        if ($Hash -ne $File.hashes.sha1.ToLower()) { throw "SHA-1 校验失败：$($File.filename)" }
    } else { throw "Modrinth 未提供哈希：$($File.filename)" }
}
function Add-Version($Meta,$Version,[bool]$Optional = $false) {
    # PowerShell may wrap a single REST object in a one-element array.
    # Unwrap only that harmless case; reject genuinely ambiguous multi-version input.
    if ($Version -is [System.Array]) {
        # Some Modrinth dependency paths can hand back the whole version
        # collection. Never use it directly: narrow it to this project and
        # the active game/loader, then select exactly one deterministic build.
        $Candidates = @($Version | Where-Object {
            $_.project_id -eq $Meta.id -and
            @($_.game_versions).Count -eq 1 -and $_.game_versions[0] -eq $Game -and
            @($_.loaders).Count -eq 1 -and $_.loaders[0] -eq $Loader
        })
        if ($Candidates.Count -eq 0) {
            throw "版本解析错误：$($Meta.title) 收到 $($Version.Count) 个版本对象，但没有任何版本匹配 $Game / $Loader。"
        }
        $Candidates = @($Candidates | Sort-Object @{Expression={switch ($_.version_type) {'release'{0} 'beta'{1} 'alpha'{2} default{3}}}},@{Expression={$_.date_published};Descending=$true})
        $Version = $Candidates | Select-Object -First 1
        Write-Host "[VERSION-ARRAY-RECOVERED] $($Meta.title): received=$($Candidates.Count), selected=$($Version.version_number)" -ForegroundColor Yellow
    }
    if ($null -eq $Version -or [string]::IsNullOrWhiteSpace([string]$Version.id) -or
        [string]::IsNullOrWhiteSpace([string]$Version.version_number)) {
        throw "版本解析错误：$($Meta.title) 收到的版本对象缺少单一版本 ID 或版本号。"
    }
    Write-Host "[VERSION-SHAPE] $($Meta.title): type=$($Version.GetType().FullName), id=$($Version.id), version=$($Version.version_number)" -ForegroundColor DarkGray
    # Never allow Iris into this pack, including transitive required dependencies.
    if ($Meta.slug -eq 'iris' -or $Meta.id -eq 'YL57xq9U') { throw 'Iris is explicitly excluded from AEON ARK.' }
    # Required dependencies can arrive with an exact Modrinth version_id, bypassing Get-Version.
    # Enforce the Keybindery-compatible MenuKit pin here as well, before downloading or recording it.
    if ($Meta.id -eq '3vGajyPr' -and $Version.version_number -ne '7.5.1+26.3') {
        $PinnedMenuKit = Invoke-RestMethod "$Api/version/Cot6K42R" -TimeoutSec 45
        if ($PinnedMenuKit.project_id -ne '3vGajyPr' -or $PinnedMenuKit.version_number -ne '7.5.1+26.3' -or
            -not ($PinnedMenuKit.game_versions -contains $Game) -or -not ($PinnedMenuKit.loaders -contains $Loader)) {
            throw 'Pinned MenuKit version Cot6K42R failed validation; refusing incompatible package.'
        }
        Write-Host "[PIN] MenuKit dependency override: $($Version.version_number) -> $($PinnedMenuKit.version_number)" -ForegroundColor Yellow
        $Version = $PinnedMenuKit
    }
    if ($Meta.id -eq '3vGajyPr' -and $Version.version_number -ne '7.5.1+26.3') { throw 'Refusing to package incompatible MenuKit version.' }
    if ($Resolved.ContainsKey($Meta.id)) { return }
    $GameTags = @($Version.game_versions)
    $LoaderTags = @($Version.loaders)
    if ($GameTags.Count -ne 1 -or $GameTags[0] -ne $Game) {
        throw "$($Meta.title) 版本 $($Version.version_number) 游戏版本标签不精确：[$($GameTags -join ',')]；只允许 $Game"
    }
    if ($LoaderTags.Count -ne 1 -or $LoaderTags[0] -ne $Loader) {
        throw "$($Meta.title) 版本 $($Version.version_number) 加载器标签不精确：[$($LoaderTags -join ',')]；只允许 $Loader"
    }
    $File = Get-File $Version '.jar'
    if ($ModNames.ContainsKey($File.filename)) {
        $Existing = $IndexFiles | Where-Object { $_.filename -eq $File.filename } | Select-Object -First 1
        $SameHash = ($Existing -and (($Existing.sha512 -and $File.hashes.sha512 -and $Existing.sha512 -eq $File.hashes.sha512) -or ($Existing.sha1 -and $File.hashes.sha1 -and $Existing.sha1 -eq $File.hashes.sha1)))
        if ($SameHash) {
            $Resolved[$Meta.id] = @{name=$Meta.title;version=$Version.version_number;filename=$File.filename;version_id=$Version.id}
            Write-Host "[DEPENDENCY-DUPLICATE] $($Meta.title): identical JAR already included as $($File.filename)" -ForegroundColor DarkYellow
            return
        }
        throw "不同项目出现同名且内容不同的 JAR：$($File.filename)"
    }
    $ModNames[$File.filename] = $true
    if (-not $File.hashes.sha1 -and -not $File.hashes.sha512) { throw "Modrinth 未提供可校验哈希：$($File.filename)" }
    if (-not $File.url -or [long]$File.size -le 0) { throw "Modrinth 文件信息不完整：$($File.filename)" }
    $DefaultEnv = if ($Optional) { 'optional' } else { 'required' }
    $Client = if ($Meta.client_side -eq 'unsupported') { 'unsupported' } elseif ($Optional) { 'optional' } elseif ($Meta.client_side) { $Meta.client_side } else { 'required' }
    $Server = if ($Meta.server_side -eq 'unsupported') { 'unsupported' } elseif ($Optional) { 'optional' } elseif ($Meta.server_side) { $Meta.server_side } else { 'required' }
    $JarPath = Join-Path $ModsDir $File.filename
    Download-Verified $File $JarPath
    try {
        $ValidationJson = & python (Join-Path $Root 'scripts/validate_fabric_mod.py') --jar $JarPath --minecraft $Game --loader-version $LoaderVersion
        if ($LASTEXITCODE -ne 0) { throw (($ValidationJson | Out-String).Trim()) }
        Write-Host "[JAR-COMPAT] $($Meta.title): $($Version.version_number) passed fabric.mod.json validation" -ForegroundColor DarkGreen
    } catch {
        Remove-Item $JarPath -Force -ErrorAction SilentlyContinue
        throw "JAR 内部兼容性校验失败：$($Meta.title) / $($File.filename)：$($_.Exception.Message)"
    }
    $IndexFiles.Add([ordered]@{filename=$File.filename;version=$Version.version_number;project=$Meta.id;game_versions=@($Version.game_versions);loaders=@($Version.loaders);sha1=$File.hashes.sha1;sha512=$File.hashes.sha512;size=[long]$File.size;url=$File.url;client=$Client;server=$Server})
    $Resolved[$Meta.id] = @{name=$Meta.title;version=$Version.version_number;filename=$File.filename;version_id=$Version.id;game_versions=@($Version.game_versions);loaders=@($Version.loaders)}
    Write-Host "[MOD] $($Meta.title) -> $($Version.version_number)" -ForegroundColor Green
    foreach ($Dep in @($Version.dependencies)) {
        if ($Dep.dependency_type -ne 'required') { continue }
        if ($Dep.version_id) {
            $Exact = Invoke-RestMethod "$Api/version/$($Dep.version_id)" -TimeoutSec 45
            $DepMeta = Get-Meta ([string]$Exact.project_id)
            # QFAPI/QSL is Quilt-only and has no 26.3 release. Some multi-loader
            # Modrinth metadata incorrectly exposes it as a required dependency of
            # MidnightLib even when resolving the Fabric artifact. It is not a
            # dependency for the Fabric loader, so do not attempt to install it.
            if ($Loader -eq 'fabric' -and $DepMeta.id -eq 'qvIfYCYJ') {
                Write-Host "[DEPENDENCY-SKIP] $($DepMeta.title): Quilt-only library is not required on Fabric" -ForegroundColor Yellow
                continue
            }
            if (($Exact.game_versions -contains $Game) -and ($Exact.loaders -contains $Loader)) {
                Add-Version $DepMeta $Exact
            } else {
                # Upstream may pin a dependency build for another Minecraft version/loader.
                # Resolve the same dependency project to a compatible release instead of
                # failing the entire pack on an incompatible transitive version ID.
                Write-Host "[DEPENDENCY-FALLBACK] $($DepMeta.title): pinned $($Exact.version_number) is not $Game / $Loader; resolving compatible release" -ForegroundColor Yellow
                # Known-good 26.3 Fabric dependency builds. Use exact Modrinth version IDs
                # for these upstream pins because the generic version-list fallback can
                # return an empty result even when a compatible release exists.
                $DependencyVersionPins = @{
                    'codAaoxh' = 'G9RaNHAC'  # MidnightLib 1.10.0+26.3-fabric
                    '7tEfOcA7' = '26GXFp06'  # MezzConfig 0.7.1 for Fabric 26.3
                }
                if ($DependencyVersionPins.ContainsKey([string]$DepMeta.id)) {
                    $Compatible = Invoke-RestMethod "$Api/version/$($DependencyVersionPins[[string]$DepMeta.id])" -TimeoutSec 45
                    if ($Compatible.project_id -ne $DepMeta.id -or
                        -not ($Compatible.game_versions -contains $Game) -or
                        -not ($Compatible.loaders -contains $Loader)) {
                        throw "依赖 $($DepMeta.title) 的固定兼容版本未通过项目/游戏/加载器校验"
                    }
                    Write-Host "[DEPENDENCY-PIN] $($DepMeta.title) -> $($Compatible.version_number)" -ForegroundColor Yellow
                } else {
                    $Compatible = Get-Version $DepMeta.id @($Loader)
                    if ($null -eq $Compatible) { throw "依赖 $($DepMeta.title) 的固定版本 $($Exact.version_number) 不兼容，且找不到 $Game / $Loader 兼容版本" }
                }
                Add-Version $DepMeta $Compatible
            }
        } elseif ($Dep.project_id) { Add-Project ([string]$Dep.project_id) $true }
    }
}
function Add-Project([string]$Project,[bool]$Required,[string]$PinnedVersionId = '') {
    try {
        $Meta = Get-Meta $Project
        if ($Resolved.ContainsKey($Meta.id)) { return }
        if ($PinnedVersionId) {
            $Version = Invoke-RestMethod "$Api/version/$PinnedVersionId" -TimeoutSec 45
            if ($Version.project_id -ne $Meta.id) { throw "固定版本 ID 不属于项目 $Project" }
            if (@($Version.game_versions).Count -ne 1 -or $Version.game_versions[0] -ne $Game -or
                @($Version.loaders).Count -ne 1 -or $Version.loaders[0] -ne $Loader) {
                throw "固定版本 $PinnedVersionId 必须精确标记为 Minecraft $Game / $Loader，实际 game=[$(@($Version.game_versions) -join ',')] loaders=[$(@($Version.loaders) -join ',')]"
            }
        } else {
            $Version = Get-Version $Meta.id @($Loader)
        }
        if ($null -eq $Version) { throw "没有 $Game / $Loader 发布文件" }
        Add-Version $Meta $Version (-not $Required)
    } catch {
        if ($Required) { throw "必需模组/依赖 $Project 失败：$($_.Exception.Message)" }
        $Warnings.Add("可选模组 $Project 跳过：$($_.Exception.Message)")
        Write-Warning "可选模组 $Project 跳过：$($_.Exception.Message)"
    }
}
function Add-DiscoveredMods([int]$TargetCount,[string[]]$ExcludedProjects) {
    # Discover only Modrinth projects declaring Minecraft 26.3 + Fabric support.
    # Keep Iris explicitly excluded; count actual downloaded JARs, not project metadata.
    $Excluded = @{}
    foreach ($Id in $ExcludedProjects) {
        try { $Excluded[(Get-Meta $Id).id] = $true } catch { $Excluded[$Id] = $true }
    }
    $FacetJson = '[["project_type:mod"],["versions:' + $Game + '"],["categories:fabric"]]'
    $FacetQuery = [uri]::EscapeDataString($FacetJson)
    $Offset = 0
    $PageSize = 100
    while (@(Get-ChildItem -Path $ModsDir -Filter '*.jar' -File).Count -lt $TargetCount -and $Offset -lt 10000) {
        $SearchUrl = "$Api/search?query=&facets=$FacetQuery&index=downloads&limit=$PageSize&offset=$Offset"
        $Search = Invoke-RestMethod $SearchUrl -TimeoutSec 60
        $Hits = @($Search.hits)
        if ($Hits.Count -eq 0) { break }
        foreach ($Hit in $Hits) {
            if (@(Get-ChildItem -Path $ModsDir -Filter '*.jar' -File).Count -ge $TargetCount) { break }
            if (-not $Hit.project_id -or $Excluded.ContainsKey([string]$Hit.project_id)) { continue }
            try {
                $Meta = Get-Meta ([string]$Hit.project_id)
                if ($Meta.project_type -ne 'mod' -or $Meta.client_side -eq 'unsupported') { continue }
                if ($Excluded.ContainsKey([string]$Meta.id) -or $Resolved.ContainsKey([string]$Meta.id)) { continue }
                $Version = Get-Version ([string]$Meta.id) @($Loader)
                if ($null -eq $Version) { continue }
                Add-Version $Meta $Version $true
            } catch {
                $Warnings.Add("自动发现项目 $($Hit.slug) 跳过：$($_.Exception.Message)")
                Write-Warning "自动发现项目 $($Hit.slug) 跳过：$($_.Exception.Message)"
            }
        }
        $Offset += $Hits.Count
        if ($Hits.Count -lt $PageSize) { break }
    }
    $ActualJars = @(Get-ChildItem -Path $ModsDir -Filter '*.jar' -File)
    if ($ActualJars.Count -lt $TargetCount) {
        throw "模组数量验收失败：需要至少 $TargetCount 个实际 JAR，当前只有 $($ActualJars.Count) 个；拒绝发布。"
    }
    Write-Host "[PASS] 实际模组 JAR 数量达到目标：$($ActualJars.Count)" -ForegroundColor Green
}
function Add-Datapack([string]$Project,[string]$Filename,[string]$Directory,[bool]$Required) {
    try {
        if ($Directory -notin @('required_data','optional_data')) { throw "非法数据包目录：$Directory" }
        $Version = Get-Version $Project @('datapack')
        if ($null -eq $Version) { throw "找不到 Minecraft $Game 数据包版本" }
        $File = Get-File $Version '.zip'
        # Store the verified datapack in source so both MRPACK and PCL ZIP include it.
        $Destination = Join-Path $Root "global_packs/$Directory/$Filename"
        Download-Verified $File $Destination
        $StageDestination = Join-Path $GameRoot "global_packs/$Directory/$Filename"
        New-Item -ItemType Directory -Force -Path (Split-Path -Parent $StageDestination) | Out-Null
        Copy-Item $Destination $StageDestination -Force
        Write-Host "[DATAPACK] $Project -> $($Version.version_number)" -ForegroundColor Green
    } catch {
        if ($Required) { throw "必需数据包 $Project 失败：$($_.Exception.Message)" }
        $Warnings.Add("可选数据包 $Project 跳过：$($_.Exception.Message)")
        Write-Warning "可选数据包 $Project 跳过：$($_.Exception.Message)"
    }
}

try {
    Write-Host "=== 方舟纪元：失落的世界 | Minecraft $Game / Fabric ===" -ForegroundColor Cyan
    & (Join-Path $Root 'scripts/expand_quest_bundle.ps1')
    if (Test-Path $Stage) { Remove-Item $Stage -Recurse -Force }
    if (Test-Path $Out) { Remove-Item $Out -Recurse -Force }
    New-Item -ItemType Directory -Force -Path $ModsDir,$Out | Out-Null
    if (Test-Path (Join-Path $Root 'config')) { Copy-Item (Join-Path $Root 'config') (Join-Path $GameRoot 'config') -Recurse -Force }
    if (Test-Path (Join-Path $Root 'global_packs')) { Copy-Item (Join-Path $Root 'global_packs') (Join-Path $GameRoot 'global_packs') -Recurse -Force }
    foreach ($Folder in @('resourcepacks','shaderpacks','defaultconfigs','kubejs','scripts')) {
        $Source = Join-Path $Root $Folder
        if (Test-Path $Source) { Copy-Item $Source (Join-Path $GameRoot $Folder) -Recurse -Force }
    }
    $Manifest = Get-Content (Join-Path $Root 'modpack_sources.json') -Raw -Encoding UTF8 | ConvertFrom-Json
    # Collect every required project/dependency failure instead of stopping at the first one.
    $RequiredFailures = New-Object System.Collections.Generic.List[string]
    foreach ($Mod in $Manifest.required_mods) {
        try {
            Add-Project ([string]$Mod.project) $true ([string]$Mod.version_id)
        } catch {
            $RequiredFailures.Add("$($Mod.project): $($_.Exception.Message)")
            Write-Host "[REQUIRED-ERROR] $($Mod.project): $($_.Exception.Message)" -ForegroundColor Red
        }
    }
    if ($RequiredFailures.Count -gt 0) {
        $FailureReport = "必需模组/依赖预检发现 $($RequiredFailures.Count) 项问题：`n - " + ($RequiredFailures -join "`n - ")
        throw $FailureReport
    }
    foreach ($Mod in $Manifest.optional_mods) { Add-Project ([string]$Mod.project) $false ([string]$Mod.version_id) }
    $MinimumModCount = if ($Manifest.minimum_mod_count) { [int]$Manifest.minimum_mod_count } else { 300 }
    Add-DiscoveredMods $MinimumModCount @($Manifest.excluded_projects)
    foreach ($Pack in $Manifest.datapack_projects) {
        $Dir = if ($Pack.directory) { [string]$Pack.directory } else { 'optional_data' }
        $Required = if ($null -ne $Pack.required) { [bool]$Pack.required } else { $false }
        Add-Datapack ([string]$Pack.project) ([string]$Pack.filename) $Dir $Required
    }
    # Validate the complete set of top-level and nested Fabric mods before packaging.
    & python (Join-Path $Root 'scripts/validate_fabric_pack.py') --mods $ModsDir --minecraft $Game --loader-version $LoaderVersion
    if ($LASTEXITCODE -ne 0) { throw '整包 Fabric 依赖/冲突检查失败；拒绝生成 ZIP。' }

    $Components = @(
        [ordered]@{uid='net.minecraft';version=$Game;important=$true},
        [ordered]@{uid='net.fabricmc.fabric-loader';version=$LoaderVersion;important=$true}
    )
    $MmcPack = [ordered]@{components=$Components;formatVersion=1}
    [IO.File]::WriteAllText((Join-Path $Stage 'mmc-pack.json'),($MmcPack | ConvertTo-Json -Depth 10),$Utf8)
    [IO.File]::WriteAllText((Join-Path $Stage 'instance.cfg'),"InstanceType=OneSix`r`nname=Aeon Ark - The Lost Frontier`r`n",$Utf8)
    $Report = [ordered]@{minecraft=$Game;loader=$Loader;loader_version=$LoaderVersion;resolved=$Resolved;warnings=$Warnings.ToArray()}
    [IO.File]::WriteAllText((Join-Path $GameRoot 'aeon-ark-mod-resolution-report.json'),($Report | ConvertTo-Json -Depth 30),$Utf8)
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    if ($IndexFiles.Count -eq 0) { throw '没有解析到任何模组 JAR，拒绝生成空整合包。' }
    $PackZip = Join-Path $Out "AeonArk-26.3-Fabric-v$PackVersion.zip"
    $PackMrpack = Join-Path $Out "AeonArk-26.3-Fabric-v$PackVersion.mrpack"
    if (Test-Path $PackZip) { Remove-Item $PackZip -Force }
    if (Test-Path $PackMrpack) { Remove-Item $PackMrpack -Force }

    # PCL import package: all mod JARs bundled under .minecraft/mods.
    [IO.Compression.ZipFile]::CreateFromDirectory($Stage,$PackZip,[IO.Compression.CompressionLevel]::Optimal,$false)

    # Modrinth .mrpack: mods are referenced by verified Modrinth download URLs;
    # user-authored configs, quests and datapacks are included in overrides.
    $MrpackStage = Join-Path $Root '.build_mrpack'
    if (Test-Path $MrpackStage) { Remove-Item $MrpackStage -Recurse -Force }
    $Overrides = Join-Path $MrpackStage 'overrides'
    New-Item -ItemType Directory -Force -Path $Overrides | Out-Null
    foreach ($Folder in @('config','global_packs','resourcepacks','shaderpacks','defaultconfigs','kubejs','scripts')) {
        $Source = Join-Path $GameRoot $Folder
        if (Test-Path $Source) { Copy-Item $Source (Join-Path $Overrides $Folder) -Recurse -Force }
    }
    $MrpackFiles = @($IndexFiles | ForEach-Object {
        $Hashes = [ordered]@{}
        if ($_.sha1) { $Hashes.sha1 = $_.sha1 }
        if ($_.sha512) { $Hashes.sha512 = $_.sha512 }
        [ordered]@{path=("mods/" + $_.filename);hashes=$Hashes;downloads=@($_.url);fileSize=[long]$_.size;env=[ordered]@{client=$_.client;server=$_.server}}
    })
    $MrpackManifest = [ordered]@{
        formatVersion=1
        game='minecraft'
        versionId=$PackVersion
        name='AEON ARK - The Lost Frontier'
        summary='AEON ARK 1.1.0pre2 - Minecraft 26.3 Fabric adventure and exploration modpack; Sodium included, Iris excluded.'
        files=$MrpackFiles
        dependencies=[ordered]@{'minecraft'=$Game;'fabric-loader'=$LoaderVersion}
    }
    [IO.File]::WriteAllText((Join-Path $MrpackStage 'modrinth.index.json'),($MrpackManifest | ConvertTo-Json -Depth 20),$Utf8)
    [IO.Compression.ZipFile]::CreateFromDirectory($MrpackStage,$PackMrpack,[IO.Compression.CompressionLevel]::Optimal,$false)
    Remove-Item $MrpackStage -Recurse -Force

    $MrCheck = [IO.Compression.ZipFile]::OpenRead($PackMrpack)
    try {
        if ($null -eq $MrCheck.GetEntry('modrinth.index.json')) { throw 'MRPACK 缺少 modrinth.index.json' }
        # ZIP archives do not need explicit directory entries; validate actual files beneath each path.
        $OverrideEntries = @($MrCheck.Entries | Where-Object { $_.FullName -like 'overrides/*' })
        if ($OverrideEntries.Count -eq 0) { throw 'MRPACK 缺少 overrides 内容' }
        if (@($OverrideEntries | Where-Object { $_.FullName -like 'overrides/config/*' }).Count -eq 0) { throw 'MRPACK 缺少 overrides/config 配置文件' }
        if ($null -eq ($OverrideEntries | Where-Object { $_.FullName -eq 'overrides/global_packs/required_data/arkfrontier_quests/pack.mcmeta' } | Select-Object -First 1)) { throw 'MRPACK 缺少 AEON ARK 必需任务数据包' }
        $IndexEntry = $MrCheck.GetEntry('modrinth.index.json')
        $Reader = New-Object IO.StreamReader($IndexEntry.Open())
        try { $MrIndex = $Reader.ReadToEnd() | ConvertFrom-Json } finally { $Reader.Dispose() }
        if (@($MrIndex.files).Count -ne $IndexFiles.Count) { throw "MRPACK 模组索引数量不一致：$(@($MrIndex.files).Count)，解析=$($IndexFiles.Count)" }
        Write-Host "MRPACK 验证通过：$(@($MrIndex.files).Count) 个模组索引，含 overrides 配置与任务数据" -ForegroundColor Green
    } finally { $MrCheck.Dispose() }

    $Check = [IO.Compression.ZipFile]::OpenRead($PackZip)
    try {
        if ($null -eq $Check.GetEntry('mmc-pack.json') -or $null -eq $Check.GetEntry('instance.cfg')) { throw 'ZIP 根目录缺少 PCL 可识别的 MMC 整合包文件' }
        $ModEntries = @($Check.Entries | Where-Object { $_.FullName -match '^\.minecraft/mods/[^/]+\.jar$' })
        if ($ModEntries.Count -ne $IndexFiles.Count) { throw "模组打包数量不一致：ZIP=$($ModEntries.Count)，解析=$($IndexFiles.Count)" }
        if ($ModEntries.Count -lt $MinimumModCount) { throw "ZIP 中实际 JAR 不足 $MinimumModCount：$($ModEntries.Count)" }
        if ($ModEntries.Count -eq 0) { throw 'ZIP 中没有实际模组 JAR 文件' }
        if (@($Check.Entries | Where-Object { $_.FullName -like '.minecraft/config/*' }).Count -eq 0) { throw 'ZIP 中缺少 .minecraft/config 配置文件' }
        if ($null -eq $Check.GetEntry('.minecraft/global_packs/required_data/arkfrontier_quests/pack.mcmeta')) { throw 'ZIP 中缺少 AEON ARK 必需任务数据包' }
        Write-Host "PCL 完整包验证通过：$($ModEntries.Count) 个实际模组 JAR 已装入 ZIP，$(@($Check.Entries).Count) 个压缩条目" -ForegroundColor Green
    } finally {
        $Check.Dispose()
    }
    Write-Host "构建完成：$PackZip" -ForegroundColor Green
    Write-Host "MRPACK 完成：$PackMrpack" -ForegroundColor Green
    Write-Host "实际安装模组 JAR（含依赖）：$($IndexFiles.Count)；可选项目跳过：$($Warnings.Count)" -ForegroundColor Green
    if ($Warnings.Count -gt 0) { Write-Host '可选项目警告：' -ForegroundColor Yellow; $Warnings | ForEach-Object { Write-Host " - $_" -ForegroundColor Yellow } }
    Write-Host '将此 ZIP 直接拖入 PCL 导入；首次安装需要联网下载 Minecraft、Fabric 和运行库。建议 Java 25 x64，内存先设为 5GB。' -ForegroundColor Yellow
} catch {
    Write-Host "构建失败：$($_.Exception.Message)" -ForegroundColor Red
    Write-Host $_.ScriptStackTrace -ForegroundColor DarkYellow
    exit 1
} finally {
    if (Test-Path $Stage) { Remove-Item $Stage -Recurse -Force }
}

# COOBRA - collecte initiale des medias publics
# Compatible Windows PowerShell 5.1 et PowerShell 7+
# A placer a la racine du projet, a cote de index.html, assets/ et media/.
# Le script peut etre supprime apres execution. Il ne supprime aucun fichier existant.

[CmdletBinding()]
param(
    [switch]$Force
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

# TLS 1.2 pour Windows PowerShell 5.1.
try {
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
} catch {}

$ProjectRoot = if ($PSScriptRoot) { $PSScriptRoot } else { (Get-Location).Path }
$SourceRoot = 'https://coobra.liris.cnrs.fr'
$MediaRoot = Join-Path $ProjectRoot 'media'
$AssetsRoot = Join-Path $ProjectRoot 'assets'
$TempRoot = Join-Path ([IO.Path]::GetTempPath()) ('coobra-media-' + [Guid]::NewGuid().ToString('N'))

$Folders = @(
    'publications', 'slides', 'presentations', 'protocols',
    'images', 'audio', 'video', 'documents', 'captions',
    'presentations\assets'
)
foreach ($folder in $Folders) {
    $path = Join-Path $MediaRoot $folder
    if (-not (Test-Path -LiteralPath $path)) {
        New-Item -ItemType Directory -Path $path -Force | Out-Null
    }
}
if (-not (Test-Path -LiteralPath $AssetsRoot)) {
    New-Item -ItemType Directory -Path $AssetsRoot -Force | Out-Null
}
New-Item -ItemType Directory -Path $TempRoot -Force | Out-Null

$Headers = @{ 'User-Agent' = 'COOBRA-static-site-resource-collector/1.0' }
$AllowedExtensions = @(
    '.pdf', '.zip', '.ppt', '.pptx', '.doc', '.docx', '.odt', '.rtf',
    '.mp3', '.wav', '.ogg', '.m4a', '.aac',
    '.mp4', '.m4v', '.webm', '.mov', '.ogv',
    '.png', '.jpg', '.jpeg', '.gif', '.webp', '.avif', '.svg',
    '.html', '.htm', '.css', '.js', '.woff', '.woff2', '.ttf', '.otf', '.eot',
    '.vtt', '.srt'
)

$Candidates = @{}
$Downloaded = New-Object System.Collections.Generic.List[object]
$ExternalVideos = New-Object System.Collections.Generic.List[object]
$Failures = New-Object System.Collections.Generic.List[object]
$UrlToLocal = @{}

function Get-ExtensionFromUrl {
    param([string]$Url)
    try {
        $uri = [Uri]$Url
        return [IO.Path]::GetExtension($uri.AbsolutePath).ToLowerInvariant()
    } catch { return '' }
}

function Get-ReadableName {
    param([string]$FileName)
    $stem = [IO.Path]::GetFileNameWithoutExtension($FileName)
    $stem = $stem -replace '[_-]+', ' '
    $stem = $stem -replace '\s+', ' '
    return $stem.Trim()
}

function Get-Category {
    param([string]$Url, [string]$Extension, [string]$Hint = '')
    $text = ($Url + ' ' + $Hint).ToLowerInvariant()
    switch ($Extension) {
        { $_ -in '.pdf', '.doc', '.docx', '.odt', '.rtf' } {
            if ($text -match 'slide|slides|diapo|presentation|présentation') { return 'slides' }
            if ($text -match 'protocol|protocole|bvi_stem|slr') { return 'protocols' }
            return 'publications'
        }
        { $_ -in '.ppt', '.pptx' } { return 'slides' }
        { $_ -in '.zip' } { return 'protocols' }
        { $_ -in '.mp3', '.wav', '.ogg', '.m4a', '.aac' } { return 'audio' }
        { $_ -in '.mp4', '.m4v', '.webm', '.mov', '.ogv' } { return 'video' }
        { $_ -in '.png', '.jpg', '.jpeg', '.gif', '.webp', '.avif', '.svg' } { return 'images' }
        { $_ -in '.html', '.htm' } { return 'presentations' }
        { $_ -in '.vtt', '.srt' } { return 'captions' }
        { $_ -in '.css', '.js', '.woff', '.woff2', '.ttf', '.otf', '.eot' } { return 'presentations\assets' }
        default { return 'documents' }
    }
}

function Resolve-Url {
    param([string]$BaseUrl, [string]$Value)
    if ([string]::IsNullOrWhiteSpace($Value)) { return $null }
    $valueClean = [Net.WebUtility]::HtmlDecode($Value.Trim())
    if ($valueClean -match '^(?i)(data:|javascript:|mailto:|tel:|blob:|#)') { return $null }
    try {
        $base = [Uri]$BaseUrl
        $resolved = New-Object System.Uri -ArgumentList $base, $valueClean
        if ($resolved.Scheme -notin @('http', 'https')) { return $null }
        return $resolved.AbsoluteUri
    } catch { return $null }
}

function Add-Candidate {
    param(
        [string]$Url,
        [string]$PreferredPath = '',
        [string]$Title = '',
        [string]$Category = ''
    )
    if ([string]::IsNullOrWhiteSpace($Url)) { return }
    try { $uri = [Uri]$Url } catch { return }
    $ext = [IO.Path]::GetExtension($uri.AbsolutePath).ToLowerInvariant()
    if (($ext -notin $AllowedExtensions) -and $PreferredPath) {
        $ext = [IO.Path]::GetExtension($PreferredPath).ToLowerInvariant()
    }
    if ($ext -notin $AllowedExtensions) { return }

    $key = $uri.AbsoluteUri
    if (-not $Candidates.ContainsKey($key)) {
        $fileName = [IO.Path]::GetFileName($uri.AbsolutePath)
        if ([string]::IsNullOrWhiteSpace($fileName) -or [IO.Path]::GetExtension($fileName) -eq '') {
            if ($PreferredPath) { $fileName = [IO.Path]::GetFileName($PreferredPath) }
        }
        if ([string]::IsNullOrWhiteSpace($fileName)) { return }
        $Candidates[$key] = [pscustomobject]@{
            Url = $key
            PreferredPath = $PreferredPath
            FileName = $fileName
            Title = $(if ($Title) { $Title } else { Get-ReadableName $fileName })
            Category = $(if ($Category) { $Category } else { Get-Category $key $ext $fileName })
            Extension = $ext
        }
    } elseif ($PreferredPath) {
        $Candidates[$key].PreferredPath = $PreferredPath
        if ($Title) { $Candidates[$key].Title = $Title }
        if ($Category) { $Candidates[$key].Category = $Category }
    }
}

function Get-ReferencesFromHtml {
    param([string]$Html, [string]$BaseUrl)
    $values = New-Object System.Collections.Generic.List[string]
    $attributePattern = '(?is)\b(?:href|src|poster|data-src|data-original|data-lazy-src|data-file-url|data-media-url|data-audio-url|data-video-url|data-poster|data-original-src)\s*=\s*["'']([^"'']+)["'']'
    foreach ($match in [regex]::Matches($Html, $attributePattern)) {
        $values.Add($match.Groups[1].Value)
    }
    $srcsetPattern = '(?is)\bsrcset\s*=\s*["'']([^"'']+)["'']'
    foreach ($match in [regex]::Matches($Html, $srcsetPattern)) {
        foreach ($part in ($match.Groups[1].Value -split ',')) {
            $candidate = ($part.Trim() -split '\s+')[0]
            if ($candidate) { $values.Add($candidate) }
        }
    }
    $cssPattern = '(?is)url\(\s*["'']?([^"'')]+)["'']?\s*\)'
    foreach ($match in [regex]::Matches($Html, $cssPattern)) {
        $values.Add($match.Groups[1].Value)
    }
    $fileReferencePattern = '(?is)["'']([^"'']+\.(?:pdf|zip|pptx?|docx?|odt|mp3|wav|ogg|m4a|aac|mp4|m4v|webm|mov|ogv|png|jpe?g|gif|webp|avif|svg|vtt|srt)(?:\?[^"'']*)?)["'']'
    foreach ($match in [regex]::Matches($Html, $fileReferencePattern)) {
        $values.Add($match.Groups[1].Value)
    }
    foreach ($value in $values) {
        $resolved = Resolve-Url -BaseUrl $BaseUrl -Value $value
        if ($resolved) { $resolved }
    }
}

function Get-TargetPath {
    param($Candidate)
    if ($Candidate.PreferredPath) { return ($Candidate.PreferredPath -replace '/', '\') }
    $category = $Candidate.Category
    $safeName = [IO.Path]::GetFileName($Candidate.FileName)
    if ($safeName -match '[<>:"/\\|?*]') {
        $safeName = $safeName -replace '[<>:"/\\|?*]', '-'
    }
    return (Join-Path $category $safeName)
}

function Test-DownloadedFile {
    param([string]$Path, [string]$Extension)
    $stream = [IO.File]::OpenRead($Path)
    try {
        $buffer = New-Object byte[] 64
        $read = $stream.Read($buffer, 0, $buffer.Length)
        if ($read -le 0) { return $false }
        $ascii = [Text.Encoding]::ASCII.GetString($buffer, 0, $read)
        switch ($Extension) {
            '.pdf' { return ($ascii.StartsWith('%PDF-')) }
            '.zip' { return ($buffer[0] -eq 0x50 -and $buffer[1] -eq 0x4B) }
            '.pptx' { return ($buffer[0] -eq 0x50 -and $buffer[1] -eq 0x4B) }
            '.docx' { return ($buffer[0] -eq 0x50 -and $buffer[1] -eq 0x4B) }
            '.png' { return ($read -ge 8 -and $buffer[0] -eq 0x89 -and $buffer[1] -eq 0x50 -and $buffer[2] -eq 0x4E -and $buffer[3] -eq 0x47) }
            { $_ -in '.jpg', '.jpeg' } { return ($read -ge 3 -and $buffer[0] -eq 0xFF -and $buffer[1] -eq 0xD8 -and $buffer[2] -eq 0xFF) }
            '.gif' { return ($ascii.StartsWith('GIF8')) }
            '.mp4' { return ($ascii.Contains('ftyp')) }
            '.m4v' { return ($ascii.Contains('ftyp')) }
            '.mp3' { return ($ascii.StartsWith('ID3') -or ($buffer[0] -eq 0xFF -and ($buffer[1] -band 0xE0) -eq 0xE0)) }
            { $_ -in '.html', '.htm' } { return ($ascii -match '(?i)<(!doctype\s+html|html|head|body|section|div)') }
            '.svg' { return ($ascii -match '(?i)<\?xml|<svg') }
            default { return ($read -gt 0) }
        }
    } finally { $stream.Dispose() }
}

function Download-Candidate {
    param($Candidate)
    $relative = Get-TargetPath $Candidate
    $destination = Join-Path $MediaRoot $relative
    $destinationDirectory = Split-Path -Parent $destination
    if (-not (Test-Path -LiteralPath $destinationDirectory)) {
        New-Item -ItemType Directory -Path $destinationDirectory -Force | Out-Null
    }

    if ((Test-Path -LiteralPath $destination) -and (-not $Force)) {
        $UrlToLocal[$Candidate.Url] = ('media/' + ($relative -replace '\\', '/'))
        return [pscustomobject]@{
            Url = $Candidate.Url; Local = ('media/' + ($relative -replace '\\', '/'))
            Title = $Candidate.Title; Category = $Candidate.Category; Extension = $Candidate.Extension
            Size = (Get-Item -LiteralPath $destination).Length; Status = 'already-present'
        }
    }

    $tempFile = Join-Path $TempRoot ([Guid]::NewGuid().ToString('N') + $Candidate.Extension)
    try {
        Invoke-WebRequest -Uri $Candidate.Url -OutFile $tempFile -Headers $Headers -UseBasicParsing -TimeoutSec 90
        if (-not (Test-Path -LiteralPath $tempFile)) { throw 'Aucun fichier recu.' }
        $length = (Get-Item -LiteralPath $tempFile).Length
        if ($length -lt 100) { throw 'Reponse trop courte : fichier probablement absent.' }
        if (-not (Test-DownloadedFile -Path $tempFile -Extension $Candidate.Extension)) {
            throw 'Le contenu recu ne correspond pas au format attendu.'
        }
        Move-Item -LiteralPath $tempFile -Destination $destination -Force
        $local = 'media/' + ($relative -replace '\\', '/')
        $UrlToLocal[$Candidate.Url] = $local
        return [pscustomobject]@{
            Url = $Candidate.Url; Local = $local; Title = $Candidate.Title
            Category = $Candidate.Category; Extension = $Candidate.Extension
            Size = $length; Status = 'downloaded'
        }
    } catch {
        if (Test-Path -LiteralPath $tempFile) { Remove-Item -LiteralPath $tempFile -Force -ErrorAction SilentlyContinue }
        $Failures.Add([pscustomobject]@{ Url = $Candidate.Url; Error = $_.Exception.Message }) | Out-Null
        Write-Warning ("Echec: {0} — {1}" -f $Candidate.Url, $_.Exception.Message)
        return $null
    }
}

function Get-RelativeWebPath {
    param([string]$FromFile, [string]$ToFile)
    $fromDir = (Split-Path ($FromFile -replace '/', '\') -Parent) -replace '\\', '/'
    $fromParts = @($fromDir -split '/' | Where-Object { $_ })
    $toNormalized = $ToFile -replace '\\', '/'
    $toParts = @($toNormalized -split '/' | Where-Object { $_ })
    $common = 0
    while ($common -lt $fromParts.Count -and $common -lt $toParts.Count -and $fromParts[$common] -eq $toParts[$common]) { $common++ }
    $parts = New-Object System.Collections.Generic.List[string]
    for ($i = $common; $i -lt $fromParts.Count; $i++) { $parts.Add('..') }
    for ($i = $common; $i -lt $toParts.Count; $i++) { $parts.Add($toParts[$i]) }
    return ($parts -join '/')
}

Write-Host ''
Write-Host 'COOBRA - Telechargement et classement des ressources' -ForegroundColor Cyan
Write-Host ('Racine du projet : ' + $ProjectRoot)
Write-Host ''

# Ressources dont les URL ont ete verifiees sur les pages publiques COOBRA.
$KnownFiles = @(
    @{ Url = "$SourceRoot/sites/default/files/2026-05/sadallah_al.2026Coobra.pdf"; Path = 'publications/partenariat-epistemique-coobra.pdf'; Title = 'Partenariat epistemique et recherche participative'; Category = 'publications' },
    @{ Url = "$SourceRoot/sites/default/files/2026-05/coobra.html"; Path = 'presentations/handicap-2026-partenariat-coobra.html'; Title = 'Presentation Handicap 2026 - Partenariat epistemique'; Category = 'presentations' },
    @{ Url = "$SourceRoot/sites/default/files/2026-05/sadallah2026Ancre_Flux.pdf"; Path = 'publications/ancre-et-flux.pdf'; Title = 'L Ancre et le Flux'; Category = 'publications' },
    @{ Url = "$SourceRoot/sites/default/files/2026-05/ancre_et_flux.html"; Path = 'presentations/handicap-2026-ancre-flux.html'; Title = 'Presentation Handicap 2026 - L Ancre et le Flux'; Category = 'presentations' },
    @{ Url = "$SourceRoot/sites/default/files/2026-10/sadallah2026ihm_arc.pdf"; Path = 'publications/orchestration-multimodale-ihm-2026.pdf'; Title = 'Orchestration multimodale en accessibilite STEM - IHM 2026'; Category = 'publications' },
    @{ Url = "$SourceRoot/sites/default/files/2026-10/sadallah2026ihm_arc_slides.pdf"; Path = 'slides/ihm-2026.pdf'; Title = 'Diapositives - Orchestration multimodale IHM 2026'; Category = 'slides' },
    @{ Url = "$SourceRoot/sites/default/files/2026-10/sadallah2026ihm_vcbi.pdf"; Path = 'publications/agentivite-epistemique-ihm-2026.pdf'; Title = 'Concevoir pour l agentivite epistemique - IHM 2026'; Category = 'publications' },
    @{ Url = "$SourceRoot/sites/default/files/2026-05/logocoobra.png"; Path = ''; Title = 'Logo COOBRA original'; Category = 'images'; IsLogo = $true }
)
foreach ($item in $KnownFiles) {
    if ($item.IsLogo) {
        # Le logo fait partie de l'identite du site : le conserver dans assets/.
        $logoUrl = $item.Url
        $logoPath = Join-Path $AssetsRoot 'coobra-logo-original.png'
        if ((Test-Path -LiteralPath $logoPath) -and (-not $Force)) {
            Write-Host 'Logo original deja present dans assets/.' -ForegroundColor Green
        } else {
            try {
                $tmpLogo = Join-Path $TempRoot 'coobra-logo.png'
                Invoke-WebRequest -Uri $logoUrl -OutFile $tmpLogo -Headers $Headers -UseBasicParsing -TimeoutSec 90
                if ((Get-Item $tmpLogo).Length -lt 100 -or -not (Test-DownloadedFile -Path $tmpLogo -Extension '.png')) { throw 'Le fichier recu ne semble pas etre un PNG valide.' }
                Copy-Item -LiteralPath $tmpLogo -Destination $logoPath -Force
                Write-Host 'Logo original installe dans assets/coobra-logo-original.png.' -ForegroundColor Green
            } catch {
                $Failures.Add([pscustomobject]@{ Url = $logoUrl; Error = $_.Exception.Message }) | Out-Null
                Write-Warning ('Logo non telecharge : ' + $_.Exception.Message)
            }
        }
    } else {
        Add-Candidate -Url $item.Url -PreferredPath $item.Path -Title $item.Title -Category $item.Category
    }
}

# Pages publiques a explorer : les balises audio, video, source, img, a, iframe et CSS sont inspectees.
$PagesToScan = @(
    "$SourceRoot/", "$SourceRoot/en", "$SourceRoot/recherche", "$SourceRoot/en/recherche",
    "$SourceRoot/projet", "$SourceRoot/en/projet", "$SourceRoot/equipe", "$SourceRoot/en/equipe",
    "$SourceRoot/contact", "$SourceRoot/en/contact"
)
$HtmlQueue = New-Object System.Collections.Generic.Queue[string]
foreach ($page in $PagesToScan) { $HtmlQueue.Enqueue($page) }
$ScannedPages = @{}
$HtmlBodies = @{}

while ($HtmlQueue.Count -gt 0) {
    $pageUrl = $HtmlQueue.Dequeue()
    if ($ScannedPages.ContainsKey($pageUrl)) { continue }
    $ScannedPages[$pageUrl] = $true
    try {
        $response = Invoke-WebRequest -Uri $pageUrl -Headers $Headers -UseBasicParsing -TimeoutSec 60
        $html = [string]$response.Content
        if (-not $html) { continue }
        $HtmlBodies[$pageUrl] = $html
        foreach ($resourceUrl in (Get-ReferencesFromHtml -Html $html -BaseUrl $pageUrl)) {
            $resourceUri = [Uri]$resourceUrl
            $extension = [IO.Path]::GetExtension($resourceUri.AbsolutePath).ToLowerInvariant()
            if ($resourceUri.Host -match '(^|\.)youtube\.com$|(^|\.)youtu\.be$|(^|\.)vimeo\.com$') {
                if ($resourceUrl -match '(?i)youtube|youtu\.be|vimeo') {
                    $ExternalVideos.Add([pscustomobject]@{ url = $resourceUrl }) | Out-Null
                }
                continue
            }
            $isPresentationPage = ($pageUrl -match '/sites/default/files/')
            $isPresentationDependency = $extension -in @('.css', '.js', '.woff', '.woff2', '.ttf', '.otf', '.eot')
            if ($extension -in $AllowedExtensions -and (-not $isPresentationDependency -or $isPresentationPage)) {
                Add-Candidate -Url $resourceUrl
                if ($resourceUri.Host -eq 'coobra.liris.cnrs.fr' -and $extension -in @('.html', '.htm')) { $HtmlQueue.Enqueue($resourceUrl) }
            }
        }
        Write-Host ('Page analysee : ' + $pageUrl)
    } catch {
        Write-Host ('Page non accessible : ' + $pageUrl) -ForegroundColor DarkYellow
    }
}

# Documents du protocole SLR1 : recuperation via l'API publique Zenodo.
foreach ($recordId in @('21137716', '19461731')) {
    try {
        $record = Invoke-RestMethod -Uri ("https://zenodo.org/api/records/{0}" -f $recordId) -Headers $Headers -TimeoutSec 60
        foreach ($file in @($record.files)) {
            $fileName = [string]$file.key
            $ext = [IO.Path]::GetExtension($fileName).ToLowerInvariant()
            if ($ext -notin @('.pdf', '.zip')) { continue }
            $downloadUrl = $null
            if ($file.links -and $file.links.self) { $downloadUrl = [string]$file.links.self }
            elseif ($file.links -and $file.links.download) { $downloadUrl = [string]$file.links.download }
            if (-not $downloadUrl) { continue }
            if ($ext -eq '.pdf') {
                Add-Candidate -Url $downloadUrl -PreferredPath 'protocols/protocole-slr1-bvi-stem.pdf' -Title 'Protocole SLR1 - acces non visuel aux contenus STEM' -Category 'protocols'
            } elseif ($ext -eq '.zip') {
                Add-Candidate -Url $downloadUrl -PreferredPath 'protocols/materiaux-slr1-bvi-stem.zip' -Title 'Materiaux methodologiques SLR1' -Category 'protocols'
            }
        }
        Write-Host ('Depot Zenodo analyse : ' + $recordId)
    } catch {
        Write-Host ('Depot Zenodo non accessible : ' + $recordId) -ForegroundColor DarkYellow
    }
}

# Fallback direct pour les deux fichiers publics du depot Zenodo reference par COOBRA.
# Les URL restent liees au record ; l'API ci-dessus est preferee quand elle fournit les liens de fichiers.
Add-Candidate -Url 'https://zenodo.org/records/21137716/files/bvi_stem_slr.pdf?download=1' -PreferredPath 'protocols/protocole-slr1-bvi-stem.pdf' -Title 'Protocole SLR1 - acces non visuel aux contenus STEM' -Category 'protocols'
Add-Candidate -Url 'https://zenodo.org/records/21137716/files/bvi_stem_slr.zip?download=1' -PreferredPath 'protocols/materiaux-slr1-bvi-stem.zip' -Title 'Materiaux methodologiques SLR1' -Category 'protocols'

# Publications deposees dans HAL : l'API fournit les URL des fichiers lorsqu'un PDF est disponible.
$HalRecords = @(
    @{ Id = 'hal-05530653'; Path = 'publications/beyond-additive-design-chi-2026.pdf'; Title = 'Beyond Additive Design - CHI 2026' },
    @{ Id = 'hal-05530676'; Path = 'publications/verification-gap-w4a-2026.pdf'; Title = 'The Verification Gap in AI Accessibility - W4A 2026' },
    @{ Id = 'hal-05571785'; Path = 'publications/technical-capability-fallacy-csedu-2026.pdf'; Title = 'The Technical Capability Fallacy - CSEDU 2026' },
    @{ Id = 'hal-05581226'; Path = 'publications/agentivite-epistemique-ihm-2026-hal.pdf'; Title = 'Concevoir pour l agentivite epistemique - IHM 2026' },
    @{ Id = 'hal-05581185'; Path = 'publications/orchestration-multimodale-ihm-2026-hal.pdf'; Title = 'Orchestration multimodale - IHM 2026' }
)
foreach ($recordInfo in $HalRecords) {
    try {
        $encodedQuery = [Uri]::EscapeDataString('halId_s:' + $recordInfo.Id)
        $apiUrl = 'https://api.archives-ouvertes.fr/search/?q=' + $encodedQuery + '&fl=files_s,fileMain_s,title_s&wt=json'
        $result = Invoke-RestMethod -Uri $apiUrl -Headers $Headers -TimeoutSec 60
        foreach ($doc in @($result.response.docs)) {
            $fileUrls = New-Object System.Collections.Generic.List[string]
            foreach ($value in @($doc.files_s)) {
                if ($value -is [string]) { $fileUrls.Add($value) }
            }
            foreach ($value in @($doc.fileMain_s)) {
                if ($value -is [string]) { $fileUrls.Add($value) }
            }
            foreach ($fileUrl in $fileUrls) {
                $resolvedHal = Resolve-Url -BaseUrl 'https://hal.science/' -Value $fileUrl
                if ($resolvedHal -and (Get-ExtensionFromUrl $resolvedHal) -eq '.pdf') {
                    Add-Candidate -Url $resolvedHal -PreferredPath $recordInfo.Path -Title $recordInfo.Title -Category 'publications'
                    break
                }
            }
        }
        # URL de telechargement standard HAL : utilisee comme solution de repli si l'API ne fournit pas files_s.
        Add-Candidate -Url ('https://hal.science/' + $recordInfo.Id + '/document') -PreferredPath $recordInfo.Path -Title $recordInfo.Title -Category 'publications'
        Write-Host ('Notice HAL analysee : ' + $recordInfo.Id)
    } catch {
        # Le repli direct est ajoute meme si l'API HAL est momentanement indisponible.
        Add-Candidate -Url ('https://hal.science/' + $recordInfo.Id + '/document') -PreferredPath $recordInfo.Path -Title $recordInfo.Title -Category 'publications'
        Write-Host ('Notice HAL analysee via URL de document : ' + $recordInfo.Id) -ForegroundColor DarkYellow
    }
}

# Telechargement des fichiers connus et des medias decouverts dans les pages publiques.
Write-Host ''
Write-Host ('Ressources candidates : ' + $Candidates.Count) -ForegroundColor Cyan
foreach ($candidate in @($Candidates.Values | Sort-Object Url)) {
    $result = Download-Candidate -Candidate $candidate
    if ($null -ne $result) { $Downloaded.Add($result) | Out-Null }
}

# Reparcourt les presentations HTML telechargees afin de recuperer leurs images, polices et scripts locaux.
$presentationHtml = @($Downloaded | Where-Object { $_.Extension -in @('.html', '.htm') })
foreach ($entry in $presentationHtml) {
    try {
        $fullPath = Join-Path $ProjectRoot ($entry.Local -replace '/', '\')
        $html = [IO.File]::ReadAllText($fullPath)
        $sourceUrl = $entry.Url
        foreach ($resourceUrl in (Get-ReferencesFromHtml -Html $html -BaseUrl $sourceUrl)) {
            $uri = [Uri]$resourceUrl
            if ($uri.Host -eq 'coobra.liris.cnrs.fr' -and [IO.Path]::GetExtension($uri.AbsolutePath).ToLowerInvariant() -in $AllowedExtensions) {
                Add-Candidate -Url $resourceUrl
            }
        }
    } catch {}
}

# Analyse aussi les feuilles CSS des presentations pour recuperer images, polices et autres ressources associees.
$cssItems = @($Downloaded | Where-Object { $_.Extension -eq '.css' })
foreach ($entry in $cssItems) {
    try {
        $fullPath = Join-Path $ProjectRoot ($entry.Local -replace '/', '\')
        $css = [IO.File]::ReadAllText($fullPath)
        foreach ($resourceUrl in (Get-ReferencesFromHtml -Html $css -BaseUrl $entry.Url)) {
            $uri = [Uri]$resourceUrl
            if ([IO.Path]::GetExtension($uri.AbsolutePath).ToLowerInvariant() -in $AllowedExtensions) {
                Add-Candidate -Url $resourceUrl
            }
        }
    } catch {}
}

# Les dependances decouvertes dans les presentations peuvent ne pas encore etre telechargees.
$pending = @($Candidates.Values | Where-Object { -not $UrlToLocal.ContainsKey($_.Url) })
foreach ($candidate in $pending) {
    $result = Download-Candidate -Candidate $candidate
    if ($null -ne $result) { $Downloaded.Add($result) | Out-Null }
}

# Reecrit dans les presentations HTML les URL du serveur source quand une copie locale existe.
foreach ($entry in @($Downloaded | Where-Object { $_.Extension -in @('.html', '.htm', '.css') })) {
    try {
        $fullPath = Join-Path $ProjectRoot ($entry.Local -replace '/', '\')
        $content = [IO.File]::ReadAllText($fullPath)
        foreach ($sourceUrl in @($UrlToLocal.Keys)) {
            $targetLocal = $UrlToLocal[$sourceUrl]
            $relative = Get-RelativeWebPath -FromFile $entry.Local -ToFile $targetLocal
            $escapedSource = [regex]::Escape($sourceUrl)
            $content = [regex]::Replace($content, $escapedSource, [System.Text.RegularExpressions.MatchEvaluator]{ param($m) $relative }, [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)
            try {
                $sourceUri = [Uri]$sourceUrl
                $pathAndQuery = $sourceUri.PathAndQuery
                if ($pathAndQuery) {
                    $escapedPath = [regex]::Escape($pathAndQuery)
                    $content = [regex]::Replace($content, '(?<![A-Za-z0-9])' + $escapedPath, [System.Text.RegularExpressions.MatchEvaluator]{ param($m) $relative }, [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)
                }
                $baseUri = [Uri]$entry.Url
                $relativeSourceUrl = $baseUri.MakeRelativeUri($sourceUri).ToString()
                if ($relativeSourceUrl -and $relativeSourceUrl -notmatch '^https?://') {
                    $content = $content.Replace($relativeSourceUrl, $relative)
                }
            } catch {}
        }
        [IO.File]::WriteAllText($fullPath, $content, ([System.Text.UTF8Encoding]::new($false)))
    } catch {
        Write-Warning ('Presentation non re-ecrite : ' + $entry.Local)
    }
}

# Catalogue final : indexe tous les medias utiles deja presents dans media/, pas seulement les nouveaux fichiers.
$catalogueFiles = New-Object System.Collections.Generic.List[object]
$mediaExtensions = @('.pdf', '.zip', '.ppt', '.pptx', '.doc', '.docx', '.odt', '.rtf', '.mp3', '.wav', '.ogg', '.m4a', '.aac', '.mp4', '.m4v', '.webm', '.mov', '.ogv', '.png', '.jpg', '.jpeg', '.gif', '.webp', '.avif', '.svg', '.html', '.htm', '.vtt', '.srt')
$mediaItems = Get-ChildItem -LiteralPath $MediaRoot -Recurse -File | Where-Object {
    $_.FullName -notmatch '[\\/]presentations[\\/]assets[\\/]' -and $_.Extension.ToLowerInvariant() -in $mediaExtensions -and $_.Name -ne 'catalogue.json'
}
foreach ($file in $mediaItems) {
    $relative = $file.FullName.Substring($MediaRoot.Length).TrimStart([char[]]@([char]92, [char]47)) -replace '\\', '/'
    $ext = $file.Extension.ToLowerInvariant()
    $category = ($relative -split '/')[0]
    $catalogueFiles.Add([pscustomobject]@{
        file = $relative
        name = Get-ReadableName $file.Name
        extension = $ext
        category = $category
    }) | Out-Null
}

$catalogue = [ordered]@{
    schemaVersion = 1
    files = @($catalogueFiles | Sort-Object category, name -Unique)
    externalVideos = @($ExternalVideos | Sort-Object url -Unique)
}
$cataloguePath = Join-Path $MediaRoot 'catalogue.json'
$json = $catalogue | ConvertTo-Json -Depth 8
[IO.File]::WriteAllText($cataloguePath, $json, ([System.Text.UTF8Encoding]::new($false)))

Write-Host ''
Write-Host 'Collecte terminee.' -ForegroundColor Green
Write-Host ('Fichiers indexes dans media/catalogue.json : ' + $catalogue.files.Count)
Write-Host ('Nouveaux telechargements : ' + (@($Downloaded | Where-Object Status -eq 'downloaded').Count))
Write-Host ('Fichiers deja presents : ' + (@($Downloaded | Where-Object Status -eq 'already-present').Count))
Write-Host ('Echecs : ' + $Failures.Count)
if ($Failures.Count -gt 0) {
    Write-Host 'Certaines ressources publiques n ont pas pu etre obtenues. Aucun fichier factice n a ete cree.' -ForegroundColor Yellow
    Write-Host 'Les fichiers existants ont ete conserves.' -ForegroundColor Yellow
}

# Nettoyage des fichiers temporaires : seul le script reste a supprimer manuellement.
Remove-Item -LiteralPath $TempRoot -Recurse -Force -ErrorAction SilentlyContinue
Write-Host ''
Write-Host 'Le script peut maintenant etre supprime. Le catalogue et les medias restent dans le projet.' -ForegroundColor Cyan

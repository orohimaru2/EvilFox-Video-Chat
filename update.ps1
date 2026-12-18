# Embedded in the Windows executable. This helper uses Windows PowerShell 5.1.
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$hostFile = $env:EVILFOX_UPDATE_FILE
$ownerId = [int]$env:EVILFOX_UPDATE_PID
$manual = $env:EVILFOX_UPDATE_MANUAL -eq '1'
$english = $env:EVILFOX_UPDATE_LANGUAGE -eq '1'
$repository = 'orohimaru2/EvilFox-Video-Chat'
$assetName = 'EvilFoxNative.exe'
$profileKey = 'HKCU:\Software\EvilFox\NativePreview'

function Read-Version([string]$tag) {
    if ($tag -notmatch '^(?:v)?(\d{1,5})\.(\d{1,5})\.(\d{1,5})(?:[ -](?<beta>beta)(?:[.-](?<revision>\d{1,4}))?)?$') {
        return
    }
    $rank = if ($Matches.beta) { [int]$Matches.revision } else { 65535 }
    [version]::new([int]$Matches[1], [int]$Matches[2], [int]$Matches[3], $rank)
}

function Select-Upgrade($releases, [version]$installed, [version]$skipped) {
    $best = $null
    foreach ($release in $releases) {
        if ($release.draft) { continue }
        $version = Read-Version $release.tag_name
        if (!$version -or $version -le $installed -or ($skipped -and $version -le $skipped)) { continue }
        if ($best -and $version -le $best.Version) { continue }
        $asset = $release.assets | Where-Object {
            $_.name -ceq $assetName -and $_.state -eq 'uploaded' -and $_.size -gt 0 -and
            $_.size -le 64MB -and $_.digest -match '^sha256:[0-9a-f]{64}$'
        } | Select-Object -First 1
        if (!$asset) { continue }
        $tag = [uri]::EscapeDataString($release.tag_name)
        $url = "https://github.com/$repository/releases/download/$tag/$assetName"
        if ($asset.browser_download_url -cne $url) { continue }
        $best = [pscustomobject]@{ Version = $version; Tag = $release.tag_name; Asset = $asset; Url = $url }
    }
    $best
}

function Local($ru, $en) {
    if ($english) { $en } else { $ru }
}

function Notice($message) {
    [void][Windows.Forms.MessageBox]::Show($message, 'EvilFox Video Chat')
}

function Choose-Upgrade($offer) {
    $form = [Windows.Forms.Form]::new()
    try {
        $form.Text = Local 'Обновление EvilFox' 'EvilFox update'
        $form.StartPosition = 'CenterScreen'
        $form.FormBorderStyle = 'FixedDialog'
        $form.MaximizeBox = $false
        $form.MinimizeBox = $false
        $form.BackColor = [Drawing.Color]::FromArgb(36, 34, 48)
        $form.ForeColor = [Drawing.Color]::FromArgb(244, 244, 250)
        $form.ClientSize = [Drawing.Size]::new(500, 148)
        $label = [Windows.Forms.Label]::new()
        $label.SetBounds(20, 18, 460, 60)
        $label.Text = (Local 'Доступна версия {0}. Если вы согласитесь, она скачается и установится после выхода из клиента.' 'Version {0} is available. If you accept, it will download and install when you exit the client.') -f $offer.Tag
        $form.Controls.Add($label)
        $choices = @(
            @{Text=(Local 'Установить при выходе' 'Install on exit'); Result='Yes'; X=20; Width=170},
            @{Text=(Local 'Пропустить версию' 'Skip this version'); Result='No'; X=200; Width=170},
            @{Text=(Local 'Позже' 'Later'); Result='Cancel'; X=380; Width=98}
        )
        foreach ($choice in $choices) {
            $button = [Windows.Forms.Button]::new()
            $button.Text = $choice.Text
            $button.FlatStyle = 'Flat'
            $button.BackColor = [Drawing.Color]::FromArgb(74, 51, 73)
            if ($choice.Result -eq 'Yes') {
                $button.BackColor = [Drawing.Color]::FromArgb(223, 188, 255)
                $button.ForeColor = [Drawing.Color]::FromArgb(30, 25, 38)
            }
            $button.DialogResult = $choice.Result
            $button.SetBounds($choice.X, 89, $choice.Width, 36)
            $form.Controls.Add($button)
            if ($choice.Result -eq 'Cancel') { $form.CancelButton = $button }
        }
        $form.ShowDialog()
    } finally {
        $form.Dispose()
    }
}

function Write-UpdateError([string]$stage, $exception) {
    try {
        $path = Join-Path $env:LOCALAPPDATA 'EvilFox\errors.log'
        $code = $exception.HResult
        if ($exception.Response -and $exception.Response.StatusCode) {
            $code = [int]$exception.Response.StatusCode
        }
        $entry = [Text.Encoding]::ASCII.GetBytes(('{0:yyyy-MM-ddTHH:mm:ssZ} {1} code=0x{2:X8}' -f [DateTime]::UtcNow, $stage, $code) + "`r`n")
        $file = [IO.File]::Open($path, 'OpenOrCreate', 'Write', 'Read')
        try {
            if ($file.Length -ge 262144) { $file.SetLength(0) }
            $file.Position = $file.Length
            $file.Write($entry, 0, $entry.Length)
        } finally { $file.Dispose() }
    } catch {
        # Logging failure must not interrupt the updater.
    }
}

function Install-Upgrade($offer, $owner) {
    $nonce = [guid]::NewGuid().ToString('N')
    $incoming = "$hostFile.update-$nonce.exe"
    $backup = "$hostFile.previous-$nonce"
    try {
        $script:updateStage = 'update.download'
        Invoke-WebRequest -UseBasicParsing -Uri $offer.Url -OutFile $incoming -TimeoutSec 60
        $script:updateStage = 'update.verify'
        if ((Get-Item -LiteralPath $incoming).Length -ne $offer.Asset.size -or
            (Get-FileHash -LiteralPath $incoming -Algorithm SHA256).Hash -ne $offer.Asset.digest.Substring(7)) {
            throw 'Invalid release asset hash or size'
        }
        $incomingVersion = Read-Version ([Diagnostics.FileVersionInfo]::GetVersionInfo($incoming).ProductVersion)
        if ($incomingVersion -ne $offer.Version) { throw 'Version in EXE differs from the release tag' }
        $script:updateStage = 'update.replace'
        $owner.WaitForExit()
        # Another copy may have already installed a newer version.
        $nowInstalled = Read-Version ([Diagnostics.FileVersionInfo]::GetVersionInfo($hostFile).ProductVersion)
        if ($nowInstalled -and $nowInstalled -ge $offer.Version) { return }
        [IO.File]::Replace($incoming, $hostFile, $backup)
        Remove-Item -LiteralPath $backup -Force -ErrorAction SilentlyContinue
    } finally {
        if (Test-Path -LiteralPath $incoming) { Remove-Item -LiteralPath $incoming -Force -ErrorAction SilentlyContinue }
    }
}

function Invoke-Update {
    $owner = Get-Process -Id $ownerId -ErrorAction SilentlyContinue
    if (!$owner -or $owner.Path -ne $hostFile) { return }
    $installed = Read-Version ([Diagnostics.FileVersionInfo]::GetVersionInfo($hostFile).ProductVersion)
    if (!$installed) { return }
    $sha = [Security.Cryptography.SHA256]::Create()
    try {
        $pathHash = [BitConverter]::ToString($sha.ComputeHash([Text.Encoding]::Unicode.GetBytes($hostFile.ToUpperInvariant())))
    } finally { $sha.Dispose() }
    $mutex = [Threading.Mutex]::new($false, "Local\EvilFoxUpdate-$pathHash")
    $locked = $false
    $installation = $false
    $script:updateStage = 'update.check'
    try {
        try { $locked = $mutex.WaitOne(0) } catch [Threading.AbandonedMutexException] { $locked = $true }
        if (!$locked) { return }
        Add-Type -AssemblyName System.Windows.Forms
        Add-Type -AssemblyName System.Drawing
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        $stored = Get-ItemProperty -LiteralPath $profileKey -Name SkippedRelease -ErrorAction SilentlyContinue
        $skipped = if ($stored) { Read-Version $stored.SkippedRelease }
        $headers = @{Accept='application/vnd.github+json'; 'X-GitHub-Api-Version'='2022-11-28'}
        $releases = Invoke-RestMethod -Uri "https://api.github.com/repos/$repository/releases?per_page=30" -Headers $headers -TimeoutSec 15
        $offer = Select-Upgrade $releases $installed $skipped
        if ($owner.HasExited) { return }
        if (!$offer) {
            if ($manual) { Notice (Local 'Нет новых обновлений для этого клиента.' 'No new updates for this client.') }
            return
        }
        switch (Choose-Upgrade $offer) {
            'No' {
                [void](New-Item -Path $profileKey -Force)
                Set-ItemProperty -LiteralPath $profileKey -Name SkippedRelease -Value $offer.Tag
            }
            'Yes' {
                $installation = $true
                Install-Upgrade $offer $owner
            }
        }
    } catch {
        Write-UpdateError $script:updateStage $_.Exception
        if ($installation) {
            Notice (Local 'Не удалось установить обновление. Попробуйте ещё раз.' 'Could not install the update. Try again.')
        } elseif ($manual) {
            Notice (Local 'Не удалось проверить релизы на GitHub.' 'Could not check GitHub releases.')
        }
    } finally {
        if ($locked) { $mutex.ReleaseMutex() }
        $mutex.Dispose()
    }
}

Invoke-Update

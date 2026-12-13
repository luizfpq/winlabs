#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Remove apps Appx pre-instalados do Windows 10/11.

.DESCRIPTION
    Por padrao roda em MODO SIMULACAO: apenas lista o que seria removido.
    Use -Apply para remover de verdade. Gera log em ..\logs\.

.EXAMPLE
    .\appx-debloat.ps1            # simulacao
    .\appx-debloat.ps1 -Apply     # remove
#>
[CmdletBinding()]
param(
    [switch]$Apply
)

$ErrorActionPreference = 'Continue'

# --- Log --------------------------------------------------------------------
$logDir = Join-Path $PSScriptRoot '..\logs'
New-Item -ItemType Directory -Path $logDir -Force | Out-Null
$logFile = Join-Path $logDir ("appx-debloat-{0:yyyyMMdd-HHmmss}.log" -f (Get-Date))
Start-Transcript -Path $logFile | Out-Null

# --- Lista de remocao (padroes de nome; aceita curinga *) -------------------
# Edite: comente com # o que voce quer MANTER, descomente o que quer REMOVER.
$remover = @(
    # --- Perfil jogos + IA: remocao recomendada ---
    'Clipchamp.Clipchamp'
    'Microsoft.BingNews'
    'Microsoft.BingWeather'
    'Microsoft.BingSearch'
    'Microsoft.GetHelp'
    'Microsoft.Getstarted'
    'Microsoft.WindowsFeedbackHub'
    'Microsoft.WindowsMaps'
    'Microsoft.ZuneVideo'                     # Filmes e TV
    'Microsoft.Todos'
    'Microsoft.PowerAutomateDesktop'
    'Microsoft.People'
    'Microsoft.MixedReality.Portal'
    'Microsoft.SkypeApp'
    'Microsoft.MicrosoftSolitaireCollection'
    'Microsoft.YourPhone'                     # Vinculo com o celular
    'Microsoft.Microsoft3DViewer'
    'Microsoft.MSPaint'                       # Paint 3D (o Paint comum e Microsoft.Paint, nao e removido)
    'Microsoft.Office.OneNote'
    'microsoft.windowscommunicationsapps'     # Email e Calendario
    'Microsoft.MicrosoftStickyNotes'
    'Microsoft.OutlookForWindows'             # novo Outlook
    'Microsoft.Windows.DevHome'               # "Windows Advanced Settings"
    'Microsoft.549981C3F5F10'                 # Cortana
    'MicrosoftTeams'
    'MSTeams'
    'Microsoft.XboxApp'                       # Xbox Console Companion (obsoleto)

    # --- Opcionais: descomente se quiser remover tambem ---
     'Microsoft.ZuneMusic'                   # Reprodutor Multimidia
    # 'Microsoft.GamingApp'                   # app Xbox (necessario p/ Game Pass e jogos da Store)
    # 'Microsoft.XboxGamingOverlay'           # Game Bar (pode gerar popup ms-gamingoverlay)
     'Microsoft.XboxSpeechToTextOverlay'
     'MicrosoftCorporationII.QuickAssist'    # Assistencia Rapida
    # 'Microsoft.WindowsCamera'
    # 'Microsoft.WindowsSoundRecorder'
     'Microsoft.WindowsAlarms'
)

# --- Nunca remover (protecao) -----------------------------------------------
$protegidos = @(
    'Microsoft.WindowsStore'
    'Microsoft.StorePurchaseApp'
    'Microsoft.DesktopAppInstaller'           # winget
    'Microsoft.SecHealthUI'                   # Seguranca do Windows
    'Microsoft.WindowsTerminal'
    'Microsoft.VCLibs*'
    'Microsoft.NET*'
    'Microsoft.UI.Xaml*'
    'Microsoft.WindowsAppRuntime*'
    'Microsoft.Windows.ShellExperienceHost'
    'Microsoft.Windows.StartMenuExperienceHost'
    'Microsoft.AAD.BrokerPlugin'
    'Microsoft.AccountsControl'
    'Microsoft.LockApp'
    'windows.immersivecontrolpanel'
    'Microsoft.XboxIdentityProvider'          # login Xbox/Store
    'Microsoft.Xbox.TCUI'
    'NVIDIACorp.*'
    'RealtekSemiconductorCorp.*'
    'Microsoft.*VideoExtension*'              # codecs de video
    'Microsoft.*ImageExtension*'
    'Microsoft.HEIFImageExtension'
    'Microsoft.WebMediaExtensions'
    'Microsoft.Paint'
    'Microsoft.WindowsNotepad'
    'Microsoft.WindowsCalculator'
    'Microsoft.Windows.Photos'
    'Microsoft.ScreenSketch'
    'MicrosoftWindows.Client.*'
    'MicrosoftWindows.CrossDevice*'
    'Microsoft.StartExperiencesApp'
    'Microsoft.WidgetsPlatformRuntime'
)

function Test-Protegido([string]$nome) {
    foreach ($p in $protegidos) { if ($nome -like $p) { return $true } }
    return $false
}

Write-Host ("Modo: {0}" -f $(if ($Apply) { 'APLICAR (remocao real)' } else { 'SIMULACAO (nada sera removido)' }))
Write-Host "Log: $logFile`n"

$provisionados = Get-AppxProvisionedPackage -Online
$removidos = 0
$ignorados = 0

foreach ($padrao in $remover) {
    if (Test-Protegido $padrao) {
        Write-Warning "Padrao protegido, ignorado: $padrao"
        $ignorados++
        continue
    }

    # Pacotes instalados (todos os usuarios)
    $instalados = Get-AppxPackage -AllUsers -Name $padrao
    foreach ($pkg in $instalados) {
        if (Test-Protegido $pkg.Name) { $ignorados++; continue }
        if ($Apply) {
            try {
                Remove-AppxPackage -Package $pkg.PackageFullName -AllUsers -ErrorAction Stop
                Write-Host "[REMOVIDO]   $($pkg.Name)"
                $removidos++
            } catch {
                Write-Warning "Falha ao remover $($pkg.Name): $($_.Exception.Message)"
            }
        } else {
            Write-Host "[SIMULACAO]  removeria $($pkg.Name)"
            $removidos++
        }
    }

    # Pacotes provisionados (evita reinstalar em novos usuarios)
    foreach ($prov in ($provisionados | Where-Object { $_.DisplayName -like $padrao })) {
        if (Test-Protegido $prov.DisplayName) { continue }
        if ($Apply) {
            try {
                Remove-AppxProvisionedPackage -Online -PackageName $prov.PackageName -ErrorAction Stop | Out-Null
                Write-Host "[PROVISION.] removido $($prov.DisplayName)"
            } catch {
                Write-Warning "Falha no provisionado $($prov.DisplayName): $($_.Exception.Message)"
            }
        } else {
            Write-Host "[SIMULACAO]  removeria provisionado $($prov.DisplayName)"
        }
    }
}

Write-Host ("`nResumo: {0} pacote(s) {1}, {2} ignorado(s) por protecao." -f `
    $removidos, $(if ($Apply) { 'removido(s)' } else { 'encontrado(s)' }), $ignorados)

Stop-Transcript | Out-Null
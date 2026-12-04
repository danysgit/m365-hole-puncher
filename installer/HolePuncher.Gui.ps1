<#
.SYNOPSIS
    Hole Puncher guided wizard (WPF, hosted by Windows PowerShell 5.1 - no extra runtime).

.DESCRIPTION
    Page 1  Readiness check   - verifies the bundled components (never downloads anything)
    Page 2  Choose products   - which Microsoft 365 areas to review, and where to save the report
    Page 3  Sign in and run   - opens the browser sign-in, runs the scan in a background runspace
                                and shows progress / problems in plain language
    Page 4  Done              - open the report or its folder

    The scan itself is Invoke-SCuBA, unchanged. This file only wraps it.

    Start with:  powershell.exe -NoProfile -STA -ExecutionPolicy Bypass -WindowStyle Hidden -File HolePuncher.Gui.ps1
.PARAMETER SelfTest
    Build the window, run the readiness check, print the result and exit (no UI shown). Used by CI/dev.
#>
[CmdletBinding()]
param([switch]$SelfTest)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Windows.Forms

. (Join-Path $PSScriptRoot 'HolePuncher.Environment.ps1')
$Layout = Get-HolePuncherLayout -ScriptDir $PSScriptRoot
Initialize-HolePuncherEnvironment -Layout $Layout

function Show-Fatal([string]$Message) {
    [void][System.Windows.MessageBox]::Show($Message, 'Hole Puncher', 'OK', 'Error')
}

# ---- plain-language error translation ------------------------------------------------------
function ConvertTo-FriendlyError {
    param([string]$Raw)
    switch -Regex ($Raw) {
        'cancel|AADSTS65004|user_cancel|authentication_canceled' { return 'The sign-in was cancelled. Click "Try again" and complete the sign-in in the browser window.' }
        'timed? ?out|timeout.*sign|TaskCanceled|OperationCanceled' { return 'The sign-in or a request to Microsoft timed out. Check your internet connection, then try again.' }
        'AADSTS50076|AADSTS50079|AADSTS50158|multi-?factor|MFA' { return 'Microsoft asked for extra verification (multi-factor authentication) that was not completed. Try again and finish the verification prompt.' }
        'AADSTS65001|consent|AADSTS90094|AADSTS700016' { return 'The signed-in account has not approved (or is not allowed to approve) the read-only permissions Hole Puncher needs. Sign in as a Global Reader or Global Administrator, or ask one to approve it.' }
        'Forbidden|403|Unauthorized|401|insufficient privileges|Authorization_RequestDenied' { return 'The signed-in account does not have enough permission to read part of the tenant settings. Use a Global Reader or Global Administrator account.' }
        'AADSTS50020|AADSTS500200|guest|external user' { return 'That account is a guest or personal account in the tenant. Sign in with an account that belongs to the tenant you want to review.' }
        'NameResolution|remote name could not be resolved|unable to connect|No such host|network|proxy' { return 'Hole Puncher could not reach Microsoft 365. Check your internet connection or proxy settings, then try again.' }
        'opa|Rego' { return 'The built-in policy engine could not run. It may be blocked by antivirus. Reinstall Hole Puncher or ask IT to allow it.' }
        default { return 'Something went wrong while running the review. Click "Show technical details" to see the message, and send it to your support contact if it keeps happening.' }
    }
}

# ---- product catalogue (labels only; names are the tool's own product codes) ------------------
$Products = @(
    @{ Code = 'aad';           Label = 'Microsoft Entra ID (sign-in, MFA, admin roles)'; Default = $true  }
    @{ Code = 'exo';           Label = 'Exchange Online (email security)';               Default = $true  }
    @{ Code = 'sharepoint';    Label = 'SharePoint and OneDrive (file sharing)';         Default = $true  }
    @{ Code = 'teams';         Label = 'Microsoft Teams';                                Default = $true  }
    @{ Code = 'securitysuite'; Label = 'Defender and Purview (security suite)';          Default = $true  }
    @{ Code = 'powerplatform'; Label = 'Power Platform';                                 Default = $false }
    @{ Code = 'powerbi';       Label = 'Power BI';                                       Default = $false }
)

[xml]$xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Hole Puncher for Microsoft 365" Width="720" Height="660" MinWidth="640" MinHeight="620"
        WindowStartupLocation="CenterScreen" FontFamily="Segoe UI" FontSize="14" Background="#F5F6F8">
  <Grid Margin="0">
    <Grid.RowDefinitions>
      <RowDefinition Height="Auto"/>
      <RowDefinition Height="*"/>
      <RowDefinition Height="Auto"/>
    </Grid.RowDefinitions>

    <Border Grid.Row="0" Background="#1F2937" Padding="24,16">
      <StackPanel>
        <TextBlock Text="Hole Puncher for Microsoft 365" Foreground="White" FontSize="20" FontWeight="SemiBold"/>
        <TextBlock x:Name="StepText" Foreground="#C7CDD6" Margin="0,4,0,0" Text="Step 1 of 4"/>
      </StackPanel>
    </Border>

    <Grid Grid.Row="1" Margin="24,18,24,8">
      <!-- Page 1: readiness -->
      <StackPanel x:Name="Page1">
        <TextBlock Text="Checking this PC" FontSize="18" FontWeight="SemiBold"/>
        <TextBlock TextWrapping="Wrap" Margin="0,6,0,12" Foreground="#4B5563"
                   Text="Hole Puncher reviews a Microsoft 365 tenant's security settings. It only reads settings; it never changes anything. First, a quick check that everything it needs is installed."/>
        <ItemsControl x:Name="CheckList">
          <ItemsControl.ItemTemplate>
            <DataTemplate>
              <Grid Margin="0,3">
                <Grid.ColumnDefinitions><ColumnDefinition Width="28"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
                <TextBlock Text="{Binding Icon}" Foreground="{Binding Color}" FontWeight="Bold" FontSize="16"/>
                <StackPanel Grid.Column="1">
                  <TextBlock Text="{Binding Name}"/>
                  <TextBlock Text="{Binding Detail}" Foreground="#6B7280" FontSize="12" TextWrapping="Wrap"/>
                </StackPanel>
              </Grid>
            </DataTemplate>
          </ItemsControl.ItemTemplate>
        </ItemsControl>
        <TextBlock x:Name="CheckSummary" Margin="0,12,0,0" TextWrapping="Wrap" FontWeight="SemiBold"/>
      </StackPanel>

      <!-- Page 2: choose -->
      <StackPanel x:Name="Page2" Visibility="Collapsed">
        <TextBlock Text="What should we review?" FontSize="18" FontWeight="SemiBold"/>
        <TextBlock TextWrapping="Wrap" Margin="0,6,0,10" Foreground="#4B5563"
                   Text="Tick the Microsoft 365 areas to include. The first five are recommended."/>
        <StackPanel x:Name="ProductPanel"/>
        <TextBlock Text="Prepared by (shown on the report and the PDF, optional):" Margin="0,16,0,4"/>
        <TextBox x:Name="PreparedByBox" Padding="6,4"/>
        <TextBlock Text="Save the report in:" Margin="0,12,0,4"/>
        <Grid>
          <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
          <TextBox x:Name="OutPathBox" Padding="6,4"/>
          <Button x:Name="BrowseBtn" Grid.Column="1" Content="Browse..." Margin="8,0,0,0" Padding="14,4"/>
        </Grid>
      </StackPanel>

      <!-- Page 3: sign in and run -->
      <Grid x:Name="Page3" Visibility="Collapsed">
        <Grid.RowDefinitions>
          <RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/>
        </Grid.RowDefinitions>
        <TextBlock x:Name="RunTitle" Text="Sign in and run" FontSize="18" FontWeight="SemiBold"/>
        <TextBlock x:Name="RunIntro" Grid.Row="1" TextWrapping="Wrap" Margin="0,6,0,10" Foreground="#4B5563"
                   Text="Click Start. Your web browser will open a Microsoft sign-in page. Sign in with an administrator account of the organization you want to review - the review runs against whichever organization that account belongs to. Use a Global Reader or Global Administrator account. Then come back here; the review takes several minutes."/>
        <StackPanel Grid.Row="2">
          <TextBlock x:Name="StatusText" Text="Ready." FontWeight="SemiBold" TextWrapping="Wrap"/>
          <ProgressBar x:Name="Progress" Height="10" Margin="0,8,0,8" IsIndeterminate="False" Minimum="0" Maximum="100"/>
          <CheckBox x:Name="ShowDetails" Content="Show technical details" Margin="0,2,0,6"/>
        </StackPanel>
        <TextBox x:Name="LogBox" Grid.Row="3" Visibility="Collapsed" IsReadOnly="True" TextWrapping="Wrap"
                 VerticalScrollBarVisibility="Auto" FontFamily="Consolas" FontSize="12" Background="White"/>
      </Grid>

      <!-- Page 4: done -->
      <StackPanel x:Name="Page4" Visibility="Collapsed">
        <TextBlock x:Name="DoneTitle" Text="All done" FontSize="18" FontWeight="SemiBold"/>
        <TextBlock x:Name="DoneText" TextWrapping="Wrap" Margin="0,8,0,16" Foreground="#4B5563"/>
        <StackPanel Orientation="Horizontal">
          <Button x:Name="OpenReportBtn" Content="Open the report" Padding="18,8" Margin="0,0,10,0" FontWeight="SemiBold"/>
          <Button x:Name="OpenFolderBtn" Content="Open the folder" Padding="18,8" Margin="0,0,10,0"/>
          <Button x:Name="PdfBtn" Content="Save executive PDF" Padding="18,8"/>
        </StackPanel>
        <TextBlock Text="Prepared by (shown on the PDF, you can change it before saving):" Margin="0,16,0,4" Foreground="#4B5563"/>
        <TextBox x:Name="PreparedByBox2" Padding="6,4"/>
      </StackPanel>
    </Grid>

    <Border Grid.Row="2" Background="White" BorderBrush="#E5E7EB" BorderThickness="0,1,0,0" Padding="24,12">
      <Grid>
        <Button x:Name="CancelBtn" Content="Cancel" HorizontalAlignment="Left" Padding="18,6"/>
        <StackPanel Orientation="Horizontal" HorizontalAlignment="Right">
          <Button x:Name="BackBtn" Content="Back" Padding="18,6" Margin="0,0,8,0"/>
          <Button x:Name="NextBtn" Content="Next" Padding="22,6" FontWeight="SemiBold"/>
        </StackPanel>
      </Grid>
    </Border>
  </Grid>
</Window>
'@

$Window = [Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader $xaml))
# Give the process its own taskbar identity so Windows shows our window icon rather than grouping it as "Windows PowerShell"
try {
    Add-Type -Namespace HolePuncher -Name Shell -MemberDefinition '[System.Runtime.InteropServices.DllImport("shell32.dll")] public static extern int SetCurrentProcessExplicitAppUserModelID([System.Runtime.InteropServices.MarshalAs(System.Runtime.InteropServices.UnmanagedType.LPWStr)] string id);'
    [void][HolePuncher.Shell]::SetCurrentProcessExplicitAppUserModelID('HolePuncher.M365.Wizard')
} catch { }$icoPath = Join-Path $PSScriptRoot 'HolePuncher.ico'
if (Test-Path -LiteralPath $icoPath) { try {
        # Use the largest frame of the .ico; BitmapFrame.Create alone takes the first (small) frame, which looks blurry on the taskbar.
        $dec = [System.Windows.Media.Imaging.BitmapDecoder]::Create([Uri]$icoPath, [System.Windows.Media.Imaging.BitmapCreateOptions]::None, [System.Windows.Media.Imaging.BitmapCacheOption]::OnLoad)
        $Window.Icon = $dec.Frames | Sort-Object -Property PixelWidth -Descending | Select-Object -First 1
    } catch { } }
$ui = @{}
foreach ($n in 'StepText','Page1','Page2','Page3','Page4','CheckList','CheckSummary','ProductPanel','OutPathBox','BrowseBtn','PreparedByBox','PreparedByBox2',
               'RunTitle','RunIntro','StatusText','Progress','ShowDetails','LogBox','DoneTitle','DoneText','OpenReportBtn',
               'OpenFolderBtn','PdfBtn','CancelBtn','BackBtn','NextBtn') { $ui[$n] = $Window.FindName($n) }

# ---- state ---------------------------------------------------------------------------------
$State = @{
    Page = 1; ChecksOk = $false; Running = $false; Finished = $false
    PS = $null; Runspace = $null; Async = $null; Timer = $null
    Counts = @{ Info = 0; Warn = 0; Err = 0; Prog = 0 }
    ReportPath = $null; OutPath = $null; RunStart = $null; PreExisting = @(); WarnList = New-Object System.Collections.Generic.List[string]
}
# Remembered between runs (per Windows user)
$SettingsFile = Join-Path ([Environment]::GetFolderPath('ApplicationData')) 'HolePuncher\settings.json'
function Save-PreparedBy([string]$Name) {
    try {
        New-Item -ItemType Directory -Path (Split-Path $SettingsFile) -Force | Out-Null
        @{ PreparedBy = $Name.Trim() } | ConvertTo-Json | Set-Content -LiteralPath $SettingsFile -Encoding UTF8
    } catch { }
}
try { if (Test-Path -LiteralPath $SettingsFile) { $ui.PreparedByBox.Text = [string](Get-Content -LiteralPath $SettingsFile -Raw | ConvertFrom-Json).PreparedBy } } catch { }
$ui.OutPathBox.Text = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'Hole Puncher Reports'
$ProductChecks = @{}
foreach ($p in $Products) {
    $cb = New-Object System.Windows.Controls.CheckBox
    $cb.Content = $p.Label; $cb.IsChecked = $p.Default; $cb.Margin = '0,3'
    [void]$ui.ProductPanel.Children.Add($cb)
    $ProductChecks[$p.Code] = $cb
}

function Add-Log([string]$Text) {
    if ([string]::IsNullOrWhiteSpace($Text)) { return }
    $ui.LogBox.AppendText(("[{0:HH:mm:ss}] {1}`r`n" -f (Get-Date), $Text.TrimEnd()))
    $ui.LogBox.ScrollToEnd()
}

function Set-Page([int]$n) {
    $State.Page = $n
    1..4 | ForEach-Object { $ui["Page$_"].Visibility = if ($_ -eq $n) { 'Visible' } else { 'Collapsed' } }
    $ui.StepText.Text = "Step $n of 4"
    $ui.BackBtn.Visibility = if ($n -in 2) { 'Visible' } else { 'Collapsed' }
    $ui.BackBtn.IsEnabled = $true
    switch ($n) {
        1 { $ui.NextBtn.Content = 'Next'; $ui.NextBtn.IsEnabled = $State.ChecksOk; $ui.CancelBtn.Content = 'Close' }
        2 { $ui.NextBtn.Content = 'Next'; $ui.NextBtn.IsEnabled = $true; $ui.CancelBtn.Content = 'Close' }
        3 { $ui.NextBtn.Content = 'Start'; $ui.NextBtn.IsEnabled = $true; $ui.BackBtn.Visibility = 'Visible'; $ui.CancelBtn.Content = 'Close' }
        4 { $ui.NextBtn.Content = 'Finish'; $ui.NextBtn.IsEnabled = $true; $ui.BackBtn.Visibility = 'Collapsed'; $ui.CancelBtn.Content = 'Close' }
    }
}

# ---- page 1: readiness ---------------------------------------------------------------------
function Invoke-Readiness {
    $items = New-Object System.Collections.ObjectModel.ObservableCollection[object]
    $results = @(Test-HolePuncherDependency -Layout $Layout)
    foreach ($r in $results) {
        $items.Add([pscustomobject]@{
            Icon   = if ($r.Ok) { [string][char]0x2713 } else { [string][char]0x2717 }
            Color  = if ($r.Ok) { '#15803D' } else { '#B91C1C' }
            Name   = $r.Name
            Detail = if (-not $r.Ok) { $r.Message } elseif ($r.Found -match '^\d') { "Version $($r.Found)" } else { 'OK' }
        })
    }
    $ui.CheckList.ItemsSource = $items
    $failed = @($results | Where-Object { -not $_.Ok })
    $State.ChecksOk = ($failed.Count -eq 0)
    if ($State.ChecksOk) { $ui.CheckSummary.Text = 'Everything is ready.'; $ui.CheckSummary.Foreground = '#15803D' }
    else { $ui.CheckSummary.Text = 'Hole Puncher cannot start until the problems above are fixed.'; $ui.CheckSummary.Foreground = '#B91C1C' }
    return $results
}

# ---- page 3: run in a background runspace ----------------------------------------------------
$RunScript = {
    param($ModuleDir, $Vendor, $Products, $OutPath, $MsalPath, $PreparedBy)
    $ErrorActionPreference = 'Stop'
    $env:HOLEPUNCHER_PREPARED_BY = $PreparedBy
    $env:PSModulePath = (Join-Path $Vendor 'Modules') + ';' + (Join-Path $PSHOME 'Modules')
    $env:ScubaGearMsalPath = $MsalPath
    $env:SCUBAGEAR_SKIP_VERSION_CHECK = '1'
    Import-Module (Join-Path $ModuleDir 'HolePuncher.psd1') -Force
    New-Item -ItemType Directory -Path $OutPath -Force | Out-Null
    Invoke-SCuBA -ProductNames $Products -OPAPath (Join-Path $Vendor 'Tools') -OutPath $OutPath -Quiet
}

function Get-FriendlyProgress([string]$Activity, [string]$Status) {
    $t = "$Activity $Status"
    if ($t -match 'rego|policy|evaluat') { return 'Checking the settings against the security baseline...' }
    if ($t -match 'report') { return 'Building your report...' }
    if ($t -match 'provider|export|collect|retriev|read') { return 'Reading tenant settings from Microsoft 365...' }
    if ($t -match 'sign|auth|connect|login') { return 'Signing in. Complete the sign-in in your browser if it is open...' }
    return "Working... $Status".Trim()
}

function Complete-Run {
    $State.Timer.Stop(); $State.Running = $false
    $ps = $State.PS
    $failed = $false; $raw = $null
    try { [void]$ps.EndInvoke($State.Async) } catch { $failed = $true; $raw = $_.Exception.InnerException.Message; if (-not $raw) { $raw = $_.Exception.Message } }
    if (-not $failed -and $ps.HadErrors) {
        $e = @($ps.Streams.Error) | Select-Object -First 1
        if ($e) { $failed = $true; $raw = $e.Exception.Message }
    }
    $ps.Dispose(); $State.Runspace.Dispose()
    $ui.Progress.IsIndeterminate = $false

    # Find the report this run produced
    # Only report folders that did not exist before this run started count as this run's output
    # (a run whose products all fail sign-in produces no report; never open an older one).
    # -LiteralPath so output folders such as "Tenant [Prod]" are not treated as wildcards.
    $report = Get-ChildItem -LiteralPath $State.OutPath -Directory -Filter 'M365BaselineConformance*' -ErrorAction SilentlyContinue |
        Where-Object { $State.PreExisting -notcontains $_.FullName } | Sort-Object LastWriteTime -Descending |
        ForEach-Object { Get-ChildItem -LiteralPath $_.FullName -Filter '*.html' -File | Where-Object Name -like 'BaselineReports*' | Select-Object -First 1 } |
        Select-Object -First 1

    # Keep the technical log with the report (or in the output folder when there is no report)
    try {
        $logDir = if ($report) { Split-Path $report.FullName -Parent } else { $State.OutPath }
        if ($logDir -and (Test-Path -LiteralPath $logDir)) { Set-Content -LiteralPath (Join-Path $logDir 'HolePuncher-GUI-log.txt') -Value $ui.LogBox.Text -Encoding UTF8 }
    } catch { }
    if ($report -and -not $failed) {
        $State.ReportPath = $report.FullName; $State.Finished = $true
        $ui.DoneTitle.Text = 'Your report is ready'
        $note = if ($State.WarnList.Count) { "`r`n`r`nNote: $($State.WarnList.Count) part(s) of the review reported a problem and may be missing from the report. Details were saved with the report." } else { '' }
        $ui.DoneText.Text = "The review finished. The report opens in your web browser.$note`r`n`r`nSaved in: $(Split-Path $State.ReportPath -Parent)"
        $ui.OpenReportBtn.IsEnabled = $true
        $ui.PreparedByBox2.Text = $ui.PreparedByBox.Text
        Set-Page 4
        Start-Process $State.ReportPath
        return
    }

    $ui.Progress.Value = 0
    $msg = ConvertTo-FriendlyError ($(if ($raw) { $raw } else { ($State.WarnList -join ' ') }))
    $ui.StatusText.Text = $msg; $ui.StatusText.Foreground = '#B91C1C'
    if ($raw) { Add-Log "ERROR: $raw" }
    $ui.NextBtn.Content = 'Try again'; $ui.NextBtn.IsEnabled = $true
    $ui.BackBtn.IsEnabled = $true; $ui.ShowDetails.IsChecked = $true
}

function Start-Run {
    $codes = @($Products | Where-Object { $ProductChecks[$_.Code].IsChecked } | ForEach-Object { $_.Code })
    $State.OutPath = $ui.OutPathBox.Text.Trim()
    Save-PreparedBy $ui.PreparedByBox.Text
    $manifest = Get-Content (Join-Path $Layout.Vendor 'vendor-manifest.json') -Raw | ConvertFrom-Json
    $msal = Join-Path $Layout.Vendor "MSAL\$($manifest.Pins.MSAL)\net462"

    $ui.LogBox.Clear(); $ui.StatusText.Foreground = '#111827'
    $ui.StatusText.Text = 'Starting... your browser will open for sign-in.'
    $ui.Progress.IsIndeterminate = $true
    $ui.NextBtn.IsEnabled = $false; $ui.BackBtn.IsEnabled = $false
    $State.Counts = @{ Info = 0; Warn = 0; Err = 0; Prog = 0 }; $State.WarnList.Clear()
    $State.RunStart = Get-Date; $State.Running = $true
    $State.PreExisting = @(Get-ChildItem -LiteralPath $State.OutPath -Directory -Filter 'M365BaselineConformance*' -ErrorAction SilentlyContinue | ForEach-Object FullName)
    Add-Log "Products: $($codes -join ', ')"; Add-Log "Output: $($State.OutPath)"

    $rs = [runspacefactory]::CreateRunspace(); $rs.ApartmentState = 'STA'; $rs.ThreadOptions = 'ReuseThread'; $rs.Open()
    $ps = [powershell]::Create(); $ps.Runspace = $rs
    [void]$ps.AddScript($RunScript).AddArgument($Layout.ModuleDir).AddArgument($Layout.Vendor).AddArgument($codes).AddArgument($State.OutPath).AddArgument($msal).AddArgument($ui.PreparedByBox.Text.Trim())
    $State.Runspace = $rs; $State.PS = $ps
    $State.Async = $ps.BeginInvoke()

    $timer = New-Object System.Windows.Threading.DispatcherTimer
    $timer.Interval = [TimeSpan]::FromMilliseconds(400)
    $timer.Add_Tick({
        $ps = $State.PS
        while ($State.Counts.Info -lt $ps.Streams.Information.Count) { Add-Log ([string]$ps.Streams.Information[$State.Counts.Info].MessageData); $State.Counts.Info++ }
        while ($State.Counts.Warn -lt $ps.Streams.Warning.Count) {
            $w = [string]$ps.Streams.Warning[$State.Counts.Warn].Message; $State.Counts.Warn++
            $State.WarnList.Add($w); Add-Log "WARNING: $w"
        }
        while ($State.Counts.Prog -lt $ps.Streams.Progress.Count) {
            $pr = $ps.Streams.Progress[$State.Counts.Prog]; $State.Counts.Prog++
            $ui.StatusText.Text = Get-FriendlyProgress $pr.Activity $pr.StatusDescription
            if ($pr.PercentComplete -ge 0 -and $pr.PercentComplete -le 100) { $ui.Progress.IsIndeterminate = $false; $ui.Progress.Value = $pr.PercentComplete }
            Add-Log "$($pr.Activity): $($pr.StatusDescription)"
        }
        if ($State.Async.IsCompleted) { Complete-Run }
    })
    $State.Timer = $timer; $timer.Start()
}

function Stop-Run {
    if ($State.Running) {
        $State.Timer.Stop()
        try { $State.PS.Stop() } catch { }
        try { $State.Runspace.Dispose() } catch { }
        $State.Running = $false
    }
}

# ---- navigation ----------------------------------------------------------------------------
$ui.NextBtn.Add_Click({
    switch ($State.Page) {
        1 { Set-Page 2 }
        2 {
            $sel = @($Products | Where-Object { $ProductChecks[$_.Code].IsChecked })
            if ($sel.Count -eq 0) { [void][System.Windows.MessageBox]::Show('Tick at least one area to review.', 'Hole Puncher'); return }
            if ([string]::IsNullOrWhiteSpace($ui.OutPathBox.Text)) { [void][System.Windows.MessageBox]::Show('Choose a folder to save the report in.', 'Hole Puncher'); return }
            $ui.StatusText.Text = 'Ready.'; $ui.StatusText.Foreground = '#111827'; $ui.Progress.Value = 0
            Set-Page 3
        }
        3 { Start-Run }
        4 { $Window.Close() }
    }
})
$ui.BackBtn.Add_Click({ if ($State.Page -gt 1 -and -not $State.Running) { Set-Page ($State.Page - 1) } })
$ui.CancelBtn.Add_Click({ $Window.Close() })
$ui.BrowseBtn.Add_Click({
    $d = New-Object System.Windows.Forms.FolderBrowserDialog
    $d.Description = 'Choose where to save the report'; $d.SelectedPath = $ui.OutPathBox.Text
    if ($d.ShowDialog() -eq 'OK') { $ui.OutPathBox.Text = $d.SelectedPath }
})
$ui.ShowDetails.Add_Click({ $ui.LogBox.Visibility = if ($ui.ShowDetails.IsChecked) { 'Visible' } else { 'Collapsed' } })
$ui.ShowDetails.Add_Checked({ $ui.LogBox.Visibility = 'Visible' }); $ui.ShowDetails.Add_Unchecked({ $ui.LogBox.Visibility = 'Collapsed' })
$ui.OpenReportBtn.Add_Click({ if ($State.ReportPath) { Start-Process $State.ReportPath } })
$ui.PdfBtn.Add_Click({
    if (-not $State.ReportPath) { return }
    $ui.PdfBtn.IsEnabled = $false; $Window.Cursor = [System.Windows.Input.Cursors]::Wait
    try {
        Import-Module (Join-Path $Layout.ModuleDir 'Modules\CreateReport\ExecutiveReport.psm1') -Force -DisableNameChecking
        Save-PreparedBy $ui.PreparedByBox2.Text
        $pdf = New-ExecutiveReport -ReportFolder (Split-Path $State.ReportPath -Parent) -PreparedBy $ui.PreparedByBox2.Text
        Start-Process $pdf
    } catch {
        [void][System.Windows.MessageBox]::Show("The executive PDF could not be created.`r`n`r`n$($_.Exception.Message)", 'Hole Puncher', 'OK', 'Warning')
    } finally { $Window.Cursor = $null; $ui.PdfBtn.IsEnabled = $true }
})
$ui.OpenFolderBtn.Add_Click({ if ($State.ReportPath) { Start-Process explorer.exe "/select,`"$($State.ReportPath)`"" } })
$Window.Add_Closing({
    param($s, $e)
    if ($State.Running) {
        $a = [System.Windows.MessageBox]::Show('A review is still running. Stop it and close?', 'Hole Puncher', 'YesNo', 'Question')
        if ($a -ne 'Yes') { $e.Cancel = $true; return }
        Stop-Run
    }
})

# ---- go ------------------------------------------------------------------------------------
try {
    $first = Invoke-Readiness
    if ($SelfTest) {
        $first | Format-Table Name, Expected, Found, Ok -AutoSize | Out-String | Write-Host
        'GUI built OK; readiness ' + $(if ($State.ChecksOk) { 'PASS' } else { 'FAIL' }) | Write-Host
        exit $(if ($State.ChecksOk) { 0 } else { 1 })
    }
    Set-Page 1
    [void]$Window.ShowDialog()
}
catch {
    Show-Fatal "Hole Puncher could not start.`r`n`r`n$($_.Exception.Message)"
    exit 1
}

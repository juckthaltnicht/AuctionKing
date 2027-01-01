<#
The window of the AuctionKing companion: shows whether the prices arrive, and switches the start with Windows on and off.
The work is done by AuctionKing-Companion.ps1 in the same process. Closing the window leaves it running next to the clock.
It starts with Windows only if you tick that. Then a copy of these files is kept in %LOCALAPPDATA%\AuctionKing\Companion,
and a shortcut in your Startup folder opens it. Unticking removes the shortcut. Nothing is written to the registry.

  -Hidden  start without showing the window
  -Game    folder of the game, e.g. "D:\World of Warcraft\_forever_"   (found automatically if left out)
  -AddOns, -Houses, -Test   handed on to AuctionKing-Companion.ps1, for tests
  -Store, -Startup          other folders for the settings and the shortcut, for tests
  -Shot    saves a picture of the window as soon as there is a result, then ends, for tests
  -Autostart on/off         switches the start with Windows and ends
#>
param([switch]$Hidden, [string]$Game, [string]$AddOns, [string]$Houses, [int]$Test, [string]$Store, [string]$Startup, [string]$Shot, [ValidateSet('', 'on', 'off')][string]$Autostart = '', [switch]$Child)
$ErrorActionPreference = 'Stop'
$Version = '1.6.0'
$Files = 'AuctionKing-Companion.cmd', 'AuctionKing-Window.ps1', 'AuctionKing-Companion.ps1', 'logo.png', 'README.txt', 'LIESMICH.txt'
if (-not $Store) { $Store = Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'AuctionKing' }
if (-not $Startup) { $Startup = [Environment]::GetFolderPath('Startup') }
$Installed = Join-Path $Store 'Companion'
$Link = Join-Path $Startup 'AuctionKing Companion.lnk'
$Config = Join-Path $Store 'companion.json'

# START WITH WINDOWS
function Get-Autostart { return [IO.File]::Exists($Link) }
function Copy-Files {
  if ([IO.Path]::GetFullPath($PSScriptRoot).TrimEnd('\') -eq [IO.Path]::GetFullPath($Installed).TrimEnd('\')) { return }
  [void][IO.Directory]::CreateDirectory($Installed)
  foreach ($f in $Files) { $from = Join-Path $PSScriptRoot $f; if ([IO.File]::Exists($from)) { [IO.File]::Copy($from, (Join-Path $Installed $f), $true) } }
}
function Set-Autostart([bool]$on) {
  if (-not $on) { if (Get-Autostart) { [IO.File]::Delete($Link) }; return }
  Copy-Files
  $shell = New-Object -ComObject WScript.Shell
  $s = $shell.CreateShortcut($Link)
  $s.TargetPath = Join-Path $Installed 'AuctionKing-Companion.cmd'
  $s.Arguments = '-Hidden'
  $s.WorkingDirectory = $Installed
  $s.WindowStyle = 7 # minimized, for the moment until it is hidden
  $s.Description = 'Hourly prices for the WoW add-on AuctionKing'
  $s.Save()
}
if ($Autostart) { Set-Autostart ($Autostart -eq 'on'); exit 0 }

# Once more without a console, so that only the window is left
if (-not $Child) {
  $words = '-NoLogo', '-NoProfile', '-STA', '-ExecutionPolicy', 'Bypass', '-File', $PSCommandPath, '-Child'
  foreach ($p in $PSBoundParameters.GetEnumerator()) {
    if ($p.Value -is [switch]) { if ($p.Value) { $words += "-$($p.Key)" } } elseif ("$($p.Value)") { $words += "-$($p.Key)"; $words += ([string]$p.Value).TrimEnd('\') }
  }
  $i = New-Object Diagnostics.ProcessStartInfo 'powershell.exe'
  $i.Arguments = ($words | ForEach-Object { if ($_ -match '\s') { '"' + $_ + '"' } else { $_ } }) -join ' '
  $i.UseShellExecute = $false; $i.CreateNoWindow = $true; $i.WorkingDirectory = $PSScriptRoot
  [void][Diagnostics.Process]::Start($i)
  exit 0
}

Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Windows.Forms, System.Drawing

# Only one window. A second start brings the first one to the front.
$name = 'Local\AuctionKingCompanionWindow' + $(if ($Test) { $Test })
$call = New-Object Threading.EventWaitHandle($false, [Threading.EventResetMode]::AutoReset, ($name + 'Show'))
$one = New-Object Threading.Mutex($false, $name)
$mine = $false
try { $mine = $one.WaitOne(0) } catch [Threading.AbandonedMutexException] { $mine = $true }
if (-not $mine) { if (-not $Hidden) { [void]$call.Set() }; exit 0 }

$settings = @{ game = '' }
try { if ([IO.File]::Exists($Config)) { $settings.game = [string](ConvertFrom-Json ([IO.File]::ReadAllText($Config))).game } } catch { }
function Save-Settings {
  [void][IO.Directory]::CreateDirectory($Store)
  [IO.File]::WriteAllText($Config, (ConvertTo-Json $settings), (New-Object Text.UTF8Encoding $false))
}
# The folder _forever_ with AuctionKing, from whatever folder of the game was chosen
function Resolve-Game([string]$dir) {
  for ($i = 0; $dir -and $i -lt 5; $i++) {
    foreach ($d in $dir, (Join-Path $dir '_forever_')) { if (Test-Path -LiteralPath (Join-Path $d 'Interface\AddOns\AuctionKing\AuctionKing.toc')) { return $d } }
    $dir = Split-Path $dir
  }
}
if ($Game) { $settings.game = $Game }
if ($settings.game -and -not $AddOns) { $settings.game = [string](Resolve-Game $settings.game) }

[xml]$xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
  Title="AuctionKing Companion" Width="500" SizeToContent="Height" WindowStyle="None" AllowsTransparency="True" Background="Transparent"
  ResizeMode="CanMinimize" WindowStartupLocation="CenterScreen" FontFamily="Segoe UI" FontSize="13" Foreground="#F2F2FA" UseLayoutRounding="True">
  <Window.Resources>
    <Style TargetType="Button">
      <Setter Property="Foreground" Value="#F2F2FA"/><Setter Property="Background" Value="#2A2A40"/><Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Padding" Value="16,8"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="Button">
        <Border x:Name="b" CornerRadius="8" Background="{TemplateBinding Background}" BorderBrush="#414160" BorderThickness="1" Padding="{TemplateBinding Padding}"><ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/></Border>
        <ControlTemplate.Triggers>
          <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="b" Property="BorderBrush" Value="#F5B83D"/></Trigger>
          <Trigger Property="IsKeyboardFocused" Value="True"><Setter TargetName="b" Property="BorderBrush" Value="#F5B83D"/></Trigger>
        </ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter>
    </Style>
    <Style TargetType="CheckBox">
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="CheckBox">
        <Border x:Name="t" Width="44" Height="24" CornerRadius="12" Background="#08080F" BorderBrush="#414160" BorderThickness="1"><Ellipse x:Name="k" Width="16" Height="16" Fill="#9E9FBE" HorizontalAlignment="Left" Margin="3,0"/></Border>
        <ControlTemplate.Triggers>
          <Trigger Property="IsChecked" Value="True"><Setter TargetName="t" Property="Background" Value="#F5B83D"/><Setter TargetName="t" Property="BorderBrush" Value="#F5B83D"/><Setter TargetName="k" Property="Fill" Value="#14120A"/><Setter TargetName="k" Property="HorizontalAlignment" Value="Right"/></Trigger>
          <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="t" Property="BorderBrush" Value="#F5B83D"/></Trigger>
          <Trigger Property="IsKeyboardFocused" Value="True"><Setter TargetName="t" Property="BorderBrush" Value="#F2F2FA"/></Trigger>
        </ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter>
    </Style>
  </Window.Resources>
  <Border Margin="14" CornerRadius="14" Background="#0D0D16" BorderBrush="#414160" BorderThickness="1">
    <Border.Effect><DropShadowEffect BlurRadius="14" ShadowDepth="0" Opacity="0.7"/></Border.Effect>
    <StackPanel Margin="22,18,22,20">
      <DockPanel x:Name="Head" Background="Transparent">
        <Button x:Name="Close" DockPanel.Dock="Right" Padding="9,4" VerticalAlignment="Top" ToolTip="Hide. It keeps running next to the clock." AutomationProperties.Name="Hide">&#x2715;</Button>
        <Image x:Name="Logo" Width="44" Height="44" Margin="0,0,12,0" RenderOptions.BitmapScalingMode="HighQuality"/>
        <StackPanel VerticalAlignment="Center">
          <TextBlock FontSize="18" FontWeight="SemiBold">Auction<Run Foreground="#F5B83D">King</Run> Companion</TextBlock>
          <TextBlock Foreground="#9E9FBE" FontSize="12">Hourly prices for your auction house</TextBlock>
        </StackPanel>
      </DockPanel>
      <Border CornerRadius="10" Background="#191928" BorderBrush="#414160" BorderThickness="1" Padding="18,16" Margin="0,18,0,0">
        <StackPanel>
          <StackPanel Orientation="Horizontal"><Ellipse x:Name="Dot" Width="11" Height="11" Fill="#F5B83D" Margin="0,2,10,0"/><TextBlock x:Name="Title" FontSize="18" FontWeight="SemiBold"/></StackPanel>
          <TextBlock x:Name="Info" TextWrapping="Wrap" Foreground="#C9CAE0" Margin="21,6,0,0" LineHeight="19"/>
          <Border x:Name="Track" Height="6" CornerRadius="3" Background="#08080F" Margin="21,12,0,0"><Border x:Name="Bar" CornerRadius="3" Background="#F5B83D" HorizontalAlignment="Left" Width="0"/></Border>
        </StackPanel>
      </Border>
      <DockPanel Margin="2,18,0,0">
        <Button x:Name="Choose" DockPanel.Dock="Right" VerticalAlignment="Center" Margin="12,0,0,0">Change...</Button>
        <StackPanel><TextBlock>Game folder</TextBlock><TextBlock x:Name="Folder" Foreground="#9E9FBE" FontSize="12" TextTrimming="CharacterEllipsis"/></StackPanel>
      </DockPanel>
      <DockPanel Margin="2,16,0,0">
        <CheckBox x:Name="Auto" DockPanel.Dock="Right" VerticalAlignment="Center" Margin="12,0,0,0" AutomationProperties.Name="Start with Windows"/>
        <StackPanel><TextBlock>Start with Windows</TextBlock><TextBlock Foreground="#9E9FBE" FontSize="12" TextWrapping="Wrap">Runs quietly next to the clock. You can switch it off here at any time.</TextBlock></StackPanel>
      </DockPanel>
      <Grid Margin="0,22,0,0"><Grid.ColumnDefinitions><ColumnDefinition/><ColumnDefinition Width="10"/><ColumnDefinition/></Grid.ColumnDefinitions>
        <Button x:Name="Quit">Quit</Button>
        <Button x:Name="Hide" Grid.Column="2" Background="#F5B83D" Foreground="#14120A">Hide, keep running</Button>
      </Grid>
      <TextBlock x:Name="Foot" Foreground="#9E9FBE" FontSize="11" HorizontalAlignment="Center" Margin="0,14,0,0"/>
    </StackPanel>
  </Border>
</Window>
'@
$w = [Windows.Markup.XamlReader]::Load((New-Object Xml.XmlNodeReader $xaml))
$ui = @{}; foreach ($n in 'Head', 'Close', 'Logo', 'Dot', 'Title', 'Info', 'Track', 'Bar', 'Choose', 'Folder', 'Auto', 'Quit', 'Hide', 'Foot') { $ui[$n] = $w.FindName($n) }
$ui.Foot.Text = "Version $Version  " + [char]0xB7 + '  Prices: Forever AH (forever-ah.com), data: Blizzard Battle.net API'
$brush = New-Object Windows.Media.BrushConverter
$picture = Join-Path $PSScriptRoot 'logo.png'
$icon = [Drawing.SystemIcons]::Application
if ([IO.File]::Exists($picture)) {
  $b = New-Object Windows.Media.Imaging.BitmapImage
  $b.BeginInit(); $b.CacheOption = 'OnLoad'; $b.UriSource = [Uri]$picture; $b.EndInit()
  $ui.Logo.Source = $b; $w.Icon = $b
  $bmp = New-Object Drawing.Bitmap $picture; $small = New-Object Drawing.Bitmap($bmp, 32, 32)
  $icon = [Drawing.Icon]::FromHandle($small.GetHicon()); $bmp.Dispose()
}

# THE WORK, in the background
$status = [hashtable]::Synchronized(@{ state = 'start'; text = '' })
$job = $null
function Stop-Work {
  if (-not $script:job) { return }
  $j = $script:job; $script:job = $null
  # Not waited for long: a download can hang. Files are only ever exchanged whole, so an end in between does no harm.
  try { if ($j.shell.BeginStop($null, $null).AsyncWaitHandle.WaitOne(2000)) { $j.shell.Dispose(); $j.space.Dispose() } } catch { }
}
function Start-Work([bool]$again) { # again: on its own, so the words stay until there are new ones
  Stop-Work
  if (-not $again) { $status.state = 'start'; $status.text = ''; $status.Remove('folder') }
  $space = [RunspaceFactory]::CreateRunspace(); $space.ThreadOptions = 'ReuseThread'; $space.Open()
  $shell = [PowerShell]::Create(); $shell.Runspace = $space
  [void]$shell.AddCommand((Join-Path $PSScriptRoot 'AuctionKing-Companion.ps1')).AddParameter('Status', $status)
  if ($settings.game) { [void]$shell.AddParameter('Game', $settings.game) }
  foreach ($k in 'AddOns', 'Houses', 'Test') { $v = Get-Variable $k -ValueOnly; if ($v) { [void]$shell.AddParameter($k, $v) } }
  $script:job = @{ shell = $shell; space = $space; run = $shell.BeginInvoke(); since = [DateTime]::UtcNow }
}

# The game knows new folders only after a complete restart.
function Test-Restart {
  if (-not $status.folder) { return $false }
  $dir = Join-Path $status.folder 'AuctionKing_Live12'
  if (-not [IO.Directory]::Exists($dir)) { return $false }
  $made = [IO.Directory]::GetCreationTime($dir)
  foreach ($p in @(Get-Process -Name 'Wow*' -ErrorAction SilentlyContinue)) { try { if ($p.StartTime -lt $made) { return $true } } catch { } }
  return $false
}
function Get-Clock([long]$unix) { return ([DateTime]::new(1970, 1, 1, 0, 0, 0, [DateTimeKind]::Utc)).AddSeconds($unix).ToLocalTime().ToString('HH:mm', [Globalization.CultureInfo]::InvariantCulture) }
function Get-Words { # title, text, colour
  $good = '#5FE3A1'; $wait = '#F5B83D'; $bad = '#FF6B6B'
  $next = ''; if ($status.next) { $next = Get-Clock $status.next }
  switch ($status.state) {
    'nogame' { return 'Game not found', 'Install the add-on AuctionKing in WoW Forever first. If it is installed already, choose the folder of the game below.', $bad }
    'nohouse' { return 'One step left', 'Log in to WoW Forever with AuctionKing once and log out again. Then the program knows your auction house.', $wait }
    'load' { return 'Loading prices', 'This takes about a minute.', $wait }
    'late' { return 'Trying again soon', "Forever AH does not have new prices for you at the moment. Next try at $next.", $wait }
    'busy' { return 'Already running', 'The companion is already running in another window. Close that one first.', $wait }
    'ready' {
      if (Test-Restart) { return 'Restart the game once', 'The prices are here. Close WoW completely and start it again, so that it finds them. This is needed only the first time.', $wait }
      $n = ([long]$status.count).ToString('N0', [Globalization.CultureInfo]::InvariantCulture)
      return 'Ready', "Prices from $(Get-Clock $status.at), $n items for sale. Next look at $next.`nAuctionKing loads them in the game on its own.", $good
    }
  }
  return 'Starting', 'Looking for the game.', $wait
}

$tray = New-Object Windows.Forms.NotifyIcon
$script:leaving = $false; $script:told = $false
function Show-Window { $w.Show(); $w.WindowState = 'Normal'; [void]$w.Activate(); $w.Topmost = $true; $w.Topmost = $false }
function Hide-Window {
  $w.Hide()
  if (-not $script:told) { $script:told = $true; $tray.ShowBalloonTip(4000, 'AuctionKing Companion', 'Still running here. Double-click this picture to open the window.', 'Info') }
}
function Update-Window {
  $title, $text, $color = Get-Words
  $ui.Title.Text = $title; $ui.Info.Text = $text; $ui.Dot.Fill = $brush.ConvertFromString($color)
  $ui.Track.Visibility = $(if ($status.state -eq 'load') { 'Visible' } else { 'Collapsed' })
  $part = 0.02; if ($status.total) { $part = [Math]::Max(0.02, [Math]::Min(1, $status.done / $status.total)) }
  $ui.Bar.Width = [Math]::Max(0, $ui.Track.ActualWidth * $part)
  $dir = $status.folder; if ($dir -and -not $AddOns) { $dir = Split-Path (Split-Path $dir) }
  $ui.Folder.Text = $(if ($dir) { $dir } else { 'not found yet' }); $ui.Folder.ToolTip = $dir
  $ui.Choose.Content = $(if ($dir) { 'Change...' } else { 'Choose folder...' })
  $tip = "AuctionKing Companion: $title"; $tray.Text = $tip.Substring(0, [Math]::Min(63, $tip.Length))
}
function Close-All { $script:leaving = $true; $w.Close(); [Windows.Threading.Dispatcher]::ExitAllFrames() }

$ui.Head.Add_MouseLeftButtonDown({ try { $w.DragMove() } catch { } })
$ui.Close.Add_Click({ Hide-Window })
$ui.Hide.Add_Click({ Hide-Window })
$ui.Quit.Add_Click({ Close-All })
$ui.Auto.IsChecked = Get-Autostart
$ui.Auto.Add_Click({
  try { Set-Autostart ([bool]$ui.Auto.IsChecked) } catch { [void][Windows.MessageBox]::Show($w, "This did not work: $($_.Exception.Message)", 'AuctionKing Companion') }
  $ui.Auto.IsChecked = Get-Autostart
})
$ui.Choose.Add_Click({
  $d = New-Object Windows.Forms.FolderBrowserDialog
  $d.Description = 'Choose the folder "World of Warcraft" or "_forever_"'; $d.ShowNewFolderButton = $false
  if ($status.folder) { $d.SelectedPath = Split-Path (Split-Path $status.folder) }
  if ($d.ShowDialog() -eq 'OK') {
    $found = Resolve-Game $d.SelectedPath
    if ($found) { $settings.game = [string]$found; Save-Settings; Start-Work } else { [void][Windows.MessageBox]::Show($w, 'There is no WoW Forever with the add-on AuctionKing in this folder.', 'AuctionKing Companion') }
  }
  $d.Dispose()
})
$w.Add_Closing({ if (-not $script:leaving) { $_.Cancel = $true; Hide-Window } })

$menu = New-Object Windows.Forms.ContextMenuStrip
[void]$menu.Items.Add('Open', $null, { Show-Window })
[void]$menu.Items.Add('Quit', $null, { Close-All })
$tray.Icon = $icon; $tray.ContextMenuStrip = $menu; $tray.Visible = -not $Shot
$tray.Add_DoubleClick({ Show-Window })

function Save-Picture([string]$file) {
  $w.UpdateLayout()
  $r = New-Object Windows.Media.Imaging.RenderTargetBitmap([int]($w.ActualWidth * 2), [int]($w.ActualHeight * 2), 192, 192, [Windows.Media.PixelFormats]::Pbgra32)
  $r.Render($w)
  $e = New-Object Windows.Media.Imaging.PngBitmapEncoder; $e.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($r))
  $s = [IO.File]::Create($file); try { $e.Save($s) } finally { $s.Dispose() }
}
$timer = New-Object Windows.Threading.DispatcherTimer
$timer.Interval = [TimeSpan]::FromMilliseconds(500)
$timer.Add_Tick({
  try {
    if ($call.WaitOne(0)) { Show-Window }
    Update-Window
    # The work has ended: no game yet, or something unexpected. Look again now and then.
    if ($job -and $job.run.IsCompleted -and ([DateTime]::UtcNow - $job.since).TotalSeconds -gt 15 -and -not $Shot) { Start-Work $true }
    if ($Shot -and $status.state -notin 'start', 'load') {
      $timer.Stop(); Save-Picture $Shot
      [IO.File]::WriteAllText("$Shot.txt", "$($ui.Title.Text)`n$($ui.Info.Text)")
      Close-All
    }
  } catch { if ($Shot) { [IO.File]::WriteAllText("$Shot.txt", "error: $($_ | Out-String)"); Close-All } }
})

try {
  # A newer version that was opened by hand replaces the copy that starts with Windows.
  if (Get-Autostart) { try { $old = [regex]::Match([IO.File]::ReadAllText((Join-Path $Installed 'AuctionKing-Window.ps1')), "Version = '([\d.]+)'").Groups[1].Value; if (-not $old -or [Version]$Version -gt [Version]$old) { Copy-Files } } catch { try { Copy-Files } catch { } } }
  Start-Work
  Update-Window
  if ($Shot) { $w.ShowActivated = $false; $w.ShowInTaskbar = $false; $w.Left = -5000; $w.WindowStartupLocation = 'Manual' }
  $timer.Start()
  if (-not $Hidden) { $w.Show() }
  [Windows.Threading.Dispatcher]::Run()
} finally {
  $timer.Stop(); $tray.Visible = $false; $tray.Dispose()
  Stop-Work
  $one.ReleaseMutex(); $one.Dispose(); $call.Dispose()
}
[Environment]::Exit(0)

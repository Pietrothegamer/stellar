# Stellar Launcher - libreria giochi + ottimizzazione automatica
Add-Type -AssemblyName PresentationFramework
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
Add-Type -TypeDefinition @'
using System; using System.Collections.Generic; using System.Text;
namespace Stellar {
  // Lettore dei file .vdf di Steam (testo con "chiave" "valore" e blocchi { })
  public static class Vdf {
    public static Dictionary<string, object> Parse(string s) { int i = 0; return Obj(s, ref i); }
    static Dictionary<string, object> Obj(string s, ref int i) {
      var d = new Dictionary<string, object>(StringComparer.OrdinalIgnoreCase);
      string key = null;
      while (i < s.Length) {
        char c = s[i];
        if (c == '"') { string t = Str(s, ref i); if (key == null) key = t; else { d[key] = t; key = null; } }
        else if (c == '{') { i++; var o = Obj(s, ref i); if (key != null) { d[key] = o; key = null; } }
        else if (c == '}') { i++; return d; }
        else if (c == '/' && i + 1 < s.Length && s[i + 1] == '/') { while (i < s.Length && s[i] != '\n') i++; }
        else i++;
      }
      return d;
    }
    static string Str(string s, ref int i) {
      i++; var sb = new StringBuilder();
      while (i < s.Length && s[i] != '"') { if (s[i] == '\\' && i + 1 < s.Length) i++; sb.Append(s[i]); i++; }
      i++; return sb.ToString();
    }
  }
}
'@
Add-Type -Namespace Win -Name Mem -MemberDefinition '[DllImport("psapi.dll")] public static extern bool EmptyWorkingSet(IntPtr h);'
Add-Type -Namespace Win -Name Spi -MemberDefinition @'
[DllImport("user32.dll", EntryPoint = "SystemParametersInfo")] public static extern bool Arr(uint a, uint u, int[] p, uint f);
[DllImport("user32.dll", EntryPoint = "SystemParametersInfo")] public static extern bool Ptr(uint a, uint u, IntPtr p, uint f);
[DllImport("user32.dll", EntryPoint = "SystemParametersInfo")] public static extern bool GetBool(uint a, uint u, ref bool p, uint f);
'@

# ---- IMPOSTAZIONI DI BASE (quasi tutto si cambia dentro il launcher) ----
$DefaultClose = @("Spotify", "OneDrive", "msedge")   # programmi da chiudere di default
$DefaultLower = @("Discord")                         # restano aperti, priorità bassa
# -------------------------------------------------------------------------
$Protected = @("explorer", "steam", "steamwebhelper", "powershell", "dwm", "csrss", "winlogon", "system",
               "eadesktop", "eabackgroundservice", "epicgameslauncher", "galaxyclient", "xboxpcapp", "gamingservices")

$AppDir       = $PSScriptRoot
$DataDir      = Join-Path $env:APPDATA "StellarLauncher"
$StatsFile    = Join-Path $DataDir "stats.json"
$SettingsFile = Join-Path $DataDir "settings.json"
$LibFile      = Join-Path $DataDir "library.json"
$LogoFile     = Join-Path $AppDir "Stellar_Logo.png"
$AppVersion   = "2.5.9"
$DefaultUpdateUrl = "https://raw.githubusercontent.com/Pietrothegamer/stellar/main/"
$PlanHigh     = "8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c"   # Prestazioni elevate
$PlanUltimate = "e9a42b02-d5df-448d-aa00-03f14749eb61"   # Prestazioni ottimali

$BuiltIn = [pscustomobject]@{ Id = 'steam:2807960'; Name = 'Battlefield 6'; Source = 'Steam'
                              Launch = 'steam://rungameid/2807960'; Process = 'bf6'; Dir = '' }

$xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Stellar Launcher" Width="1204" Height="784" MinWidth="1060" MinHeight="704"
        WindowStartupLocation="CenterScreen" ResizeMode="CanResize"
        WindowStyle="None" AllowsTransparency="True" Background="#01000000"
        FontFamily="Segoe UI Variable Text, Segoe UI">
  <WindowChrome.WindowChrome>
    <WindowChrome CaptionHeight="0" ResizeBorderThickness="14" GlassFrameThickness="0" CornerRadius="0" UseAeroCaptionButtons="False"/>
  </WindowChrome.WindowChrome>
  <Window.Resources>
    <Style x:Key="Btn" TargetType="Button">
      <Setter Property="Foreground" Value="White"/>
      <Setter Property="FontSize" Value="14"/>
      <Setter Property="FontWeight" Value="SemiBold"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="b" CornerRadius="10" Background="{TemplateBinding Background}" Padding="{TemplateBinding Padding}">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="b" Property="Opacity" Value="0.85"/></Trigger>
              <Trigger Property="IsEnabled" Value="False"><Setter TargetName="b" Property="Opacity" Value="0.4"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style x:Key="Ghost" TargetType="Button" BasedOn="{StaticResource Btn}">
      <Setter Property="Background" Value="#24193A"/>
      <Setter Property="Foreground" Value="#E9DDFF"/>
      <Setter Property="FontSize" Value="12"/>
      <Setter Property="Padding" Value="12,7"/>
      <Setter Property="Margin" Value="0,0,8,0"/>
    </Style>
    <Style x:Key="Card" TargetType="Button">
      <Setter Property="Foreground" Value="White"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="b" CornerRadius="12" Background="Transparent" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="2" Padding="2">
              <ContentPresenter/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="b" Property="BorderBrush" Value="#C084FC"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style x:Key="Nav" TargetType="Button">
      <Setter Property="Height" Value="42"/>
      <Setter Property="FontSize" Value="14"/>
      <Setter Property="FontWeight" Value="SemiBold"/>
      <Setter Property="Foreground" Value="#B9AED3"/>
      <Setter Property="Background" Value="Transparent"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="b" CornerRadius="10" Background="{TemplateBinding Background}" Padding="14,0">
              <ContentPresenter HorizontalAlignment="Left" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="b" Property="Opacity" Value="0.85"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <LinearGradientBrush x:Key="GlowEdge" StartPoint="0,0" EndPoint="1,1">
      <GradientStop Color="#8B5CF6" Offset="0"/>
      <GradientStop Color="#2A1B47" Offset="0.45"/>
      <GradientStop Color="#1A1229" Offset="1"/>
    </LinearGradientBrush>
    <LinearGradientBrush x:Key="TileBg" StartPoint="0,0" EndPoint="0,1">
      <GradientStop Color="#120C20" Offset="0"/>
      <GradientStop Color="#0E0918" Offset="1"/>
    </LinearGradientBrush>
    <Style x:Key="Tab" TargetType="Button">
      <Setter Property="Foreground" Value="#9D8FC0"/>
      <Setter Property="FontSize" Value="14"/>
      <Setter Property="FontWeight" Value="SemiBold"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="BorderBrush" Value="Transparent"/>
      <Setter Property="Margin" Value="0,0,22,0"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border Background="Transparent" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="0,0,0,2" Padding="0,6,0,8">
              <ContentPresenter/>
            </Border>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style x:Key="Link" TargetType="Button">
      <Setter Property="Foreground" Value="#B9AED3"/>
      <Setter Property="FontSize" Value="13"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="HorizontalAlignment" Value="Left"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border Background="Transparent"><TextBlock x:Name="t" Text="{Binding Content, RelativeSource={RelativeSource TemplatedParent}}"/></Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="t" Property="Foreground" Value="#E9D5FF"/><Setter TargetName="t" Property="TextDecorations" Value="Underline"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style x:Key="Quick" TargetType="Button">
      <Setter Property="Foreground" Value="#E9DDFF"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Width" Value="96"/>
      <Setter Property="Height" Value="84"/>
      <Setter Property="Margin" Value="0,0,10,10"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="b" CornerRadius="14" Background="{StaticResource TileBg}" BorderBrush="#2A1B47" BorderThickness="1">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="b" Property="BorderBrush" Value="#A855F7"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style x:Key="Tile" TargetType="Border">
      <Setter Property="Background" Value="{StaticResource TileBg}"/>
      <Setter Property="BorderBrush" Value="#1F1633"/>
      <Setter Property="BorderThickness" Value="1"/>
      <Setter Property="CornerRadius" Value="14"/>
      <Setter Property="Padding" Value="16"/>
      <Setter Property="Margin" Value="0,0,0,12"/>
    </Style>
    <Style x:Key="Head" TargetType="TextBlock">
      <Setter Property="Foreground" Value="#CFC6E6"/>
      <Setter Property="FontFamily" Value="Bahnschrift"/>
      <Setter Property="FontSize" Value="15"/>
      <Setter Property="FontWeight" Value="SemiBold"/>
    </Style>
    <Style x:Key="Display" TargetType="TextBlock">
      <Setter Property="FontFamily" Value="Bahnschrift"/>
      <Setter Property="FontStretch" Value="SemiCondensed"/>
      <Setter Property="FontWeight" Value="Bold"/>
      <Setter Property="Foreground" Value="#F5F3FF"/>
    </Style>
    <Style x:Key="Switch" TargetType="CheckBox">
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="CheckBox">
            <Border x:Name="track" Width="44" Height="24" CornerRadius="12" Background="#2A2140" BorderBrush="#3B2A66" BorderThickness="1">
              <Ellipse x:Name="knob" Width="16" Height="16" Fill="#9D8FC0" HorizontalAlignment="Left" Margin="4,0,4,0"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsChecked" Value="True">
                <Setter TargetName="track" Property="Background" Value="#A855F7"/>
                <Setter TargetName="track" Property="BorderBrush" Value="#C084FC"/>
                <Setter TargetName="knob" Property="Fill" Value="White"/>
                <Setter TargetName="knob" Property="HorizontalAlignment" Value="Right"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style x:Key="Row" TargetType="Border">
      <Setter Property="Background" Value="#130E1F"/>
      <Setter Property="BorderBrush" Value="#231939"/>
      <Setter Property="BorderThickness" Value="1"/>
      <Setter Property="CornerRadius" Value="12"/>
      <Setter Property="Padding" Value="16,12"/>
      <Setter Property="Margin" Value="0,0,0,8"/>
    </Style>
    <Style x:Key="RowTitle" TargetType="TextBlock">
      <Setter Property="Foreground" Value="White"/>
      <Setter Property="FontSize" Value="14"/>
      <Setter Property="FontWeight" Value="SemiBold"/>
    </Style>
    <Style x:Key="RowDesc" TargetType="TextBlock">
      <Setter Property="Foreground" Value="#9D8FC0"/>
      <Setter Property="FontSize" Value="12"/>
      <Setter Property="TextWrapping" Value="Wrap"/>
      <Setter Property="Margin" Value="0,3,16,0"/>
    </Style>
    <Style TargetType="CheckBox">
      <Setter Property="Foreground" Value="#E2DAF5"/>
      <Setter Property="FontSize" Value="13"/>
      <Setter Property="Margin" Value="0,5"/>
    </Style>
    <Style TargetType="ProgressBar">
      <Setter Property="Foreground" Value="#A855F7"/>
      <Setter Property="Background" Value="#261C3D"/>
      <Setter Property="BorderThickness" Value="0"/>
      <Setter Property="Height" Value="6"/>
      <Setter Property="Maximum" Value="100"/>
    </Style>
    <Style TargetType="ScrollBar">
      <Setter Property="Width" Value="8"/>
      <Setter Property="MinWidth" Value="8"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="ScrollBar">
            <Track x:Name="PART_Track" IsDirectionReversed="True" Orientation="{TemplateBinding Orientation}">
              <Track.Thumb>
                <Thumb>
                  <Thumb.Template>
                    <ControlTemplate TargetType="Thumb"><Border CornerRadius="4" Background="#3B2A66"/></ControlTemplate>
                  </Thumb.Template>
                </Thumb>
              </Track.Thumb>
            </Track>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
  </Window.Resources>

  <Grid x:Name="rootGrid" Margin="12">
  <Border x:Name="glow" CornerRadius="20" Background="#07050D">
    <Border.Effect><DropShadowEffect Color="#A855F7" BlurRadius="30" ShadowDepth="0" Opacity="0.6"/></Border.Effect>
  </Border>
  <Border x:Name="ledBorder" CornerRadius="20" Background="#07050D" BorderBrush="#7C3AED" BorderThickness="2">
    <Grid>
      <Grid.ColumnDefinitions>
        <ColumnDefinition Width="220"/>
        <ColumnDefinition Width="*"/>
      </Grid.ColumnDefinitions>

      <!-- Barra laterale -->
      <Border Grid.Column="0" CornerRadius="18,0,0,18" BorderBrush="#1C142C" BorderThickness="0,0,1,0">
        <Border.Background>
          <LinearGradientBrush StartPoint="0,0" EndPoint="0,1">
            <GradientStop Color="#140B24" Offset="0"/>
            <GradientStop Color="#07050C" Offset="1"/>
          </LinearGradientBrush>
        </Border.Background>
        <Grid Margin="14,18,14,16">
          <Grid.RowDefinitions>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="*"/>
            <RowDefinition Height="Auto"/>
          </Grid.RowDefinitions>
          <StackPanel Grid.Row="0" Orientation="Horizontal" Margin="4,0,0,22">
            <Image x:Name="imgLogo" Width="40" Height="40" Margin="0,0,10,0"/>
            <StackPanel VerticalAlignment="Center">
              <TextBlock Text="Stellar" Style="{StaticResource Display}" FontSize="24"/>
              <TextBlock Text="launcher di Pietro" Foreground="#A78BFA" FontSize="11" Margin="1,-3,0,0"/>
            </StackPanel>
          </StackPanel>
          <StackPanel Grid.Row="1">
            <Grid Margin="0,0,0,4"><Border x:Name="pillHome" Width="4" Height="22" CornerRadius="2" Background="#C084FC" HorizontalAlignment="Left" Margin="-10,0,0,0" Visibility="Collapsed"/>
              <Button x:Name="navHome" Style="{StaticResource Nav}"><StackPanel Orientation="Horizontal"><TextBlock Text="⌂" FontFamily="Segoe UI Symbol" Width="26"/><TextBlock Text="Home"/></StackPanel></Button></Grid>
            <Grid Margin="0,0,0,4"><Border x:Name="pillLib" Width="4" Height="22" CornerRadius="2" Background="#C084FC" HorizontalAlignment="Left" Margin="-10,0,0,0" Visibility="Collapsed"/>
              <Button x:Name="navLib" Style="{StaticResource Nav}"><StackPanel Orientation="Horizontal"><TextBlock Text="▦" FontFamily="Segoe UI Symbol" Width="26"/><TextBlock Text="Libreria"/></StackPanel></Button></Grid>
            <Grid Margin="0,0,0,4"><Border x:Name="pillOpt" Width="4" Height="22" CornerRadius="2" Background="#C084FC" HorizontalAlignment="Left" Margin="-10,0,0,0" Visibility="Collapsed"/>
              <Button x:Name="navOpt" Style="{StaticResource Nav}"><StackPanel Orientation="Horizontal"><TextBlock Text="⚡" FontFamily="Segoe UI Symbol" Width="26"/><TextBlock Text="Ottimizzazioni"/></StackPanel></Button></Grid>
            <Grid Margin="0,0,0,4"><Border x:Name="pillTools" Width="4" Height="22" CornerRadius="2" Background="#C084FC" HorizontalAlignment="Left" Margin="-10,0,0,0" Visibility="Collapsed"/>
              <Button x:Name="navTools" Style="{StaticResource Nav}"><StackPanel Orientation="Horizontal"><TextBlock Text="⚙" FontFamily="Segoe UI Symbol" Width="26"/><TextBlock Text="Strumenti"/></StackPanel></Button></Grid>
            <Grid Margin="0,0,0,4"><Border x:Name="pillCloud" Width="4" Height="22" CornerRadius="2" Background="#C084FC" HorizontalAlignment="Left" Margin="-10,0,0,0" Visibility="Collapsed"/>
              <Button x:Name="navCloud" Style="{StaticResource Nav}"><StackPanel Orientation="Horizontal"><TextBlock Text="☁" FontFamily="Segoe UI Symbol" Width="26"/><TextBlock Text="Collegamenti"/></StackPanel></Button></Grid>
            <Grid Margin="0,0,0,4"><Border x:Name="pillSys" Width="4" Height="22" CornerRadius="2" Background="#C084FC" HorizontalAlignment="Left" Margin="-10,0,0,0" Visibility="Collapsed"/>
              <Button x:Name="navSys" Style="{StaticResource Nav}"><StackPanel Orientation="Horizontal"><TextBlock Text="▣" FontFamily="Segoe UI Symbol" Width="26"/><TextBlock Text="Il tuo PC"/></StackPanel></Button></Grid>

            <TextBlock Text="Steam" Style="{StaticResource Head}" Margin="6,20,0,6"/>
            <WrapPanel>
              <Button x:Name="scSteamStore" Style="{StaticResource Ghost}" Content="Negozio" Margin="0,0,6,6"/>
              <Button x:Name="scSteamFriends" Style="{StaticResource Ghost}" Content="Amici" Margin="0,0,6,6"/>
              <Button x:Name="scSteamDl" Style="{StaticResource Ghost}" Content="Download" Margin="0,0,6,6"/>
            </WrapPanel>
            <TextBlock Text="Epic Games" Style="{StaticResource Head}" Margin="6,10,0,6"/>
            <WrapPanel>
              <Button x:Name="scEpicStore" Style="{StaticResource Ghost}" Content="Negozio" Margin="0,0,6,6"/>
              <Button x:Name="scEpicLib" Style="{StaticResource Ghost}" Content="Libreria" Margin="0,0,6,6"/>
            </WrapPanel>
          </StackPanel>
          <StackPanel Grid.Row="2">
            <Button x:Name="btnSteamLink" Style="{StaticResource Btn}" Content="Collega Steam" Background="#2A1B47" FontSize="12" Height="38" Margin="0,0,0,8"/>
            <TextBlock x:Name="lblVerSide" Text="" Foreground="#6E6290" FontSize="11" HorizontalAlignment="Center"/>
          </StackPanel>
        </Grid>
      </Border>

      <!-- Contenuto -->
      <Grid Grid.Column="1" Margin="24,14,22,10">
        <Grid.RowDefinitions>
          <RowDefinition Height="Auto"/>
          <RowDefinition Height="*"/>
          <RowDefinition Height="Auto"/>
        </Grid.RowDefinitions>

        <Grid Grid.Row="0" Margin="0,0,0,12">
          <StackPanel Orientation="Horizontal" VerticalAlignment="Center">
            <TextBlock x:Name="lblTitle" Text="Home" Style="{StaticResource Display}" FontSize="22" VerticalAlignment="Center"/>
            <Border x:Name="badge" CornerRadius="6" Padding="8,2" Margin="14,2,0,0" Background="#2A2140" VerticalAlignment="Center">
              <TextBlock x:Name="lblBadge" Text="Pronto" Foreground="White" FontSize="12" FontWeight="SemiBold"/>
            </Border>
          </StackPanel>
          <StackPanel Orientation="Horizontal" HorizontalAlignment="Right" VerticalAlignment="Center">
            <TextBlock x:Name="lblToast" Text="" Foreground="#C4A6FF" FontSize="12" Margin="0,0,14,0" MaxWidth="420"
                       TextTrimming="CharacterEllipsis" VerticalAlignment="Center"/>
            <Button x:Name="btnMin" Style="{StaticResource Btn}" Content="—" Width="34" Height="30" Background="#1A1328" Foreground="#B9AED3" Margin="0,0,6,0"/>
            <Button x:Name="btnMax" Style="{StaticResource Btn}" Content="☐" FontFamily="Segoe UI Symbol" ToolTip="Ingrandisci" Width="34" Height="30" Background="#1A1328" Foreground="#B9AED3" Margin="0,0,6,0"/>
            <Button x:Name="btnClose" Style="{StaticResource Btn}" Content="✕" Width="34" Height="30" Background="#1A1328" Foreground="#B9AED3"/>
          </StackPanel>
        </Grid>

        <Grid Grid.Row="1">

          <!-- HOME -->
          <ScrollViewer x:Name="pnlHome" VerticalScrollBarVisibility="Auto">
          <StackPanel Margin="0,0,8,0">
            <StackPanel Margin="2,0,0,14">
              <TextBlock x:Name="lblWelcome" Text="Bentornato" Style="{StaticResource Display}" FontSize="34"/>
              <TextBlock x:Name="lblWelcomeSub" Text="" Foreground="#9D8FC0" FontSize="13" Margin="0,2,0,0"/>
            </StackPanel>

            <!-- In evidenza: carosello -->
            <Grid Height="320" Margin="0,0,0,8">
              <Border x:Name="heroBg" CornerRadius="22" Background="#2A1650"/>
              <Border CornerRadius="22" BorderBrush="{StaticResource GlowEdge}" BorderThickness="1">
                <Border.Background>
                  <LinearGradientBrush StartPoint="0,0" EndPoint="1,0">
                    <GradientStop Color="#F707050D" Offset="0"/>
                    <GradientStop Color="#B307050D" Offset="0.45"/>
                    <GradientStop Color="#0007050D" Offset="1"/>
                  </LinearGradientBrush>
                </Border.Background>
              </Border>
              <Canvas x:Name="heroStars" IsHitTestVisible="False" ClipToBounds="True"/>
              <Button x:Name="heroPrev" Style="{StaticResource Btn}" Content="‹" FontSize="26" Width="36" Height="60" Background="#99140A26" HorizontalAlignment="Left" Margin="-6,0,0,0"/>
              <Button x:Name="heroNext" Style="{StaticResource Btn}" Content="›" FontSize="26" Width="36" Height="60" Background="#99140A26" HorizontalAlignment="Right" Margin="0,0,-6,0"/>
              <StackPanel VerticalAlignment="Bottom" Margin="40,0,40,22">
                <Border Background="#A855F7" CornerRadius="5" Padding="8,2" HorizontalAlignment="Left" Margin="0,0,0,8">
                  <TextBlock x:Name="lblGameSrc" Text="Steam" Foreground="White" FontSize="12" FontWeight="SemiBold"/>
                </Border>
                <TextBlock x:Name="lblGameName" Text="Battlefield 6" Style="{StaticResource Display}" FontSize="48" TextTrimming="CharacterEllipsis" Margin="0,0,0,-2"/>
                <TextBlock x:Name="lblTotal" Text="" Foreground="#D8C8FA" FontSize="12" Margin="0,2,0,2"/>
                <TextBlock x:Name="lblStatus" Text="Pronto." Foreground="#E9D5FF" FontSize="13" Margin="0,0,0,12"/>
                <StackPanel Orientation="Horizontal">
                  <Button x:Name="btnStart" Style="{StaticResource Btn}" Content="▶  Avvia ottimizzato"
                          Background="#A855F7" Foreground="White" FontSize="16" FontWeight="Bold" Width="260" Height="48" Margin="0,0,10,0"/>
                  <Button x:Name="btnPlain" Style="{StaticResource Btn}" Content="Avvia normale"
                          Background="#B32A1B47" Foreground="#E9D5FF" FontSize="13" Width="140" Height="48" Margin="0,0,10,0"/>
                  <Button x:Name="btnFav" Style="{StaticResource Btn}" Content="☆" FontFamily="Segoe UI Symbol" ToolTip="Preferito"
                          Background="#B32A1B47" Foreground="#FDE68A" FontSize="20" Width="48" Height="48"/>
                </StackPanel>
                <WrapPanel Margin="0,10,0,0">
                  <Button x:Name="btnGFolder" Style="{StaticResource Ghost}" Content="Apri cartella"/>
                  <Button x:Name="btnGVerify" Style="{StaticResource Ghost}" Content="Verifica file"/>
                  <Button x:Name="btnGStore" Style="{StaticResource Ghost}" Content="Pagina del negozio"/>
                  <Button x:Name="btnGUninstall" Style="{StaticResource Ghost}" Content="Disinstalla"/>
                </WrapPanel>
              </StackPanel>
            </Grid>
            <StackPanel x:Name="heroDots" Orientation="Horizontal" HorizontalAlignment="Center" Margin="0,0,0,16"/>

            <!-- Numeri: una striscia, senza riquadri -->
            <Grid Margin="4,0,4,22">
              <Grid.ColumnDefinitions><ColumnDefinition/><ColumnDefinition Width="1"/><ColumnDefinition/><ColumnDefinition Width="1"/><ColumnDefinition/></Grid.ColumnDefinitions>
              <StackPanel Orientation="Horizontal">
                <Grid Width="58" Height="58" Margin="0,0,14,0" VerticalAlignment="Center">
                  <Ellipse Stroke="#261C3D" StrokeThickness="5"/>
                  <Path x:Name="arcScore" Stroke="#A855F7" StrokeThickness="5" StrokeStartLineCap="Round" StrokeEndLineCap="Round"/>
                  <TextBlock x:Name="lblScore" Text="0%" Style="{StaticResource Display}" FontSize="13" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                </Grid>
                <StackPanel VerticalAlignment="Center">
                  <TextBlock x:Name="lblStatOpt" Text="-" Style="{StaticResource Display}" FontSize="34"/>
                  <Button x:Name="btnGoOpt" Style="{StaticResource Link}" Content="ottimizzazioni accese"/>
                </StackPanel>
              </StackPanel>
              <Rectangle Grid.Column="1" Fill="#241A3A" Margin="0,8"/>
              <StackPanel Grid.Column="2" Margin="28,0,0,0" VerticalAlignment="Center">
                <TextBlock x:Name="lblStatGames" Text="-" Style="{StaticResource Display}" FontSize="34"/>
                <Button x:Name="btnStatLib" Style="{StaticResource Link}" Content="giochi pronti da avviare"/>
              </StackPanel>
              <Rectangle Grid.Column="3" Fill="#241A3A" Margin="0,8"/>
              <StackPanel Grid.Column="4" Margin="28,0,0,0" VerticalAlignment="Center">
                <TextBlock x:Name="lblStatHours" Text="-" Style="{StaticResource Display}" FontSize="34"/>
                <Button x:Name="btnStatHours" Style="{StaticResource Link}" Content="ore di gioco in tutto"/>
              </StackPanel>
            </Grid>

            <!-- Ottimizzazioni rapide + prestazioni -->
            <Grid Margin="0,0,0,14">
              <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="12"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
              <Border Style="{StaticResource Tile}" Margin="0">
                <StackPanel>
                  <Grid Margin="0,0,0,10">
                    <TextBlock Text="Le tue ottimizzazioni" Style="{StaticResource Head}" VerticalAlignment="Center"/>
                    <Button x:Name="btnOptAll" Style="{StaticResource Ghost}" Content="Tutte ›" HorizontalAlignment="Right" Margin="0"/>
                  </Grid>
                  <StackPanel x:Name="spQuickOpt"/>
                </StackPanel>
              </Border>
              <Border Grid.Column="2" Style="{StaticResource Tile}" Margin="0">
                <StackPanel>
                  <Grid>
                    <TextBlock Text="Il PC in questo momento" Style="{StaticResource Head}"/>
                    <StackPanel Orientation="Horizontal" HorizontalAlignment="Right">
                      <TextBlock Text="Sessione  " Style="{StaticResource Head}" VerticalAlignment="Center"/>
                      <TextBlock x:Name="lblSession" Text="00:00:00" Foreground="White" FontSize="12" FontWeight="Bold"/>
                    </StackPanel>
                  </Grid>
                  <Canvas x:Name="cvCpu" Height="80" Margin="0,10,0,12" ClipToBounds="True">
                    <Polygon x:Name="polyCpuFill">
                      <Polygon.Fill>
                        <LinearGradientBrush StartPoint="0,0" EndPoint="0,1">
                          <GradientStop Color="#77A855F7" Offset="0"/>
                          <GradientStop Color="#00A855F7" Offset="1"/>
                        </LinearGradientBrush>
                      </Polygon.Fill>
                    </Polygon>
                    <Polyline x:Name="polyCpu" Stroke="#C084FC" StrokeThickness="2" StrokeLineJoin="Round"/>
                  </Canvas>
                  <UniformGrid Columns="3">
                    <StackPanel HorizontalAlignment="Center">
                      <Grid Width="80" Height="80">
                        <Ellipse Stroke="#261C3D" StrokeThickness="8"/>
                        <Path x:Name="arcCpu" Stroke="#A855F7" StrokeThickness="8" StrokeStartLineCap="Round" StrokeEndLineCap="Round"/>
                        <TextBlock x:Name="lblCpu" Text="0%" Style="{StaticResource Display}" FontSize="17" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                      </Grid>
                      <TextBlock Text="CPU" Style="{StaticResource Head}" FontSize="13" HorizontalAlignment="Center" Margin="0,6,0,0"/>
                      <TextBlock x:Name="lblCpuSub" Text="" Foreground="#9D8FC0" FontSize="10" HorizontalAlignment="Center"/>
                    </StackPanel>
                    <StackPanel HorizontalAlignment="Center">
                      <Grid Width="80" Height="80">
                        <Ellipse Stroke="#261C3D" StrokeThickness="8"/>
                        <Path x:Name="arcRam" Stroke="#C084FC" StrokeThickness="8" StrokeStartLineCap="Round" StrokeEndLineCap="Round"/>
                        <TextBlock x:Name="lblRam" Text="0%" Style="{StaticResource Display}" FontSize="17" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                      </Grid>
                      <TextBlock Text="RAM" Style="{StaticResource Head}" FontSize="13" HorizontalAlignment="Center" Margin="0,6,0,0"/>
                      <TextBlock x:Name="lblRamSub" Text="" Foreground="#9D8FC0" FontSize="10" HorizontalAlignment="Center"/>
                    </StackPanel>
                    <StackPanel HorizontalAlignment="Center">
                      <Grid Width="80" Height="80">
                        <Ellipse Stroke="#261C3D" StrokeThickness="8"/>
                        <Path x:Name="arcGpu" Stroke="#E879F9" StrokeThickness="8" StrokeStartLineCap="Round" StrokeEndLineCap="Round"/>
                        <TextBlock x:Name="lblGpu" Text="0%" Style="{StaticResource Display}" FontSize="17" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                      </Grid>
                      <TextBlock Text="GPU" Style="{StaticResource Head}" FontSize="13" HorizontalAlignment="Center" Margin="0,6,0,0"/>
                      <TextBlock x:Name="lblGpuSub" Text="" Foreground="#9D8FC0" FontSize="10" HorizontalAlignment="Center"/>
                    </StackPanel>
                  </UniformGrid>
                </StackPanel>
              </Border>
            </Grid>

            <!-- Scorciatoie -->
            <TextBlock Text="Scorciatoie" Style="{StaticResource Head}" Margin="2,0,0,8"/>
            <WrapPanel Margin="0,0,0,8">
              <Button x:Name="qsRam" Style="{StaticResource Quick}"><StackPanel><TextBlock Text="▤" FontFamily="Segoe UI Symbol" FontSize="22" Foreground="#C084FC" HorizontalAlignment="Center"/><TextBlock Text="Libera RAM" FontSize="11" Foreground="#E9DDFF" HorizontalAlignment="Center" Margin="0,6,0,0"/></StackPanel></Button>
              <Button x:Name="qsTemp" Style="{StaticResource Quick}"><StackPanel><TextBlock Text="✂" FontFamily="Segoe UI Symbol" FontSize="22" Foreground="#C084FC" HorizontalAlignment="Center"/><TextBlock Text="Pulisci file" FontSize="11" Foreground="#E9DDFF" HorizontalAlignment="Center" Margin="0,6,0,0"/></StackPanel></Button>
              <Button x:Name="qsShader" Style="{StaticResource Quick}"><StackPanel><TextBlock Text="◈" FontFamily="Segoe UI Symbol" FontSize="22" Foreground="#C084FC" HorizontalAlignment="Center"/><TextBlock Text="Cache shader" FontSize="11" Foreground="#E9DDFF" HorizontalAlignment="Center" Margin="0,6,0,0"/></StackPanel></Button>
              <Button x:Name="qsPing" Style="{StaticResource Quick}"><StackPanel><TextBlock Text="⇅" FontFamily="Segoe UI Symbol" FontSize="22" Foreground="#C084FC" HorizontalAlignment="Center"/><TextBlock Text="Test ping" FontSize="11" Foreground="#E9DDFF" HorizontalAlignment="Center" Margin="0,6,0,0"/></StackPanel></Button>
              <Button x:Name="qsDns" Style="{StaticResource Quick}"><StackPanel><TextBlock Text="⟲" FontFamily="Segoe UI Symbol" FontSize="22" Foreground="#C084FC" HorizontalAlignment="Center"/><TextBlock Text="Cache DNS" FontSize="11" Foreground="#E9DDFF" HorizontalAlignment="Center" Margin="0,6,0,0"/></StackPanel></Button>
              <Button x:Name="qsTask" Style="{StaticResource Quick}"><StackPanel><TextBlock Text="☰" FontFamily="Segoe UI Symbol" FontSize="22" Foreground="#C084FC" HorizontalAlignment="Center"/><TextBlock Text="Attività" FontSize="11" Foreground="#E9DDFF" HorizontalAlignment="Center" Margin="0,6,0,0"/></StackPanel></Button>
              <Button x:Name="qsSteam" Style="{StaticResource Quick}"><StackPanel><TextBlock Text="◉" FontFamily="Segoe UI Symbol" FontSize="22" Foreground="#C084FC" HorizontalAlignment="Center"/><TextBlock Text="Steam" FontSize="11" Foreground="#E9DDFF" HorizontalAlignment="Center" Margin="0,6,0,0"/></StackPanel></Button>
              <Button x:Name="qsEpic" Style="{StaticResource Quick}"><StackPanel><TextBlock Text="◆" FontFamily="Segoe UI Symbol" FontSize="22" Foreground="#C084FC" HorizontalAlignment="Center"/><TextBlock Text="Epic Games" FontSize="11" Foreground="#E9DDFF" HorizontalAlignment="Center" Margin="0,6,0,0"/></StackPanel></Button>
              <Button x:Name="qsDiscord" Style="{StaticResource Quick}"><StackPanel><TextBlock Text="✉" FontFamily="Segoe UI Symbol" FontSize="22" Foreground="#C084FC" HorizontalAlignment="Center"/><TextBlock Text="Discord" FontSize="11" Foreground="#E9DDFF" HorizontalAlignment="Center" Margin="0,6,0,0"/></StackPanel></Button>
            </WrapPanel>

            <Grid Margin="0,0,0,8">
              <TextBlock Text="Giocati di recente" Style="{StaticResource Head}" VerticalAlignment="Center"/>
              <Button x:Name="btnAllGames" Style="{StaticResource Ghost}" Content="Tutta la libreria ›" HorizontalAlignment="Right" Margin="0"/>
            </Grid>
            <Grid Height="186" Margin="0,0,0,10">
              <WrapPanel x:Name="wpRecent" ClipToBounds="True"/>
              <TextBlock x:Name="lblNoRecent" Text="Qui compariranno gli ultimi giochi aperti." Foreground="#6E6290" FontSize="12" Visibility="Collapsed"/>
            </Grid>
            <TextBlock Text="Cosa ha fatto Stellar" Style="{StaticResource Head}" Margin="2,0,0,8"/>
            <TextBox x:Name="txtLog" Height="90" IsReadOnly="True" Background="#0D0916" Foreground="#C4A6FF"
                     BorderThickness="0" FontFamily="Consolas" FontSize="12" Padding="10"
                     VerticalScrollBarVisibility="Auto" TextWrapping="Wrap"/>
          </StackPanel>
          </ScrollViewer>

          <!-- LIBRERIA -->
          <Grid x:Name="pnlLib" Visibility="Collapsed">
            <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="16"/><ColumnDefinition Width="250"/></Grid.ColumnDefinitions>
            <Grid>
              <Grid.RowDefinitions>
                <RowDefinition Height="Auto"/>
                <RowDefinition Height="Auto"/>
                <RowDefinition Height="*"/>
              </Grid.RowDefinitions>
              <Grid Grid.Row="0" Margin="0,0,0,10">
                <WrapPanel VerticalAlignment="Bottom">
                  <Button x:Name="fAll"    Tag="Tutti"      Style="{StaticResource Tab}" Content="Giochi"/>
                  <Button x:Name="fFav"    Tag="Preferiti"  Style="{StaticResource Tab}" Content="Preferiti"/>
                  <Button x:Name="fInst"   Tag="Installati" Style="{StaticResource Tab}" Content="Installati"/>
                  <Button x:Name="fSteam"  Tag="Steam"      Style="{StaticResource Tab}" Content="Steam"/>
                  <Button x:Name="fEpic"   Tag="Epic"       Style="{StaticResource Tab}" Content="Epic"/>
                  <Button x:Name="fXbox"   Tag="Xbox"       Style="{StaticResource Tab}" Content="Xbox"/>
                  <Button x:Name="fGog"    Tag="GOG"        Style="{StaticResource Tab}" Content="GOG"/>
                  <Button x:Name="fManual" Tag="Manuale"    Style="{StaticResource Tab}" Content="Aggiunti"/>
                </WrapPanel>
              </Grid>
              <Grid Grid.Row="1" Margin="0,0,0,12">
                <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
                <Border Background="#130E1F" CornerRadius="18" BorderBrush="#2A1B47" BorderThickness="1" Margin="0,0,12,0" VerticalAlignment="Top">
                  <StackPanel Orientation="Horizontal">
                    <TextBlock Text="⌕" FontFamily="Segoe UI Symbol" Foreground="#9D8FC0" FontSize="15" VerticalAlignment="Center" Margin="12,0,4,0"/>
                    <TextBox x:Name="txtSearch" Width="200" Background="Transparent" Foreground="White" CaretBrush="White" BorderThickness="0" Padding="4,8" FontSize="13"/>
                  </StackPanel>
                </Border>
                <WrapPanel Grid.Column="1">
                  <TextBlock Text="Ordina per" Style="{StaticResource Head}" VerticalAlignment="Center" Margin="0,0,8,6"/>
                  <Button x:Name="sName"   Tag="Nome"    Style="{StaticResource Ghost}" Content="Nome" Margin="0,0,4,6"/>
                  <Button x:Name="sRecent" Tag="Recenti" Style="{StaticResource Ghost}" Content="Recenti" Margin="0,0,4,6"/>
                  <Button x:Name="sHours"  Tag="Ore"     Style="{StaticResource Ghost}" Content="Ore giocate" Margin="0,0,14,6"/>
                  <Button x:Name="vGrid" Tag="grid" Style="{StaticResource Ghost}" Content="▦" FontFamily="Segoe UI Symbol" ToolTip="Copertine" Margin="0,0,4,6"/>
                  <Button x:Name="vList" Tag="list" Style="{StaticResource Ghost}" Content="☰" FontFamily="Segoe UI Symbol" ToolTip="Elenco" Margin="0,0,14,6"/>
                  <Button x:Name="btnScan" Style="{StaticResource Ghost}" Content="⟲ Aggiorna" FontFamily="Segoe UI Symbol" Margin="0,0,4,6"/>
                  <Button x:Name="btnOwned" Style="{StaticResource Ghost}" Content="Non installati" Margin="0,0,4,6"/>
                  <Button x:Name="btnRemoveGame" Style="{StaticResource Ghost}" Content="Rimuovi" Margin="0,0,4,6"/>
                </WrapPanel>
              </Grid>
              <ScrollViewer Grid.Row="2" VerticalScrollBarVisibility="Auto">
                <StackPanel>
                  <WrapPanel x:Name="wpGames" Margin="0,0,4,0"/>
                  <TextBlock x:Name="lblLibInfo" Text="" Foreground="#6E6290" FontSize="12" Margin="2,6,0,10"/>
                </StackPanel>
              </ScrollViewer>
            </Grid>

            <!-- Pannello a destra: account e attività -->
            <Border Grid.Column="2" Style="{StaticResource Tile}" Margin="0" Padding="16">
              <Grid>
                <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
                <StackPanel>
                  <TextBlock Text="Il tuo account" Style="{StaticResource Head}" Margin="0,0,0,12"/>
                  <StackPanel Orientation="Horizontal" Margin="0,0,0,10">
                    <Grid Width="42" Height="42">
                      <Ellipse>
                        <Ellipse.Fill>
                          <LinearGradientBrush StartPoint="0,0" EndPoint="1,1"><GradientStop Color="#A855F7" Offset="0"/><GradientStop Color="#6D28D9" Offset="1"/></LinearGradientBrush>
                        </Ellipse.Fill>
                      </Ellipse>
                      <TextBlock x:Name="lblAvatar" Text="?" Foreground="White" FontSize="18" FontWeight="Bold" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                      <Ellipse x:Name="dotOnline" Width="12" Height="12" Fill="#22C55E" Stroke="#130E1F" StrokeThickness="2" HorizontalAlignment="Right" VerticalAlignment="Bottom"/>
                    </Grid>
                    <StackPanel Margin="10,0,0,0" VerticalAlignment="Center">
                      <TextBlock x:Name="lblAccName" Text="Giocatore" Foreground="White" FontSize="14" FontWeight="SemiBold"/>
                      <TextBlock x:Name="lblAccState" Text="Steam non collegato" Foreground="#9D8FC0" FontSize="11"/>
                    </StackPanel>
                  </StackPanel>
                  <WrapPanel>
                    <Button x:Name="btnAccFriends" Style="{StaticResource Ghost}" Content="Amici" Margin="0,0,6,6"/>
                    <Button x:Name="btnAccChat" Style="{StaticResource Ghost}" Content="Discord" Margin="0,0,6,6"/>
                    <Button x:Name="btnAddGame" Style="{StaticResource Ghost}" Content="+ Gioco" Margin="0,0,6,6"/>
                  </WrapPanel>
                  <Rectangle Height="1" Fill="#2A1B47" Margin="0,10,0,12"/>
                  <TextBlock Text="Giocato di recente" Style="{StaticResource Head}" Margin="0,0,0,10"/>
                </StackPanel>
                <ScrollViewer Grid.Row="1" VerticalScrollBarVisibility="Auto">
                  <StackPanel x:Name="spActivity"/>
                </ScrollViewer>
                <TextBlock Grid.Row="2" Text="Gli amici e la chat restano dentro Steam e Discord: i pulsanti li aprono." Foreground="#6E6290" FontSize="10" TextWrapping="Wrap" Margin="0,10,0,0"/>
              </Grid>
            </Border>
          </Grid>

          <!-- OTTIMIZZAZIONI -->
          <ScrollViewer x:Name="pnlOpt" Visibility="Collapsed" VerticalScrollBarVisibility="Auto">
          <StackPanel Margin="0,0,8,0">
            <TextBlock Text="Quando premi Avvia ottimizzato" Style="{StaticResource Head}" Margin="2,0,0,8"/>
            <Border Style="{StaticResource Row}">
              <Grid>
                <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                <StackPanel>
                  <TextBlock Text="Piano energetico al massimo" Style="{StaticResource RowTitle}"/>
                  <TextBlock Text="Il processore lavora al massimo mentre giochi. Quando chiudi il gioco torna il piano di prima." Style="{StaticResource RowDesc}"/>
                </StackPanel>
                <CheckBox x:Name="chkPower" Grid.Column="1" Style="{StaticResource Switch}" IsChecked="True" VerticalAlignment="Center"/>
              </Grid>
            </Border>
            <Border Style="{StaticResource Row}">
              <Grid>
                <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                <StackPanel>
                  <TextBlock Text="Chiudi i programmi inutili" Style="{StaticResource RowTitle}"/>
                  <TextBlock Text="Chiude i programmi della lista qui sotto, per esempio Spotify, OneDrive ed Edge." Style="{StaticResource RowDesc}"/>
                </StackPanel>
                <CheckBox x:Name="chkClose" Grid.Column="1" Style="{StaticResource Switch}" IsChecked="True" VerticalAlignment="Center"/>
              </Grid>
            </Border>
            <Border Style="{StaticResource Row}">
              <Grid>
                <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                <StackPanel>
                  <TextBlock Text="Priorità bassa ai programmi in background" Style="{StaticResource RowTitle}"/>
                  <TextBlock Text="Discord e gli altri della lista restano aperti, ma lasciano la precedenza al gioco." Style="{StaticResource RowDesc}"/>
                </StackPanel>
                <CheckBox x:Name="chkLower" Grid.Column="1" Style="{StaticResource Switch}" IsChecked="True" VerticalAlignment="Center"/>
              </Grid>
            </Border>
            <Border Style="{StaticResource Row}">
              <Grid>
                <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                <StackPanel>
                  <TextBlock Text="Libera la RAM" Style="{StaticResource RowTitle}"/>
                  <TextBlock Text="Svuota la memoria che i programmi in background tengono occupata senza usarla." Style="{StaticResource RowDesc}"/>
                </StackPanel>
                <CheckBox x:Name="chkRam" Grid.Column="1" Style="{StaticResource Switch}" IsChecked="True" VerticalAlignment="Center"/>
              </Grid>
            </Border>
            <Border Style="{StaticResource Row}">
              <Grid>
                <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                <StackPanel>
                  <TextBlock Text="Modalità Gioco di Windows" Style="{StaticResource RowTitle}"/>
                  <TextBlock Text="Windows dà la precedenza al gioco e rimanda aggiornamenti e notifiche." Style="{StaticResource RowDesc}"/>
                </StackPanel>
                <CheckBox x:Name="chkGameMode" Grid.Column="1" Style="{StaticResource Switch}" IsChecked="True" VerticalAlignment="Center"/>
              </Grid>
            </Border>
            <Border Style="{StaticResource Row}">
              <Grid>
                <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                <StackPanel>
                  <TextBlock Text="Disattiva la registrazione della Game Bar" Style="{StaticResource RowTitle}"/>
                  <TextBlock Text="Niente registrazione video in background: meno lavoro per scheda video e disco." Style="{StaticResource RowDesc}"/>
                </StackPanel>
                <CheckBox x:Name="chkDvr" Grid.Column="1" Style="{StaticResource Switch}" IsChecked="True" VerticalAlignment="Center"/>
              </Grid>
            </Border>
            <TextBlock Text="Windows: cambiano subito, spegni per tornare come prima" Style="{StaticResource Head}" Margin="2,12,0,8"/>
            <Border Style="{StaticResource Row}">
              <Grid>
                <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                <StackPanel>
                  <TextBlock Text="Mira precisa: niente accelerazione del mouse" Style="{StaticResource RowTitle}"/>
                  <TextBlock Text="Il puntatore si sposta sempre della stessa distanza, utile negli sparatutto." Style="{StaticResource RowDesc}"/>
                </StackPanel>
                <CheckBox x:Name="chkMouse" Grid.Column="1" Style="{StaticResource Switch}" IsChecked="False" VerticalAlignment="Center"/>
              </Grid>
            </Border>
            <Border Style="{StaticResource Row}">
              <Grid>
                <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                <StackPanel>
                  <TextBlock Text="Trasparenze di Windows disattivate" Style="{StaticResource RowTitle}"/>
                  <TextBlock Text="Barra delle applicazioni e menu senza effetto vetro: un po' di scheda video libera." Style="{StaticResource RowDesc}"/>
                </StackPanel>
                <CheckBox x:Name="chkTransp" Grid.Column="1" Style="{StaticResource Switch}" IsChecked="False" VerticalAlignment="Center"/>
              </Grid>
            </Border>
            <Border Style="{StaticResource Row}">
              <Grid>
                <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                <StackPanel>
                  <TextBlock Text="Animazioni di Windows ridotte" Style="{StaticResource RowTitle}"/>
                  <TextBlock Text="Finestre e menu si aprono subito, senza animazioni." Style="{StaticResource RowDesc}"/>
                </StackPanel>
                <CheckBox x:Name="chkAnim" Grid.Column="1" Style="{StaticResource Switch}" IsChecked="False" VerticalAlignment="Center"/>
              </Grid>
            </Border>
            <TextBlock Text="Sicurezza" Style="{StaticResource Head}" Margin="2,12,0,8"/>
            <Border Style="{StaticResource Row}">
              <Grid>
                <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                <StackPanel>
                  <TextBlock Text="Punto di ripristino" Style="{StaticResource RowTitle}"/>
                  <TextBlock Text="Salva lo stato di Windows: se qualcosa va storto puoi tornare indietro. Windows chiede il permesso." Style="{StaticResource RowDesc}"/>
                </StackPanel>
                <Button x:Name="btnRestorePt" Grid.Column="1" Style="{StaticResource Btn}" Content="Crea" Background="#7C3AED" FontSize="12" Padding="18,7" VerticalAlignment="Center"/>
              </Grid>
            </Border>
            <TextBlock Text="Liste dei programmi" Style="{StaticResource Head}" Margin="2,12,0,8"/>
            <Border Style="{StaticResource Tile}">
              <StackPanel>
                <TextBlock Text="Da chiudere (nomi separati da virgola, senza .exe)" Foreground="#E2DAF5" FontSize="12"/>
                <TextBox x:Name="txtCloseApps" Margin="0,6,0,12" Background="#0D0916" Foreground="White" CaretBrush="White" BorderThickness="0" Padding="8" FontSize="13"/>
                <TextBlock Text="Con priorità bassa" Foreground="#E2DAF5" FontSize="12"/>
                <TextBox x:Name="txtLowerApps" Margin="0,6,0,0" Background="#0D0916" Foreground="White" CaretBrush="White" BorderThickness="0" Padding="8" FontSize="13"/>
              </StackPanel>
            </Border>
            <TextBlock Text="Aspetto" Style="{StaticResource Head}" Margin="2,4,0,8"/>
            <Border Style="{StaticResource Row}">
              <Grid>
                <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                <StackPanel>
                  <TextBlock Text="Bordo luminoso animato" Style="{StaticResource RowTitle}"/>
                  <TextBlock Text="Il bordo della finestra cambia colore. Si ferma da solo mentre giochi." Style="{StaticResource RowDesc}"/>
                </StackPanel>
                <CheckBox x:Name="chkLed" Grid.Column="1" Style="{StaticResource Switch}" IsChecked="True" VerticalAlignment="Center"/>
              </Grid>
            </Border>
            <StackPanel Orientation="Horizontal" Margin="0,8,0,4">
              <Button x:Name="btnProfMax" Style="{StaticResource Btn}" Content="Profilo: massime prestazioni" Background="#7C3AED" Padding="16,10" Margin="0,0,10,0"/>
              <Button x:Name="btnProfBal" Style="{StaticResource Btn}" Content="Profilo: equilibrato" Background="#2A1B47" Padding="16,10" Margin="0,0,10,0"/>
              <Button x:Name="btnSave" Style="{StaticResource Btn}" Content="Salva impostazioni" Background="#2A1B47" Padding="16,10"/>
            </StackPanel>
          </StackPanel>
          </ScrollViewer>

          <!-- STRUMENTI -->
          <StackPanel x:Name="pnlTools" Visibility="Collapsed">
            <WrapPanel>
              <Button x:Name="btnRam"    Style="{StaticResource Btn}" Content="Libera RAM ora" Background="#1D1530" Width="212" Height="46" Margin="0,0,10,10"/>
              <Button x:Name="btnTemp"   Style="{StaticResource Btn}" Content="Pulisci file temporanei" Background="#1D1530" Width="212" Height="46" Margin="0,0,10,10"/>
              <Button x:Name="btnShader" Style="{StaticResource Btn}" Content="Pulisci cache shader" Background="#1D1530" Width="212" Height="46" Margin="0,0,10,10"/>
              <Button x:Name="btnDns"    Style="{StaticResource Btn}" Content="Svuota cache DNS" Background="#1D1530" Width="212" Height="46" Margin="0,0,0,10"/>
              <Button x:Name="btnPing"   Style="{StaticResource Btn}" Content="Test connessione (ping)" Background="#1D1530" Width="212" Height="46" Margin="0,0,10,10"/>
              <Button x:Name="btnTask"   Style="{StaticResource Btn}" Content="Gestione attività" Background="#1D1530" Width="212" Height="46" Margin="0,0,10,10"/>
              <Button x:Name="btnGfx"    Style="{StaticResource Btn}" Content="Impostazioni grafiche" Background="#1D1530" Width="212" Height="46" Margin="0,0,10,10"/>
              <Button x:Name="btnPlan"   Style="{StaticResource Btn}" Content="Opzioni di alimentazione" Background="#1D1530" Width="212" Height="46" Margin="0,0,0,10"/>
              <Button x:Name="btnDriver" Style="{StaticResource Btn}" Content="Driver NVIDIA (sito)" Background="#1D1530" Width="212" Height="46" Margin="0,0,10,10"/>
              <Button x:Name="btnBfDir"  Style="{StaticResource Btn}" Content="Cartella impostazioni BF6" Background="#1D1530" Width="212" Height="46" Margin="0,0,10,10"/>
              <Button x:Name="btnUpdate" Style="{StaticResource Btn}" Content="Aggiorna da Download" Background="#7C3AED" Width="212" Height="46" Margin="0,0,0,10"/>
            </WrapPanel>
            <Border Style="{StaticResource Tile}">
              <StackPanel>
                <Grid>
                  <TextBlock Text="Programmi che usano più RAM" Style="{StaticResource Head}" VerticalAlignment="Center"/>
                  <Button x:Name="btnTop" Style="{StaticResource Ghost}" Content="Aggiorna" HorizontalAlignment="Right" Margin="0"/>
                </Grid>
                <TextBox x:Name="txtTop" Height="200" IsReadOnly="True" Margin="0,10,0,0" Background="#0D0916" Foreground="#E2DAF5"
                         BorderThickness="0" FontFamily="Consolas" FontSize="13" Padding="10"/>
              </StackPanel>
            </Border>
          </StackPanel>

          <!-- COLLEGAMENTI -->
          <ScrollViewer x:Name="pnlCloud" Visibility="Collapsed" VerticalScrollBarVisibility="Auto">
          <StackPanel Margin="0,0,8,0">
            <Border Style="{StaticResource Tile}">
              <StackPanel>
                <TextBlock Text="Steam ed Epic Games" Style="{StaticResource Head}" Margin="0,0,0,10"/>
                <WrapPanel>
                  <Button x:Name="btnOpenSteam" Style="{StaticResource Btn}" Content="Apri Steam" Background="#1D1530" Width="150" Height="40" Margin="0,0,10,10"/>
                  <Button x:Name="scSteamLib" Style="{StaticResource Btn}" Content="Libreria Steam" Background="#1D1530" Width="150" Height="40" Margin="0,0,10,10"/>
                  <Button x:Name="scSteamStore2" Style="{StaticResource Btn}" Content="Negozio Steam" Background="#1D1530" Width="150" Height="40" Margin="0,0,10,10"/>
                  <Button x:Name="scSteamFriends2" Style="{StaticResource Btn}" Content="Amici e chat" Background="#1D1530" Width="150" Height="40" Margin="0,0,10,10"/>
                  <Button x:Name="scSteamDl2" Style="{StaticResource Btn}" Content="Download Steam" Background="#1D1530" Width="150" Height="40" Margin="0,0,10,10"/>
                  <Button x:Name="btnOpenEpic" Style="{StaticResource Btn}" Content="Apri Epic Games" Background="#1D1530" Width="150" Height="40" Margin="0,0,10,10"/>
                  <Button x:Name="scEpicStore2" Style="{StaticResource Btn}" Content="Negozio Epic" Background="#1D1530" Width="150" Height="40" Margin="0,0,10,10"/>
                  <Button x:Name="scEpicLib2" Style="{StaticResource Btn}" Content="Libreria Epic" Background="#1D1530" Width="150" Height="40" Margin="0,0,10,10"/>
                </WrapPanel>
              </StackPanel>
            </Border>
            <Border Style="{StaticResource Tile}">
              <StackPanel>
                <TextBlock Text="Cloud gaming" Style="{StaticResource Head}"/>
                <TextBlock Foreground="#E2DAF5" FontSize="12" TextWrapping="Wrap" Margin="0,6,0,10"
                  Text="Giochi in streaming, senza bisogno di un PC potente. GeForce NOW ha un piano gratuito con sessioni da 1 ora, pubblicità e coda. Xbox Cloud Gaming è gratis solo per alcuni titoli free-to-play. Condizioni e giochi supportati cambiano spesso: controlla sui siti."/>
                <WrapPanel>
                  <Button x:Name="btnGfn"  Style="{StaticResource Btn}" Content="GeForce NOW" Background="#1D1530" Width="190" Height="42" Margin="0,0,10,0"/>
                  <Button x:Name="btnXcloud" Style="{StaticResource Btn}" Content="Xbox Cloud Gaming" Background="#1D1530" Width="190" Height="42" Margin="0,0,10,0"/>
                  <Button x:Name="btnLuna" Style="{StaticResource Btn}" Content="Amazon Luna" Background="#1D1530" Width="190" Height="42"/>
                </WrapPanel>
              </StackPanel>
            </Border>
            <Border Style="{StaticResource Tile}">
              <StackPanel>
                <TextBlock Text="Salvataggi e backup" Style="{StaticResource Head}"/>
                <TextBlock Foreground="#E2DAF5" FontSize="12" TextWrapping="Wrap" Margin="0,6,0,10"
                  Text="Steam, Epic ed EA salvano i progressi nel cloud da soli, se l'opzione è attiva nel loro launcher. Qui puoi salvare un backup delle impostazioni di Stellar (libreria, ore di gioco, preferiti, ottimizzazioni) in una cartella sincronizzata, ad esempio OneDrive."/>
                <WrapPanel>
                  <Button x:Name="btnBackup" Style="{StaticResource Btn}" Content="Esporta backup" Background="#7C3AED" Width="190" Height="42" Margin="0,0,10,0"/>
                  <Button x:Name="btnRestore" Style="{StaticResource Btn}" Content="Importa backup" Background="#1D1530" Width="190" Height="42" Margin="0,0,10,0"/>
                  <Button x:Name="btnOneDrive" Style="{StaticResource Btn}" Content="Apri OneDrive" Background="#1D1530" Width="190" Height="42"/>
                </WrapPanel>
              </StackPanel>
            </Border>
            <Border Style="{StaticResource Tile}">
              <StackPanel>
                <TextBlock Text="Altri collegamenti" Style="{StaticResource Head}" Margin="0,0,0,10"/>
                <WrapPanel>
                  <Button x:Name="btnOpenXbox"    Style="{StaticResource Btn}" Content="Xbox (sito)" Background="#1D1530" Width="150" Height="40" Margin="0,0,10,0"/>
                  <Button x:Name="btnOpenDiscord" Style="{StaticResource Btn}" Content="Apri Discord" Background="#1D1530" Width="150" Height="40" Margin="0,0,10,0"/>
                  <Button x:Name="btnOpenTwitch"  Style="{StaticResource Btn}" Content="Twitch (sito)" Background="#1D1530" Width="150" Height="40"/>
                </WrapPanel>
              </StackPanel>
            </Border>
            <Border Style="{StaticResource Tile}">
              <StackPanel>
                <TextBlock x:Name="lblVersion" Text="Aggiornamenti online" Style="{StaticResource Head}"/>
                <TextBlock Foreground="#E2DAF5" FontSize="12" TextWrapping="Wrap" Margin="0,6,0,8"
                  Text="Indirizzo (https://...) della cartella online che contiene update.json. Usa solo indirizzi di cui ti fidi: gli aggiornamenti sono programmi che girano sul tuo PC."/>
                <TextBox x:Name="txtUpdateUrl" Background="#0D0916" Foreground="White" CaretBrush="White" BorderThickness="0" Padding="8" FontSize="12"/>
                <StackPanel Orientation="Horizontal" Margin="0,8,0,0">
                  <CheckBox x:Name="chkAutoUpdate" Content="Controlla all'apertura" IsChecked="True" Margin="0,0,16,0" VerticalAlignment="Center"/>
                  <Button x:Name="btnCheckUpdate" Style="{StaticResource Btn}" Content="Controlla ora" Background="#7C3AED" Padding="16,7"/>
                </StackPanel>
              </StackPanel>
            </Border>
          </StackPanel>
          </ScrollViewer>

          <!-- IL TUO PC -->
          <StackPanel x:Name="pnlSys" Visibility="Collapsed">
            <Border Style="{StaticResource Tile}">
              <StackPanel>
                <Grid>
                  <TextBlock Text="Componenti del PC" Style="{StaticResource Head}" VerticalAlignment="Center"/>
                  <Button x:Name="btnSys" Style="{StaticResource Ghost}" Content="Aggiorna" HorizontalAlignment="Right" Margin="0"/>
                </Grid>
                <TextBox x:Name="txtSys" Height="400" IsReadOnly="True" Margin="0,10,0,0" Background="#0D0916" Foreground="#E2DAF5"
                         BorderThickness="0" FontFamily="Consolas" FontSize="13" Padding="12" TextWrapping="Wrap" VerticalScrollBarVisibility="Auto"/>
              </StackPanel>
            </Border>
          </StackPanel>

        </Grid>

        <!-- Barra in basso -->
        <Border Grid.Row="2" Margin="0,10,0,0" Padding="0,8,0,0" BorderBrush="#1C142C" BorderThickness="0,1,0,0">
          <Grid>
            <Button x:Name="barAdd" Style="{StaticResource Nav}" Height="30" HorizontalAlignment="Left"><TextBlock Text="+  Aggiungi un gioco" FontSize="12"/></Button>
            <Button x:Name="barDl" Style="{StaticResource Nav}" Height="30" HorizontalAlignment="Center"><TextBlock Text="⇩  Download" FontFamily="Segoe UI Symbol" FontSize="12"/></Button>
            <Button x:Name="barFriends" Style="{StaticResource Nav}" Height="30" HorizontalAlignment="Right"><TextBlock Text="Amici e chat  ☺" FontFamily="Segoe UI Symbol" FontSize="12"/></Button>
          </Grid>
        </Border>
      </Grid>
    </Grid>
  </Border>
  </Grid>
</Window>
'@

$win = [Windows.Markup.XamlReader]::Parse($xaml)
$names = @('ledBorder','imgLogo','navHome','navLib','navOpt','navTools','navCloud','navSys',
           'pillHome','pillLib','pillOpt','pillTools','pillCloud','pillSys','rootGrid','glow',
           'lblWelcome','lblWelcomeSub','arcCpu','arcRam','arcGpu','arcScore','lblScore','lblCpuSub','lblRamSub','btnGoOpt','heroPrev','heroNext','heroDots','heroStars','lblStatOpt','lblStatGames','lblStatHours','btnStatLib','btnStatHours','btnOptAll','spQuickOpt',
           'qsRam','qsTemp','qsShader','qsPing','qsDns','qsTask','qsSteam','qsEpic','qsDiscord','lblAvatar','dotOnline','lblAccName','lblAccState','btnAccFriends','btnAccChat','spActivity','barAdd','barDl','barFriends',
           'cvCpu','polyCpu','polyCpuFill','chkPower','chkMouse','chkTransp','chkAnim','btnRestorePt','sName','sRecent','sHours','vGrid','vList',
           'pnlHome','pnlLib','pnlOpt','pnlTools','pnlCloud','pnlSys',
           'lblTitle','badge','lblBadge','lblToast','btnMin','btnMax','btnClose','lblVerSide',
           'heroBg','lblGameSrc','lblGameName','lblStatus','lblTotal','btnStart','btnPlain','btnFav',
           'btnGFolder','btnGVerify','btnGStore','btnGUninstall','btnAllGames','wpRecent','lblNoRecent',
           'lblCpu','lblRam','lblGpu','lblGpuSub','lblSession','txtLog',
           'txtSearch','fAll','fFav','fInst','fSteam','fEpic','fXbox','fGog','fManual','btnSteamLink','btnScan','btnOwned','btnAddGame','btnRemoveGame','lblLibInfo','wpGames',
           'scSteamStore','scSteamFriends','scSteamDl','scEpicStore','scEpicLib',
           'scSteamLib','scSteamStore2','scSteamFriends2','scSteamDl2','scEpicStore2','scEpicLib2',
           'chkClose','chkLower','chkRam','chkGameMode','chkDvr','chkLed','txtCloseApps','txtLowerApps','btnProfMax','btnProfBal','btnSave',
           'btnRam','btnTemp','btnShader','btnDns','btnPing','btnTask','btnGfx','btnPlan','btnDriver','btnBfDir','btnUpdate','btnTop','txtTop',
           'btnGfn','btnXcloud','btnLuna','btnBackup','btnRestore','btnOneDrive',
           'lblVersion','txtUpdateUrl','chkAutoUpdate','btnCheckUpdate','btnOpenSteam','btnOpenEpic','btnOpenXbox','btnOpenDiscord','btnOpenTwitch','btnSys','txtSys')
foreach ($n in $names) { Set-Variable -Name $n -Value $win.FindName($n) }

$script:state     = 'idle'
$script:oldPlan   = $null
$script:t0        = Get-Date
$script:sessionStart = $null
$script:tick      = 0
$script:sysLoaded = $false
$script:libShown  = $false
$script:cur       = $null
$script:curPid    = 0
$script:optimized = $true
$script:selected  = $BuiltIn
$script:filter    = 'Tutti'
$script:scanned   = @()
$script:manual    = @()
$script:Library   = @()
$script:totalSec  = 0.0
$script:gameSec   = @{}
$script:ledAngle  = 0.0
$script:steamLinked = $false
$script:steamName = ''
$script:steamRoot = $null
$script:steamApps = @{}     # appid -> ore e ultima partita lette da Steam
$script:owned     = @()     # giochi Steam del tuo account non installati
$script:lastPlayed = @{}    # id gioco -> data ultima partita
$script:favs      = New-Object 'System.Collections.Generic.HashSet[string]'
$script:imgCache  = @{}
$script:assetCache = @{}
$script:details   = @{}     # appid Steam -> nome, tipo, immagini (dal negozio Steam)
$script:sort      = 'Nome'
$script:view      = 'grid'
$script:cpuHist   = New-Object System.Collections.Generic.List[double]
$script:heroList  = @()
$NamesFile = Join-Path $DataDir "steam_names.json"

# ---------- Utilità ----------
function Brush($hex) { (New-Object Windows.Media.BrushConverter).ConvertFromString($hex) }
function Log($m) { $txtLog.AppendText("$m`r`n"); $txtLog.ScrollToEnd(); $lblToast.Text = $m }
function Flush-UI { try { $win.Dispatcher.Invoke([Action]{}, [Windows.Threading.DispatcherPriority]::Render) } catch {} }
function Get-List($text) { @($text -split '[,;]' | ForEach-Object { ($_.Trim()) -replace '\.exe$', '' } | Where-Object { $_ }) }
function Fmt-Hours($sec) { "{0:N1} h" -f ($sec / 3600) }

# ---------- Statistiche e impostazioni ----------
function Load-Stats {
    if (-not (Test-Path $StatsFile)) { return }
    try {
        $o = Get-Content $StatsFile -Raw -Encoding UTF8 -ErrorAction Stop | ConvertFrom-Json
        if ($null -ne $o.total) { $script:totalSec = [double]$o.total }
        if ($o.games) { foreach ($pr in $o.games.PSObject.Properties) { $script:gameSec[$pr.Name] = [double]$pr.Value } }
        if ($o.last)  { foreach ($pr in $o.last.PSObject.Properties)  { $script:lastPlayed[$pr.Name] = [string]$pr.Value } }
    } catch {}
}
function Save-Stats {
    try {
        New-Item -ItemType Directory -Force -Path $DataDir | Out-Null
        @{ total = $script:totalSec; games = $script:gameSec; last = $script:lastPlayed } | ConvertTo-Json -Depth 3 | Set-Content $StatsFile -Encoding UTF8
    } catch {}
}
function Show-Total {
    $g = $script:selected
    if (-not $g) { return }
    $i = Get-GameInfo $g
    $lblTotal.Text = $(if ($i.Sec -gt 0) { "Ci hai giocato " + (Fmt-Hours $i.Sec) + ", l'ultima volta " + (Fmt-Ago $i.Last) + "." } else { "Non ci hai ancora giocato." })
}

function Save-Settings {
    try {
        New-Item -ItemType Directory -Force -Path $DataDir | Out-Null
        @{
            closeApps = $txtCloseApps.Text; lowerApps = $txtLowerApps.Text
            chkClose = [bool]$chkClose.IsChecked; chkLower = [bool]$chkLower.IsChecked; chkRam = [bool]$chkRam.IsChecked
            chkGameMode = [bool]$chkGameMode.IsChecked; chkPower = [bool]$chkPower.IsChecked; sort = $script:sort; view = $script:view; chkDvr = [bool]$chkDvr.IsChecked; chkLed = [bool]$chkLed.IsChecked
            selectedId = $script:selected.Id
            updateUrl = $txtUpdateUrl.Text; autoUpdate = [bool]$chkAutoUpdate.IsChecked
            perfPlan = $script:perfPlan
            steamLinked = $script:steamLinked; steamName = $script:steamName
            favs = @($script:favs)
        } | ConvertTo-Json | Set-Content $SettingsFile -Encoding UTF8
    } catch {}
}
function Load-Settings {
    $txtCloseApps.Text = ($DefaultClose -join ", ")
    $txtLowerApps.Text = ($DefaultLower -join ", ")
    $txtUpdateUrl.Text = $DefaultUpdateUrl
    if (-not (Test-Path $SettingsFile)) { return }
    try {
        $s = Get-Content $SettingsFile -Raw -Encoding UTF8 -ErrorAction Stop | ConvertFrom-Json
        if ($null -ne $s.closeApps)   { $txtCloseApps.Text = $s.closeApps }
        if ($null -ne $s.lowerApps)   { $txtLowerApps.Text = $s.lowerApps }
        if ($null -ne $s.chkClose)    { $chkClose.IsChecked    = [bool]$s.chkClose }
        if ($null -ne $s.chkLower)    { $chkLower.IsChecked    = [bool]$s.chkLower }
        if ($null -ne $s.chkRam)      { $chkRam.IsChecked      = [bool]$s.chkRam }
        if ($null -ne $s.chkGameMode) { $chkGameMode.IsChecked = [bool]$s.chkGameMode }
        if ($null -ne $s.chkPower)    { $chkPower.IsChecked    = [bool]$s.chkPower }
        if ($s.sort) { $script:sort = [string]$s.sort }
        if ($s.view) { $script:view = [string]$s.view }
        if ($null -ne $s.chkDvr)      { $chkDvr.IsChecked      = [bool]$s.chkDvr }
        if ($null -ne $s.chkLed)      { $chkLed.IsChecked      = [bool]$s.chkLed }
        if ($s.updateUrl -and ([string]$s.updateUrl).Trim()) { $txtUpdateUrl.Text = $s.updateUrl }
        if ($s.perfPlan) { $script:perfPlan = [string]$s.perfPlan }
        if ($null -ne $s.steamLinked) { $script:steamLinked = [bool]$s.steamLinked }
        if ($s.steamName) { $script:steamName = [string]$s.steamName }
        if ($s.favs) { foreach ($f in @($s.favs)) { if ($f) { [void]$script:favs.Add([string]$f) } } }
        if ($null -ne $s.autoUpdate) { $chkAutoUpdate.IsChecked = [bool]$s.autoUpdate }
        if ($s.selectedId) {
            $f = $script:Library | Where-Object { $_.Id -eq $s.selectedId } | Select-Object -First 1
            if ($f) { $script:selected = $f }
        }
    } catch {}
}

# ---------- Libreria giochi ----------
function Get-SteamRoot {
    $root = $null
    try { $root = (Get-ItemProperty 'HKCU:\Software\Valve\Steam' -ErrorAction Stop).SteamPath } catch {}
    if (-not $root) {
        foreach ($c in @("${env:ProgramFiles(x86)}\Steam", "$env:ProgramFiles\Steam")) { if ($c -and (Test-Path $c)) { $root = $c; break } }
    }
    if (-not $root) { return $null }
    return ($root -replace '/', '\')
}
# Account con cui Steam e' aperto su questo PC (letto da loginusers.vdf: nessuna password)
function Get-SteamUser {
    $root = Get-SteamRoot
    if (-not $root) { return $null }
    $f = Join-Path $root 'config\loginusers.vdf'
    if (-not (Test-Path $f)) { return $null }
    $txt = Get-Content $f -Raw -Encoding UTF8 -ErrorAction SilentlyContinue
    $best = $null
    foreach ($m in [regex]::Matches([string]$txt, '"(\d{17})"\s*\{([^}]*)\}')) {
        $body = $m.Groups[2].Value
        $u = [pscustomobject]@{
            Id     = $m.Groups[1].Value
            Name   = [regex]::Match($body, '"PersonaName"\s*"([^"]*)"').Groups[1].Value
            Recent = ($body -match '"(?i:MostRecent)"\s*"1"')
        }
        if (-not $best -or $u.Recent) { $best = $u }
    }
    return $best
}
function Update-SteamButton {
    if ($script:steamLinked -and $script:steamName) { $btnSteamLink.Content = "Steam: " + $script:steamName }
    else { $btnSteamLink.Content = "Collega Steam" }
    Update-Account
}
function Connect-Steam {
    if (-not (Get-SteamRoot)) {
        Log "Steam non è installato su questo PC. Apro la pagina per scaricarlo."
        Start-Process "https://store.steampowered.com/about/"; return
    }
    $u = Get-SteamUser
    if (-not $u) {
        Log "Accedi a Steam nella finestra che si apre, poi premi di nuovo Collega Steam."
        try { Start-Process "steam://open/main" } catch {}
        return
    }
    $script:steamLinked = $true
    $script:steamName = if ($u.Name) { $u.Name } else { $u.Id }
    Save-Settings; Update-SteamButton
    Scan-Library
    $n = @($script:Library | Where-Object { $_.Source -eq 'Steam' }).Count
    Log ("Steam collegato ({0}): {1} giochi Steam pronti da ottimizzare" -f $script:steamName, $n)
}

function Get-SteamGames {
    $res = New-Object System.Collections.Generic.List[object]
    $root = Get-SteamRoot
    if (-not $root) { return $res }
    $libs = New-Object System.Collections.Generic.List[string]
    $libs.Add($root)
    $vdf = Join-Path $root 'steamapps\libraryfolders.vdf'
    if (Test-Path $vdf) {
        $txt = Get-Content $vdf -Raw -Encoding UTF8
        foreach ($m in [regex]::Matches($txt, '"path"\s+"([^"]+)"')) { $libs.Add(($m.Groups[1].Value -replace '\\\\', '\')) }
    }
    foreach ($lib in ($libs | Select-Object -Unique)) {
        $sa = Join-Path $lib 'steamapps'
        if (-not (Test-Path $sa)) { continue }
        foreach ($f in (Get-ChildItem $sa -Filter 'appmanifest_*.acf' -ErrorAction SilentlyContinue)) {
            $t = Get-Content $f.FullName -Raw -Encoding UTF8
            $id  = [regex]::Match($t, '"appid"\s+"(\d+)"').Groups[1].Value
            $nm  = [regex]::Match($t, '"name"\s+"([^"]+)"').Groups[1].Value
            $dir = [regex]::Match($t, '"installdir"\s+"([^"]+)"').Groups[1].Value
            if (-not $id -or -not $nm) { continue }
            if ($nm -match 'Steamworks|Proton|Steam Linux Runtime|Redistributable|Steam Controller') { continue }
            $proc = ''
            if ($id -eq '2807960') { $proc = 'bf6' }
            $res.Add([pscustomobject]@{ Id = "steam:$id"; Name = $nm; Source = 'Steam'; Launch = "steam://rungameid/$id"
                                        Process = $proc; Dir = (Join-Path (Join-Path $sa 'common') $dir) })
        }
    }
    return $res
}

function Get-EpicGames {
    $res = New-Object System.Collections.Generic.List[object]
    $dir = Join-Path $env:ProgramData 'Epic\EpicGamesLauncher\Data\Manifests'
    if (-not (Test-Path $dir)) { return $res }
    foreach ($f in (Get-ChildItem $dir -Filter '*.item' -ErrorAction SilentlyContinue)) {
        try { $j = Get-Content $f.FullName -Raw -Encoding UTF8 | ConvertFrom-Json } catch { continue }
        if (-not $j.DisplayName -or -not $j.AppName) { continue }
        if ($j.MainGameAppName -and $j.MainGameAppName -ne $j.AppName) { continue }
        $proc = ''
        if ($j.LaunchExecutable) { $proc = [IO.Path]::GetFileNameWithoutExtension([string]$j.LaunchExecutable) }
        $res.Add([pscustomobject]@{ Id = "epic:$($j.AppName)"; Name = [string]$j.DisplayName; Source = 'Epic'
                                    Launch = "com.epicgames.launcher://apps/$($j.AppName)?action=launch&silent=true"
                                    Process = $proc; Dir = [string]$j.InstallLocation })
    }
    return $res
}

function Get-GogGames {
    $res = New-Object System.Collections.Generic.List[object]
    foreach ($k in (Get-ChildItem 'HKLM:\SOFTWARE\WOW6432Node\GOG.com\Games' -ErrorAction SilentlyContinue)) {
        try {
            $p = Get-ItemProperty $k.PSPath
            if ($p.gameName -and $p.exe -and (Test-Path $p.exe)) {
                $res.Add([pscustomobject]@{ Id = "gog:$($k.PSChildName)"; Name = [string]$p.gameName; Source = 'GOG'; Launch = [string]$p.exe
                                            Process = [IO.Path]::GetFileNameWithoutExtension([string]$p.exe); Dir = [string]$p.path })
            }
        } catch {}
    }
    return $res
}

function Get-XboxGames {
    $res = New-Object System.Collections.Generic.List[object]
    try {
        $start = @(Get-StartApps)
        $pkgs = Get-AppxPackage | Where-Object { $_.InstallLocation -like '*\XboxGames\*' -and -not $_.IsFramework }
        foreach ($pkg in $pkgs) {
            $pfn = $pkg.PackageFamilyName
            $app = $start | Where-Object { $_.AppID -like "$pfn!*" } | Select-Object -First 1
            if ($app) {
                $res.Add([pscustomobject]@{ Id = "xbox:$pfn"; Name = [string]$app.Name; Source = 'Xbox'
                                            Launch = "shell:AppsFolder\$($app.AppID)"; Process = ''; Dir = [string]$pkg.InstallLocation })
            }
        }
    } catch {}
    return $res
}

function Rebuild-Library {
    $list = New-Object System.Collections.Generic.List[object]
    $ids = @{}
    $all = @($BuiltIn) + @($script:scanned) + @($script:manual) + @($script:owned)
    foreach ($g in $all) {
        if ($g -and $g.Id -and -not $ids.ContainsKey($g.Id)) { $ids[$g.Id] = $true; $list.Add($g) }
    }
    $script:Library = $list
}
function Save-Library {
    try {
        New-Item -ItemType Directory -Force -Path $DataDir | Out-Null
        @{ scanned = @($script:scanned); manual = @($script:manual); owned = @($script:owned) } | ConvertTo-Json -Depth 4 | Set-Content $LibFile -Encoding UTF8
    } catch {}
}
function Load-Library {
    if (Test-Path $LibFile) {
        try {
            $j = Get-Content $LibFile -Raw -Encoding UTF8 -ErrorAction Stop | ConvertFrom-Json
            $script:scanned = @(@($j.scanned) | Where-Object { $_ })
            $script:manual  = @(@($j.manual)  | Where-Object { $_ })
            $script:owned   = @(@($j.owned)   | Where-Object { $_ })
        } catch {}
    }
    Rebuild-Library
}
function Scan-Library {
    $lblLibInfo.Text = "Scansione in corso..."; Flush-UI
    $res = New-Object System.Collections.Generic.List[object]
    foreach ($fn in 'Get-SteamGames', 'Get-EpicGames', 'Get-GogGames', 'Get-XboxGames') {
        foreach ($g in @(& $fn)) { if ($g) { $res.Add($g) } }
    }
    $script:scanned = @($res)
    Load-SteamLocal
    Save-Library; Rebuild-Library; Render-Library; Render-Recent
    Log ("Libreria aggiornata: {0} giochi trovati" -f $res.Count)
}

# ---------- Dati di Steam sul PC (ore, ultima partita, giochi del tuo account) ----------
function Load-SteamLocal {
    $script:steamApps = @{}
    if (-not $script:steamRoot) { $script:steamRoot = Get-SteamRoot }
    if (-not $script:steamRoot) { return }
    $u = Get-SteamUser
    if (-not $u) { return }
    try {
        $acc = [string](([uint64]$u.Id) - [uint64]76561197960265728)
        $f = Join-Path $script:steamRoot "userdata\$acc\config\localconfig.vdf"
        if (-not (Test-Path $f)) { return }
        $d = [Stellar.Vdf]::Parse([IO.File]::ReadAllText($f))
        $apps = $d['UserLocalConfigStore']['Software']['Valve']['Steam']['apps']
        if (-not $apps) { return }
        foreach ($k in @($apps.Keys)) {
            $a = $apps[$k]
            if ($a -isnot [System.Collections.IDictionary]) { continue }
            $pt = 0; $lp = [long]0
            if ($a.ContainsKey('Playtime'))   { [void][int]::TryParse([string]$a['Playtime'], [ref]$pt) }
            if ($a.ContainsKey('LastPlayed')) { [void][long]::TryParse([string]$a['LastPlayed'], [ref]$lp) }
            $script:steamApps[[string]$k] = @{ Playtime = $pt; LastPlayed = $lp }
        }
    } catch {}
}
function Load-Names {
    $h = @{}
    if (Test-Path $NamesFile) {
        try {
            $j = Get-Content $NamesFile -Raw -Encoding UTF8 | ConvertFrom-Json
            foreach ($p in $j.PSObject.Properties) {
                $e = @{}
                foreach ($q in $p.Value.PSObject.Properties) { $e[$q.Name] = [string]$q.Value }
                $h[$p.Name] = $e
            }
        } catch {}
    }
    return $h
}
# Dati di un gioco dal negozio Steam (nome, tipo, immagini). Restituisce $false se la rete non risponde.
function Fetch-SteamDetails($id) {
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        $r = Invoke-RestMethod -Uri "https://store.steampowered.com/api/appdetails?appids=$id&l=italian" -TimeoutSec 8 -ErrorAction Stop
        $e = $r."$id"
        if ($e -and $e.success -and $e.data) {
            $script:details[$id] = @{ name = [string]$e.data.name; type = [string]$e.data.type
                                      header = [string]$e.data.header_image; bg = [string]$e.data.background_raw }
        } else { $script:details[$id] = @{ name = ''; type = 'none'; header = ''; bg = '' } }
        return $true
    } catch { return $false }
}
# Scarica le immagini che mancano per i giochi Steam della libreria (poche per volta)
function Ensure-SteamArt($max) {
    $n = 0
    foreach ($g in @($script:Library)) {
        if ($n -ge $max) { break }
        $id = Get-SteamAppId $g
        if (-not $id) { continue }
        if (Find-SteamLocal $id 'library_600x900.jpg') { continue }
        $d = $script:details[$id]
        if ($d -and $d.ContainsKey('header')) { continue }
        if (-not (Fetch-SteamDetails $id)) { break }
        $n++
        Flush-UI
    }
    if ($n -gt 0) { Save-Names $script:details; $script:imgCache = @{}; Render-Library; Render-Recent; Update-GameActions $script:selected }
}
function Save-Names($h) {
    try { New-Item -ItemType Directory -Force -Path $DataDir | Out-Null; $h | ConvertTo-Json -Depth 3 | Set-Content $NamesFile -Encoding UTF8 } catch {}
}
# Giochi del tuo account Steam che non sono installati su questo PC
function Get-SteamOwned {
    Load-SteamLocal
    if ($script:steamApps.Count -eq 0) { Log "Prima premi Collega Steam (con Steam aperto e il tuo account dentro)."; return }
    $installed = @{}
    foreach ($g in @($BuiltIn) + @($script:scanned)) { if ($g) { $installed[$g.Id] = $true } }
    $names = $script:details
    $todo = @($script:steamApps.Keys | Where-Object { -not $installed.ContainsKey("steam:$_") -and -not $names.ContainsKey($_) })
    $max = 60; $n = 0
    foreach ($id in $todo) {
        if ($n -ge $max) { break }
        $n++
        $lblLibInfo.Text = "Cerco i nomi dei giochi... $n / $([math]::Min($max, $todo.Count))"; Flush-UI
        if (-not (Fetch-SteamDetails $id)) { $n--; break }
    }
    Save-Names $names
    $list = New-Object System.Collections.Generic.List[object]
    foreach ($id in @($script:steamApps.Keys)) {
        if ($installed.ContainsKey("steam:$id")) { continue }
        $nm = $names[$id]
        if (-not $nm -or $nm.type -ne 'game' -or -not $nm.name) { continue }
        $list.Add([pscustomobject]@{ Id = "steam:$id"; Name = $nm.name; Source = 'Steam'; Launch = "steam://rungameid/$id"
                                     Process = ''; Dir = ''; Installed = $false })
    }
    $script:owned = @($list)
    Save-Library; Rebuild-Library; Render-Library
    $left = $todo.Count - $n
    $msg = "Giochi Steam non installati trovati: {0}" -f $list.Count
    if ($left -gt 0) { $msg += " (premi di nuovo per controllarne altri $left)" }
    Log $msg
}

# ---------- Copertine e informazioni ----------
function Is-Installed($g) { -not ($g.PSObject.Properties['Installed'] -and $g.Installed -eq $false) }
function Get-SteamAppId($g) { if ($g -and ([string]$g.Id) -like 'steam:*') { return ([string]$g.Id).Substring(6) }; return $null }
function Find-SteamLocal($id, $file) {
    $key = "$id|$file"
    if ($script:assetCache.ContainsKey($key)) { return $script:assetCache[$key] }
    $res = $null
    if ($script:steamRoot) {
        $lc = Join-Path $script:steamRoot 'appcache\librarycache'
        $flat = Join-Path $lc ("{0}_{1}" -f $id, $file)
        if (Test-Path $flat) { $res = $flat }
        else {
            $d = Join-Path $lc $id
            if (Test-Path $d) {
                $f = Get-ChildItem $d -Recurse -Filter $file -ErrorAction SilentlyContinue | Select-Object -First 1
                if ($f) { $res = $f.FullName }
            }
        }
    }
    $script:assetCache[$key] = $res
    return $res
}
# Copertina: verticale dalla cache di Steam, altrimenti l'immagine orizzontale del negozio
function Get-CoverArt($g) {
    $id = Get-SteamAppId $g
    if (-not $id) { return $null }
    $loc = Find-SteamLocal $id 'library_600x900.jpg'
    if ($loc) { return @{ Kind = 'portrait'; Src = $loc } }
    $d = $script:details[$id]
    if ($d -and $d.header) { return @{ Kind = 'header'; Src = $d.header } }
    $loc = Find-SteamLocal $id 'header.jpg'
    if ($loc) { return @{ Kind = 'header'; Src = $loc } }
    return $null
}
function Get-HeroArt($g) {
    $id = Get-SteamAppId $g
    if (-not $id) { return $null }
    $loc = Find-SteamLocal $id 'library_hero.jpg'
    if ($loc) { return $loc }
    $d = $script:details[$id]
    if ($d -and $d.bg) { return $d.bg }
    if ($d -and $d.header) { return $d.header }
    return $null
}
function Get-Bitmap($src, $w) {
    if (-not $src) { return $null }
    $key = "$src|$w"
    if ($script:imgCache.ContainsKey($key)) { return $script:imgCache[$key] }
    try {
        $bi = New-Object Windows.Media.Imaging.BitmapImage
        $bi.BeginInit()
        $bi.UriSource = New-Object Uri $src
        if ($w) { $bi.DecodePixelWidth = $w }
        if ($src -notlike 'http*') { $bi.CacheOption = 'OnLoad' }
        $bi.EndInit()
        $script:imgCache[$key] = $bi
        return $bi
    } catch { return $null }
}
function Get-ExeIcon($path) {
    $key = "ico|$path"
    if ($script:imgCache.ContainsKey($key)) { return $script:imgCache[$key] }
    try {
        if (-not $path -or -not (Test-Path $path)) { return $null }
        $ico = [System.Drawing.Icon]::ExtractAssociatedIcon($path)
        $src = [System.Windows.Interop.Imaging]::CreateBitmapSourceFromHIcon($ico.Handle, [System.Windows.Int32Rect]::Empty,
                   [System.Windows.Media.Imaging.BitmapSizeOptions]::FromEmptyOptions())
        $script:imgCache[$key] = $src
        return $src
    } catch { return $null }
}
function Get-GameInfo($g) {
    $sec = 0.0; $last = $null
    if ($script:gameSec.ContainsKey($g.Id)) { $sec = [double]$script:gameSec[$g.Id] }
    if ($script:lastPlayed.ContainsKey($g.Id)) {
        try { $last = [datetime]::Parse($script:lastPlayed[$g.Id], [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]::RoundtripKind).ToLocalTime() } catch {}
    }
    $id = Get-SteamAppId $g
    if ($id -and $script:steamApps.ContainsKey($id)) {
        $a = $script:steamApps[$id]
        if (($a.Playtime * 60.0) -gt $sec) { $sec = $a.Playtime * 60.0 }
        if ($a.LastPlayed -gt 0) {
            $d = [DateTimeOffset]::FromUnixTimeSeconds($a.LastPlayed).LocalDateTime
            if (-not $last -or $d -gt $last) { $last = $d }
        }
    }
    return @{ Sec = $sec; Last = $last }
}
function Fmt-Ago($d) {
    if (-not $d) { return "mai" }
    $days = ((Get-Date).Date - $d.Date).Days
    if ($days -le 0) { return "oggi" }
    if ($days -eq 1) { return "ieri" }
    if ($days -lt 7) { return "$days giorni fa" }
    return $d.ToString('d MMM yyyy', [Globalization.CultureInfo]::GetCultureInfo('it-IT'))
}
function New-Grad($c1, $c2) {
    $a = [Windows.Media.ColorConverter]::ConvertFromString($c1); $b = [Windows.Media.ColorConverter]::ConvertFromString($c2)
    return (New-Object Windows.Media.LinearGradientBrush -ArgumentList $a, $b, 55.0)
}
function Toggle-Fav($g) {
    if (-not $g) { return }
    if ($script:favs.Contains($g.Id)) { [void]$script:favs.Remove($g.Id); Log "Tolto dai preferiti: $($g.Name)" }
    else { [void]$script:favs.Add($g.Id); Log "Aggiunto ai preferiti: $($g.Name)" }
    Save-Settings
    Update-GameActions $script:selected
    Render-Library; Render-Recent
}

function Add-CoverLayers($grid, $bmp, $kind) {
    if ($kind -eq 'portrait') {
        $cv = New-Object Windows.Controls.Border
        $cv.CornerRadius = 10
        $ib = New-Object Windows.Media.ImageBrush -ArgumentList $bmp
        $ib.Stretch = 'UniformToFill'
        $cv.Background = $ib
        [void]$grid.Children.Add($cv)
        return
    }
    # Immagine orizzontale: sfondo sfocato + immagine intera al centro
    $grid.ClipToBounds = $true
    $bg = New-Object Windows.Controls.Border
    $bg.CornerRadius = 10
    $ib = New-Object Windows.Media.ImageBrush -ArgumentList $bmp
    $ib.Stretch = 'UniformToFill'
    $bg.Background = $ib
    $bl = New-Object Windows.Media.Effects.BlurEffect; $bl.Radius = 22
    $bg.Effect = $bl
    [void]$grid.Children.Add($bg)
    $dk = New-Object Windows.Controls.Border
    $dk.CornerRadius = 10; $dk.Background = Brush '#8C09060F'
    [void]$grid.Children.Add($dk)
    $im = New-Object Windows.Controls.Image
    $im.Source = $bmp; $im.Stretch = 'Uniform'; $im.VerticalAlignment = 'Center'
    [void]$grid.Children.Add($im)
}
function New-GameCard($g, $w, $h, $small) {
    $inst = Is-Installed $g
    $b = New-Object Windows.Controls.Button
    $b.Style = $win.Resources['Card']
    $b.Margin = '0,0,10,10'
    $sel = ($script:selected -and $script:selected.Id -eq $g.Id)
    $b.BorderBrush = Brush $(if ($sel) { '#A855F7' } else { '#00000000' })
    $sp = New-Object Windows.Controls.StackPanel
    $grid = New-Object Windows.Controls.Grid
    $grid.Width = $w; $grid.Height = $h

    # Sfondo di riserva: colore + nome, se la copertina non c'e'
    $ph = New-Object Windows.Controls.Border
    $ph.CornerRadius = 10
    $cols = switch ($g.Source) { 'Steam' { '#3B1F6E', '#120A22' } 'Epic' { '#2E2A3F', '#0E0C15' } 'Xbox' { '#1F3B2A', '#0A140E' } 'GOG' { '#4C1D95', '#160A2A' } default { '#5B21B6', '#140A26' } }
    $ph.Background = New-Grad $cols[0] $cols[1]
    $pst = New-Object Windows.Controls.StackPanel
    $pst.VerticalAlignment = 'Center'; $pst.Margin = '10'
    if ($g.Source -eq 'Manuale' -or $g.Source -eq 'GOG') {
        $ic = Get-ExeIcon ([string]$g.Launch)
        if ($ic) { $im = New-Object Windows.Controls.Image; $im.Source = $ic; $im.Width = 40; $im.Height = 40; $im.Margin = '0,0,0,8'; [void]$pst.Children.Add($im) }
    }
    $tn = New-Object Windows.Controls.TextBlock
    $tn.Text = $g.Name; $tn.Foreground = Brush '#F3EEFF'; $tn.FontWeight = 'Bold'; $tn.TextWrapping = 'Wrap'; $tn.TextAlignment = 'Center'
    $tn.FontSize = $(if ($small) { 12 } else { 15 })
    [void]$pst.Children.Add($tn)
    $ph.Child = $pst
    [void]$grid.Children.Add($ph)

    # Copertina vera (Steam)
    $id = Get-SteamAppId $g
    $art = Get-CoverArt $g
    if ($art) {
        $bmp = Get-Bitmap $art.Src $(if ($art.Kind -eq 'portrait') { 300 } else { 460 })
        if ($bmp) { Add-CoverLayers $grid $bmp $art.Kind }
    }
    if ($script:favs.Contains($g.Id)) {
        $st = New-Object Windows.Controls.TextBlock
        $st.Text = [string][char]0x2605; $st.FontFamily = 'Segoe UI Symbol'; $st.Foreground = Brush '#FDE68A'; $st.FontSize = 16
        $st.HorizontalAlignment = 'Right'; $st.VerticalAlignment = 'Top'; $st.Margin = '0,6,8,0'
        [void]$grid.Children.Add($st)
    }
    if (-not $inst) {
        $grid.Opacity = 0.55
        $tag = New-Object Windows.Controls.Border
        $tag.Background = Brush '#CC09060F'; $tag.CornerRadius = 6; $tag.Padding = '6,2'
        $tag.HorizontalAlignment = 'Left'; $tag.VerticalAlignment = 'Bottom'; $tag.Margin = '6'
        $tt = New-Object Windows.Controls.TextBlock; $tt.Text = 'Da installare'; $tt.FontSize = 10; $tt.FontWeight = 'Bold'; $tt.Foreground = Brush '#E9DDFF'
        $tag.Child = $tt
        [void]$grid.Children.Add($tag)
    }
    # Nome e ore: compaiono passando sopra con il mouse
    $i = Get-GameInfo $g
    $ov = New-Object Windows.Controls.Border
    $ov.Tag = 'ov'; $ov.VerticalAlignment = 'Bottom'; $ov.CornerRadius = '0,0,10,10'; $ov.Padding = '10,28,10,10'
    $ob = New-Object Windows.Media.LinearGradientBrush
    $ob.StartPoint = New-Object Windows.Point 0, 0; $ob.EndPoint = New-Object Windows.Point 0, 1
    [void]$ob.GradientStops.Add((New-Object Windows.Media.GradientStop -ArgumentList ([Windows.Media.ColorConverter]::ConvertFromString('#0009060F')), 0.0))
    [void]$ob.GradientStops.Add((New-Object Windows.Media.GradientStop -ArgumentList ([Windows.Media.ColorConverter]::ConvertFromString('#F209060F')), 0.6))
    $ov.Background = $ob
    $os = New-Object Windows.Controls.StackPanel
    $t1 = New-Object Windows.Controls.TextBlock
    $t1.Text = $g.Name; $t1.Foreground = Brush '#FFFFFF'; $t1.FontSize = $(if ($small) { 11 } else { 13 }); $t1.FontWeight = 'SemiBold'
    $t1.TextTrimming = 'CharacterEllipsis'
    [void]$os.Children.Add($t1)
    $t2 = New-Object Windows.Controls.TextBlock
    $t2.Text = $(if ($i.Sec -gt 0) { (Fmt-Hours $i.Sec) + ', ' + (Fmt-Ago $i.Last) } else { $g.Source + ', mai giocato' })
    $t2.FontSize = 10; $t2.Foreground = Brush '#C4B5FD'; $t2.TextTrimming = 'CharacterEllipsis'
    [void]$os.Children.Add($t2)
    $ov.Child = $os
    $ov.Opacity = 0
    [void]$grid.Children.Add($ov)
    [void]$sp.Children.Add($grid)
    $b.Content = $sp
    $b.Tag = $g
    $b.ToolTip = $g.Name
    $b.Add_Click({ param($s, $e) Select-Game $s.Tag })
    $b.Add_MouseEnter({ param($s, $e) foreach ($c in $s.Content.Children[0].Children) { if ($c.Tag -eq 'ov') { $c.Opacity = 1 } } })
    $b.Add_MouseLeave({ param($s, $e) foreach ($c in $s.Content.Children[0].Children) { if ($c.Tag -eq 'ov') { $c.Opacity = 0 } } })

    # Menu con il tasto destro
    $cm = New-Object Windows.Controls.ContextMenu
    $items = @(
        @{ T = $(if ($inst) { 'Gioca (ottimizzato)' } else { 'Installa' }); A = { param($s, $e) Select-Game $s.Tag; Start-Game $s.Tag $true } },
        @{ T = $(if ($script:favs.Contains($g.Id)) { 'Togli dai preferiti' } else { 'Aggiungi ai preferiti' }); A = { param($s, $e) Toggle-Fav $s.Tag } },
        @{ T = 'Apri cartella'; A = { param($s, $e) Open-GameFolder $s.Tag } }
    )
    if ($id) { $items += @{ T = 'Pagina del negozio'; A = { param($s, $e) Open-Uri ("steam://store/" + (Get-SteamAppId $s.Tag)) 'Steam' } } }
    if ($g.Source -eq 'Manuale') { $items += @{ T = 'Rimuovi da Stellar'; A = { param($s, $e) Remove-Manual $s.Tag } } }
    foreach ($it in $items) {
        $mi = New-Object Windows.Controls.MenuItem
        $mi.Header = $it.T; $mi.Tag = $g
        $mi.Add_Click($it.A)
        [void]$cm.Items.Add($mi)
    }
    $b.ContextMenu = $cm
    return $b
}


function Render-Recent {
    $wpRecent.Children.Clear()
    $all = @($script:Library | ForEach-Object {
        $i = Get-GameInfo $_
        [pscustomobject]@{ G = $_; Last = $i.Last; Sec = $i.Sec }
    })
    $items = @($all | Where-Object { $_.Last } | Sort-Object Last -Descending | Select-Object -First 8)
    foreach ($it in $items) { [void]$wpRecent.Children.Add((New-GameCard $it.G 112 168 $true)) }
    $lblNoRecent.Visibility = $(if ($items.Count -gt 0) { 'Collapsed' } else { 'Visible' })

    # Attività recente (pannello a destra della libreria)
    $spActivity.Children.Clear()
    foreach ($it in ($items | Select-Object -First 7)) {
        $bt = New-Object Windows.Controls.Button
        $bt.Style = $win.Resources['Nav']; $bt.Height = 48; $bt.Margin = '-8,0,0,2'; $bt.Tag = $it.G
        $st = New-Object Windows.Controls.StackPanel
        $a1 = New-Object Windows.Controls.TextBlock; $a1.Text = $it.G.Name; $a1.Foreground = Brush '#FFFFFF'; $a1.FontSize = 12; $a1.FontWeight = 'SemiBold'; $a1.TextTrimming = 'CharacterEllipsis'; $a1.MaxWidth = 190
        $a2 = New-Object Windows.Controls.TextBlock; $a2.Text = (Fmt-Ago $it.Last).Substring(0,1).ToUpper() + (Fmt-Ago $it.Last).Substring(1) + ", " + (Fmt-Hours $it.Sec); $a2.Foreground = Brush '#9D8FC0'; $a2.FontSize = 11; $a2.FontWeight = 'Normal'
        [void]$st.Children.Add($a1); [void]$st.Children.Add($a2)
        $bt.Content = $st
        $bt.Add_Click({ param($s, $e) Select-Game $s.Tag })
        [void]$spActivity.Children.Add($bt)
    }
    if ($items.Count -eq 0) {
        $tx = New-Object Windows.Controls.TextBlock; $tx.Text = "Ancora nessuna partita."; $tx.Foreground = Brush '#6E6290'; $tx.FontSize = 12
        [void]$spActivity.Children.Add($tx)
    }

    # Numeri della Home
    $lblStatGames.Text = [string]@($script:Library | Where-Object { Is-Installed $_ }).Count
    $tot = ($all | Measure-Object -Property Sec -Sum).Sum
    $lblStatHours.Text = ("{0:N0} h" -f ($tot / 3600))

    # Carosello: gioco scelto, preferiti e recenti
    $list = New-Object System.Collections.Generic.List[object]
    $ids = @{}
    foreach ($g in @($script:selected) + @($script:Library | Where-Object { $script:favs.Contains($_.Id) }) + @($items | ForEach-Object { $_.G })) {
        if ($g -and -not $ids.ContainsKey($g.Id) -and $list.Count -lt 6) { $ids[$g.Id] = $true; $list.Add($g) }
    }
    if ($script:heroList) {
        # se il gioco scelto era già nel carosello, tengo l'ordine di prima
        $old = @($script:heroList | Where-Object { $_ -and $ids.ContainsKey($_.Id) })
        if ($old.Count -eq $list.Count) { $list = New-Object System.Collections.Generic.List[object]; foreach ($o in $old) { $list.Add($o) } }
    }
    $script:heroList = @($list)
    $heroDots.Children.Clear()
    foreach ($g in $script:heroList) {
        $d = New-Object Windows.Controls.Border
        $on = ($script:selected -and $g.Id -eq $script:selected.Id)
        $d.Width = $(if ($on) { 22 } else { 8 }); $d.Height = 6; $d.CornerRadius = 3; $d.Margin = '3,0,3,0'
        $d.Background = Brush $(if ($on) { '#A855F7' } else { '#3B2A66' })
        [void]$heroDots.Children.Add($d)
    }
    $vis = $(if ($script:heroList.Count -gt 1) { 'Visible' } else { 'Collapsed' })
    $heroPrev.Visibility = $vis; $heroNext.Visibility = $vis
}
# Cielo stellato nel riquadro del gioco: disegnato una volta, sempre uguale
function Draw-Stars {
    $heroStars.Children.Clear()
    $w = $heroStars.ActualWidth; $h = $heroStars.ActualHeight
    if ($w -lt 50) { return }
    $rnd = New-Object System.Random 7
    for ($k = 0; $k -lt 110; $k++) {
        $x = $rnd.NextDouble(); $y = $rnd.NextDouble()
        # più fitte a destra, dove l'immagine è più scura
        $x = [math]::Sqrt($x)
        $d = 0.8 + 2.2 * [math]::Pow($rnd.NextDouble(), 3)
        $e = New-Object Windows.Shapes.Ellipse
        $e.Width = $d; $e.Height = $d
        $e.Fill = Brush $(if ($rnd.NextDouble() -lt 0.25) { '#E9D5FF' } else { '#FFFFFF' })
        $e.Opacity = 0.25 + 0.65 * $rnd.NextDouble()
        [Windows.Controls.Canvas]::SetLeft($e, $x * $w); [Windows.Controls.Canvas]::SetTop($e, $y * $h)
        [void]$heroStars.Children.Add($e)
    }
    # una sola stella più grande, con alone
    $big = New-Object Windows.Shapes.Ellipse
    $big.Width = 5; $big.Height = 5; $big.Fill = Brush '#FFFFFF'
    $gl = New-Object Windows.Media.Effects.DropShadowEffect
    $gl.Color = [Windows.Media.ColorConverter]::ConvertFromString('#C084FC'); $gl.BlurRadius = 18; $gl.ShadowDepth = 0; $gl.Opacity = 1
    $big.Effect = $gl
    [Windows.Controls.Canvas]::SetLeft($big, $w * 0.86); [Windows.Controls.Canvas]::SetTop($big, $h * 0.18)
    [void]$heroStars.Children.Add($big)
}
function Move-Hero($dir) {
    $l = @($script:heroList)
    if ($l.Count -lt 2) { return }
    $i = 0
    for ($k = 0; $k -lt $l.Count; $k++) { if ($script:selected -and $l[$k].Id -eq $script:selected.Id) { $i = $k } }
    $n = ($i + $dir + $l.Count) % $l.Count
    Select-Game $l[$n]
}
function Click-Btn($b) { $b.RaiseEvent((New-Object Windows.RoutedEventArgs ([Windows.Controls.Primitives.ButtonBase]::ClickEvent))) }
function Update-Account {
    $nm = $(if ($script:steamLinked -and $script:steamName) { $script:steamName } else { 'Giocatore' })
    $lblAccName.Text = $nm
    $lblAvatar.Text = $nm.Substring(0, 1).ToUpper()
    $lblAccState.Text = $(if ($script:steamLinked) { 'Steam collegato' } else { 'Steam non collegato' })
    $dotOnline.Fill = Brush $(if ($script:steamLinked) { '#22C55E' } else { '#6B7280' })
}
# Ottimizzazioni rapide nella Home: interruttori collegati a quelli della pagina Ottimizzazioni
function Build-QuickOpt {
    $spQuickOpt.Children.Clear()
    $defs = @(
        @('chkPower', 'Piano energetico al massimo'), @('chkGameMode', 'Modalità Gioco di Windows'),
        @('chkClose', 'Chiudi i programmi inutili'), @('chkRam', 'Libera la RAM'),
        @('chkDvr', 'Niente registrazione Game Bar'), @('chkMouse', 'Mouse senza accelerazione')
    )
    foreach ($d in $defs) {
        $orig = Get-Variable -Name $d[0] -ValueOnly
        $gr = New-Object Windows.Controls.Grid
        $gr.Margin = '0,0,0,10'
        $tb = New-Object Windows.Controls.TextBlock
        $tb.Text = $d[1]; $tb.Foreground = Brush '#E9DDFF'; $tb.FontSize = 13; $tb.VerticalAlignment = 'Center'
        [void]$gr.Children.Add($tb)
        $sw = New-Object Windows.Controls.CheckBox
        $sw.Style = $win.Resources['Switch']; $sw.HorizontalAlignment = 'Right'; $sw.Tag = $d[0]
        $bind = New-Object Windows.Data.Binding 'IsChecked'
        $bind.Source = $orig; $bind.Mode = 'TwoWay'
        [void]$sw.SetBinding([Windows.Controls.Primitives.ToggleButton]::IsCheckedProperty, $bind)
        $sw.Add_Click({ param($s, $e)
            if ($s.Tag -eq 'chkMouse') { Set-MouseAccel ([bool]$chkMouse.IsChecked) }
            Save-Settings; Update-Score
        })
        [void]$gr.Children.Add($sw)
        [void]$spQuickOpt.Children.Add($gr)
    }
}

function Open-Uri($u, $what) { try { Start-Process $u } catch { Log "$what non trovato su questo PC." } }
function Open-GameFolder($g) {
    if ($g -and $g.Dir -and (Test-Path ([string]$g.Dir))) { Start-Process explorer.exe ([string]$g.Dir) }
    else { Log "Cartella del gioco non trovata." }
}
function Remove-Manual($g) {
    if ($g -and $g.Source -eq 'Manuale') {
        $script:manual = @(@($script:manual) | Where-Object { $_ -and $_.Id -ne $g.Id })
        Save-Library; Rebuild-Library
        if ($script:selected -and $script:selected.Id -eq $g.Id) { $script:selected = $BuiltIn }
        Render-Library; Render-Recent
        Log "Gioco rimosso: $($g.Name)"
    } else { Log "Si possono rimuovere solo i giochi aggiunti a mano." }
}
function Uninstall-Game($g) {
    if (-not $g) { return }
    $id = Get-SteamAppId $g
    switch ($g.Source) {
        'Steam'   { Open-Uri "steam://uninstall/$id" 'Steam' }
        'Epic'    { Open-Uri 'com.epicgames.launcher://library' 'Epic Games'; Log "In Epic: tre puntini sul gioco, poi Disinstalla." }
        'Manuale' { Remove-Manual $g }
        default   { Open-Uri 'ms-settings:appsfeatures' 'Impostazioni'; Log "Cerca il gioco nell'elenco e premi Disinstalla." }
    }
}
function Update-GameActions($g) {
    if (-not $g) { return }
    $inst = Is-Installed $g
    $isSteam = [bool](Get-SteamAppId $g)
    $btnFav.Content = $(if ($script:favs.Contains($g.Id)) { [string][char]0x2605 } else { [string][char]0x2606 })
    $btnStart.Content = $(if ($inst) { [string][char]0x25B6 + "  Avvia ottimizzato" } else { "Installa con Steam" })
    $btnPlain.Visibility = $(if ($inst) { 'Visible' } else { 'Collapsed' })
    $btnGFolder.Visibility = $(if ($inst -and $g.Dir) { 'Visible' } else { 'Collapsed' })
    $btnGVerify.Visibility = $(if ($inst -and $isSteam) { 'Visible' } else { 'Collapsed' })
    $btnGStore.Visibility = $(if ($isSteam) { 'Visible' } else { 'Collapsed' })
    $btnGUninstall.Visibility = $(if ($inst) { 'Visible' } else { 'Collapsed' })
    $btnGUninstall.Content = $(if ($g.Source -eq 'Manuale') { 'Rimuovi da Stellar' } else { 'Disinstalla' })
    # Immagine grande del gioco sullo sfondo
    $hero = $null
    $hsrc = Get-HeroArt $g
    if ($hsrc) { $hero = Get-Bitmap $hsrc 1400 }
    if ($hero) {
        $ib = New-Object Windows.Media.ImageBrush -ArgumentList $hero
        $ib.Stretch = 'UniformToFill'; $ib.AlignmentX = 'Right'
        $heroBg.Background = $ib
    } else { $heroBg.Background = New-Grad '#4C1D95' '#0B0714' }
}

function Render-Library {
    $wpGames.Children.Clear()
    $q = $txtSearch.Text.Trim()
    $f = $script:filter
    $items = @($script:Library | Where-Object {
        $g = $_
        $ok = $true
        if ($f -eq 'Preferiti') { $ok = $script:favs.Contains($g.Id) }
        elseif ($f -eq 'Installati') { $ok = (Is-Installed $g) }
        elseif ($f -ne 'Tutti') { $ok = ($g.Source -eq $f) }
        $ok -and (-not $q -or $g.Name -like "*$q*")
    } | ForEach-Object {
        $i = Get-GameInfo $_
        [pscustomobject]@{ G = $_; Sec = $i.Sec; Last = $(if ($i.Last) { $i.Last } else { [datetime]::MinValue })
                           Inst = (Is-Installed $_); Fav = $script:favs.Contains($_.Id); Name = $_.Name }
    })
    $order = @(@{ Expression = 'Inst'; Descending = $true })
    switch ($script:sort) {
        'Recenti' { $order += @{ Expression = 'Last'; Descending = $true } }
        'Ore'     { $order += @{ Expression = 'Sec';  Descending = $true } }
        default   { $order += @{ Expression = 'Fav';  Descending = $true } }
    }
    $order += @{ Expression = 'Name'; Descending = $false }
    $items = @($items | Sort-Object -Property $order)
    foreach ($it in $items) {
        if ($script:view -eq 'list') { [void]$wpGames.Children.Add((New-GameRow $it.G)) }
        else { [void]$wpGames.Children.Add((New-GameCard $it.G 156 234 $false)) }
    }
    $nInst = @($script:Library | Where-Object { Is-Installed $_ }).Count
    $lblLibInfo.Text = ("{0} giochi mostrati su {2}, di cui {1} installati." -f $items.Count, $nInst, @($script:Library).Count)
    foreach ($fb in @($fAll, $fFav, $fInst, $fSteam, $fEpic, $fXbox, $fGog, $fManual)) {
        $act = ($fb.Tag -eq $script:filter)
        $fb.Foreground = Brush $(if ($act) { '#FFFFFF' } else { '#9D8FC0' })
        $fb.BorderBrush = Brush $(if ($act) { '#A855F7' } else { '#00000000' })
    }
    foreach ($sb in @($sName, $sRecent, $sHours)) { $sb.Background = Brush $(if ($sb.Tag -eq $script:sort) { '#7C3AED' } else { '#24193A' }) }
    foreach ($vb in @($vGrid, $vList)) { $vb.Background = Brush $(if ($vb.Tag -eq $script:view) { '#7C3AED' } else { '#24193A' }) }
}
# Riga per la vista a elenco
function New-GameRow($g) {
    $inst = Is-Installed $g
    $i = Get-GameInfo $g
    $b = New-Object Windows.Controls.Button
    $b.Style = $win.Resources['Card']
    $b.Margin = '0,0,0,6'
    $b.Width = [math]::Max(640, $wpGames.ActualWidth - 12)
    $sel = ($script:selected -and $script:selected.Id -eq $g.Id)
    $b.BorderBrush = Brush $(if ($sel) { '#A855F7' } else { '#00000000' })
    $bd = New-Object Windows.Controls.Border
    $bd.Background = Brush '#130E1F'; $bd.CornerRadius = 10; $bd.Padding = '8'
    $gr = New-Object Windows.Controls.Grid
    foreach ($w in @('124', '*', '200', 'Auto')) {
        $cd = New-Object Windows.Controls.ColumnDefinition
        $cd.Width = $(if ($w -eq '*') { New-Object Windows.GridLength 1, 'Star' } elseif ($w -eq 'Auto') { [Windows.GridLength]::Auto } else { New-Object Windows.GridLength ([double]$w) })
        [void]$gr.ColumnDefinitions.Add($cd)
    }
    $th = New-Object Windows.Controls.Grid
    $th.Width = 112; $th.Height = 52; $th.HorizontalAlignment = 'Left'; $th.ClipToBounds = $true
    $ph = New-Object Windows.Controls.Border
    $ph.CornerRadius = 8; $ph.Background = New-Grad '#4C1D95' '#140A26'
    [void]$th.Children.Add($ph)
    $art = Get-CoverArt $g
    if ($art) {
        $bmp = Get-Bitmap $art.Src $(if ($art.Kind -eq 'portrait') { 300 } else { 460 })
        if ($bmp) {
            $cv = New-Object Windows.Controls.Border
            $cv.CornerRadius = 8
            $ib = New-Object Windows.Media.ImageBrush -ArgumentList $bmp
            $ib.Stretch = 'UniformToFill'
            $cv.Background = $ib
            [void]$th.Children.Add($cv)
        }
    }
    if (-not $inst) { $th.Opacity = 0.5 }
    [void]$gr.Children.Add($th)
    $sp = New-Object Windows.Controls.StackPanel
    $sp.VerticalAlignment = 'Center'
    [Windows.Controls.Grid]::SetColumn($sp, 1)
    $t1 = New-Object Windows.Controls.TextBlock
    $t1.Text = $(if ($script:favs.Contains($g.Id)) { [string][char]0x2605 + '  ' + $g.Name } else { $g.Name })
    $t1.Foreground = Brush '#FFFFFF'; $t1.FontSize = 14; $t1.FontWeight = 'SemiBold'; $t1.TextTrimming = 'CharacterEllipsis'
    $t2 = New-Object Windows.Controls.TextBlock
    $t2.Text = $g.Source + $(if ($inst) { '' } else { ', da installare' })
    $t2.Foreground = Brush '#9D8FC0'; $t2.FontSize = 12
    [void]$sp.Children.Add($t1); [void]$sp.Children.Add($t2)
    [void]$gr.Children.Add($sp)
    $t3 = New-Object Windows.Controls.TextBlock
    $t3.Text = $(if ($i.Sec -gt 0) { (Fmt-Hours $i.Sec) + ', ' + (Fmt-Ago $i.Last) } else { 'mai giocato' })
    $t3.Foreground = Brush '#C4B5FD'; $t3.FontSize = 12; $t3.VerticalAlignment = 'Center'
    [Windows.Controls.Grid]::SetColumn($t3, 2)
    [void]$gr.Children.Add($t3)
    $pb = New-Object Windows.Controls.Button
    $pb.Style = $win.Resources['Btn']
    $pb.Content = $(if ($inst) { [string][char]0x25B6 + '  Gioca' } else { 'Installa' })
    $pb.Background = Brush $(if ($inst) { '#A855F7' } else { '#2A1B47' })
    $pb.FontSize = 12; $pb.Padding = '18,7'; $pb.VerticalAlignment = 'Center'; $pb.Tag = $g
    $pb.Add_Click({ param($s, $e) $e.Handled = $true; Select-Game $s.Tag; Start-Game $s.Tag $true })
    [Windows.Controls.Grid]::SetColumn($pb, 3)
    [void]$gr.Children.Add($pb)
    $bd.Child = $gr
    $b.Content = $bd
    $b.Tag = $g
    $b.Add_Click({ param($s, $e) Select-Game $s.Tag })
    return $b
}

function Select-Game($g) {
    if (-not $g) { return }
    $script:selected = $g
    $lblGameName.Text = $g.Name
    $lblGameSrc.Text  = $g.Source + $(if (Is-Installed $g) { '' } else { ', da installare' })
    Show-Total
    Update-GameActions $g
    Save-Settings
    Show-Panel 'Home'
    Render-Recent
    $lblToast.Text = "Selezionato: " + $g.Name
}

# ---------- Funzioni di sistema ----------
function Get-ActivePlan {
    [regex]::Match((powercfg /getactivescheme | Out-String), '[a-fA-F0-9]{8}-[a-fA-F0-9\-]{27}').Value.ToLower()
}
function Get-PlanList {
    @([regex]::Matches((powercfg /list | Out-String), '[a-fA-F0-9]{8}-[a-fA-F0-9\-]{27}') | ForEach-Object { $_.Value.ToLower() })
}
# Trova un piano "prestazioni" che esiste davvero su questo PC (molti portatili hanno solo "Bilanciato").
function Find-PerfPlan {
    $list = Get-PlanList
    foreach ($g in @($script:perfPlan, $PlanUltimate, $PlanHigh)) { if ($g -and ($list -contains $g)) { return $g } }
    # Non c'e': provo a crearlo copiando il modello di Windows (una volta sola, poi lo ricordo nelle impostazioni)
    foreach ($tpl in @($PlanHigh, $PlanUltimate)) {
        $out = powercfg /duplicatescheme $tpl 2>$null | Out-String
        $g = [regex]::Match($out, '[a-fA-F0-9]{8}-[a-fA-F0-9\-]{27}').Value.ToLower()
        if ($g -and ((Get-PlanList) -contains $g)) { $script:perfPlan = $g; Save-Settings; return $g }
    }
    return $null
}
function Set-PerfPower {
    $script:oldPlan = $null
    $before = Get-ActivePlan
    $target = Find-PerfPlan
    if (-not $target) { Log "Piano energetico: questo PC non ha un piano Prestazioni elevate, resta quello attuale."; return }
    if ($before -eq $target) { Log "Piano energetico: già su Prestazioni elevate."; return }
    powercfg /setactive $target 2>$null
    if ((Get-ActivePlan) -eq $target) { $script:oldPlan = $before; Log "Piano energetico: Prestazioni elevate" }
    else { Log "Piano energetico: Windows non ha permesso il cambio, resta quello attuale." }
}
function Restore-Power {
    if ($script:oldPlan) { powercfg /setactive $script:oldPlan 2>$null; $script:oldPlan = $null; Log "Piano energetico ripristinato." }
}

function Trim-Ram {
    $skip = @("explorer", "dwm", "System", "Idle", "csrss", "winlogon", "powershell")
    if ($script:cur -and $script:cur.Process) { $skip += $script:cur.Process }
    $count = 0
    Get-Process | Where-Object { $skip -notcontains $_.ProcessName -and $_.WorkingSet64 -gt 50MB } | ForEach-Object {
        try { [void][Win.Mem]::EmptyWorkingSet($_.Handle); $count++ } catch {}
    }
    return $count
}

function Disable-GameDvr {
    try {
        $k1 = 'HKCU:\System\GameConfigStore'
        if (-not (Test-Path $k1)) { New-Item $k1 -Force | Out-Null }
        Set-ItemProperty $k1 -Name GameDVR_Enabled -Value 0 -Type DWord
        $k2 = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR'
        if (-not (Test-Path $k2)) { New-Item $k2 -Force | Out-Null }
        Set-ItemProperty $k2 -Name AppCaptureEnabled -Value 0 -Type DWord
        Log "Registrazione Game Bar: disattivata"
    } catch { Log "Registrazione Game Bar non modificabile." }
}

function Get-GpuInfo {
    try {
        $exe = (Get-Command nvidia-smi -ErrorAction SilentlyContinue).Source
        if (-not $exe) {
            $alt = Join-Path $env:ProgramFiles "NVIDIA Corporation\NVSMI\nvidia-smi.exe"
            if (Test-Path $alt) { $exe = $alt }
        }
        if (-not $exe) { return $null }
        $o = & $exe --query-gpu=utilization.gpu,temperature.gpu,memory.used,memory.total --format=csv,noheader,nounits 2>$null
        $v = (($o | Select-Object -First 1) -split ',\s*')
        return @{ Util = [int]$v[0]; Temp = [int]$v[1]; Used = [int]$v[2]; Total = [int]$v[3] }
    } catch { return $null }
}

# Arco degli indicatori rotondi (0-100%)
function Set-Arc($p, $pct, $size, $th) {
    $v = [math]::Max(0.0, [math]::Min(99.99, [double]$pct))
    $r = ($size - $th) / 2.0; $c = $size / 2.0
    $a = 2 * [math]::PI * $v / 100.0
    $x2 = $c + $r * [math]::Sin($a); $y2 = $c - $r * [math]::Cos($a)
    $large = $(if ($v -gt 50) { 1 } else { 0 })
    $inv = [Globalization.CultureInfo]::InvariantCulture
    if ($v -le 0.01) { $p.Data = $null; return }
    $p.Data = [Windows.Media.Geometry]::Parse([string]::Format($inv, "M {0},{1} A {2},{2} 0 {3} 1 {4},{5}", $c, ($c - $r), $r, $large, $x2, $y2))
}
# Grafico della CPU
function Add-CpuPoint($v) {
    $script:cpuHist.Add([double]$v)
    while ($script:cpuHist.Count -gt 60) { $script:cpuHist.RemoveAt(0) }
    $w = $cvCpu.ActualWidth; $h = $cvCpu.ActualHeight
    if ($w -lt 10 -or $h -lt 10) { return }
    $n = $script:cpuHist.Count
    $pts = New-Object Windows.Media.PointCollection
    $fill = New-Object Windows.Media.PointCollection
    $step = $w / 59.0
    $x0 = $w - ($n - 1) * $step
    [void]$fill.Add((New-Object Windows.Point $x0, $h))
    for ($i = 0; $i -lt $n; $i++) {
        $pt = New-Object Windows.Point ($x0 + $i * $step), ($h - 4 - ($h - 8) * $script:cpuHist[$i] / 100.0)
        [void]$pts.Add($pt); [void]$fill.Add($pt)
    }
    [void]$fill.Add((New-Object Windows.Point $w, $h))
    $polyCpu.Points = $pts
    $polyCpuFill.Points = $fill
}
# Punteggio: quante ottimizzazioni sono accese
function Update-Score {
    $all = @($chkPower, $chkClose, $chkLower, $chkRam, $chkGameMode, $chkDvr, $chkMouse, $chkTransp, $chkAnim)
    $on = @($all | Where-Object { $_.IsChecked }).Count
    $pct = [int](100 * $on / $all.Count)
    Set-Arc $arcScore $pct 56 6
    $lblScore.Text = "$pct%"
    $lblStatOpt.Text = "$on / $($all.Count)"
    $who = $(if ($script:steamName) { ", " + $script:steamName } else { "" })
    $lblWelcome.Text = "Bentornato$who"
    $lblWelcomeSub.Text = $(if ($pct -ge 70) { "Il PC è pronto per giocare: $on ottimizzazioni su $($all.Count) sono attive." }
                             else { "Puoi spremere di più il PC: attiva altre ottimizzazioni dalla pagina Ottimizzazioni." })
}

# ---------- Regolazioni di Windows (si tolgono spegnendo l'interruttore) ----------
$TranspKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'
function Get-MouseAccelOff { $m = New-Object int[] 3; [void][Win.Spi]::Arr(3, 0, $m, 0); return ($m[2] -eq 0) }
function Set-MouseAccel($off) {
    $m = $(if ($off) { [int[]](0, 0, 0) } else { [int[]](6, 10, 1) })
    [void][Win.Spi]::Arr(4, 0, $m, 3)
    Log $(if ($off) { "Accelerazione del mouse: disattivata" } else { "Accelerazione del mouse: come prima" })
}
function Get-AnimOff { $b = $true; [void][Win.Spi]::GetBool(0x1042, 0, [ref]$b, 0); return (-not $b) }
function Set-Anim($off) {
    [void][Win.Spi]::Ptr(0x1043, 0, [IntPtr][int](-not $off), 3)
    Log $(if ($off) { "Animazioni di Windows: ridotte" } else { "Animazioni di Windows: come prima" })
}
function Get-TranspOff { try { return ((Get-ItemProperty $TranspKey -Name EnableTransparency -ErrorAction Stop).EnableTransparency -eq 0) } catch { return $false } }
function Set-Transp($off) {
    try {
        Set-ItemProperty $TranspKey -Name EnableTransparency -Value $(if ($off) { 0 } else { 1 }) -Type DWord
        Log $(if ($off) { "Trasparenze di Windows: disattivate" } else { "Trasparenze di Windows: come prima" })
    } catch { Log "Trasparenze non modificabili." }
}

function Update-Stats {
    # Mentre giochi il launcher non misura nulla: aggiorna solo il cronometro.
    if ($script:state -ne 'running') {
        $script:tick++
        try {
            $cpu = [int]((Get-CimInstance Win32_Processor | Measure-Object -Property LoadPercentage -Average).Average)
            $os  = Get-CimInstance Win32_OperatingSystem
            $tot = $os.TotalVisibleMemorySize; $free = $os.FreePhysicalMemory
            Set-Arc $arcCpu $cpu 80 8; $lblCpu.Text = "$cpu%"
            Add-CpuPoint $cpu
            $ramPct = [int](100 * ($tot - $free) / $tot)
            Set-Arc $arcRam $ramPct 80 8; $lblRam.Text = "$ramPct%"
            $lblRamSub.Text = ("{0:N1} / {1:N1} GB" -f (($tot - $free) / 1MB), ($tot / 1MB))
        } catch {}
        if ($script:tick % 2 -eq 1) {
            $g = Get-GpuInfo
            if ($g) {
                Set-Arc $arcGpu $g.Util 80 8; $lblGpu.Text = "$($g.Util)%"
                $lblGpuSub.Text = ("{0}°C, VRAM {1:N1}/{2:N1} GB" -f $g.Temp, ($g.Used / 1024), ($g.Total / 1024))
            } else { Set-Arc $arcGpu 0 80 8; $lblGpu.Text = "N/D"; $lblGpuSub.Text = "solo schede NVIDIA" }
        }
    }
    if ($script:sessionStart) {
        $span = (Get-Date) - $script:sessionStart
        $lblSession.Text = ("{0:00}:{1:00}:{2:00}" -f [int][math]::Floor($span.TotalHours), $span.Minutes, $span.Seconds)
    }
}

function Refresh-Top {
    $lines = Get-Process | Sort-Object WorkingSet64 -Descending | Select-Object -First 8 | ForEach-Object {
        "{0,-26}{1,8:N0} MB" -f $_.ProcessName, ($_.WorkingSet64 / 1MB)
    }
    $txtTop.Text = ($lines -join "`r`n")
}

function Refresh-Sys {
    $script:sysLoaded = $true
    $L = New-Object System.Collections.Generic.List[string]
    try {
        $cpu = Get-CimInstance Win32_Processor | Select-Object -First 1
        $L.Add("Processore    : " + $cpu.Name.Trim())
        $L.Add(("Core / thread : {0} / {1}" -f $cpu.NumberOfCores, $cpu.NumberOfLogicalProcessors))
    } catch { $L.Add("Processore    : non leggibile") }
    try { $L.Add("Scheda video  : " + ((Get-CimInstance Win32_VideoController).Name -join " + ")) } catch {}
    try {
        $mods = @(Get-CimInstance Win32_PhysicalMemory)
        $totGb = ($mods | Measure-Object -Property Capacity -Sum).Sum / 1GB
        $L.Add(("RAM           : {0:N0} GB in {1} moduli ({2} MHz)" -f $totGb, $mods.Count, $mods[0].Speed))
        if ($mods.Count -lt 2) { $L.Add("                 Un solo modulo = single channel, più lento. Due moduli uguali aiutano molto.") }
        if ($totGb -lt 15)     { $L.Add("                 Con meno di 16 GB Battlefield 6 può andare a scatti.") }
    } catch {}
    try { Get-PhysicalDisk | ForEach-Object { $L.Add(("Disco         : {0} ({1})" -f $_.FriendlyName, $_.MediaType)) } } catch {}
    try { $o = Get-CimInstance Win32_OperatingSystem; $L.Add("Windows       : " + $o.Caption + " (build " + $o.BuildNumber + ")") } catch {}
    try {
        $sb = Confirm-SecureBootUEFI -ErrorAction Stop
        $L.Add("Secure Boot   : " + $(if ($sb) { "attivo" } else { "NON attivo (Battlefield 6 lo richiede)" }))
    } catch { $L.Add("Secure Boot   : non verificabile da qui (serve avviare come amministratore)") }
    $txtSys.Text = ($L -join "`r`n")
}

function Test-PingHost($h) {
    $p = New-Object System.Net.NetworkInformation.Ping
    $ok = 0; $sum = 0
    for ($i = 0; $i -lt 3; $i++) {
        try { $r = $p.Send($h, 800); if ($r.Status -eq 'Success') { $ok++; $sum += $r.RoundtripTime } } catch {}
    }
    if ($ok -eq 0) { return "$h : nessuna risposta" }
    return ("{0} : {1:N0} ms ({2}/3 risposte)" -f $h, ($sum / $ok), $ok)
}

# ---------- LED e badge ----------
function Init-Led {
    $br = New-Object Windows.Media.LinearGradientBrush
    $br.StartPoint = New-Object Windows.Point 0, 0
    $br.EndPoint   = New-Object Windows.Point 1, 1
    $stops = @(@('#A855F7', 0.0), @('#6366F1', 0.33), @('#EC4899', 0.66), @('#A855F7', 1.0))
    foreach ($s in $stops) {
        $c = [Windows.Media.ColorConverter]::ConvertFromString($s[0])
        [void]$br.GradientStops.Add((New-Object Windows.Media.GradientStop -ArgumentList $c, ([double]$s[1])))
    }
    $script:ledRot = New-Object Windows.Media.RotateTransform -ArgumentList 0, 0.5, 0.5
    $br.RelativeTransform = $script:ledRot
    $ledBorder.BorderBrush = $br
}
function Update-Led {
    if ($chkLed.IsChecked -and $script:state -ne 'running' -and $win.WindowState -ne 'Minimized') { $ledTimer.Start() } else { $ledTimer.Stop() }
}
function Update-Badge {
    switch ($script:state) {
        'running' { $lblBadge.Text = 'In gioco';  $badge.Background = Brush '#E91916' }
        'idle'    { $lblBadge.Text = 'Pronto';    $badge.Background = Brush '#2A2140' }
        default   { $lblBadge.Text = 'Avvio...';  $badge.Background = Brush '#B7791F' }
    }
}
function Set-State($s) { $script:state = $s; Update-Badge; Update-Led }

# ---------- Navigazione ----------
$panels = @{ Home = $pnlHome; Lib = $pnlLib; Opt = $pnlOpt; Tools = $pnlTools; Cloud = $pnlCloud; Sys = $pnlSys }
$navs   = @{ Home = $navHome; Lib = $navLib; Opt = $navOpt; Tools = $navTools; Cloud = $navCloud; Sys = $navSys }
$pills  = @{ Home = $pillHome; Lib = $pillLib; Opt = $pillOpt; Tools = $pillTools; Cloud = $pillCloud; Sys = $pillSys }
$titles = @{ Home = "Home"; Lib = "Libreria"; Opt = "Ottimizzazioni"; Tools = "Strumenti"; Cloud = "Cloud e collegamenti"; Sys = "Il tuo PC" }

function Show-Panel($k) {
    foreach ($key in @($panels.Keys)) {
        if ($key -eq $k) {
            $panels[$key].Visibility = 'Visible'; $pills[$key].Visibility = 'Visible'
            $navs[$key].Background = Brush '#2A1B47'; $navs[$key].Foreground = Brush '#FFFFFF'; $navs[$key].Tag = 'active'
        } else {
            $panels[$key].Visibility = 'Collapsed'; $pills[$key].Visibility = 'Collapsed'
            $navs[$key].Background = Brush '#00000000'; $navs[$key].Foreground = Brush '#B9AED3'; $navs[$key].Tag = ''
        }
    }
    $lblTitle.Text = $titles[$k]
    if ($k -eq 'Sys' -and -not $script:sysLoaded) { Refresh-Sys }
    if ($k -eq 'Tools') { Refresh-Top }
    if ($k -eq 'Lib') {
        if (-not $script:libShown) {
            $script:libShown = $true
            if (-not (Test-Path $LibFile)) { Render-Library; Scan-Library } else { Render-Library }
        } else { Render-Library }
    }
}

# ---------- Avvio dei giochi ----------
function Find-GameProcess($g) {
    if ($g.Process) {
        $p = Get-Process -Name $g.Process -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($p) { return $p }
    }
    if ($g.Dir) {
        $d = ([string]$g.Dir).TrimEnd('\') + '\'
        foreach ($p in (Get-Process -ErrorAction SilentlyContinue)) {
            try { if ($p.Path -and $p.Path.StartsWith($d, [StringComparison]::OrdinalIgnoreCase)) { return $p } } catch {}
        }
    }
    return $null
}

function Invoke-GameLaunch($g) {
    try {
        if (([string]$g.Launch) -match '^[A-Za-z][A-Za-z0-9.+\-]*://' -or ([string]$g.Launch) -like 'shell:*') { Start-Process $g.Launch }
        else { Start-Process -FilePath $g.Launch -WorkingDirectory (Split-Path $g.Launch) }
    } catch { Log "Errore nell'avvio: $_" }
}

function Run-Optimizations {
    if ($chkPower.IsChecked) { Set-PerfPower }

    if ($chkGameMode.IsChecked) {
        try {
            $k = 'HKCU:\Software\Microsoft\GameBar'
            if (-not (Test-Path $k)) { New-Item $k -Force | Out-Null }
            Set-ItemProperty $k -Name AutoGameModeEnabled -Value 1 -Type DWord
            Log "Modalità Gioco di Windows: attiva"
        } catch { Log "Modalità Gioco non modificabile." }
    }
    if ($chkDvr.IsChecked) { Disable-GameDvr }

    $prot = @($Protected)
    if ($script:cur -and $script:cur.Process) { $prot += $script:cur.Process }
    if ($chkClose.IsChecked) {
        foreach ($n in (Get-List $txtCloseApps.Text)) {
            if ($prot -contains $n) { continue }
            foreach ($pr in @(Get-Process -Name $n -ErrorAction SilentlyContinue)) { Log "Chiudo $($pr.ProcessName)"; [void]$pr.CloseMainWindow() }
        }
    }
    if ($chkLower.IsChecked) {
        foreach ($n in (Get-List $txtLowerApps.Text)) {
            foreach ($pr in @(Get-Process -Name $n -ErrorAction SilentlyContinue)) { try { $pr.PriorityClass = "BelowNormal" } catch {} }
            Log "Priorità bassa: $n"
        }
    }
    if ($chkRam.IsChecked) {
        Start-Sleep -Milliseconds 1500
        $c = Trim-Ram
        Log "RAM alleggerita su $c programmi"
    }
}

function Start-Game($g, $optimize) {
    if (-not $g) { return }
    if (-not (Is-Installed $g)) {
        $id = Get-SteamAppId $g
        if ($id) { Open-Uri "steam://install/$id" 'Steam'; Log "Steam apre l'installazione di $($g.Name). Quando finisce premi Aggiorna libreria." }
        return
    }
    $script:lastPlayed[$g.Id] = (Get-Date).ToUniversalTime().ToString('o'); Save-Stats
    $script:cur = $g
    $script:optimized = [bool]$optimize
    $btnStart.IsEnabled = $false; $btnPlain.IsEnabled = $false
    $txtLog.Clear()
    Save-Settings
    if ($optimize) { $lblStatus.Text = "Ottimizzo il sistema..."; Flush-UI; Run-Optimizations }
    Log "Avvio $($g.Name)..."
    Invoke-GameLaunch $g
    $script:t0 = Get-Date
    Set-State 'waiting'
    $lblStatus.Text = "In attesa del gioco..."
    $timer.Start()
}

function End-Session {
    if ($script:sessionStart -and $script:cur) {
        $sec = ((Get-Date) - $script:sessionStart).TotalSeconds
        $script:totalSec += $sec
        $id = $script:cur.Id
        if ($script:gameSec.ContainsKey($id)) { $script:gameSec[$id] += $sec } else { $script:gameSec[$id] = $sec }
        $script:lastPlayed[$id] = (Get-Date).ToUniversalTime().ToString('o')
        Save-Stats
        Render-Recent
        $script:sessionStart = $null
        Show-Total
    }
}

function Finish-Game($msg) {
    $timer.Stop()
    Set-State 'idle'
    End-Session
    Restore-Power
    $script:curPid = 0
    $btnStart.IsEnabled = $true; $btnPlain.IsEnabled = $true
    $lblStatus.Text = $msg
}

# ---------- Aggiornamenti online ----------
function Restart-App {
    $win.Close()
    Start-Process wscript.exe ('"' + (Join-Path $AppDir 'Avvia_Stellar.vbs') + '"')
}

function Get-RemoteManifest($base) {
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        $r = Invoke-WebRequest -Uri ($base + 'update.json') -UseBasicParsing -TimeoutSec 6 -ErrorAction Stop
        return ($r.Content | ConvertFrom-Json)
    } catch { return $null }
}

function Apply-Update($base, $m) {
    $files = @($m.files)
    if ($files.Count -eq 0) { Log "Aggiornamento vuoto."; return }
    $tmp = Join-Path $env:TEMP ('stellar_upd_' + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Force -Path $tmp | Out-Null
    try {
        foreach ($name in $files) {
            if ($name -notmatch '^[A-Za-z0-9_\-]+\.(ps1|png|ico|vbs)$') { throw "Nome file non ammesso: $name" }
            $dest = Join-Path $tmp $name
            Invoke-WebRequest -Uri ($base + $name) -OutFile $dest -UseBasicParsing -TimeoutSec 30 -ErrorAction Stop
            if ($name -like '*.ps1') {
                $errs = $null; $tok = $null
                [void][System.Management.Automation.Language.Parser]::ParseFile($dest, [ref]$tok, [ref]$errs)
                if ($errs.Count -gt 0) { throw "File non valido: $name" }
            }
        }
        $cur = Join-Path $AppDir 'Stellar_Launcher.ps1'
        if (Test-Path $cur) { Copy-Item $cur ($cur + '.bak') -Force }
        foreach ($name in $files) { Copy-Item (Join-Path $tmp $name) (Join-Path $AppDir $name) -Force }
        Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue
        Log "Aggiornato alla versione $($m.version). Riavvio..."
        Restart-App
    } catch {
        Log "Aggiornamento non riuscito: $_"
        Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue
    }
}

# $true solo se la versione online e' PIU' NUOVA di quella installata (mai tornare indietro)
function Test-NewerVersion($remote, $local) {
    $r = $null; $l = $null
    if ([version]::TryParse(([string]$remote).Trim(), [ref]$r) -and [version]::TryParse(([string]$local).Trim(), [ref]$l)) { return ($r -gt $l) }
    return $false
}
function Check-Update($silent) {
    $base = $txtUpdateUrl.Text.Trim()
    if (-not $base) { if (-not $silent) { Log "Inserisci prima l'indirizzo degli aggiornamenti." }; return }
    if ($base -notmatch '^https://') { if (-not $silent) { Log "L'indirizzo deve iniziare con https://" }; return }
    if (-not $base.EndsWith('/')) { $base += '/' }
    $m = Get-RemoteManifest $base
    if (-not $m -or -not $m.version) { if (-not $silent) { Log "Impossibile controllare gli aggiornamenti." }; return }
    if (-not (Test-NewerVersion $m.version $AppVersion)) { if (-not $silent) { Log "Sei già all'ultima versione ($AppVersion)." }; return }
    $notes = ''
    if ($m.notes) { $notes = "`r`n`r`n" + [string]$m.notes }
    $msg = "Nuova versione disponibile: {0} (tu hai la {1}).{2}`r`n`r`nLa installo e riavvio Stellar? Tengo una copia di sicurezza (.bak)." -f $m.version, $AppVersion, $notes
    $r = [Windows.MessageBox]::Show($msg, "Aggiornamento", [Windows.MessageBoxButton]::YesNo, [Windows.MessageBoxImage]::Question)
    if ($r -eq 'Yes') { Save-Settings; Apply-Update $base $m }
}

# ---------- Timer ----------
$statTimer = New-Object Windows.Threading.DispatcherTimer
$statTimer.Interval = [TimeSpan]::FromSeconds(3)
$statTimer.Add_Tick({ Update-Stats })

$ledTimer = New-Object Windows.Threading.DispatcherTimer
$ledTimer.Interval = [TimeSpan]::FromMilliseconds(70)
$ledTimer.Add_Tick({ $script:ledAngle = ($script:ledAngle + 4) % 360; $script:ledRot.Angle = $script:ledAngle })

$timer = New-Object Windows.Threading.DispatcherTimer
$timer.Interval = [TimeSpan]::FromSeconds(3)
$timer.Add_Tick({
    $g = $script:cur
    switch ($script:state) {
        'waiting' {
            $p = Find-GameProcess $g
            if ($p) {
                $script:curPid = $p.Id; $script:t0 = Get-Date; $script:sessionStart = Get-Date
                Set-State 'loading'
                $lblStatus.Text = "Gioco in caricamento..."; Log "Gioco rilevato."
            }
            elseif (((Get-Date) - $script:t0).TotalMinutes -gt 5) { Finish-Game "Gioco non rilevato dopo 5 minuti." }
        }
        'loading' {
            $p = Get-Process -Id $script:curPid -ErrorAction SilentlyContinue
            if (-not $p) { Finish-Game "Pronto." }
            elseif (((Get-Date) - $script:t0).TotalSeconds -gt 20) {
                if ($script:optimized) {
                    try { $p.PriorityClass = "High"; Log "Priorità CPU del gioco: ALTA" }
                    catch { Log "Priorità non modificabile (anti-cheat). Nessun danno." }
                }
                Set-State 'running'; $lblStatus.Text = "In gioco. Buon divertimento!"
            }
        }
        'running' {
            if (-not (Get-Process -Id $script:curPid -ErrorAction SilentlyContinue)) { Finish-Game "Gioco chiuso. Pronto." }
        }
    }
})

# ---------- Pulsanti ----------
$btnStart.Add_Click({ Start-Game $script:selected $true })
$btnPlain.Add_Click({ Start-Game $script:selected $false })

$btnProfMax.Add_Click({
    $chkClose.IsChecked = $true; $chkLower.IsChecked = $true; $chkRam.IsChecked = $true
    $chkGameMode.IsChecked = $true; $chkDvr.IsChecked = $true; $chkPower.IsChecked = $true
    Update-Score; Save-Settings
    Log "Profilo massime prestazioni applicato"
})
$btnProfBal.Add_Click({
    $chkClose.IsChecked = $false; $chkLower.IsChecked = $true; $chkRam.IsChecked = $false
    $chkGameMode.IsChecked = $true; $chkDvr.IsChecked = $false; $chkPower.IsChecked = $true
    Update-Score; Save-Settings
    Log "Profilo equilibrato applicato"
})
$btnSave.Add_Click({ Save-Settings; Log "Impostazioni salvate" })
$chkLed.Add_Click({ Update-Led; Save-Settings })

# Libreria
$btnScan.Add_Click({ Scan-Library })
$btnSteamLink.Add_Click({ Connect-Steam })
$txtSearch.Add_TextChanged({ Render-Library })
foreach ($fb in @($fAll, $fFav, $fInst, $fSteam, $fEpic, $fXbox, $fGog, $fManual)) {
    $fb.Add_Click({ param($s, $e) $script:filter = $s.Tag; Render-Library })
}
$btnAddGame.Add_Click({
    $dlg = New-Object Microsoft.Win32.OpenFileDialog
    $dlg.Filter = "Programmi (*.exe)|*.exe"
    $dlg.Title = "Scegli l'eseguibile del gioco"
    if ($dlg.ShowDialog()) {
        $name = [IO.Path]::GetFileNameWithoutExtension($dlg.FileName)
        $g = [pscustomobject]@{ Id = 'manual:' + $dlg.FileName.ToLower(); Name = $name; Source = 'Manuale'
                                Launch = $dlg.FileName; Process = $name; Dir = (Split-Path $dlg.FileName) }
        $script:manual = @(@($script:manual) | Where-Object { $_ -and $_.Id -ne $g.Id }) + @($g)
        Save-Library; Rebuild-Library; Render-Library
        Select-Game $g
        Log "Gioco aggiunto: $name"
    }
})
$btnRemoveGame.Add_Click({ Remove-Manual $script:selected })
$btnOwned.Add_Click({ Get-SteamOwned })
foreach ($sb in @($sName, $sRecent, $sHours)) { $sb.Add_Click({ param($s, $e) $script:sort = $s.Tag; Save-Settings; Render-Library }) }
foreach ($vb in @($vGrid, $vList)) { $vb.Add_Click({ param($s, $e) $script:view = $s.Tag; Save-Settings; Render-Library }) }
$btnGoOpt.Add_Click({ Show-Panel 'Opt' })
$btnOptAll.Add_Click({ Show-Panel 'Opt' })
$btnStatLib.Add_Click({ Show-Panel 'Lib' })
$btnStatHours.Add_Click({ $script:sort = 'Ore'; Save-Settings; Show-Panel 'Lib' })
$heroStars.Add_SizeChanged({ Draw-Stars })
$heroPrev.Add_Click({ Move-Hero -1 })
$heroNext.Add_Click({ Move-Hero 1 })
$qsRam.Add_Click({ Click-Btn $btnRam })
$qsTemp.Add_Click({ Click-Btn $btnTemp })
$qsShader.Add_Click({ Click-Btn $btnShader })
$qsPing.Add_Click({ Click-Btn $btnPing })
$qsDns.Add_Click({ Click-Btn $btnDns })
$qsTask.Add_Click({ Click-Btn $btnTask })
$qsSteam.Add_Click({ Click-Btn $btnOpenSteam })
$qsEpic.Add_Click({ Click-Btn $btnOpenEpic })
$qsDiscord.Add_Click({ Click-Btn $btnOpenDiscord })
$btnAccFriends.Add_Click({ Open-Uri 'steam://open/friends' 'Steam' })
$btnAccChat.Add_Click({ Click-Btn $btnOpenDiscord })
$barAdd.Add_Click({ Click-Btn $btnAddGame })
$barDl.Add_Click({ Open-Uri 'steam://open/downloads' 'Steam' })
$barFriends.Add_Click({ Open-Uri 'steam://open/friends' 'Steam' })
foreach ($c in @($chkPower, $chkClose, $chkLower, $chkRam, $chkGameMode, $chkDvr)) { $c.Add_Click({ Update-Score; Save-Settings }) }
$chkMouse.Add_Click({ Set-MouseAccel ([bool]$chkMouse.IsChecked); Update-Score })
$chkTransp.Add_Click({ Set-Transp ([bool]$chkTransp.IsChecked); Update-Score })
$chkAnim.Add_Click({ Set-Anim ([bool]$chkAnim.IsChecked); Update-Score })
$btnRestorePt.Add_Click({
    $cmd = "Enable-ComputerRestore -Drive '$env:SystemDrive\'; Checkpoint-Computer -Description 'Stellar Launcher' -RestorePointType MODIFY_SETTINGS"
    try {
        Start-Process powershell.exe -Verb RunAs -WindowStyle Hidden -ArgumentList "-NoProfile -ExecutionPolicy Bypass -Command `"$cmd`""
        Log "Creo il punto di ripristino (ci vuole qualche minuto; Windows ne fa al massimo uno al giorno)."
    } catch { Log "Punto di ripristino annullato." }
})
$btnAllGames.Add_Click({ Show-Panel 'Lib' })
$btnFav.Add_Click({ Toggle-Fav $script:selected })
$btnGFolder.Add_Click({ Open-GameFolder $script:selected })
$btnGVerify.Add_Click({ $id = Get-SteamAppId $script:selected; if ($id) { Open-Uri "steam://validate/$id" 'Steam' } })
$btnGStore.Add_Click({ $id = Get-SteamAppId $script:selected; if ($id) { Open-Uri "steam://store/$id" 'Steam' } })
$btnGUninstall.Add_Click({ Uninstall-Game $script:selected })
foreach ($b in @($scSteamStore, $scSteamStore2))     { $b.Add_Click({ Open-Uri 'steam://store' 'Steam' }) }
foreach ($b in @($scSteamFriends, $scSteamFriends2)) { $b.Add_Click({ Open-Uri 'steam://open/friends' 'Steam' }) }
foreach ($b in @($scSteamDl, $scSteamDl2))           { $b.Add_Click({ Open-Uri 'steam://open/downloads' 'Steam' }) }
$scSteamLib.Add_Click({ Open-Uri 'steam://open/games' 'Steam' })
foreach ($b in @($scEpicStore, $scEpicStore2))       { $b.Add_Click({ Open-Uri 'com.epicgames.launcher://store' 'Epic Games' }) }
foreach ($b in @($scEpicLib, $scEpicLib2))           { $b.Add_Click({ Open-Uri 'com.epicgames.launcher://library' 'Epic Games' }) }

# Strumenti
$btnRam.Add_Click({ $c = Trim-Ram; Log "RAM alleggerita su $c programmi"; Update-Stats; Refresh-Top })
$btnTemp.Add_Click({
    $r = [Windows.MessageBox]::Show("Elimino i file temporanei che non sono in uso?", "Pulizia", [Windows.MessageBoxButton]::YesNo, [Windows.MessageBoxImage]::Question)
    if ($r -eq 'Yes') {
        $n = 0
        foreach ($f in (Get-ChildItem $env:TEMP -Force -ErrorAction SilentlyContinue)) {
            try { Remove-Item $f.FullName -Recurse -Force -ErrorAction Stop; $n++ } catch {}
        }
        Log "File temporanei eliminati: $n elementi"
    }
})
$btnShader.Add_Click({
    $r = [Windows.MessageBox]::Show("Elimino la cache degli shader (DirectX e NVIDIA)? Il primo avvio dei giochi può essere un po' più lento, poi si ricrea da sola.", "Cache shader", [Windows.MessageBoxButton]::YesNo, [Windows.MessageBoxImage]::Question)
    if ($r -eq 'Yes') {
        $n = 0
        foreach ($d in @("$env:LOCALAPPDATA\D3DSCache", "$env:LOCALAPPDATA\NVIDIA\DXCache", "$env:LOCALAPPDATA\NVIDIA\GLCache")) {
            if (Test-Path $d) {
                foreach ($f in (Get-ChildItem $d -Force -ErrorAction SilentlyContinue)) {
                    try { Remove-Item $f.FullName -Recurse -Force -ErrorAction Stop; $n++ } catch {}
                }
            }
        }
        Log "Cache shader eliminata: $n elementi"
    }
})
$btnDns.Add_Click({ try { ipconfig /flushdns | Out-Null; Log "Cache DNS svuotata" } catch { Log "Impossibile svuotare la cache DNS" } })
$btnPing.Add_Click({
    Log "Test connessione in corso..."; Flush-UI
    $a = Test-PingHost "1.1.1.1"; $b = Test-PingHost "8.8.8.8"
    [void][Windows.MessageBox]::Show("$a`r`n$b`r`n`r`nSotto i 50 ms va bene per giocare online. Con valori alti o risposte mancanti prova il cavo di rete.", "Test connessione")
    Log "Ping: $a"
})
$btnTask.Add_Click({ Start-Process taskmgr })
$btnGfx.Add_Click({ try { Start-Process "ms-settings:display-advancedgraphics" } catch { Log "Impossibile aprire le impostazioni grafiche." } })
$btnPlan.Add_Click({ try { Start-Process "control.exe" "powercfg.cpl" } catch {} })
$btnDriver.Add_Click({ Start-Process "https://www.nvidia.com/Download/index.aspx" })
$btnBfDir.Add_Click({
    $d = Join-Path ([Environment]::GetFolderPath('MyDocuments')) "Battlefield 6"
    if (Test-Path $d) { Start-Process explorer.exe $d } else { Log "Cartella di Battlefield 6 non trovata (si crea al primo avvio)." }
})
$btnUpdate.Add_Click({
    $dl  = Join-Path $env:USERPROFILE 'Downloads'
    $cur = Join-Path $AppDir 'Stellar_Launcher.ps1'
    $f = Get-ChildItem $dl -Filter 'Stellar_Launcher*.ps1' -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if (-not $f) { Log "Nessun file Stellar_Launcher*.ps1 trovato nella cartella Download."; return }
    if ((Get-FileHash $f.FullName).Hash -eq (Get-FileHash $cur).Hash) { Log "Sei già aggiornato: il file in Download è uguale a quello in uso."; return }
    $errs = $null; $tok = $null
    [void][System.Management.Automation.Language.Parser]::ParseFile($f.FullName, [ref]$tok, [ref]$errs)
    if ($errs.Count -gt 0 -or -not ((Get-Content $f.FullName -Raw -Encoding UTF8) -match 'Stellar Launcher')) {
        Log "Il file in Download non sembra valido. Aggiornamento annullato."; return
    }
    $r = [Windows.MessageBox]::Show(("Trovato: {0}`r`nDel: {1}`r`n`r`nLo installo e riavvio Stellar? Tengo una copia di sicurezza del file attuale (.bak)." -f $f.Name, $f.LastWriteTime), "Aggiornamento", [Windows.MessageBoxButton]::YesNo, [Windows.MessageBoxImage]::Question)
    if ($r -ne 'Yes') { return }
    try {
        Copy-Item $cur ($cur + '.bak') -Force
        Copy-Item $f.FullName $cur -Force
        Log "Aggiornato. Riavvio..."
        $win.Close()
        Start-Process wscript.exe ('"' + (Join-Path $AppDir 'Avvia_Stellar.vbs') + '"')
    } catch { Log "Aggiornamento non riuscito: $_" }
})
$btnTop.Add_Click({ Refresh-Top })
$btnSys.Add_Click({ Refresh-Sys })

# Cloud e collegamenti
$btnGfn.Add_Click({ Start-Process "https://play.geforcenow.com" })
$btnXcloud.Add_Click({ Start-Process "https://www.xbox.com/play" })
$btnLuna.Add_Click({ Start-Process "https://luna.amazon.com" })
$btnCheckUpdate.Add_Click({ Check-Update $false })
$btnOpenSteam.Add_Click({ try { Start-Process "steam://open/main" } catch { Log "Steam non trovato." } })
$btnOpenEpic.Add_Click({ try { Start-Process "com.epicgames.launcher://" } catch { Log "Epic Games non trovato." } })
$btnOpenXbox.Add_Click({ Start-Process "https://www.xbox.com/games" })
$btnOpenDiscord.Add_Click({ try { Start-Process "discord://" } catch { Log "Discord non trovato." } })
$btnOpenTwitch.Add_Click({ Start-Process "https://www.twitch.tv" })
$btnOneDrive.Add_Click({
    if ($env:OneDrive -and (Test-Path $env:OneDrive)) { Start-Process explorer.exe $env:OneDrive } else { Log "Cartella OneDrive non trovata." }
})
$btnBackup.Add_Click({
    $fb = New-Object System.Windows.Forms.FolderBrowserDialog
    $fb.Description = "Scegli dove salvare il backup (ad esempio una cartella di OneDrive)"
    if ($fb.ShowDialog() -eq 'OK') {
        Save-Settings; Save-Library; Save-Stats
        $dest = Join-Path $fb.SelectedPath 'StellarBackup'
        try {
            New-Item -ItemType Directory -Force -Path $dest | Out-Null
            foreach ($f in @($SettingsFile, $StatsFile, $LibFile)) { if (Test-Path $f) { Copy-Item $f $dest -Force } }
            Log "Backup salvato in: $dest"
        } catch { Log "Backup non riuscito." }
    }
})
$btnRestore.Add_Click({
    $fb = New-Object System.Windows.Forms.FolderBrowserDialog
    $fb.Description = "Scegli la cartella che contiene StellarBackup"
    if ($fb.ShowDialog() -eq 'OK') {
        $src = Join-Path $fb.SelectedPath 'StellarBackup'
        if (-not (Test-Path $src)) { $src = $fb.SelectedPath }
        $any = $false
        try {
            foreach ($n in 'settings.json', 'stats.json', 'library.json') {
                $f = Join-Path $src $n
                if (Test-Path $f) { New-Item -ItemType Directory -Force -Path $DataDir | Out-Null; Copy-Item $f $DataDir -Force; $any = $true }
            }
        } catch {}
        if ($any) {
            $script:gameSec = @{}; $script:totalSec = 0.0
            Load-Stats; Load-Library; Load-Settings
            Select-Game $script:selected
            Log "Backup importato"
        } else { Log "Nessun backup trovato in quella cartella." }
    }
})

# Barra e navigazione
$navHome.Add_Click({ Show-Panel 'Home' })
$navLib.Add_Click({ Show-Panel 'Lib' })
$navOpt.Add_Click({ Show-Panel 'Opt' })
$navTools.Add_Click({ Show-Panel 'Tools' })
$navCloud.Add_Click({ Show-Panel 'Cloud' })
$navSys.Add_Click({ Show-Panel 'Sys' })
$btnClose.Add_Click({ $win.Close() })
$btnMin.Add_Click({ $win.WindowState = 'Minimized' })
function Toggle-Max { if ($win.WindowState -eq 'Maximized') { $win.WindowState = 'Normal' } else { $win.WindowState = 'Maximized' } }
$btnMax.Add_Click({ Toggle-Max })
# Ingrandita: non copre la barra delle applicazioni e toglie gli angoli arrotondati
$win.MaxHeight = [System.Windows.SystemParameters]::WorkArea.Height + 14
$win.Add_StateChanged({
    if ($win.WindowState -eq 'Maximized') { $rootGrid.Margin = '7'; $ledBorder.CornerRadius = 0; $glow.Visibility = 'Collapsed'; $btnMax.Content = [string][char]0x2750; $btnMax.ToolTip = 'Rimpicciolisci' }
    else { $rootGrid.Margin = '12'; $ledBorder.CornerRadius = 20; $glow.Visibility = 'Visible'; $btnMax.Content = [string][char]0x2610; $btnMax.ToolTip = 'Ingrandisci' }
    if ($script:view -eq 'list' -and $pnlLib.Visibility -eq 'Visible') { Render-Library }
    Update-Led
})
$win.Add_MouseLeftButtonDown({ param($s, $e)
    if ($e.ClickCount -eq 2) { Toggle-Max; return }
    if ($win.WindowState -ne 'Maximized') { try { $win.DragMove() } catch {} }
})
$win.Add_Closing({ Save-Settings; Save-Stats; $timer.Stop(); $statTimer.Stop(); $ledTimer.Stop(); End-Session; Restore-Power })

# ---------- Avvio ----------
if (Test-Path $LogoFile) {
    try {
        $bi = New-Object Windows.Media.Imaging.BitmapImage
        $bi.BeginInit(); $bi.UriSource = New-Object Uri $LogoFile; $bi.CacheOption = 'OnLoad'; $bi.EndInit()
        $imgLogo.Source = $bi
        $win.Icon = $bi
    } catch {}
}
Init-Led
$script:steamRoot = Get-SteamRoot
Load-Library
Load-Settings
Load-Stats
Load-SteamLocal
$script:details = Load-Names
try { $chkMouse.IsChecked = Get-MouseAccelOff; $chkTransp.IsChecked = Get-TranspOff; $chkAnim.IsChecked = Get-AnimOff } catch {}
Update-Score
Build-QuickOpt
Select-Game $script:selected
Update-SteamButton
Update-Badge
Update-Stats
Update-Led
$lblVersion.Text = "Aggiornamenti online (versione installata: $AppVersion)"
$lblVerSide.Text = "Stellar $AppVersion"
$startTimer = New-Object Windows.Threading.DispatcherTimer
$startTimer.Interval = [TimeSpan]::FromSeconds(3)
$startTimer.Add_Tick({
    $startTimer.Stop()
    # Steam collegato: ricarico i giochi installati a ogni avvio, cosi' i nuovi compaiono da soli
    if ($script:steamLinked) { try { Scan-Library } catch {} }
    try { Ensure-SteamArt 25 } catch {}
    if ($chkAutoUpdate.IsChecked -and $txtUpdateUrl.Text.Trim()) { Check-Update $true }
})
$statTimer.Start()
$startTimer.Start()
[void]$win.ShowDialog()

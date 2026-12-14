# Stellar Launcher - libreria giochi + ottimizzazione automatica
Add-Type -AssemblyName PresentationFramework
Add-Type -AssemblyName System.Windows.Forms
Add-Type -Namespace Win -Name Mem -MemberDefinition '[DllImport("psapi.dll")] public static extern bool EmptyWorkingSet(IntPtr h);'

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
$AppVersion   = "2.5"
$DefaultUpdateUrl = "https://raw.githubusercontent.com/Pietrothegamer/stellar/main/"
$PlanHigh     = "8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c"   # Prestazioni elevate
$PlanUltimate = "e9a42b02-d5df-448d-aa00-03f14749eb61"   # Prestazioni ottimali

$BuiltIn = [pscustomobject]@{ Id = 'steam:2807960'; Name = 'Battlefield 6'; Source = 'Steam'
                              Launch = 'steam://rungameid/2807960'; Process = 'bf6'; Dir = '' }

$xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Stellar Launcher" Width="1000" Height="710"
        WindowStartupLocation="CenterScreen" ResizeMode="NoResize"
        WindowStyle="None" AllowsTransparency="True" Background="Transparent"
        FontFamily="Segoe UI">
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
    <Style x:Key="Card" TargetType="Button">
      <Setter Property="Foreground" Value="White"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="b" CornerRadius="12" Background="{TemplateBinding Background}" Padding="{TemplateBinding Padding}"
                    BorderBrush="#2A2F3A" BorderThickness="1">
              <ContentPresenter HorizontalAlignment="Left" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="b" Property="BorderBrush" Value="#A855F7"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style x:Key="Rail" TargetType="Button">
      <Setter Property="Width" Value="50"/>
      <Setter Property="Height" Value="50"/>
      <Setter Property="FontSize" Value="20"/>
      <Setter Property="FontFamily" Value="Segoe UI Symbol"/>
      <Setter Property="Foreground" Value="#C9CED8"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="b" CornerRadius="25" Background="{TemplateBinding Background}">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="b" Property="CornerRadius" Value="16"/></Trigger>
              <Trigger Property="Tag" Value="active"><Setter TargetName="b" Property="CornerRadius" Value="16"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style x:Key="Tile" TargetType="Border">
      <Setter Property="Background" Value="#14171E"/>
      <Setter Property="CornerRadius" Value="12"/>
      <Setter Property="Padding" Value="14"/>
      <Setter Property="Margin" Value="0,0,0,10"/>
    </Style>
    <Style TargetType="CheckBox">
      <Setter Property="Foreground" Value="#D5D9E2"/>
      <Setter Property="FontSize" Value="13"/>
      <Setter Property="Margin" Value="0,5"/>
    </Style>
    <Style TargetType="ProgressBar">
      <Setter Property="Foreground" Value="#A855F7"/>
      <Setter Property="Background" Value="#262A33"/>
      <Setter Property="BorderThickness" Value="0"/>
      <Setter Property="Height" Value="8"/>
      <Setter Property="Maximum" Value="100"/>
    </Style>
  </Window.Resources>

  <Border x:Name="ledBorder" CornerRadius="20" Background="#0B0D12" BorderBrush="#7C3AED" BorderThickness="2">
    <Grid>
      <Grid.ColumnDefinitions>
        <ColumnDefinition Width="84"/>
        <ColumnDefinition Width="*"/>
      </Grid.ColumnDefinitions>

      <!-- Barra laterale stile Discord -->
      <Border Grid.Column="0" Background="#07080B" CornerRadius="18,0,0,18">
        <StackPanel Margin="0,16,0,0" HorizontalAlignment="Center">
          <Image x:Name="imgLogo" Width="54" Height="54" Margin="0,0,0,12"/>
          <Rectangle Width="32" Height="2" Fill="#1E222B" Margin="0,0,0,14" RadiusX="1" RadiusY="1"/>
          <Grid Margin="0,0,0,10">
            <Border x:Name="pillHome" Width="4" Height="26" CornerRadius="0,3,3,0" Background="White" HorizontalAlignment="Left" Margin="-17,0,0,0" Visibility="Collapsed"/>
            <Button x:Name="navHome" Style="{StaticResource Rail}" Content="⌂" ToolTip="Home"/>
          </Grid>
          <Grid Margin="0,0,0,10">
            <Border x:Name="pillLib" Width="4" Height="26" CornerRadius="0,3,3,0" Background="White" HorizontalAlignment="Left" Margin="-17,0,0,0" Visibility="Collapsed"/>
            <Button x:Name="navLib" Style="{StaticResource Rail}" Content="▦" ToolTip="Libreria giochi"/>
          </Grid>
          <Grid Margin="0,0,0,10">
            <Border x:Name="pillOpt" Width="4" Height="26" CornerRadius="0,3,3,0" Background="White" HorizontalAlignment="Left" Margin="-17,0,0,0" Visibility="Collapsed"/>
            <Button x:Name="navOpt" Style="{StaticResource Rail}" Content="⚡" ToolTip="Ottimizzazioni"/>
          </Grid>
          <Grid Margin="0,0,0,10">
            <Border x:Name="pillTools" Width="4" Height="26" CornerRadius="0,3,3,0" Background="White" HorizontalAlignment="Left" Margin="-17,0,0,0" Visibility="Collapsed"/>
            <Button x:Name="navTools" Style="{StaticResource Rail}" Content="⚙" ToolTip="Strumenti"/>
          </Grid>
          <Grid Margin="0,0,0,10">
            <Border x:Name="pillCloud" Width="4" Height="26" CornerRadius="0,3,3,0" Background="White" HorizontalAlignment="Left" Margin="-17,0,0,0" Visibility="Collapsed"/>
            <Button x:Name="navCloud" Style="{StaticResource Rail}" Content="☁" ToolTip="Cloud e collegamenti"/>
          </Grid>
          <Grid Margin="0,0,0,10">
            <Border x:Name="pillSys" Width="4" Height="26" CornerRadius="0,3,3,0" Background="White" HorizontalAlignment="Left" Margin="-17,0,0,0" Visibility="Collapsed"/>
            <Button x:Name="navSys" Style="{StaticResource Rail}" Content="▣" ToolTip="Il tuo PC"/>
          </Grid>
        </StackPanel>
      </Border>

      <!-- Contenuto -->
      <Grid Grid.Column="1" Margin="26,16,26,20">
        <Grid.RowDefinitions>
          <RowDefinition Height="Auto"/>
          <RowDefinition Height="*"/>
        </Grid.RowDefinitions>

        <Grid Grid.Row="0" Margin="0,0,0,14">
          <StackPanel Orientation="Horizontal" VerticalAlignment="Center">
            <TextBlock x:Name="lblTitle" Text="Home" Foreground="White" FontSize="22" FontWeight="Bold" VerticalAlignment="Center"/>
            <Border x:Name="badge" CornerRadius="5" Padding="8,2" Margin="14,2,0,0" Background="#2B3038" VerticalAlignment="Center">
              <TextBlock x:Name="lblBadge" Text="PRONTO" Foreground="White" FontSize="11" FontWeight="Bold"/>
            </Border>
          </StackPanel>
          <StackPanel Orientation="Horizontal" HorizontalAlignment="Right" VerticalAlignment="Center">
            <TextBlock x:Name="lblToast" Text="" Foreground="#C4A6FF" FontSize="12" Margin="0,0,14,0" MaxWidth="360"
                       TextTrimming="CharacterEllipsis" VerticalAlignment="Center"/>
            <Button x:Name="btnMin" Style="{StaticResource Btn}" Content="—" Width="34" Height="30" Background="#1B1F27" Foreground="#9AA3B2" Margin="0,0,6,0"/>
            <Button x:Name="btnClose" Style="{StaticResource Btn}" Content="✕" Width="34" Height="30" Background="#1B1F27" Foreground="#9AA3B2"/>
          </StackPanel>
        </Grid>

        <Grid Grid.Row="1">

          <!-- HOME -->
          <StackPanel x:Name="pnlHome">
            <Border CornerRadius="16" Padding="26" Height="215" Margin="0,0,0,12" BorderBrush="#3B2A66" BorderThickness="1">
              <Border.Background>
                <LinearGradientBrush StartPoint="0,0" EndPoint="1,1">
                  <GradientStop Color="#5B21B6" Offset="0"/>
                  <GradientStop Color="#1E1038" Offset="0.55"/>
                  <GradientStop Color="#0F1217" Offset="1"/>
                </LinearGradientBrush>
              </Border.Background>
              <StackPanel VerticalAlignment="Bottom">
                <TextBlock x:Name="lblGameSrc" Text="STEAM" Foreground="#C4A6FF" FontSize="12" FontWeight="Bold"/>
                <TextBlock x:Name="lblGameName" Text="BATTLEFIELD 6" Foreground="White" FontSize="32" FontWeight="Bold" TextTrimming="CharacterEllipsis"/>
                <TextBlock x:Name="lblStatus" Text="Pronto." Foreground="#E9D5FF" FontSize="13" Margin="0,2,0,12"/>
                <StackPanel Orientation="Horizontal">
                  <Button x:Name="btnStart" Style="{StaticResource Btn}" Content="▶  AVVIA OTTIMIZZATO"
                          Background="#A855F7" Foreground="White" FontSize="16" FontWeight="Bold" Width="300" Height="50" Margin="0,0,10,0"/>
                  <Button x:Name="btnPlain" Style="{StaticResource Btn}" Content="Avvia senza ottimizzazioni"
                          Background="#2A2140" Foreground="#E9D5FF" FontSize="13" Width="210" Height="50"/>
                </StackPanel>
                <TextBlock x:Name="lblTotal" Text="" Foreground="#CDB8F5" FontSize="12" Margin="0,8,0,0"/>
              </StackPanel>
            </Border>

            <UniformGrid Columns="4">
              <Border Style="{StaticResource Tile}" Margin="0,0,10,10">
                <StackPanel>
                  <TextBlock Text="CPU" Foreground="#8B93A5" FontSize="12"/>
                  <TextBlock x:Name="lblCpu" Text="0%" Foreground="White" FontSize="22" FontWeight="Bold"/>
                  <ProgressBar x:Name="barCpu" Margin="0,6,0,0"/>
                </StackPanel>
              </Border>
              <Border Style="{StaticResource Tile}" Margin="0,0,10,10">
                <StackPanel>
                  <TextBlock Text="RAM" Foreground="#8B93A5" FontSize="12"/>
                  <TextBlock x:Name="lblRam" Text="-" Foreground="White" FontSize="15" FontWeight="Bold" Margin="0,5,0,3"/>
                  <ProgressBar x:Name="barRam" Margin="0,6,0,0"/>
                </StackPanel>
              </Border>
              <Border Style="{StaticResource Tile}" Margin="0,0,10,10">
                <StackPanel>
                  <TextBlock Text="GPU" Foreground="#8B93A5" FontSize="12"/>
                  <TextBlock x:Name="lblGpu" Text="N/D" Foreground="White" FontSize="22" FontWeight="Bold"/>
                  <ProgressBar x:Name="barGpu" Margin="0,6,0,0"/>
                  <TextBlock x:Name="lblGpuSub" Text="" Foreground="#8B93A5" FontSize="11" Margin="0,4,0,0"/>
                </StackPanel>
              </Border>
              <Border Style="{StaticResource Tile}" Margin="0,0,0,10">
                <StackPanel>
                  <TextBlock Text="SESSIONE" Foreground="#8B93A5" FontSize="12"/>
                  <TextBlock x:Name="lblSession" Text="00:00:00" Foreground="White" FontSize="20" FontWeight="Bold" Margin="0,4,0,0"/>
                </StackPanel>
              </Border>
            </UniformGrid>

            <TextBox x:Name="txtLog" Height="125" IsReadOnly="True" Background="#08090D" Foreground="#C4A6FF"
                     BorderThickness="0" FontFamily="Consolas" FontSize="12" Padding="10"
                     VerticalScrollBarVisibility="Auto" TextWrapping="Wrap"/>
          </StackPanel>

          <!-- LIBRERIA -->
          <StackPanel x:Name="pnlLib" Visibility="Collapsed">
            <StackPanel Orientation="Horizontal" Margin="0,0,0,10">
              <TextBlock Text="Cerca" Foreground="#8B93A5" VerticalAlignment="Center" Margin="0,0,8,0"/>
              <TextBox x:Name="txtSearch" Width="190" Background="#0A0C10" Foreground="White" BorderThickness="0" Padding="8,6" FontSize="13" Margin="0,0,14,0"/>
              <Button x:Name="fAll"    Tag="Tutti"   Style="{StaticResource Btn}" Content="Tutti"   Padding="14,6" Margin="0,0,6,0" Background="#A855F7" FontSize="12"/>
              <Button x:Name="fSteam"  Tag="Steam"   Style="{StaticResource Btn}" Content="Steam"   Padding="14,6" Margin="0,0,6,0" Background="#1B1F27" FontSize="12"/>
              <Button x:Name="fEpic"   Tag="Epic"    Style="{StaticResource Btn}" Content="Epic"    Padding="14,6" Margin="0,0,6,0" Background="#1B1F27" FontSize="12"/>
              <Button x:Name="fXbox"   Tag="Xbox"    Style="{StaticResource Btn}" Content="Xbox"    Padding="14,6" Margin="0,0,6,0" Background="#1B1F27" FontSize="12"/>
              <Button x:Name="fGog"    Tag="GOG"     Style="{StaticResource Btn}" Content="GOG"     Padding="14,6" Margin="0,0,6,0" Background="#1B1F27" FontSize="12"/>
              <Button x:Name="fManual" Tag="Manuale" Style="{StaticResource Btn}" Content="Manuali" Padding="14,6" Background="#1B1F27" FontSize="12"/>
            </StackPanel>
            <StackPanel Orientation="Horizontal" Margin="0,0,0,10">
              <Button x:Name="btnSteamLink" Style="{StaticResource Btn}" Content="Collega Steam" Background="#1B2838" Padding="16,8" Margin="0,0,8,0"/>
              <Button x:Name="btnScan" Style="{StaticResource Btn}" Content="Scansiona libreria" Background="#6D28D9" Padding="16,8" Margin="0,0,8,0"/>
              <Button x:Name="btnAddGame" Style="{StaticResource Btn}" Content="Aggiungi un gioco (.exe)" Background="#2A2F3A" Padding="16,8" Margin="0,0,8,0"/>
              <Button x:Name="btnRemoveGame" Style="{StaticResource Btn}" Content="Rimuovi selezionato" Background="#2A2F3A" Padding="16,8" Margin="0,0,14,0"/>
              <TextBlock x:Name="lblLibInfo" Text="" Foreground="#8B93A5" VerticalAlignment="Center" FontSize="12"/>
            </StackPanel>
            <ScrollViewer Height="430" VerticalScrollBarVisibility="Auto">
              <WrapPanel x:Name="wpGames"/>
            </ScrollViewer>
          </StackPanel>

          <!-- OTTIMIZZAZIONI -->
          <StackPanel x:Name="pnlOpt" Visibility="Collapsed">
            <Border Style="{StaticResource Tile}">
              <StackPanel>
                <TextBlock Text="COSA FARE QUANDO PREMI AVVIA OTTIMIZZATO" Foreground="#8B93A5" FontSize="12" Margin="0,0,0,6"/>
                <CheckBox x:Name="chkClose" Content="Chiudi i programmi inutili (lista qui sotto)" IsChecked="True"/>
                <CheckBox x:Name="chkLower" Content="Abbassa la priorità dei programmi da tenere aperti (es. Discord)" IsChecked="True"/>
                <CheckBox x:Name="chkRam" Content="Libera RAM dai programmi in background" IsChecked="True"/>
                <CheckBox x:Name="chkGameMode" Content="Attiva la Modalità Gioco di Windows" IsChecked="True"/>
                <CheckBox x:Name="chkDvr" Content="Disattiva la registrazione di Xbox Game Bar (meno carico)" IsChecked="True"/>
              </StackPanel>
            </Border>
            <Border Style="{StaticResource Tile}">
              <StackPanel>
                <TextBlock Text="PROGRAMMI DA CHIUDERE (nomi separati da virgola, senza .exe)" Foreground="#8B93A5" FontSize="12"/>
                <TextBox x:Name="txtCloseApps" Margin="0,6,0,12" Background="#0A0C10" Foreground="White" BorderThickness="0" Padding="8" FontSize="13"/>
                <TextBlock Text="PROGRAMMI CON PRIORITÀ BASSA" Foreground="#8B93A5" FontSize="12"/>
                <TextBox x:Name="txtLowerApps" Margin="0,6,0,0" Background="#0A0C10" Foreground="White" BorderThickness="0" Padding="8" FontSize="13"/>
              </StackPanel>
            </Border>
            <Border Style="{StaticResource Tile}">
              <StackPanel>
                <TextBlock Text="ASPETTO" Foreground="#8B93A5" FontSize="12" Margin="0,0,0,4"/>
                <CheckBox x:Name="chkLed" Content="Bordo LED animato (si ferma da solo mentre giochi)" IsChecked="True"/>
              </StackPanel>
            </Border>
            <StackPanel Orientation="Horizontal">
              <Button x:Name="btnProfMax" Style="{StaticResource Btn}" Content="Profilo: massime prestazioni" Background="#6D28D9" Padding="16,10" Margin="0,0,10,0"/>
              <Button x:Name="btnProfBal" Style="{StaticResource Btn}" Content="Profilo: equilibrato" Background="#2A2F3A" Padding="16,10" Margin="0,0,10,0"/>
              <Button x:Name="btnSave" Style="{StaticResource Btn}" Content="Salva impostazioni" Background="#2A2F3A" Padding="16,10"/>
            </StackPanel>
          </StackPanel>

          <!-- STRUMENTI -->
          <StackPanel x:Name="pnlTools" Visibility="Collapsed">
            <WrapPanel>
              <Button x:Name="btnRam"    Style="{StaticResource Btn}" Content="Libera RAM ora" Background="#2A2F3A" Width="205" Height="44" Margin="0,0,10,10"/>
              <Button x:Name="btnTemp"   Style="{StaticResource Btn}" Content="Pulisci file temporanei" Background="#2A2F3A" Width="205" Height="44" Margin="0,0,10,10"/>
              <Button x:Name="btnShader" Style="{StaticResource Btn}" Content="Pulisci cache shader" Background="#2A2F3A" Width="205" Height="44" Margin="0,0,10,10"/>
              <Button x:Name="btnDns"    Style="{StaticResource Btn}" Content="Svuota cache DNS" Background="#2A2F3A" Width="205" Height="44" Margin="0,0,0,10"/>
              <Button x:Name="btnPing"   Style="{StaticResource Btn}" Content="Test connessione (ping)" Background="#2A2F3A" Width="205" Height="44" Margin="0,0,10,10"/>
              <Button x:Name="btnTask"   Style="{StaticResource Btn}" Content="Gestione attività" Background="#2A2F3A" Width="205" Height="44" Margin="0,0,10,10"/>
              <Button x:Name="btnGfx"    Style="{StaticResource Btn}" Content="Impostazioni grafiche" Background="#2A2F3A" Width="205" Height="44" Margin="0,0,10,10"/>
              <Button x:Name="btnPlan"   Style="{StaticResource Btn}" Content="Opzioni di alimentazione" Background="#2A2F3A" Width="205" Height="44" Margin="0,0,0,10"/>
              <Button x:Name="btnDriver" Style="{StaticResource Btn}" Content="Driver NVIDIA (sito)" Background="#2A2F3A" Width="205" Height="44" Margin="0,0,10,10"/>
              <Button x:Name="btnBfDir"  Style="{StaticResource Btn}" Content="Cartella impostazioni BF6" Background="#2A2F3A" Width="205" Height="44" Margin="0,0,10,10"/>
              <Button x:Name="btnUpdate" Style="{StaticResource Btn}" Content="Aggiorna da Download" Background="#6D28D9" Width="205" Height="44" Margin="0,0,0,10"/>
            </WrapPanel>
            <Border Style="{StaticResource Tile}">
              <StackPanel>
                <Grid>
                  <TextBlock Text="PROGRAMMI CHE USANO PIÙ RAM" Foreground="#8B93A5" FontSize="12" VerticalAlignment="Center"/>
                  <Button x:Name="btnTop" Style="{StaticResource Btn}" Content="Aggiorna" Background="#2A2F3A" Padding="14,5" HorizontalAlignment="Right"/>
                </Grid>
                <TextBox x:Name="txtTop" Height="185" IsReadOnly="True" Margin="0,10,0,0" Background="#08090D" Foreground="#C9CED8"
                         BorderThickness="0" FontFamily="Consolas" FontSize="13" Padding="10"/>
              </StackPanel>
            </Border>
          </StackPanel>

          <!-- CLOUD E COLLEGAMENTI -->
          <ScrollViewer x:Name="pnlCloud" Visibility="Collapsed" VerticalScrollBarVisibility="Auto">
          <StackPanel Margin="0,0,8,0">
            <Border Style="{StaticResource Tile}">
              <StackPanel>
                <TextBlock Text="CLOUD GAMING" Foreground="#8B93A5" FontSize="12"/>
                <TextBlock Foreground="#C9CED8" FontSize="12" TextWrapping="Wrap" Margin="0,6,0,10"
                  Text="Giochi in streaming, senza bisogno di un PC potente. GeForce NOW ha un piano gratuito con sessioni da 1 ora, pubblicità e coda. Xbox Cloud Gaming è gratis solo per alcuni titoli free-to-play. Condizioni e giochi supportati cambiano spesso: controlla sui siti."/>
                <WrapPanel>
                  <Button x:Name="btnGfn"  Style="{StaticResource Btn}" Content="GeForce NOW" Background="#2A2F3A" Width="190" Height="42" Margin="0,0,10,0"/>
                  <Button x:Name="btnXcloud" Style="{StaticResource Btn}" Content="Xbox Cloud Gaming" Background="#2A2F3A" Width="190" Height="42" Margin="0,0,10,0"/>
                  <Button x:Name="btnLuna" Style="{StaticResource Btn}" Content="Amazon Luna" Background="#2A2F3A" Width="190" Height="42"/>
                </WrapPanel>
              </StackPanel>
            </Border>
            <Border Style="{StaticResource Tile}">
              <StackPanel>
                <TextBlock Text="SALVATAGGI E BACKUP" Foreground="#8B93A5" FontSize="12"/>
                <TextBlock Foreground="#C9CED8" FontSize="12" TextWrapping="Wrap" Margin="0,6,0,10"
                  Text="Steam, Epic ed EA salvano i progressi nel cloud da soli, se l'opzione è attiva nel loro launcher. Qui puoi salvare un backup delle impostazioni di Stellar (libreria, ore di gioco, ottimizzazioni) in una cartella sincronizzata, ad esempio OneDrive."/>
                <WrapPanel>
                  <Button x:Name="btnBackup" Style="{StaticResource Btn}" Content="Esporta backup" Background="#6D28D9" Width="190" Height="42" Margin="0,0,10,0"/>
                  <Button x:Name="btnRestore" Style="{StaticResource Btn}" Content="Importa backup" Background="#2A2F3A" Width="190" Height="42" Margin="0,0,10,0"/>
                  <Button x:Name="btnOneDrive" Style="{StaticResource Btn}" Content="Apri OneDrive" Background="#2A2F3A" Width="190" Height="42"/>
                </WrapPanel>
              </StackPanel>
            </Border>
            <Border Style="{StaticResource Tile}">
              <StackPanel>
                <TextBlock Text="COLLEGAMENTI RAPIDI" Foreground="#8B93A5" FontSize="12" Margin="0,0,0,10"/>
                <WrapPanel>
                  <Button x:Name="btnOpenSteam"   Style="{StaticResource Btn}" Content="Apri Steam" Background="#2A2F3A" Width="140" Height="40" Margin="0,0,10,0"/>
                  <Button x:Name="btnOpenEpic"    Style="{StaticResource Btn}" Content="Apri Epic Games" Background="#2A2F3A" Width="140" Height="40" Margin="0,0,10,0"/>
                  <Button x:Name="btnOpenXbox"    Style="{StaticResource Btn}" Content="Xbox (sito)" Background="#2A2F3A" Width="140" Height="40" Margin="0,0,10,0"/>
                  <Button x:Name="btnOpenDiscord" Style="{StaticResource Btn}" Content="Apri Discord" Background="#2A2F3A" Width="140" Height="40" Margin="0,0,10,0"/>
                  <Button x:Name="btnOpenTwitch"  Style="{StaticResource Btn}" Content="Twitch (sito)" Background="#2A2F3A" Width="140" Height="40"/>
                </WrapPanel>
              </StackPanel>
            </Border>
            <Border Style="{StaticResource Tile}">
              <StackPanel>
                <TextBlock x:Name="lblVersion" Text="AGGIORNAMENTI ONLINE" Foreground="#8B93A5" FontSize="12"/>
                <TextBlock Foreground="#C9CED8" FontSize="12" TextWrapping="Wrap" Margin="0,6,0,8"
                  Text="Indirizzo (https://...) della cartella online che contiene update.json. Usa solo indirizzi di cui ti fidi: gli aggiornamenti sono programmi che girano sul tuo PC."/>
                <TextBox x:Name="txtUpdateUrl" Background="#0A0C10" Foreground="White" BorderThickness="0" Padding="8" FontSize="12"/>
                <StackPanel Orientation="Horizontal" Margin="0,8,0,0">
                  <CheckBox x:Name="chkAutoUpdate" Content="Controlla all'apertura" IsChecked="True" Margin="0,0,16,0" VerticalAlignment="Center"/>
                  <Button x:Name="btnCheckUpdate" Style="{StaticResource Btn}" Content="Controlla ora" Background="#6D28D9" Padding="16,7"/>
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
                  <TextBlock Text="COMPONENTI RILEVATI" Foreground="#8B93A5" FontSize="12" VerticalAlignment="Center"/>
                  <Button x:Name="btnSys" Style="{StaticResource Btn}" Content="Aggiorna" Background="#2A2F3A" Padding="14,5" HorizontalAlignment="Right"/>
                </Grid>
                <TextBox x:Name="txtSys" Height="360" IsReadOnly="True" Margin="0,10,0,0" Background="#08090D" Foreground="#C9CED8"
                         BorderThickness="0" FontFamily="Consolas" FontSize="13" Padding="12" TextWrapping="Wrap" VerticalScrollBarVisibility="Auto"/>
              </StackPanel>
            </Border>
          </StackPanel>

        </Grid>
      </Grid>
    </Grid>
  </Border>
</Window>
'@

$win = [Windows.Markup.XamlReader]::Parse($xaml)
$names = @('ledBorder','imgLogo','navHome','navLib','navOpt','navTools','navCloud','navSys',
           'pillHome','pillLib','pillOpt','pillTools','pillCloud','pillSys',
           'pnlHome','pnlLib','pnlOpt','pnlTools','pnlCloud','pnlSys',
           'lblTitle','badge','lblBadge','lblToast','btnMin','btnClose',
           'lblGameSrc','lblGameName','lblStatus','lblTotal','btnStart','btnPlain',
           'lblCpu','barCpu','lblRam','barRam','lblGpu','barGpu','lblGpuSub','lblSession','txtLog',
           'txtSearch','fAll','fSteam','fEpic','fXbox','fGog','fManual','btnSteamLink','btnScan','btnAddGame','btnRemoveGame','lblLibInfo','wpGames',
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
    } catch {}
}
function Save-Stats {
    try {
        New-Item -ItemType Directory -Force -Path $DataDir | Out-Null
        @{ total = $script:totalSec; games = $script:gameSec } | ConvertTo-Json -Depth 3 | Set-Content $StatsFile -Encoding UTF8
    } catch {}
}
function Show-Total {
    $g = $script:selected
    $mine = 0.0
    if ($g -and $script:gameSec.ContainsKey($g.Id)) { $mine = $script:gameSec[$g.Id] }
    $lblTotal.Text = "Su questo gioco: " + (Fmt-Hours $mine) + "   ·   Totale: " + (Fmt-Hours $script:totalSec)
}

function Save-Settings {
    try {
        New-Item -ItemType Directory -Force -Path $DataDir | Out-Null
        @{
            closeApps = $txtCloseApps.Text; lowerApps = $txtLowerApps.Text
            chkClose = [bool]$chkClose.IsChecked; chkLower = [bool]$chkLower.IsChecked; chkRam = [bool]$chkRam.IsChecked
            chkGameMode = [bool]$chkGameMode.IsChecked; chkDvr = [bool]$chkDvr.IsChecked; chkLed = [bool]$chkLed.IsChecked
            selectedId = $script:selected.Id
            updateUrl = $txtUpdateUrl.Text; autoUpdate = [bool]$chkAutoUpdate.IsChecked
            perfPlan = $script:perfPlan
            steamLinked = $script:steamLinked; steamName = $script:steamName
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
        if ($null -ne $s.chkDvr)      { $chkDvr.IsChecked      = [bool]$s.chkDvr }
        if ($null -ne $s.chkLed)      { $chkLed.IsChecked      = [bool]$s.chkLed }
        if ($s.updateUrl -and ([string]$s.updateUrl).Trim()) { $txtUpdateUrl.Text = $s.updateUrl }
        if ($s.perfPlan) { $script:perfPlan = [string]$s.perfPlan }
        if ($null -ne $s.steamLinked) { $script:steamLinked = [bool]$s.steamLinked }
        if ($s.steamName) { $script:steamName = [string]$s.steamName }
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
    $all = @($BuiltIn) + @($script:scanned) + @($script:manual)
    foreach ($g in $all) {
        if ($g -and $g.Id -and -not $ids.ContainsKey($g.Id)) { $ids[$g.Id] = $true; $list.Add($g) }
    }
    $script:Library = $list
}
function Save-Library {
    try {
        New-Item -ItemType Directory -Force -Path $DataDir | Out-Null
        @{ scanned = @($script:scanned); manual = @($script:manual) } | ConvertTo-Json -Depth 4 | Set-Content $LibFile -Encoding UTF8
    } catch {}
}
function Load-Library {
    if (Test-Path $LibFile) {
        try {
            $j = Get-Content $LibFile -Raw -Encoding UTF8 -ErrorAction Stop | ConvertFrom-Json
            $script:scanned = @(@($j.scanned) | Where-Object { $_ })
            $script:manual  = @(@($j.manual)  | Where-Object { $_ })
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
    Save-Library; Rebuild-Library; Render-Library
    Log ("Libreria aggiornata: {0} giochi trovati" -f $res.Count)
}

function New-GameCard($g) {
    $b = New-Object Windows.Controls.Button
    $b.Style = $win.Resources['Card']
    $b.Width = 190; $b.Height = 74
    $b.Margin = '0,0,10,10'
    $b.Padding = '14,8,14,8'
    $sel = ($script:selected -and $script:selected.Id -eq $g.Id)
    $b.Background = Brush $(if ($sel) { '#3B2A66' } else { '#14171E' })
    $sp = New-Object Windows.Controls.StackPanel
    $t1 = New-Object Windows.Controls.TextBlock
    $t1.Text = $g.Name; $t1.Foreground = Brush '#FFFFFF'; $t1.FontSize = 13; $t1.FontWeight = 'SemiBold'
    $t1.TextTrimming = 'CharacterEllipsis'; $t1.MaxWidth = 160
    $t2 = New-Object Windows.Controls.TextBlock
    $t2.Text = $g.Source; $t2.FontSize = 11; $t2.Margin = '0,3,0,0'
    $col = switch ($g.Source) { 'Steam' { '#66C0F4' } 'Epic' { '#E5E7EB' } 'Xbox' { '#52B043' } 'GOG' { '#B388FF' } default { '#9AA3B2' } }
    $t2.Foreground = Brush $col
    [void]$sp.Children.Add($t1); [void]$sp.Children.Add($t2)
    $b.Content = $sp
    $b.Tag = $g
    $b.Add_Click({ param($s, $e) Select-Game $s.Tag })
    return $b
}

function Render-Library {
    $wpGames.Children.Clear()
    $q = $txtSearch.Text.Trim()
    $items = @($script:Library | Where-Object {
        ($script:filter -eq 'Tutti' -or $_.Source -eq $script:filter) -and (-not $q -or $_.Name -like "*$q*")
    } | Sort-Object Name)
    foreach ($g in $items) { [void]$wpGames.Children.Add((New-GameCard $g)) }
    $lblLibInfo.Text = ("{0} giochi mostrati su {1}" -f $items.Count, @($script:Library).Count)
    foreach ($fb in @($fAll, $fSteam, $fEpic, $fXbox, $fGog, $fManual)) {
        $fb.Background = Brush $(if ($fb.Tag -eq $script:filter) { '#A855F7' } else { '#1B1F27' })
    }
}

function Select-Game($g) {
    if (-not $g) { return }
    $script:selected = $g
    $lblGameName.Text = $g.Name.ToUpper()
    $lblGameSrc.Text  = $g.Source.ToUpper()
    Show-Total
    Save-Settings
    Show-Panel 'Home'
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

function Update-Stats {
    # Mentre giochi il launcher non misura nulla: aggiorna solo il cronometro.
    if ($script:state -ne 'running') {
        $script:tick++
        try {
            $cpu = [int]((Get-CimInstance Win32_Processor | Measure-Object -Property LoadPercentage -Average).Average)
            $os  = Get-CimInstance Win32_OperatingSystem
            $tot = $os.TotalVisibleMemorySize; $free = $os.FreePhysicalMemory
            $barCpu.Value = $cpu;  $lblCpu.Text = "$cpu%"
            $barRam.Value = [int](100 * ($tot - $free) / $tot)
            $lblRam.Text  = ("{0:N1} / {1:N1} GB" -f (($tot - $free) / 1MB), ($tot / 1MB))
        } catch {}
        if ($script:tick % 2 -eq 1) {
            $g = Get-GpuInfo
            if ($g) {
                $barGpu.Value = $g.Util; $lblGpu.Text = "$($g.Util)%"
                $lblGpuSub.Text = ("{0}°C · VRAM {1:N1}/{2:N1} GB" -f $g.Temp, ($g.Used / 1024), ($g.Total / 1024))
            } else { $lblGpu.Text = "N/D"; $lblGpuSub.Text = "nvidia-smi non trovato" }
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
        'running' { $lblBadge.Text = 'IN GIOCO';  $badge.Background = Brush '#E91916' }
        'idle'    { $lblBadge.Text = 'PRONTO';    $badge.Background = Brush '#2B3038' }
        default   { $lblBadge.Text = 'AVVIO...';  $badge.Background = Brush '#B7791F' }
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
            $navs[$key].Background = Brush '#A855F7'; $navs[$key].Foreground = Brush '#FFFFFF'; $navs[$key].Tag = 'active'
        } else {
            $panels[$key].Visibility = 'Collapsed'; $pills[$key].Visibility = 'Collapsed'
            $navs[$key].Background = Brush '#181C24'; $navs[$key].Foreground = Brush '#C9CED8'; $navs[$key].Tag = ''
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
    Set-PerfPower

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
        Save-Stats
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
    $chkGameMode.IsChecked = $true; $chkDvr.IsChecked = $true
    Log "Profilo massime prestazioni applicato"
})
$btnProfBal.Add_Click({
    $chkClose.IsChecked = $false; $chkLower.IsChecked = $true; $chkRam.IsChecked = $false
    $chkGameMode.IsChecked = $true; $chkDvr.IsChecked = $false
    Log "Profilo equilibrato applicato"
})
$btnSave.Add_Click({ Save-Settings; Log "Impostazioni salvate" })
$chkLed.Add_Click({ Update-Led; Save-Settings })

# Libreria
$btnScan.Add_Click({ Scan-Library })
$btnSteamLink.Add_Click({ Connect-Steam })
$txtSearch.Add_TextChanged({ Render-Library })
foreach ($fb in @($fAll, $fSteam, $fEpic, $fXbox, $fGog, $fManual)) {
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
$btnRemoveGame.Add_Click({
    $g = $script:selected
    if ($g -and $g.Source -eq 'Manuale') {
        $script:manual = @(@($script:manual) | Where-Object { $_ -and $_.Id -ne $g.Id })
        Save-Library; Rebuild-Library
        $script:selected = $BuiltIn
        Select-Game $BuiltIn
        Show-Panel 'Lib'
        Log "Gioco rimosso: $($g.Name)"
    } else { Log "Si possono rimuovere solo i giochi aggiunti a mano." }
})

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
$win.Add_StateChanged({ Update-Led })
$win.Add_MouseLeftButtonDown({ try { $win.DragMove() } catch {} })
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
Load-Library
Load-Settings
Load-Stats
Select-Game $script:selected
Update-SteamButton
Update-Badge
Update-Stats
Update-Led
$lblVersion.Text = "AGGIORNAMENTI ONLINE   ·   versione installata: $AppVersion"
$startTimer = New-Object Windows.Threading.DispatcherTimer
$startTimer.Interval = [TimeSpan]::FromSeconds(3)
$startTimer.Add_Tick({
    $startTimer.Stop()
    # Steam collegato: ricarico i giochi installati a ogni avvio, cosi' i nuovi compaiono da soli
    if ($script:steamLinked) { try { Scan-Library } catch {} }
    if ($chkAutoUpdate.IsChecked -and $txtUpdateUrl.Text.Trim()) { Check-Update $true }
})
$statTimer.Start()
$startTimer.Start()
[void]$win.ShowDialog()

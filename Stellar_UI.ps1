# Stellar Launcher 3.6 - interfaccia grafica (XAML)
# Segnaposto sostituiti all'avvio: colori del tema (#7A00FF, #B66AFF, #2A173F e i fondi, vedi $Themes in Stellar_Core.ps1),
# @ONACC@ (scritte sopra il colore principale), @GLOW@ / @GLOWB@ (bagliore), @D80@ @D150@ @D200@ @D300@ @D2400@ (durate
# delle animazioni, 0 se sono spente), @LOOP@ (ripetizione, una volta sola se le animazioni sono spente).
$StellarXaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Stellar Launcher" Width="1320" Height="840" MinWidth="1080" MinHeight="700"
        WindowStartupLocation="CenterScreen" ResizeMode="CanResize"
        WindowStyle="None" AllowsTransparency="True" Background="#01000000" Opacity="0"
        FontFamily="Segoe UI Variable Text, Segoe UI" Foreground="#FFFFFF" UseLayoutRounding="True" SnapsToDevicePixels="True">
  <WindowChrome.WindowChrome>
    <WindowChrome CaptionHeight="0" ResizeBorderThickness="10" GlassFrameThickness="0" CornerRadius="0" UseAeroCaptionButtons="False"/>
  </WindowChrome.WindowChrome>
  <Window.Resources>
    <FontFamily x:Key="Ico">Segoe Fluent Icons, Segoe MDL2 Assets</FontFamily>
    <FontFamily x:Key="Disp">Bahnschrift</FontFamily>
    <SolidColorBrush x:Key="BgMain" Color="#080611"/>
    <SolidColorBrush x:Key="BgPanel" Color="#12101B"/>
    <SolidColorBrush x:Key="Line" Color="#1F1A2C"/>
    <SolidColorBrush x:Key="Sub" Color="#AFA3C7"/>
    <SolidColorBrush x:Key="Acc" Color="#7A00FF"/>
    <SolidColorBrush x:Key="Acl" Color="#B66AFF"/>
    <SolidColorBrush x:Key="Acd" Color="#2A173F"/>
    <LinearGradientBrush x:Key="AccGrad" StartPoint="0,0" EndPoint="1,1">
      <GradientStop Color="#7A00FF" Offset="0"/>
      <GradientStop Color="#B66AFF" Offset="1.6"/>
    </LinearGradientBrush>
    <LinearGradientBrush x:Key="CardBg" StartPoint="0,0" EndPoint="0,1">
      <GradientStop Color="#14111F" Offset="0"/>
      <GradientStop Color="#0F0D18" Offset="1"/>
    </LinearGradientBrush>

    <Style x:Key="Card" TargetType="Border">
      <Setter Property="Background" Value="{StaticResource CardBg}"/>
      <Setter Property="BorderBrush" Value="#1F1A2C"/>
      <Setter Property="BorderThickness" Value="1"/>
      <Setter Property="CornerRadius" Value="16"/>
      <Setter Property="Padding" Value="18"/>
      <Style.Triggers>
        <Trigger Property="IsMouseOver" Value="True">
          <Trigger.EnterActions><BeginStoryboard><Storyboard><ColorAnimation Storyboard.TargetProperty="(Border.BorderBrush).(SolidColorBrush.Color)" To="#887A00FF" Duration="@D200@"/></Storyboard></BeginStoryboard></Trigger.EnterActions>
          <Trigger.ExitActions><BeginStoryboard><Storyboard><ColorAnimation Storyboard.TargetProperty="(Border.BorderBrush).(SolidColorBrush.Color)" To="#1F1A2C" Duration="@D300@"/></Storyboard></BeginStoryboard></Trigger.ExitActions>
        </Trigger>
      </Style.Triggers>
    </Style>
    <Style x:Key="H1" TargetType="TextBlock">
      <Setter Property="FontFamily" Value="{StaticResource Disp}"/>
      <Setter Property="FontWeight" Value="SemiBold"/>
      <Setter Property="Foreground" Value="#FFFFFF"/>
    </Style>
    <Style x:Key="Sec" TargetType="TextBlock">
      <Setter Property="FontFamily" Value="{StaticResource Disp}"/>
      <Setter Property="FontWeight" Value="SemiBold"/>
      <Setter Property="FontSize" Value="17"/>
      <Setter Property="Foreground" Value="#FFFFFF"/>
      <Setter Property="Margin" Value="2,6,0,12"/>
    </Style>
    <Style x:Key="CardHead" TargetType="TextBlock">
      <Setter Property="FontSize" Value="14"/>
      <Setter Property="FontWeight" Value="SemiBold"/>
      <Setter Property="Foreground" Value="#FFFFFF"/>
      <Setter Property="VerticalAlignment" Value="Center"/>
    </Style>
    <Style x:Key="Small" TargetType="TextBlock">
      <Setter Property="FontSize" Value="12"/>
      <Setter Property="Foreground" Value="#AFA3C7"/>
      <Setter Property="TextWrapping" Value="Wrap"/>
    </Style>
    <Style x:Key="Big" TargetType="TextBlock">
      <Setter Property="FontFamily" Value="{StaticResource Disp}"/>
      <Setter Property="FontWeight" Value="SemiBold"/>
      <Setter Property="FontSize" Value="30"/>
      <Setter Property="Foreground" Value="#FFFFFF"/>
    </Style>
    <Style x:Key="IconText" TargetType="TextBlock">
      <Setter Property="FontFamily" Value="{StaticResource Ico}"/>
      <Setter Property="FontSize" Value="16"/>
      <Setter Property="Foreground" Value="#B66AFF"/>
      <Setter Property="VerticalAlignment" Value="Center"/>
    </Style>
    <Style x:Key="RowTitle" TargetType="TextBlock">
      <Setter Property="Foreground" Value="#FFFFFF"/>
      <Setter Property="FontSize" Value="14"/>
      <Setter Property="FontWeight" Value="SemiBold"/>
    </Style>
    <Style x:Key="RowDesc" TargetType="TextBlock">
      <Setter Property="Foreground" Value="#AFA3C7"/>
      <Setter Property="FontSize" Value="12"/>
      <Setter Property="TextWrapping" Value="Wrap"/>
      <Setter Property="Margin" Value="0,3,18,0"/>
    </Style>

    <!-- Pulsante principale viola: bagliore, ingrandimento 3% al passaggio, onda al clic (in codice) -->
    <Style x:Key="BtnPrimary" TargetType="Button">
      <Setter Property="Foreground" Value="@ONACC@"/>
      <Setter Property="Background" Value="{StaticResource AccGrad}"/>
      <Setter Property="BorderBrush" Value="#B66AFF"/>
      <Setter Property="BorderThickness" Value="0"/>
      <Setter Property="FontSize" Value="15"/>
      <Setter Property="FontWeight" Value="SemiBold"/>
      <Setter Property="Padding" Value="18,0"/>
      <Setter Property="Height" Value="44"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Grid x:Name="root" RenderTransformOrigin="0.5,0.5">
              <Grid.RenderTransform><ScaleTransform ScaleX="1" ScaleY="1"/></Grid.RenderTransform>
              <Grid x:Name="press" RenderTransformOrigin="0.5,0.5">
                <Grid.RenderTransform><ScaleTransform ScaleX="1" ScaleY="1"/></Grid.RenderTransform>
              <Border x:Name="bd" CornerRadius="12" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="{TemplateBinding BorderThickness}">
                <Border.Effect><DropShadowEffect Color="#7A00FF" BlurRadius="@GLOWB@" ShadowDepth="0" Opacity="@GLOW@"/></Border.Effect>
              </Border>
              <Border x:Name="hl" CornerRadius="12" Background="#FFFFFF" Opacity="0" IsHitTestVisible="False"/>
              <Canvas x:Name="rip" ClipToBounds="True" IsHitTestVisible="False"/>
              <ContentPresenter Margin="{TemplateBinding Padding}" HorizontalAlignment="Center" VerticalAlignment="Center"/>
              <Border x:Name="ring" CornerRadius="12" BorderThickness="1.8" Opacity="0" IsHitTestVisible="False">
                <Border.BorderBrush>
                  <LinearGradientBrush StartPoint="0,0" EndPoint="1,1">
                    <LinearGradientBrush.RelativeTransform><RotateTransform CenterX="0.5" CenterY="0.5" Angle="0"/></LinearGradientBrush.RelativeTransform>
                    <GradientStop Color="#22B66AFF" Offset="0.15"/><GradientStop Color="#FFFFFF" Offset="0.5"/><GradientStop Color="#22B66AFF" Offset="0.85"/>
                  </LinearGradientBrush>
                </Border.BorderBrush>
              </Border>
              </Grid>
            </Grid>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Trigger.EnterActions>
                  <BeginStoryboard>
                    <Storyboard>
                      <DoubleAnimation Storyboard.TargetName="ring" Storyboard.TargetProperty="Opacity" To="1" Duration="@D200@"/>
                      <DoubleAnimation Storyboard.TargetName="ring" Storyboard.TargetProperty="(Border.BorderBrush).(Brush.RelativeTransform).(RotateTransform.Angle)" From="0" To="360" Duration="@D2400@" RepeatBehavior="@LOOP@"/>
                      <DoubleAnimation Storyboard.TargetName="root" Storyboard.TargetProperty="(UIElement.RenderTransform).(ScaleTransform.ScaleX)" To="1.03" Duration="@D150@"/>
                      <DoubleAnimation Storyboard.TargetName="root" Storyboard.TargetProperty="(UIElement.RenderTransform).(ScaleTransform.ScaleY)" To="1.03" Duration="@D150@"/>
                      <DoubleAnimation Storyboard.TargetName="hl" Storyboard.TargetProperty="Opacity" To="0.08" Duration="@D150@"/>
                    </Storyboard>
                  </BeginStoryboard>
                </Trigger.EnterActions>
                <Trigger.ExitActions>
                  <BeginStoryboard>
                    <Storyboard>
                      <DoubleAnimation Storyboard.TargetName="ring" Storyboard.TargetProperty="Opacity" To="0" Duration="@D200@"/>
                      <DoubleAnimation Storyboard.TargetName="ring" Storyboard.TargetProperty="(Border.BorderBrush).(Brush.RelativeTransform).(RotateTransform.Angle)" To="0" Duration="0:0:0"/>
                      <DoubleAnimation Storyboard.TargetName="root" Storyboard.TargetProperty="(UIElement.RenderTransform).(ScaleTransform.ScaleX)" To="1" Duration="@D150@"/>
                      <DoubleAnimation Storyboard.TargetName="root" Storyboard.TargetProperty="(UIElement.RenderTransform).(ScaleTransform.ScaleY)" To="1" Duration="@D150@"/>
                      <DoubleAnimation Storyboard.TargetName="hl" Storyboard.TargetProperty="Opacity" To="0" Duration="@D150@"/>
                    </Storyboard>
                  </BeginStoryboard>
                </Trigger.ExitActions>
              </Trigger>
              <Trigger Property="IsPressed" Value="True">
                <Trigger.EnterActions><BeginStoryboard><Storyboard>
                  <DoubleAnimation Storyboard.TargetName="press" Storyboard.TargetProperty="(UIElement.RenderTransform).(ScaleTransform.ScaleX)" To="0.96" Duration="@D80@"/>
                  <DoubleAnimation Storyboard.TargetName="press" Storyboard.TargetProperty="(UIElement.RenderTransform).(ScaleTransform.ScaleY)" To="0.96" Duration="@D80@"/>
                </Storyboard></BeginStoryboard></Trigger.EnterActions>
                <Trigger.ExitActions><BeginStoryboard><Storyboard>
                  <DoubleAnimation Storyboard.TargetName="press" Storyboard.TargetProperty="(UIElement.RenderTransform).(ScaleTransform.ScaleX)" To="1" Duration="@D150@"/>
                  <DoubleAnimation Storyboard.TargetName="press" Storyboard.TargetProperty="(UIElement.RenderTransform).(ScaleTransform.ScaleY)" To="1" Duration="@D150@"/>
                </Storyboard></BeginStoryboard></Trigger.ExitActions>
              </Trigger>
              <Trigger Property="IsEnabled" Value="False"><Setter TargetName="root" Property="Opacity" Value="0.45"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <!-- Pulsante scuro con bordo viola -->
    <Style x:Key="BtnGhost" TargetType="Button" BasedOn="{StaticResource BtnPrimary}">
      <Setter Property="Background" Value="#12101B"/>
      <Setter Property="BorderBrush" Value="#7A00FF"/>
      <Setter Property="BorderThickness" Value="1.4"/>
      <Setter Property="Foreground" Value="#F2ECFF"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Grid x:Name="root" RenderTransformOrigin="0.5,0.5">
              <Grid.RenderTransform><ScaleTransform ScaleX="1" ScaleY="1"/></Grid.RenderTransform>
              <Grid x:Name="press" RenderTransformOrigin="0.5,0.5">
                <Grid.RenderTransform><ScaleTransform ScaleX="1" ScaleY="1"/></Grid.RenderTransform>
              <Border x:Name="bd" CornerRadius="12" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="{TemplateBinding BorderThickness}">
                <Border.Effect><DropShadowEffect Color="#7A00FF" BlurRadius="14" ShadowDepth="0" Opacity="0"/></Border.Effect>
              </Border>
              <Border x:Name="hl" CornerRadius="12" Background="#7A00FF" Opacity="0" IsHitTestVisible="False"/>
              <Canvas x:Name="rip" ClipToBounds="True" IsHitTestVisible="False"/>
              <ContentPresenter Margin="{TemplateBinding Padding}" HorizontalAlignment="Center" VerticalAlignment="Center"/>
              <Border x:Name="ring" CornerRadius="12" BorderThickness="1.8" Opacity="0" IsHitTestVisible="False">
                <Border.BorderBrush>
                  <LinearGradientBrush StartPoint="0,0" EndPoint="1,1">
                    <LinearGradientBrush.RelativeTransform><RotateTransform CenterX="0.5" CenterY="0.5" Angle="0"/></LinearGradientBrush.RelativeTransform>
                    <GradientStop Color="#22B66AFF" Offset="0.15"/><GradientStop Color="#FFFFFF" Offset="0.5"/><GradientStop Color="#22B66AFF" Offset="0.85"/>
                  </LinearGradientBrush>
                </Border.BorderBrush>
              </Border>
              </Grid>
            </Grid>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Trigger.EnterActions>
                  <BeginStoryboard>
                    <Storyboard>
                      <DoubleAnimation Storyboard.TargetName="ring" Storyboard.TargetProperty="Opacity" To="1" Duration="@D200@"/>
                      <DoubleAnimation Storyboard.TargetName="ring" Storyboard.TargetProperty="(Border.BorderBrush).(Brush.RelativeTransform).(RotateTransform.Angle)" From="0" To="360" Duration="@D2400@" RepeatBehavior="@LOOP@"/>
                      <DoubleAnimation Storyboard.TargetName="root" Storyboard.TargetProperty="(UIElement.RenderTransform).(ScaleTransform.ScaleX)" To="1.03" Duration="@D150@"/>
                      <DoubleAnimation Storyboard.TargetName="root" Storyboard.TargetProperty="(UIElement.RenderTransform).(ScaleTransform.ScaleY)" To="1.03" Duration="@D150@"/>
                      <DoubleAnimation Storyboard.TargetName="hl" Storyboard.TargetProperty="Opacity" To="0.16" Duration="@D150@"/>
                      <DoubleAnimation Storyboard.TargetName="bd" Storyboard.TargetProperty="(UIElement.Effect).(DropShadowEffect.Opacity)" To="@GLOW@" Duration="@D150@"/>
                    </Storyboard>
                  </BeginStoryboard>
                </Trigger.EnterActions>
                <Trigger.ExitActions>
                  <BeginStoryboard>
                    <Storyboard>
                      <DoubleAnimation Storyboard.TargetName="ring" Storyboard.TargetProperty="Opacity" To="0" Duration="@D200@"/>
                      <DoubleAnimation Storyboard.TargetName="ring" Storyboard.TargetProperty="(Border.BorderBrush).(Brush.RelativeTransform).(RotateTransform.Angle)" To="0" Duration="0:0:0"/>
                      <DoubleAnimation Storyboard.TargetName="root" Storyboard.TargetProperty="(UIElement.RenderTransform).(ScaleTransform.ScaleX)" To="1" Duration="@D150@"/>
                      <DoubleAnimation Storyboard.TargetName="root" Storyboard.TargetProperty="(UIElement.RenderTransform).(ScaleTransform.ScaleY)" To="1" Duration="@D150@"/>
                      <DoubleAnimation Storyboard.TargetName="hl" Storyboard.TargetProperty="Opacity" To="0" Duration="@D150@"/>
                      <DoubleAnimation Storyboard.TargetName="bd" Storyboard.TargetProperty="(UIElement.Effect).(DropShadowEffect.Opacity)" To="0" Duration="@D150@"/>
                    </Storyboard>
                  </BeginStoryboard>
                </Trigger.ExitActions>
              </Trigger>
              <Trigger Property="IsPressed" Value="True">
                <Trigger.EnterActions><BeginStoryboard><Storyboard>
                  <DoubleAnimation Storyboard.TargetName="press" Storyboard.TargetProperty="(UIElement.RenderTransform).(ScaleTransform.ScaleX)" To="0.96" Duration="@D80@"/>
                  <DoubleAnimation Storyboard.TargetName="press" Storyboard.TargetProperty="(UIElement.RenderTransform).(ScaleTransform.ScaleY)" To="0.96" Duration="@D80@"/>
                </Storyboard></BeginStoryboard></Trigger.EnterActions>
                <Trigger.ExitActions><BeginStoryboard><Storyboard>
                  <DoubleAnimation Storyboard.TargetName="press" Storyboard.TargetProperty="(UIElement.RenderTransform).(ScaleTransform.ScaleX)" To="1" Duration="@D150@"/>
                  <DoubleAnimation Storyboard.TargetName="press" Storyboard.TargetProperty="(UIElement.RenderTransform).(ScaleTransform.ScaleY)" To="1" Duration="@D150@"/>
                </Storyboard></BeginStoryboard></Trigger.ExitActions>
              </Trigger>
              <Trigger Property="IsEnabled" Value="False"><Setter TargetName="root" Property="Opacity" Value="0.45"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style x:Key="BtnSmall" TargetType="Button" BasedOn="{StaticResource BtnGhost}">
      <Setter Property="Height" Value="34"/>
      <Setter Property="FontSize" Value="12"/>
      <Setter Property="Padding" Value="14,0"/>
      <Setter Property="BorderThickness" Value="1"/>
      <Setter Property="BorderBrush" Value="#2A173F"/>
      <Setter Property="Margin" Value="0,0,8,0"/>
    </Style>
    <Style x:Key="BtnSmallAcc" TargetType="Button" BasedOn="{StaticResource BtnPrimary}">
      <Setter Property="Height" Value="34"/>
      <Setter Property="FontSize" Value="12"/>
      <Setter Property="Padding" Value="16,0"/>
      <Setter Property="Margin" Value="0,0,8,0"/>
    </Style>
    <!-- Pulsanti a icona della barra in alto -->
    <Style x:Key="BtnIcon" TargetType="Button">
      <Setter Property="Width" Value="38"/>
      <Setter Property="Height" Value="34"/>
      <Setter Property="Foreground" Value="#AFA3C7"/>
      <Setter Property="FontFamily" Value="{StaticResource Ico}"/>
      <Setter Property="FontSize" Value="14"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Background" Value="#FFFFFF"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Grid>
              <Border x:Name="hv" CornerRadius="9" Background="{TemplateBinding Background}" Opacity="0"/>
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Grid>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter Property="Foreground" Value="#FFFFFF"/>
                <Trigger.EnterActions><BeginStoryboard><Storyboard><DoubleAnimation Storyboard.TargetName="hv" Storyboard.TargetProperty="Opacity" To="0.09" Duration="@D150@"/></Storyboard></BeginStoryboard></Trigger.EnterActions>
                <Trigger.ExitActions><BeginStoryboard><Storyboard><DoubleAnimation Storyboard.TargetName="hv" Storyboard.TargetProperty="Opacity" To="0" Duration="@D150@"/></Storyboard></BeginStoryboard></Trigger.ExitActions>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style x:Key="BtnCloseWin" TargetType="Button" BasedOn="{StaticResource BtnIcon}">
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Grid>
              <Border x:Name="hv" CornerRadius="9" Background="#FF4D4D" Opacity="0"/>
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Grid>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter Property="Foreground" Value="#FFFFFF"/>
                <Setter TargetName="hv" Property="Opacity" Value="0.9"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style x:Key="BtnLink" TargetType="Button">
      <Setter Property="Foreground" Value="#B66AFF"/>
      <Setter Property="FontSize" Value="12"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="HorizontalAlignment" Value="Right"/>
      <Setter Property="VerticalAlignment" Value="Center"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border Background="Transparent"><TextBlock x:Name="t" Text="{Binding Content, RelativeSource={RelativeSource TemplatedParent}}"/></Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="t" Property="Foreground" Value="#FFFFFF"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <!-- Pulsante tondo (frecce del carosello) -->
    <Style x:Key="BtnRound" TargetType="Button">
      <Setter Property="Width" Value="40"/>
      <Setter Property="Height" Value="40"/>
      <Setter Property="Foreground" Value="#FFFFFF"/>
      <Setter Property="FontFamily" Value="{StaticResource Ico}"/>
      <Setter Property="FontSize" Value="13"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Grid x:Name="root" RenderTransformOrigin="0.5,0.5">
              <Grid.RenderTransform><ScaleTransform ScaleX="1" ScaleY="1"/></Grid.RenderTransform>
              <Ellipse x:Name="el" Fill="#B312101B" Stroke="#557A00FF" StrokeThickness="1"/>
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Grid>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="el" Property="Stroke" Value="#B66AFF"/>
                <Setter TargetName="el" Property="Fill" Value="#CC2A173F"/>
                <Trigger.EnterActions><BeginStoryboard><Storyboard>
                  <DoubleAnimation Storyboard.TargetName="root" Storyboard.TargetProperty="(UIElement.RenderTransform).(ScaleTransform.ScaleX)" To="1.08" Duration="@D150@"/>
                  <DoubleAnimation Storyboard.TargetName="root" Storyboard.TargetProperty="(UIElement.RenderTransform).(ScaleTransform.ScaleY)" To="1.08" Duration="@D150@"/>
                </Storyboard></BeginStoryboard></Trigger.EnterActions>
                <Trigger.ExitActions><BeginStoryboard><Storyboard>
                  <DoubleAnimation Storyboard.TargetName="root" Storyboard.TargetProperty="(UIElement.RenderTransform).(ScaleTransform.ScaleX)" To="1" Duration="@D150@"/>
                  <DoubleAnimation Storyboard.TargetName="root" Storyboard.TargetProperty="(UIElement.RenderTransform).(ScaleTransform.ScaleY)" To="1" Duration="@D150@"/>
                </Storyboard></BeginStoryboard></Trigger.ExitActions>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <!-- Voce della barra laterale -->
    <Style x:Key="Nav" TargetType="Button">
      <Setter Property="Height" Value="44"/>
      <Setter Property="Margin" Value="0,0,0,4"/>
      <Setter Property="Foreground" Value="#AFA3C7"/>
      <Setter Property="FontSize" Value="14"/>
      <Setter Property="FontWeight" Value="SemiBold"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Grid Background="Transparent">
              <Border x:Name="hv" CornerRadius="12" Background="#FFFFFF" Opacity="0"/>
              <ContentPresenter Margin="16,0,10,0" VerticalAlignment="Center" HorizontalAlignment="Left"/>
            </Grid>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Trigger.EnterActions><BeginStoryboard><Storyboard><DoubleAnimation Storyboard.TargetName="hv" Storyboard.TargetProperty="Opacity" To="0.05" Duration="@D150@"/></Storyboard></BeginStoryboard></Trigger.EnterActions>
                <Trigger.ExitActions><BeginStoryboard><Storyboard><DoubleAnimation Storyboard.TargetName="hv" Storyboard.TargetProperty="Opacity" To="0" Duration="@D150@"/></Storyboard></BeginStoryboard></Trigger.ExitActions>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <!-- Filtri e scelte (pillole) -->
    <Style x:Key="Chip" TargetType="Button">
      <Setter Property="Foreground" Value="#AFA3C7"/>
      <Setter Property="Background" Value="#12101B"/>
      <Setter Property="BorderBrush" Value="#2A173F"/>
      <Setter Property="FontSize" Value="12"/>
      <Setter Property="FontWeight" Value="SemiBold"/>
      <Setter Property="Height" Value="32"/>
      <Setter Property="Padding" Value="14,0"/>
      <Setter Property="Margin" Value="0,0,8,8"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Grid>
              <Border x:Name="bd" CornerRadius="16" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="1"/>
              <Border x:Name="hv" CornerRadius="16" Background="#FFFFFF" Opacity="0"/>
              <ContentPresenter Margin="{TemplateBinding Padding}" HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Grid>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Trigger.EnterActions><BeginStoryboard><Storyboard><DoubleAnimation Storyboard.TargetName="hv" Storyboard.TargetProperty="Opacity" To="0.06" Duration="@D150@"/></Storyboard></BeginStoryboard></Trigger.EnterActions>
                <Trigger.ExitActions><BeginStoryboard><Storyboard><DoubleAnimation Storyboard.TargetName="hv" Storyboard.TargetProperty="Opacity" To="0" Duration="@D150@"/></Storyboard></BeginStoryboard></Trigger.ExitActions>
              </Trigger>
              <Trigger Property="IsEnabled" Value="False"><Setter Property="Opacity" Value="0.4"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <!-- Barra della Libreria: pulsanti squadrati, bordo viola, quello scelto pieno -->
    <Style x:Key="LibChip" TargetType="Button">
      <Setter Property="Foreground" Value="#E9DDFF"/>
      <Setter Property="Background" Value="#0C0A14"/>
      <Setter Property="BorderBrush" Value="#807A00FF"/>
      <Setter Property="FontSize" Value="12"/>
      <Setter Property="FontWeight" Value="SemiBold"/>
      <Setter Property="Height" Value="34"/>
      <Setter Property="Padding" Value="14,0"/>
      <Setter Property="Margin" Value="0,0,8,8"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Grid>
              <Border x:Name="bd" CornerRadius="7" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="1"/>
              <Border x:Name="hv" CornerRadius="7" Background="#FFFFFF" Opacity="0"/>
              <ContentPresenter Margin="{TemplateBinding Padding}" HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Grid>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Trigger.EnterActions><BeginStoryboard><Storyboard><DoubleAnimation Storyboard.TargetName="hv" Storyboard.TargetProperty="Opacity" To="0.10" Duration="@D150@"/></Storyboard></BeginStoryboard></Trigger.EnterActions>
                <Trigger.ExitActions><BeginStoryboard><Storyboard><DoubleAnimation Storyboard.TargetName="hv" Storyboard.TargetProperty="Opacity" To="0" Duration="@D150@"/></Storyboard></BeginStoryboard></Trigger.ExitActions>
              </Trigger>
              <Trigger Property="IsEnabled" Value="False"><Setter Property="Opacity" Value="0.4"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style x:Key="LibMain" TargetType="Button" BasedOn="{StaticResource LibChip}">
      <Setter Property="Foreground" Value="@ONACC@"/>
      <Setter Property="Background" Value="{StaticResource AccGrad}"/>
      <Setter Property="BorderBrush" Value="#FF8AC8"/>
      <Setter Property="Effect"><Setter.Value><DropShadowEffect Color="#7A00FF" BlurRadius="22" ShadowDepth="0" Opacity="0.75"/></Setter.Value></Setter>
    </Style>
    <!-- Copertina della libreria: ingrandimento 5%, leggera rotazione, ombra e bordo viola -->
    <Style x:Key="CoverCard" TargetType="Button">
      <Setter Property="Foreground" Value="#D9D2EA"/>
      <Setter Property="BorderBrush" Value="Transparent"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Margin" Value="0,0,18,20"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Grid x:Name="root" RenderTransformOrigin="0.5,0.5" Background="Transparent">
              <Grid.RenderTransform>
                <TransformGroup>
                  <ScaleTransform ScaleX="1" ScaleY="1"/>
                  <SkewTransform AngleX="0" AngleY="0"/>
                  <TranslateTransform Y="0"/>
                </TransformGroup>
              </Grid.RenderTransform>
              <Border x:Name="sh" CornerRadius="14" Background="#080611" Margin="6,10,6,4" Opacity="0">
                <Border.Effect><DropShadowEffect Color="#7A00FF" BlurRadius="28" ShadowDepth="6" Direction="270" Opacity="0.75"/></Border.Effect>
              </Border>
              <ContentPresenter x:Name="cp"/>
              <Border x:Name="shine" CornerRadius="14" Background="#FFFFFF" Opacity="0" IsHitTestVisible="False"/>
              <Border CornerRadius="14" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="2" IsHitTestVisible="False"/>
              <Border x:Name="ring" CornerRadius="14" BorderBrush="#B66AFF" BorderThickness="2" Opacity="0" IsHitTestVisible="False"/>
            </Grid>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="cp" Property="TextElement.Foreground" Value="#FFFFFF"/>
                <Trigger.EnterActions>
                  <BeginStoryboard>
                    <Storyboard>
                      <DoubleAnimation Storyboard.TargetName="root" Storyboard.TargetProperty="(UIElement.RenderTransform).(TransformGroup.Children)[0].(ScaleTransform.ScaleX)" To="1.05" Duration="@D200@"/>
                      <DoubleAnimation Storyboard.TargetName="root" Storyboard.TargetProperty="(UIElement.RenderTransform).(TransformGroup.Children)[0].(ScaleTransform.ScaleY)" To="1.05" Duration="@D200@"/>
                      <DoubleAnimation Storyboard.TargetName="root" Storyboard.TargetProperty="(UIElement.RenderTransform).(TransformGroup.Children)[2].(TranslateTransform.Y)" To="-7" Duration="@D200@"/>
                      <DoubleAnimation Storyboard.TargetName="root" Storyboard.TargetProperty="(UIElement.RenderTransform).(TransformGroup.Children)[1].(SkewTransform.AngleY)" To="-0.8" Duration="@D200@"/>
                      <DoubleAnimation Storyboard.TargetName="sh" Storyboard.TargetProperty="Opacity" To="1" Duration="@D200@"/>
                      <DoubleAnimation Storyboard.TargetName="ring" Storyboard.TargetProperty="Opacity" To="1" Duration="@D200@"/>
                      <DoubleAnimation Storyboard.TargetName="shine" Storyboard.TargetProperty="Opacity" To="0.07" Duration="@D200@"/>
                    </Storyboard>
                  </BeginStoryboard>
                </Trigger.EnterActions>
                <Trigger.ExitActions>
                  <BeginStoryboard>
                    <Storyboard>
                      <DoubleAnimation Storyboard.TargetName="root" Storyboard.TargetProperty="(UIElement.RenderTransform).(TransformGroup.Children)[0].(ScaleTransform.ScaleX)" To="1" Duration="@D200@"/>
                      <DoubleAnimation Storyboard.TargetName="root" Storyboard.TargetProperty="(UIElement.RenderTransform).(TransformGroup.Children)[0].(ScaleTransform.ScaleY)" To="1" Duration="@D200@"/>
                      <DoubleAnimation Storyboard.TargetName="root" Storyboard.TargetProperty="(UIElement.RenderTransform).(TransformGroup.Children)[2].(TranslateTransform.Y)" To="0" Duration="@D200@"/>
                      <DoubleAnimation Storyboard.TargetName="root" Storyboard.TargetProperty="(UIElement.RenderTransform).(TransformGroup.Children)[1].(SkewTransform.AngleY)" To="0" Duration="@D200@"/>
                      <DoubleAnimation Storyboard.TargetName="sh" Storyboard.TargetProperty="Opacity" To="0" Duration="@D200@"/>
                      <DoubleAnimation Storyboard.TargetName="ring" Storyboard.TargetProperty="Opacity" To="0" Duration="@D200@"/>
                      <DoubleAnimation Storyboard.TargetName="shine" Storyboard.TargetProperty="Opacity" To="0" Duration="@D200@"/>
                    </Storyboard>
                  </BeginStoryboard>
                </Trigger.ExitActions>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <!-- Riquadro cliccabile (profili, temi, giochi recenti) -->
    <Style x:Key="Tile" TargetType="Button">
      <Setter Property="Foreground" Value="#FFFFFF"/>
      <Setter Property="Background" Value="{StaticResource CardBg}"/>
      <Setter Property="BorderBrush" Value="#1F1A2C"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="HorizontalContentAlignment" Value="Stretch"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Grid x:Name="root" RenderTransformOrigin="0.5,0.5">
              <Grid.RenderTransform><ScaleTransform ScaleX="1" ScaleY="1"/></Grid.RenderTransform>
              <Border x:Name="bd" CornerRadius="16" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="1.4">
                <Border.Effect><DropShadowEffect Color="#7A00FF" BlurRadius="20" ShadowDepth="0" Opacity="0"/></Border.Effect>
              </Border>
              <Border x:Name="hv" CornerRadius="16" BorderBrush="#7A00FF" BorderThickness="1.4" Opacity="0" IsHitTestVisible="False"/>
              <ContentPresenter Margin="{TemplateBinding Padding}" HorizontalAlignment="{TemplateBinding HorizontalContentAlignment}" VerticalAlignment="{TemplateBinding VerticalContentAlignment}"/>
            </Grid>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Trigger.EnterActions><BeginStoryboard><Storyboard>
                  <DoubleAnimation Storyboard.TargetName="root" Storyboard.TargetProperty="(UIElement.RenderTransform).(ScaleTransform.ScaleX)" To="1.015" Duration="@D150@"/>
                  <DoubleAnimation Storyboard.TargetName="root" Storyboard.TargetProperty="(UIElement.RenderTransform).(ScaleTransform.ScaleY)" To="1.015" Duration="@D150@"/>
                  <DoubleAnimation Storyboard.TargetName="hv" Storyboard.TargetProperty="Opacity" To="1" Duration="@D150@"/>
                  <DoubleAnimation Storyboard.TargetName="bd" Storyboard.TargetProperty="(UIElement.Effect).(DropShadowEffect.Opacity)" To="0.35" Duration="@D150@"/>
                </Storyboard></BeginStoryboard></Trigger.EnterActions>
                <Trigger.ExitActions><BeginStoryboard><Storyboard>
                  <DoubleAnimation Storyboard.TargetName="root" Storyboard.TargetProperty="(UIElement.RenderTransform).(ScaleTransform.ScaleX)" To="1" Duration="@D150@"/>
                  <DoubleAnimation Storyboard.TargetName="root" Storyboard.TargetProperty="(UIElement.RenderTransform).(ScaleTransform.ScaleY)" To="1" Duration="@D150@"/>
                  <DoubleAnimation Storyboard.TargetName="hv" Storyboard.TargetProperty="Opacity" To="0" Duration="@D150@"/>
                  <DoubleAnimation Storyboard.TargetName="bd" Storyboard.TargetProperty="(UIElement.Effect).(DropShadowEffect.Opacity)" To="0" Duration="@D150@"/>
                </Storyboard></BeginStoryboard></Trigger.ExitActions>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <!-- Interruttore -->
    <Style x:Key="Switch" TargetType="CheckBox">
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="VerticalAlignment" Value="Center"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="CheckBox">
            <Grid Width="46" Height="26" Background="Transparent">
              <Border x:Name="track" CornerRadius="13" Background="#1D1828" BorderBrush="#2A173F" BorderThickness="1"/>
              <Border x:Name="on" CornerRadius="13" Background="#7A00FF" Opacity="0">
                <Border.Effect><DropShadowEffect Color="#7A00FF" BlurRadius="12" ShadowDepth="0" Opacity="0.55"/></Border.Effect>
              </Border>
              <Ellipse x:Name="knob" Width="18" Height="18" Fill="#AFA3C7" HorizontalAlignment="Left" Margin="4,0,4,0"/>
            </Grid>
            <ControlTemplate.Triggers>
              <Trigger Property="IsChecked" Value="True">
                <Setter TargetName="on" Property="Opacity" Value="1"/>
                <Setter TargetName="knob" Property="Fill" Value="#FFFFFF"/>
                <Setter TargetName="knob" Property="HorizontalAlignment" Value="Right"/>
              </Trigger>
              <Trigger Property="IsEnabled" Value="False"><Setter Property="Opacity" Value="0.4"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style x:Key="SlideSide" TargetType="RepeatButton">
      <Setter Property="Focusable" Value="False"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="RepeatButton"><Grid Background="#01000000"><Border Height="4" CornerRadius="2" Background="{TemplateBinding Background}"/></Grid></ControlTemplate></Setter.Value></Setter>
    </Style>
    <Style x:Key="Slide" TargetType="Slider">
      <Setter Property="Height" Value="22"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="IsMoveToPointEnabled" Value="True"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Slider">
            <Track x:Name="PART_Track">
              <Track.DecreaseRepeatButton><RepeatButton Style="{StaticResource SlideSide}" Background="#7A00FF" Command="Slider.DecreaseLarge"/></Track.DecreaseRepeatButton>
              <Track.IncreaseRepeatButton><RepeatButton Style="{StaticResource SlideSide}" Background="#2A173F" Command="Slider.IncreaseLarge"/></Track.IncreaseRepeatButton>
              <Track.Thumb><Thumb><Thumb.Template><ControlTemplate TargetType="Thumb"><Ellipse Width="14" Height="14" Fill="#FFFFFF" Stroke="#7A00FF" StrokeThickness="3"/></ControlTemplate></Thumb.Template></Thumb></Track.Thumb>
            </Track>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style x:Key="Input" TargetType="TextBox">
      <Setter Property="Background" Value="#0C0A14"/>
      <Setter Property="Foreground" Value="#FFFFFF"/>
      <Setter Property="CaretBrush" Value="#FFFFFF"/>
      <Setter Property="SelectionBrush" Value="#7A00FF"/>
      <Setter Property="BorderBrush" Value="#2A173F"/>
      <Setter Property="FontSize" Value="13"/>
      <Setter Property="Padding" Value="10,8"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="TextBox">
            <Border x:Name="bd" CornerRadius="10" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="1">
              <ScrollViewer x:Name="PART_ContentHost" Margin="{TemplateBinding Padding}" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsKeyboardFocused" Value="True"><Setter TargetName="bd" Property="BorderBrush" Value="#7A00FF"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style TargetType="ToolTip">
      <Setter Property="Background" Value="#12101B"/>
      <Setter Property="Foreground" Value="#FFFFFF"/>
      <Setter Property="BorderBrush" Value="#2A173F"/>
      <Setter Property="FontSize" Value="12"/>
      <Setter Property="Padding" Value="10,6"/>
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
                    <ControlTemplate TargetType="Thumb"><Border CornerRadius="4" Background="#2A173F"/></ControlTemplate>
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
    <Grid.RenderTransform><TranslateTransform x:Name="rootShift" Y="0"/></Grid.RenderTransform>
    <!-- alone attorno alla finestra: tenuto in cache, altrimenti Windows ricalcola la sfocatura di tutta la finestra a ogni fotogramma di qualsiasi animazione -->
    <Grid IsHitTestVisible="False">
      <Grid.CacheMode><BitmapCache/></Grid.CacheMode>
      <Border x:Name="glow" CornerRadius="22" Background="#080611">
        <Border.Effect><DropShadowEffect Color="#7A00FF" BlurRadius="26" ShadowDepth="0" Opacity="@GLOW@"/></Border.Effect>
      </Border>
    </Grid>
    <Border x:Name="frame" CornerRadius="22" Background="#080611"/>
    <!-- sfondo spaziale: fermo, quindi non costa niente dopo il primo disegno -->
    <Border x:Name="nebula" CornerRadius="22" IsHitTestVisible="False">
      <Border.Background>
        <RadialGradientBrush Center="0.86,0.62" GradientOrigin="0.86,0.62" RadiusX="0.55" RadiusY="0.6">
          <GradientStop Color="#3D7A00FF" Offset="0"/><GradientStop Color="#1A7A00FF" Offset="0.45"/><GradientStop Color="#007A00FF" Offset="1"/>
        </RadialGradientBrush>
      </Border.Background>
    </Border>
    <Canvas x:Name="spaceStars" IsHitTestVisible="False" ClipToBounds="True">
      <Path x:Name="starsA" Fill="#FFFFFF" Opacity="0.45"/>
      <Path x:Name="starsB" Fill="#B66AFF" Opacity="0.65"/>
    </Canvas>
    <Border CornerRadius="22">
      <Grid x:Name="shell">
        <Grid.ColumnDefinitions>
          <ColumnDefinition x:Name="colSide" Width="232"/>
          <ColumnDefinition Width="*"/>
        </Grid.ColumnDefinitions>
        <Grid.RowDefinitions>
          <RowDefinition Height="66"/>
          <RowDefinition Height="*"/>
        </Grid.RowDefinitions>

        <!-- BARRA LATERALE (più scura del contenuto) -->
        <Border x:Name="sidebar" Grid.RowSpan="2" CornerRadius="22,0,0,22" BorderBrush="#15111F" BorderThickness="0,0,1,0">
          <Border.Background>
            <LinearGradientBrush StartPoint="0,0" EndPoint="0,1">
              <GradientStop Color="#0B0716" Offset="0"/>
              <GradientStop Color="#05030A" Offset="1"/>
            </LinearGradientBrush>
          </Border.Background>
          <Border.RenderTransform><TranslateTransform x:Name="sideShift" X="0"/></Border.RenderTransform>
        </Border>
        <Border x:Name="logoArea" Grid.Row="0" Grid.Column="0" Background="#01000000" Padding="20,0,10,0">
          <StackPanel Orientation="Horizontal" VerticalAlignment="Center">
            <Image x:Name="imgLogo" Width="38" Height="38" Margin="0,0,10,0">
              <Image.Effect><DropShadowEffect x:Name="logoGlow" Color="#B66AFF" BlurRadius="16" ShadowDepth="0" Opacity="0.0"/></Image.Effect>
            </Image>
            <StackPanel x:Name="logoText" VerticalAlignment="Center">
              <TextBlock Text="Stellar" Style="{StaticResource H1}" FontSize="20" Margin="0,-2,0,0"/>
              <TextBlock Text="Launcher" Foreground="#B66AFF" FontSize="12" FontWeight="SemiBold" Margin="1,-3,0,0"/>
            </StackPanel>
          </StackPanel>
        </Border>

        <Grid x:Name="sideBody" Grid.Row="1" Grid.Column="0" Margin="14,10,14,16">
          <Grid.RowDefinitions>
            <RowDefinition Height="*"/>
            <RowDefinition Height="Auto"/>
          </Grid.RowDefinitions>
          <Grid.RenderTransform><TranslateTransform x:Name="navShift" X="0"/></Grid.RenderTransform>
          <Grid VerticalAlignment="Top">
            <!-- indicatore viola che si sposta sulla voce attiva -->
            <Border x:Name="navIndicator" Height="44" VerticalAlignment="Top" CornerRadius="12" IsHitTestVisible="False">
              <Border.RenderTransform><TranslateTransform x:Name="navIndY" Y="0"/></Border.RenderTransform>
              <Border.Background>
                <LinearGradientBrush StartPoint="0,0" EndPoint="1,0">
                  <GradientStop Color="#557A00FF" Offset="0"/>
                  <GradientStop Color="#1A7A00FF" Offset="0.7"/>
                  <GradientStop Color="#0A7A00FF" Offset="1"/>
                </LinearGradientBrush>
              </Border.Background>
              <Grid>
                <Border CornerRadius="12" BorderBrush="#447A00FF" BorderThickness="1"/>
                <Grid ClipToBounds="True">
                  <Border Width="90" HorizontalAlignment="Left">
                    <Border.RenderTransform><TranslateTransform x:Name="navSweepX" X="-100"/></Border.RenderTransform>
                    <Border.Background>
                      <LinearGradientBrush StartPoint="0,0" EndPoint="1,0"><GradientStop Color="#00B66AFF" Offset="0"/><GradientStop Color="#66B66AFF" Offset="0.5"/><GradientStop Color="#00B66AFF" Offset="1"/></LinearGradientBrush>
                    </Border.Background>
                  </Border>
                </Grid>
                <Border Width="3" Height="24" CornerRadius="2" Background="#B66AFF" HorizontalAlignment="Left" Margin="-1,0,0,0" RenderTransformOrigin="0.5,0.5">
                  <Border.RenderTransform><ScaleTransform x:Name="navLineS" ScaleY="1"/></Border.RenderTransform>
                  <Border.Effect><DropShadowEffect Color="#B66AFF" BlurRadius="10" ShadowDepth="0" Opacity="0.9"/></Border.Effect>
                </Border>
              </Grid>
            </Border>
            <StackPanel x:Name="navPanel">
              <Button x:Name="navHome" Style="{StaticResource Nav}" ToolTip="Home"><StackPanel Orientation="Horizontal"><TextBlock Text="&#xE80F;" FontFamily="{StaticResource Ico}" FontSize="17" Width="32" VerticalAlignment="Center"/><TextBlock Text="Home" VerticalAlignment="Center"/></StackPanel></Button>
              <Button x:Name="navLib" Style="{StaticResource Nav}" ToolTip="Libreria"><StackPanel Orientation="Horizontal"><TextBlock Text="&#xE7FC;" FontFamily="{StaticResource Ico}" FontSize="17" Width="32" VerticalAlignment="Center"/><TextBlock Text="Libreria" VerticalAlignment="Center"/></StackPanel></Button>
              <Button x:Name="navOpt" Style="{StaticResource Nav}" ToolTip="Ottimizzazioni"><StackPanel Orientation="Horizontal"><TextBlock Text="&#xE945;" FontFamily="{StaticResource Ico}" FontSize="17" Width="32" VerticalAlignment="Center"/><TextBlock Text="Ottimizzazioni" VerticalAlignment="Center"/></StackPanel></Button>
              <Button x:Name="navPerf" Style="{StaticResource Nav}" ToolTip="Prestazioni"><StackPanel Orientation="Horizontal"><TextBlock Text="&#xE9D9;" FontFamily="{StaticResource Ico}" FontSize="17" Width="32" VerticalAlignment="Center"/><TextBlock Text="Prestazioni" VerticalAlignment="Center"/></StackPanel></Button>
              <Button x:Name="navTools" Style="{StaticResource Nav}" ToolTip="Strumenti"><StackPanel Orientation="Horizontal"><TextBlock Text="&#xE90F;" FontFamily="{StaticResource Ico}" FontSize="17" Width="32" VerticalAlignment="Center"/><TextBlock Text="Strumenti" VerticalAlignment="Center"/></StackPanel></Button>
              <Button x:Name="navPc" Style="{StaticResource Nav}" ToolTip="Il tuo PC"><StackPanel Orientation="Horizontal"><TextBlock Text="&#xE7F4;" FontFamily="{StaticResource Ico}" FontSize="17" Width="32" VerticalAlignment="Center"/><TextBlock Text="Il tuo PC" VerticalAlignment="Center"/></StackPanel></Button>
              <Button x:Name="navFps" Style="{StaticResource Nav}" ToolTip="FPS"><StackPanel Orientation="Horizontal"><TextBlock Text="&#xEC4A;" FontFamily="{StaticResource Ico}" FontSize="17" Width="32" VerticalAlignment="Center"/><TextBlock Text="FPS" VerticalAlignment="Center"/></StackPanel></Button>
              <Button x:Name="navDisc" Style="{StaticResource Nav}" ToolTip="Discord"><StackPanel Orientation="Horizontal"><TextBlock Text="&#xE8BD;" FontFamily="{StaticResource Ico}" FontSize="17" Width="32" VerticalAlignment="Center"/><TextBlock Text="Discord" VerticalAlignment="Center"/></StackPanel></Button>
              <Button x:Name="navCloud" Style="{StaticResource Nav}" ToolTip="Cloud"><StackPanel Orientation="Horizontal"><TextBlock Text="&#xE753;" FontFamily="{StaticResource Ico}" FontSize="17" Width="32" VerticalAlignment="Center"/><TextBlock Text="Cloud" VerticalAlignment="Center"/></StackPanel></Button>
              <Button x:Name="navSet" Style="{StaticResource Nav}" ToolTip="Impostazioni"><StackPanel Orientation="Horizontal"><TextBlock Text="&#xE713;" FontFamily="{StaticResource Ico}" FontSize="17" Width="32" VerticalAlignment="Center"/><TextBlock Text="Impostazioni" VerticalAlignment="Center"/></StackPanel></Button>
            </StackPanel>
          </Grid>
          <!-- profilo utente -->
          <Border Grid.Row="1" x:Name="profileBox" CornerRadius="14" Background="#0E0B18" BorderBrush="#1A1526" BorderThickness="1" Padding="12,10" Cursor="Hand">
            <StackPanel Orientation="Horizontal">
              <Grid Width="38" Height="38">
                <Ellipse Fill="{StaticResource AccGrad}"/>
                <TextBlock x:Name="lblAvatar" Text="?" Foreground="@ONACC@" FontSize="16" FontWeight="Bold" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                <Ellipse x:Name="dotOnline" Width="11" Height="11" Fill="#00D26A" Stroke="#0E0B18" StrokeThickness="2" HorizontalAlignment="Right" VerticalAlignment="Bottom"/>
              </Grid>
              <StackPanel x:Name="profileText" Margin="10,0,0,0" VerticalAlignment="Center">
                <TextBlock x:Name="lblUser" Text="Giocatore" Foreground="White" FontSize="13" FontWeight="SemiBold" TextTrimming="CharacterEllipsis" MaxWidth="130"/>
                <TextBlock x:Name="lblOnline" Text="Online" Foreground="#00D26A" FontSize="11"/>
              </StackPanel>
            </StackPanel>
          </Border>
        </Grid>

        <!-- BARRA SUPERIORE -->
        <Grid x:Name="topBar" Grid.Row="0" Grid.Column="1" Background="#01000000" Margin="24,0,14,0">
          <StackPanel Orientation="Horizontal" VerticalAlignment="Center">
            <TextBlock x:Name="lblTitle" Text="Home" Style="{StaticResource H1}" FontSize="22" VerticalAlignment="Center"/>
            <TextBlock x:Name="lblSubTitle" Text="" Foreground="#AFA3C7" FontSize="12" VerticalAlignment="Center" Margin="14,4,0,0"/>
          </StackPanel>
          <!-- indicatore di stato: PRONTO / AVVIO / IN GIOCO -->
          <Border x:Name="statusPill" HorizontalAlignment="Center" VerticalAlignment="Center" CornerRadius="15" Padding="14,6" Background="#0D1F16" BorderBrush="#2200D26A" BorderThickness="1">
            <StackPanel Orientation="Horizontal">
              <Grid Width="12" Height="12" Margin="0,0,8,0" VerticalAlignment="Center">
                <Ellipse x:Name="statusDot" Fill="#00D26A">
                  <Ellipse.Effect><DropShadowEffect x:Name="statusDotGlow" Color="#00D26A" BlurRadius="10" ShadowDepth="0" Opacity="0.9"/></Ellipse.Effect>
                </Ellipse>
                <Path x:Name="statusSpin" Stroke="#FFFFFF" StrokeThickness="2" Data="M 6,1 A 5,5 0 0 1 11,6" Visibility="Collapsed" RenderTransformOrigin="0.5,0.5">
                  <Path.RenderTransform><RotateTransform x:Name="statusSpinRot" Angle="0"/></Path.RenderTransform>
                </Path>
              </Grid>
              <TextBlock x:Name="lblStatus" Text="PRONTO" Foreground="#00D26A" FontSize="12" FontWeight="Bold" VerticalAlignment="Center"/>
            </StackPanel>
          </Border>
          <StackPanel Orientation="Horizontal" HorizontalAlignment="Right" VerticalAlignment="Center">
            <Grid>
              <Button x:Name="btnBell" Style="{StaticResource BtnIcon}" Content="&#xEA8F;" ToolTip="Notifiche"/>
              <Border x:Name="bellBadge" Width="16" Height="16" CornerRadius="8" Background="#7A00FF" HorizontalAlignment="Right" VerticalAlignment="Top" Margin="0,1,1,0" Visibility="Collapsed" IsHitTestVisible="False">
                <TextBlock x:Name="lblBellCount" Text="0" FontSize="9" FontWeight="Bold" Foreground="@ONACC@" HorizontalAlignment="Center" VerticalAlignment="Center"/>
              </Border>
            </Grid>
            <Grid>
              <Button x:Name="btnUpdIcon" Style="{StaticResource BtnIcon}" Content="&#xE896;" ToolTip="Aggiornamenti"/>
              <Ellipse x:Name="updDot" Width="8" Height="8" Fill="#00D26A" HorizontalAlignment="Right" VerticalAlignment="Top" Margin="0,5,6,0" Visibility="Collapsed" IsHitTestVisible="False"/>
            </Grid>
            <Button x:Name="btnQuick" Style="{StaticResource BtnIcon}" Content="&#xE713;" ToolTip="Impostazioni rapide"/>
            <Rectangle Width="1" Height="18" Fill="#2A2238" Margin="8,0"/>
            <Button x:Name="btnMin" Style="{StaticResource BtnIcon}" Content="&#xE921;" FontSize="10" ToolTip="Riduci a icona"/>
            <Button x:Name="btnMax" Style="{StaticResource BtnIcon}" Content="&#xE922;" FontSize="10" ToolTip="Ingrandisci"/>
            <Button x:Name="btnClose" Style="{StaticResource BtnCloseWin}" Content="&#xE8BB;" FontSize="10" ToolTip="Chiudi"/>
          </StackPanel>
        </Grid>

        <!-- CONTENUTO DELLE PAGINE -->
        <Grid x:Name="pageHost" Grid.Row="1" Grid.Column="1" Margin="24,4,18,18">

          <!-- ===================== HOME ===================== -->
          <ScrollViewer x:Name="pgHome" VerticalScrollBarVisibility="Auto">
            <Grid x:Name="homeGrid" Margin="0,0,8,6">
              <Grid.RowDefinitions>
                <RowDefinition Height="Auto"/>
                <RowDefinition Height="Auto"/>
                <RowDefinition Height="Auto"/>
                <RowDefinition Height="Auto"/>
              </Grid.RowDefinitions>

              <!-- PRESENTAZIONE: titoli che si alternano, gioco scelto sullo sfondo, un solo pulsante principale -->
              <Grid x:Name="hero" Grid.Row="0" Height="424">
                <Border x:Name="heroBg" CornerRadius="20" Background="#2A173F"/>
                <Border CornerRadius="20">
                  <Border.Background>
                    <LinearGradientBrush StartPoint="0,0" EndPoint="1,0">
                      <GradientStop Color="#F5080611" Offset="0"/>
                      <GradientStop Color="#C8080611" Offset="0.45"/>
                      <GradientStop Color="#18080611" Offset="1"/>
                    </LinearGradientBrush>
                  </Border.Background>
                </Border>
                <Border CornerRadius="20">
                  <Border.Background>
                    <LinearGradientBrush StartPoint="0,0" EndPoint="0,1">
                      <GradientStop Color="#00080611" Offset="0.4"/>
                      <GradientStop Color="#E0080611" Offset="1"/>
                    </LinearGradientBrush>
                  </Border.Background>
                </Border>
                <Canvas x:Name="heroStars" IsHitTestVisible="False" ClipToBounds="True"/>
                <Border CornerRadius="20" BorderThickness="1" BorderBrush="#402A173F" IsHitTestVisible="False"/>
                <Grid Margin="38,26,24,24">
                  <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/></Grid.RowDefinitions>
                  <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition x:Name="heroGameCol" Width="318"/></Grid.ColumnDefinitions>
                  <Grid x:Name="heroTitleBox" Grid.ColumnSpan="2" Height="126" MaxWidth="740" HorizontalAlignment="Left">
                    <WrapPanel x:Name="heroTitle" VerticalAlignment="Bottom">
                      <WrapPanel.RenderTransform><TranslateTransform x:Name="heroTitleY" Y="0"/></WrapPanel.RenderTransform>
                    </WrapPanel>
                  </Grid>
                  <Grid x:Name="tickHost" Grid.Row="1" Grid.ColumnSpan="2" Height="24" MaxWidth="620" HorizontalAlignment="Left" Margin="2,14,0,0" ClipToBounds="True">
                    <StackPanel x:Name="tickRow" Orientation="Horizontal">
                      <StackPanel.RenderTransform><TranslateTransform x:Name="tickX" X="0"/></StackPanel.RenderTransform>
                    </StackPanel>
                  </Grid>
                  <WrapPanel Grid.Row="2" VerticalAlignment="Bottom" Margin="0,0,10,0">
                    <Button x:Name="btnStart" Style="{StaticResource BtnPrimary}" Height="62" MinWidth="216" FontSize="18" Margin="0,10,12,0">
                      <StackPanel Orientation="Horizontal">
                        <Path Fill="{Binding Foreground, RelativeSource={RelativeSource AncestorType=Button}}" Width="15" Height="18" Stretch="Uniform" VerticalAlignment="Center" Margin="0,0,14,0" Data="M 0,0 L 15,9 L 0,18 Z"/>
                        <TextBlock x:Name="lblStartText" Text="AVVIA GIOCO" FontFamily="{StaticResource Disp}" FontWeight="Bold" VerticalAlignment="Center"/>
                      </StackPanel>
                    </Button>
                    <Button x:Name="btnLibHome" Style="{StaticResource BtnGhost}" Height="62" MinWidth="142" FontSize="14" Content="Apri la libreria" Margin="0,10,0,0"/>
                  </WrapPanel>
                  <!-- gioco in evidenza -->
                  <Border x:Name="heroGame" Grid.Row="2" Grid.Column="1" VerticalAlignment="Bottom" CornerRadius="16" Background="#C7080611" BorderBrush="#552A173F" BorderThickness="1" Padding="16,14">
                    <StackPanel>
                      <Grid Margin="0,0,0,8">
                        <Border x:Name="storeBadge" CornerRadius="7" Padding="9,3" HorizontalAlignment="Left" VerticalAlignment="Center" Background="#CC12101B" BorderBrush="#7A00FF" BorderThickness="1">
                          <StackPanel Orientation="Horizontal">
                            <TextBlock Text="&#xE719;" FontFamily="{StaticResource Ico}" FontSize="11" Foreground="#B66AFF" VerticalAlignment="Center" Margin="0,0,6,0"/>
                            <TextBlock x:Name="lblStore" Text="Steam" Foreground="White" FontSize="11" FontWeight="SemiBold"/>
                          </StackPanel>
                        </Border>
                        <StackPanel Orientation="Horizontal" HorizontalAlignment="Right">
                          <Button x:Name="btnFav" Style="{StaticResource BtnIcon}" ToolTip="Preferito"><TextBlock x:Name="lblFav" Text="&#xE734;" FontFamily="{StaticResource Ico}" FontSize="16" Foreground="#FDE68A"/></Button>
                          <Button x:Name="btnChange" Style="{StaticResource BtnIcon}" ToolTip="Cambia il gioco in evidenza" Content="&#xE8AB;"/>
                        </StackPanel>
                      </Grid>
                      <StackPanel x:Name="heroText">
                        <TextBlock x:Name="lblGameName" Text="" Style="{StaticResource H1}" FontSize="24" TextTrimming="CharacterEllipsis"/>
                        <TextBlock x:Name="lblGameDesc" Text="" Foreground="#D6CDEB" FontSize="12" TextWrapping="Wrap" MaxHeight="34" TextTrimming="CharacterEllipsis" Margin="0,3,0,5"/>
                        <TextBlock x:Name="lblGameHours" Text="" Foreground="#B66AFF" FontSize="12" FontWeight="SemiBold" TextTrimming="CharacterEllipsis"/>
                      </StackPanel>
                      <Grid x:Name="heroNav" Margin="0,10,0,0">
                        <StackPanel x:Name="heroDots" Orientation="Horizontal" HorizontalAlignment="Left" VerticalAlignment="Center"/>
                        <StackPanel Orientation="Horizontal" HorizontalAlignment="Right">
                          <Button x:Name="heroPrev" Style="{StaticResource BtnRound}" Width="32" Height="32" FontSize="11" Content="&#xE76B;" Margin="0,0,8,0" ToolTip="Gioco precedente"/>
                          <Button x:Name="heroNext" Style="{StaticResource BtnRound}" Width="32" Height="32" FontSize="11" Content="&#xE76C;" ToolTip="Gioco successivo"/>
                        </StackPanel>
                      </Grid>
                    </StackPanel>
                  </Border>
                </Grid>
                <!-- caricamento del gioco -->
                <Grid x:Name="launchOv" Visibility="Collapsed">
                  <Border CornerRadius="20" Background="#E8080611"/>
                  <StackPanel VerticalAlignment="Center" HorizontalAlignment="Center" Width="470">
                    <TextBlock x:Name="lblLaunchTitle" Text="Avvio" Style="{StaticResource H1}" FontSize="24" HorizontalAlignment="Center"/>
                    <TextBlock x:Name="lblLaunchStep" Text="" Foreground="#B66AFF" FontSize="13" HorizontalAlignment="Center" Margin="0,6,0,14"/>
                    <Grid Height="6" ClipToBounds="True">
                      <Border CornerRadius="3" Background="#1D1828"/>
                      <Border x:Name="launchBar" CornerRadius="3" HorizontalAlignment="Left" Width="0" Background="{StaticResource AccGrad}">
                        <Border.Effect><DropShadowEffect Color="#7A00FF" BlurRadius="12" ShadowDepth="0" Opacity="0.8"/></Border.Effect>
                      </Border>
                      <Border x:Name="launchShine" Width="80" HorizontalAlignment="Left" CornerRadius="3">
                        <Border.Background>
                          <LinearGradientBrush StartPoint="0,0" EndPoint="1,0">
                            <GradientStop Color="#00FFFFFF" Offset="0"/>
                            <GradientStop Color="#88FFFFFF" Offset="0.5"/>
                            <GradientStop Color="#00FFFFFF" Offset="1"/>
                          </LinearGradientBrush>
                        </Border.Background>
                        <Border.RenderTransform><TranslateTransform x:Name="launchShineX" X="-80"/></Border.RenderTransform>
                      </Border>
                    </Grid>
                    <StackPanel x:Name="spLaunchLog" Margin="0,14,0,0"/>
                    <Button x:Name="btnLaunchHide" Style="{StaticResource BtnLink}" Content="Nascondi" HorizontalAlignment="Center" Margin="0,10,0,0"/>
                  </StackPanel>
                </Grid>
              </Grid>

              <UniformGrid x:Name="homeRightCol" Grid.Row="1" Columns="3" Margin="0,16,0,0">
                <Border Style="{StaticResource Card}" Padding="16" Margin="0,0,12,0">
                  <StackPanel>
                    <Grid Margin="0,0,0,12">
                      <TextBlock Text="Giochi recenti" Style="{StaticResource CardHead}"/>
                      <Button x:Name="btnSeeAll" Style="{StaticResource BtnLink}" Content="Vedi tutti &#x203A;"/>
                    </Grid>
                    <UniformGrid x:Name="wpRecent" Columns="3" Height="84"/>
                    <TextBlock x:Name="lblNoRecent" Text="Qui compariranno gli ultimi giochi aperti." Style="{StaticResource Small}" Visibility="Collapsed"/>
                  </StackPanel>
                </Border>
                <Border Style="{StaticResource Card}" Padding="16" Margin="0,0,12,0">
                  <Grid>
                    <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
                    <Grid Width="40" Height="40" Margin="0,0,12,0" VerticalAlignment="Top">
                      <Ellipse x:Name="sysStateBg" Fill="#1A00D26A"/>
                      <TextBlock x:Name="sysStateIcon" Text="&#xE73E;" FontFamily="{StaticResource Ico}" Foreground="#00D26A" FontSize="16" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                    </Grid>
                    <StackPanel Grid.Column="1">
                      <TextBlock Text="Stato sistema" Style="{StaticResource Small}"/>
                      <TextBlock x:Name="lblSysState" Text="Controllo in corso" Foreground="White" FontSize="14" FontWeight="SemiBold" Margin="0,2,0,2"/>
                      <TextBlock x:Name="lblSysDetail" Text="" Style="{StaticResource Small}"/>
                    </StackPanel>
                  </Grid>
                </Border>
                <Border Style="{StaticResource Card}" Padding="16">
                  <Grid>
                    <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
                    <Grid Width="40" Height="40" Margin="0,0,12,0" VerticalAlignment="Top">
                      <Ellipse Fill="#262A173F"/>
                      <TextBlock Text="&#xE896;" FontFamily="{StaticResource Ico}" Foreground="#B66AFF" FontSize="16" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                    </Grid>
                    <StackPanel Grid.Column="1">
                      <TextBlock Text="Aggiornamenti" Style="{StaticResource Small}"/>
                      <TextBlock x:Name="lblUpdTitle" Text="Versione" Foreground="White" FontSize="14" FontWeight="SemiBold" Margin="0,2,0,2"/>
                      <TextBlock x:Name="lblUpdSub" Text="" Style="{StaticResource Small}"/>
                      <StackPanel Orientation="Horizontal" Margin="0,8,0,0"><TextBlock Text="profilo di avvio" Style="{StaticResource Small}" Margin="0,0,8,0"/><Button x:Name="btnProfileHome" Style="{StaticResource BtnLink}" Content="Massime prestazioni"/></StackPanel>
                      <Button x:Name="btnUpdHome" Style="{StaticResource BtnSmallAcc}" Content="Installa" HorizontalAlignment="Left" Margin="0,10,0,0" Visibility="Collapsed"/>
                    </StackPanel>
                  </Grid>
                </Border>
              </UniformGrid>

              <!-- PRESTAZIONI -->
              <UniformGrid x:Name="perfGrid" Grid.Row="2" Columns="4" Margin="0,16,0,0">
                <Border Style="{StaticResource Card}" Margin="0,0,12,0" Padding="16,14">
                  <StackPanel>
                    <Grid Height="62">
                      <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
                      <!-- cerchio: il tratto colorato si accorcia e si allunga con l'uso (42,41 = circonferenza divisa per lo spessore) -->
                      <Grid Width="58" Height="58" Margin="0,0,14,0" VerticalAlignment="Center">
                        <Ellipse Stroke="#1D1828" StrokeThickness="4"/>
                        <Ellipse x:Name="ringCpu" Stroke="#B66AFF" StrokeThickness="4" StrokeDashArray="42.41 42.41" StrokeDashOffset="42.41" RenderTransformOrigin="0.5,0.5"><Ellipse.RenderTransform><RotateTransform Angle="-90"/></Ellipse.RenderTransform></Ellipse>
                        <TextBlock Text="CPU" FontSize="12" FontWeight="SemiBold" Foreground="#FFFFFF" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                      </Grid>
                      <StackPanel Grid.Column="1" VerticalAlignment="Center">
                        <TextBlock x:Name="lblCpu" Text="--" Style="{StaticResource Big}" FontSize="28"/>
                        <TextBlock x:Name="lblCpuSub" Text="" Style="{StaticResource Small}" TextTrimming="CharacterEllipsis" TextWrapping="NoWrap"/>
                      </StackPanel>
                      <TextBlock x:Name="lblCpuTemp" Grid.Column="1" Text="" Style="{StaticResource Small}" HorizontalAlignment="Right" VerticalAlignment="Top" Margin="0,4,0,0"/>
                    </Grid>
                    <Canvas x:Name="cvCpu" Height="44" Margin="0,10,0,0" ClipToBounds="True">
                      <Polygon x:Name="polyCpuFill"><Polygon.Fill><LinearGradientBrush StartPoint="0,0" EndPoint="0,1"><GradientStop Color="#66B66AFF" Offset="0"/><GradientStop Color="#08B66AFF" Offset="1"/></LinearGradientBrush></Polygon.Fill></Polygon>
                      <Polyline x:Name="polyCpu" Stroke="#B66AFF" StrokeThickness="1.8" StrokeLineJoin="Round"/>
                    </Canvas>
                  </StackPanel>
                </Border>
                <Border Style="{StaticResource Card}" Margin="0,0,12,0" Padding="16,14">
                  <StackPanel>
                    <Grid Height="62">
                      <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
                      <!-- cerchio: il tratto colorato si accorcia e si allunga con l'uso (42,41 = circonferenza divisa per lo spessore) -->
                      <Grid Width="58" Height="58" Margin="0,0,14,0" VerticalAlignment="Center">
                        <Ellipse Stroke="#1D1828" StrokeThickness="4"/>
                        <Ellipse x:Name="ringRam" Stroke="#5B8CFF" StrokeThickness="4" StrokeDashArray="42.41 42.41" StrokeDashOffset="42.41" RenderTransformOrigin="0.5,0.5"><Ellipse.RenderTransform><RotateTransform Angle="-90"/></Ellipse.RenderTransform></Ellipse>
                        <TextBlock Text="RAM" FontSize="12" FontWeight="SemiBold" Foreground="#FFFFFF" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                      </Grid>
                      <StackPanel Grid.Column="1" VerticalAlignment="Center">
                        <TextBlock x:Name="lblRam" Text="--" Style="{StaticResource Big}" FontSize="28"/>
                        <TextBlock x:Name="lblRamSub" Text="" Style="{StaticResource Small}" TextTrimming="CharacterEllipsis" TextWrapping="NoWrap"/>
                      </StackPanel>
                    </Grid>
                    <Canvas x:Name="cvRam" Height="44" Margin="0,10,0,0" ClipToBounds="True">
                      <Polygon x:Name="polyRamFill"><Polygon.Fill><LinearGradientBrush StartPoint="0,0" EndPoint="0,1"><GradientStop Color="#665B8CFF" Offset="0"/><GradientStop Color="#085B8CFF" Offset="1"/></LinearGradientBrush></Polygon.Fill></Polygon>
                      <Polyline x:Name="polyRam" Stroke="#5B8CFF" StrokeThickness="1.8" StrokeLineJoin="Round"/>
                    </Canvas>
                  </StackPanel>
                </Border>
                <Border Style="{StaticResource Card}" Margin="0,0,12,0" Padding="16,14">
                  <StackPanel>
                    <Grid Height="62">
                      <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
                      <!-- cerchio: il tratto colorato si accorcia e si allunga con l'uso (42,41 = circonferenza divisa per lo spessore) -->
                      <Grid Width="58" Height="58" Margin="0,0,14,0" VerticalAlignment="Center">
                        <Ellipse Stroke="#1D1828" StrokeThickness="4"/>
                        <Ellipse x:Name="ringGpu" Stroke="#00D26A" StrokeThickness="4" StrokeDashArray="42.41 42.41" StrokeDashOffset="42.41" RenderTransformOrigin="0.5,0.5"><Ellipse.RenderTransform><RotateTransform Angle="-90"/></Ellipse.RenderTransform></Ellipse>
                        <TextBlock x:Name="lblGpuHead" Text="GPU" FontSize="12" FontWeight="SemiBold" Foreground="#FFFFFF" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                      </Grid>
                      <StackPanel Grid.Column="1" VerticalAlignment="Center">
                        <TextBlock x:Name="lblGpu" Text="--" Style="{StaticResource Big}" FontSize="28"/>
                        <TextBlock x:Name="lblGpuSub" Text="" Style="{StaticResource Small}" TextTrimming="CharacterEllipsis" TextWrapping="NoWrap"/>
                      </StackPanel>
                      <TextBlock x:Name="lblGpuTemp" Grid.Column="1" Text="" Style="{StaticResource Small}" HorizontalAlignment="Right" VerticalAlignment="Top" Margin="0,4,0,0"/>
                    </Grid>
                    <Canvas x:Name="cvGpu" Height="44" Margin="0,10,0,0" ClipToBounds="True">
                      <Polygon x:Name="polyGpuFill"><Polygon.Fill><LinearGradientBrush StartPoint="0,0" EndPoint="0,1"><GradientStop Color="#6600D26A" Offset="0"/><GradientStop Color="#0800D26A" Offset="1"/></LinearGradientBrush></Polygon.Fill></Polygon>
                      <Polyline x:Name="polyGpu" Stroke="#00D26A" StrokeThickness="1.8" StrokeLineJoin="Round"/>
                    </Canvas>
                  </StackPanel>
                </Border>
                <Border Style="{StaticResource Card}" Padding="16,14">
                  <StackPanel>
                    <StackPanel Orientation="Horizontal"><TextBlock Text="&#xE916;" Style="{StaticResource IconText}" Margin="0,0,8,0"/><TextBlock Text="Sessione" Style="{StaticResource CardHead}"/></StackPanel>
                    <TextBlock x:Name="lblSession" Text="00:00:00" Style="{StaticResource Big}" Margin="0,8,0,0"/>
                    <TextBlock x:Name="lblSessionSub" Text="nessuna partita in corso" Style="{StaticResource Small}" TextTrimming="CharacterEllipsis" TextWrapping="NoWrap"/>
                    <Grid Height="6" Margin="0,27,0,0" ClipToBounds="True">
                      <Border CornerRadius="3" Background="#1D1828"/>
                      <Border x:Name="sessBar" CornerRadius="3" HorizontalAlignment="Left" Width="0" Background="{StaticResource AccGrad}"/>
                    </Grid>
                    <TextBlock Text="la barra si riempie ogni 2 ore, solo indicativa" Style="{StaticResource Small}" FontSize="10" Margin="0,6,0,0" Opacity="0.7"/>
                  </StackPanel>
                </Border>
              </UniformGrid>

              <!-- STATISTICHE + REGISTRO -->
              <Grid Grid.Row="3" Margin="0,16,0,0">
                <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="16"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
                <Border Style="{StaticResource Card}">
                  <StackPanel>
                    <Grid Margin="0,0,0,14">
                      <TextBlock Text="Statistiche" Style="{StaticResource CardHead}"/>
                      <Button x:Name="btnHistory" Style="{StaticResource BtnLink}" Content="Cronologia e statistiche avanzate &#x203A;"/>
                    </Grid>
                    <UniformGrid Columns="2">
                      <StackPanel Margin="0,0,10,14">
                        <TextBlock x:Name="lblStGame" Text="0 h" Style="{StaticResource Big}" FontSize="24"/>
                        <TextBlock x:Name="lblStGameName" Text="ore giocate a questo gioco" Style="{StaticResource Small}" TextTrimming="CharacterEllipsis" TextWrapping="NoWrap"/>
                      </StackPanel>
                      <StackPanel Margin="0,0,0,14">
                        <TextBlock x:Name="lblStTotal" Text="0 h" Style="{StaticResource Big}" FontSize="24"/>
                        <TextBlock Text="ore totali su tutti i giochi" Style="{StaticResource Small}"/>
                      </StackPanel>
                      <StackPanel Margin="0,0,10,0">
                        <TextBlock x:Name="lblStSessions" Text="0" Style="{StaticResource Big}" FontSize="24"/>
                        <TextBlock Text="sessioni registrate con Stellar" Style="{StaticResource Small}"/>
                      </StackPanel>
                      <StackPanel>
                        <TextBlock x:Name="lblStLast" Text="mai" Style="{StaticResource Big}" FontSize="24" TextTrimming="CharacterEllipsis"/>
                        <TextBlock x:Name="lblStLastSub" Text="ultima sessione" Style="{StaticResource Small}" TextTrimming="CharacterEllipsis" TextWrapping="NoWrap"/>
                      </StackPanel>
                    </UniformGrid>
                  </StackPanel>
                </Border>
                <Border Grid.Column="2" Style="{StaticResource Card}">
                  <StackPanel>
                    <Grid Margin="0,0,0,10">
                      <TextBlock Text="Registro attività" Style="{StaticResource CardHead}"/>
                      <Button x:Name="btnLogAll" Style="{StaticResource BtnLink}" Content="Tutte le notifiche &#x203A;"/>
                    </Grid>
                    <StackPanel x:Name="spLog"/>
                    <TextBlock x:Name="lblNoLog" Text="Ancora nessuna operazione." Style="{StaticResource Small}"/>
                  </StackPanel>
                </Border>
              </Grid>
            </Grid>
          </ScrollViewer>

          <!-- ===================== LIBRERIA ===================== -->
          <Grid x:Name="pgLib" Visibility="Collapsed">
            <Grid.RowDefinitions>
              <RowDefinition Height="Auto"/>
              <RowDefinition Height="Auto"/>
              <RowDefinition Height="*"/>
            </Grid.RowDefinitions>
            <Border Grid.RowSpan="2" CornerRadius="12" Background="#99130E20" BorderBrush="#1F1A2C" BorderThickness="1" Margin="0,0,14,10"/>
            <Grid Margin="12,12,26,10">
              <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
              <Border CornerRadius="7" Background="#0C0A14" BorderBrush="#807A00FF" BorderThickness="1" Height="34" Margin="0,0,10,0">
                <Grid>
                  <TextBlock Text="&#xE721;" FontFamily="{StaticResource Ico}" Foreground="#AFA3C7" FontSize="13" VerticalAlignment="Center" Margin="14,0,0,0"/>
                  <TextBox x:Name="txtSearch" Background="Transparent" Foreground="White" CaretBrush="White" BorderThickness="0" Padding="2,0" FontSize="13" VerticalContentAlignment="Center" Margin="36,0,10,0"/>
                  <TextBlock x:Name="lblSearchHint" Text="Cerca un gioco" Foreground="#6E6290" FontSize="13" VerticalAlignment="Center" Margin="40,0,0,0" IsHitTestVisible="False"/>
                </Grid>
              </Border>
              <StackPanel Grid.Column="1" Orientation="Horizontal" HorizontalAlignment="Right" VerticalAlignment="Center">
                <Button x:Name="sName" Tag="name" Style="{StaticResource LibChip}" Content="A-Z" ToolTip="Ordine alfabetico" Margin="0,0,6,0" Padding="12,0"/>
                <Button x:Name="sHours" Tag="hours" Style="{StaticResource LibChip}" Content="Ore giocate" ToolTip="Prima i più giocati" Margin="0,0,6,0" Padding="12,0"/>
                <Button x:Name="sRecent" Tag="recent" Style="{StaticResource LibChip}" Content="Ultima sessione" ToolTip="Prima quelli giocati di recente" Margin="0,0,14,0" Padding="12,0"/>
                <Button x:Name="vGrid" Tag="grid" Style="{StaticResource LibChip}" ToolTip="Copertine" Padding="9,0" Margin="0,0,6,0"><TextBlock Text="&#xE8A9;" FontFamily="{StaticResource Ico}"/></Button>
                <Button x:Name="vList" Tag="list" Style="{StaticResource LibChip}" ToolTip="Elenco" Padding="9,0" Margin="0,0,14,0"><TextBlock Text="&#xE8FD;" FontFamily="{StaticResource Ico}"/></Button>
                <Button x:Name="btnScan" Style="{StaticResource LibChip}" ToolTip="Cerca di nuovo i giochi installati" Padding="9,0" Margin="0,0,6,0"><TextBlock Text="&#xE72C;" FontFamily="{StaticResource Ico}" x:Name="icoScan" RenderTransformOrigin="0.5,0.5" VerticalAlignment="Center"/></Button>
                <Button x:Name="btnAddGame" Style="{StaticResource LibChip}" ToolTip="Aggiungi un gioco scegliendo il file .exe" Padding="12,0" Margin="0,0,6,0"><StackPanel Orientation="Horizontal"><TextBlock Text="&#xE710;" FontFamily="{StaticResource Ico}" Margin="0,0,6,0" VerticalAlignment="Center"/><TextBlock Text="Aggiungi" VerticalAlignment="Center"/></StackPanel></Button>
                <Button x:Name="btnSteamLink" Style="{StaticResource LibMain}" ToolTip="Steam, Epic, GOG, Xbox, EA e Ubisoft: stato e collegamento" Padding="14,0" Margin="6,0,0,0"><StackPanel Orientation="Horizontal"><TextBlock Text="&#xE719;" FontFamily="{StaticResource Ico}" FontSize="13" Margin="0,0,7,0" VerticalAlignment="Center"/><TextBlock Text="Collega negozi" VerticalAlignment="Center"/></StackPanel></Button>
              </StackPanel>
            </Grid>
            <Grid Grid.Row="1" Margin="12,0,12,14">
              <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
              <WrapPanel x:Name="wpFilters">
                <Button x:Name="fAll" Tag="all" Style="{StaticResource LibChip}"><StackPanel Orientation="Horizontal"><TextBlock Text="&#xE8B7;" FontFamily="{StaticResource Ico}" FontSize="13" Margin="0,0,7,0" VerticalAlignment="Center"/><TextBlock Text="Installati" VerticalAlignment="Center"/></StackPanel></Button>
                <Button x:Name="fTodo" Tag="todo" Style="{StaticResource LibChip}" ToolTip="I giochi del tuo account Steam non ancora installati su questo PC"><StackPanel Orientation="Horizontal"><TextBlock Text="&#xE896;" FontFamily="{StaticResource Ico}" FontSize="13" Margin="0,0,7,0" VerticalAlignment="Center"/><TextBlock Text="Da installare" VerticalAlignment="Center"/></StackPanel></Button>
                <Button x:Name="fFav" Tag="fav" Style="{StaticResource LibChip}"><StackPanel Orientation="Horizontal"><TextBlock Text="&#xEB51;" FontFamily="{StaticResource Ico}" FontSize="13" Margin="0,0,7,0" VerticalAlignment="Center"/><TextBlock Text="Preferiti" VerticalAlignment="Center"/></StackPanel></Button>
                <Button x:Name="fRecent" Tag="recent" Style="{StaticResource LibChip}"><StackPanel Orientation="Horizontal"><TextBlock Text="&#xE81C;" FontFamily="{StaticResource Ico}" FontSize="13" Margin="0,0,7,0" VerticalAlignment="Center"/><TextBlock Text="Recenti" VerticalAlignment="Center"/></StackPanel></Button>
                <Button x:Name="fSteam" Tag="Steam" Style="{StaticResource LibChip}" Content="Steam"/>
                <Button x:Name="fEpic" Tag="Epic" Style="{StaticResource LibChip}" Content="Epic"/>
                <Button x:Name="fGog" Tag="GOG" Style="{StaticResource LibChip}" Content="GOG"/>
                <Button x:Name="fXbox" Tag="Xbox" Style="{StaticResource LibChip}" Content="Xbox"/>
                <Button x:Name="fEa" Tag="EA" Style="{StaticResource LibChip}" Content="EA"/>
                <Button x:Name="fUbi" Tag="Ubisoft" Style="{StaticResource LibChip}" Content="Ubisoft"/>
                <Button x:Name="fManual" Tag="Manuale" Style="{StaticResource LibChip}" Content="Aggiunti a mano"/>
              </WrapPanel>
              <StackPanel Grid.Column="1" Orientation="Horizontal" HorizontalAlignment="Right" VerticalAlignment="Center" Margin="12,0,14,8">
                <TextBlock x:Name="lblLibInfo" Text="" Style="{StaticResource Small}" VerticalAlignment="Center" MaxWidth="260" TextWrapping="Wrap" TextAlignment="Right"/>
                <StackPanel x:Name="coverSize" Orientation="Horizontal" Margin="18,0,0,0" ToolTip="Grandezza delle copertine">
                  <TextBlock Text="&#xE8B9;" FontFamily="{StaticResource Ico}" FontSize="11" Foreground="#AFA3C7" VerticalAlignment="Center"/>
                  <Slider x:Name="sldCover" Style="{StaticResource Slide}" Minimum="130" Maximum="260" SmallChange="10" LargeChange="30" Value="160" Width="110" Margin="8,0" VerticalAlignment="Center" AutomationProperties.Name="Grandezza delle copertine"/>
                  <TextBlock Text="&#xE8B9;" FontFamily="{StaticResource Ico}" FontSize="17" Foreground="#AFA3C7" VerticalAlignment="Center"/>
                </StackPanel>
              </StackPanel>
            </Grid>
            <!-- avanzamento vero della ricerca: un passo per ogni negozio -->
            <Grid x:Name="scanLine" Grid.Row="1" Height="3" VerticalAlignment="Bottom" Margin="0,0,14,2" Visibility="Collapsed">
              <Border CornerRadius="1.5" Background="#1D1828"/>
              <Border x:Name="scanBar" CornerRadius="1.5" HorizontalAlignment="Left" Width="0" Background="{StaticResource AccGrad}"/>
            </Grid>
            <ScrollViewer x:Name="svLib" Grid.Row="2" VerticalScrollBarVisibility="Auto">
              <WrapPanel x:Name="wpGames" Margin="8,22,0,0"/>
            </ScrollViewer>

            <!-- pannello informazioni del gioco -->
            <Grid x:Name="detailLayer" Grid.RowSpan="3" Visibility="Collapsed">
              <Border x:Name="detailScrim" Background="#99080611"/>
              <Border x:Name="pnlDetail" Width="390" HorizontalAlignment="Right" CornerRadius="18" Background="#0E0C17" BorderBrush="#2A173F" BorderThickness="1">
                <Border.RenderTransform><TranslateTransform x:Name="detailShift" X="0"/></Border.RenderTransform>
                <Border.Effect><DropShadowEffect Color="#000000" BlurRadius="30" ShadowDepth="0" Opacity="0.6"/></Border.Effect>
                <ScrollViewer VerticalScrollBarVisibility="Auto">
                  <StackPanel Margin="18">
                    <Grid Height="196">
                      <Border x:Name="dImg" CornerRadius="14" Background="#2A173F"/>
                      <Border CornerRadius="14">
                        <Border.Background>
                          <LinearGradientBrush StartPoint="0,0" EndPoint="0,1"><GradientStop Color="#00080611" Offset="0.5"/><GradientStop Color="#D90E0C17" Offset="1"/></LinearGradientBrush>
                        </Border.Background>
                      </Border>
                      <Button x:Name="btnDetailClose" Style="{StaticResource BtnRound}" Content="&#xE8BB;" FontSize="11" Width="34" Height="34" HorizontalAlignment="Right" VerticalAlignment="Top" Margin="0,10,10,0"/>
                    </Grid>
                    <TextBlock x:Name="lblDName" Text="" Style="{StaticResource H1}" FontSize="26" TextWrapping="Wrap" Margin="0,14,0,6"/>
                    <StackPanel Orientation="Horizontal" Margin="0,0,0,12">
                      <Border CornerRadius="6" Padding="8,2" Background="#262A173F" BorderBrush="#7A00FF" BorderThickness="1" Margin="0,0,8,0"><TextBlock x:Name="lblDStore" Text="" FontSize="11" FontWeight="SemiBold"/></Border>
                      <Border x:Name="dInstBadge" CornerRadius="6" Padding="8,2" Background="#1A00D26A"><TextBlock x:Name="lblDInst" Text="Installato" Foreground="#00D26A" FontSize="11" FontWeight="SemiBold"/></Border>
                    </StackPanel>
                    <TextBlock x:Name="lblDDesc" Text="" Style="{StaticResource Small}" Margin="0,0,0,14"/>
                    <TextBlock x:Name="lblDTwin" Text="" Style="{StaticResource Small}" Foreground="#FFB547" Margin="0,-6,0,14" Visibility="Collapsed"/>
                    <UniformGrid Columns="3" Margin="0,0,0,16">
                      <StackPanel><TextBlock x:Name="lblDHours" Text="0 h" Style="{StaticResource Big}" FontSize="20"/><TextBlock Text="tempo di gioco" Style="{StaticResource Small}"/></StackPanel>
                      <StackPanel><TextBlock x:Name="lblDLast" Text="mai" Style="{StaticResource Big}" FontSize="20" TextTrimming="CharacterEllipsis"/><TextBlock Text="ultima sessione" Style="{StaticResource Small}"/></StackPanel>
                      <StackPanel><TextBlock x:Name="lblDSess" Text="0" Style="{StaticResource Big}" FontSize="20"/><TextBlock Text="sessioni" Style="{StaticResource Small}"/></StackPanel>
                    </UniformGrid>
                    <TextBlock x:Name="lblDProfile" Text="Profilo di ottimizzazione per questo gioco" Style="{StaticResource CardHead}" Margin="0,0,0,8"/>
                    <WrapPanel x:Name="wpDProfile" Margin="0,0,0,12"/>
                    <Button x:Name="btnDInstall" Style="{StaticResource BtnPrimary}" Content="Installa con Steam" Height="46" Margin="0,0,0,14" Visibility="Collapsed"/>
                    <Button x:Name="btnDStart" Style="{StaticResource BtnPrimary}" Height="46" Margin="0,0,0,10" HorizontalAlignment="Stretch">
                      <StackPanel Orientation="Horizontal"><TextBlock Text="&#xE768;" FontFamily="{StaticResource Ico}" Margin="0,0,10,0" VerticalAlignment="Center"/><TextBlock x:Name="lblDStart" Text="AVVIA OTTIMIZZATO" VerticalAlignment="Center"/></StackPanel>
                    </Button>
                    <Button x:Name="btnDPlain" Style="{StaticResource BtnGhost}" Content="AVVIA NORMALE" Height="42" Margin="0,0,0,10"/>
                    <Button x:Name="btnDSelect" Style="{StaticResource BtnGhost}" Content="Mostra nella Home" Height="42" Margin="0,0,0,14"/>
                    <WrapPanel>
                      <Button x:Name="btnDFav" Style="{StaticResource BtnSmall}" Content="Preferito" Margin="0,0,8,8"/>
                      <Button x:Name="btnDCover" Style="{StaticResource BtnSmall}" Content="Scegli copertina" Margin="0,0,8,8"/>
                      <Button x:Name="btnDFolder" Style="{StaticResource BtnSmall}" Content="Apri cartella" Margin="0,0,8,8"/>
                      <Button x:Name="btnDVerify" Style="{StaticResource BtnSmall}" Content="Verifica file" Margin="0,0,8,8"/>
                      <Button x:Name="btnDStore" Style="{StaticResource BtnSmall}" Content="Pagina del negozio" Margin="0,0,8,8"/>
                      <Button x:Name="btnDUninstall" Style="{StaticResource BtnSmall}" Content="Disinstalla" Margin="0,0,8,8"/>
                    </WrapPanel>
                    <TextBlock x:Name="lblDPath" Text="" Style="{StaticResource Small}" FontSize="11" Opacity="0.7" Margin="0,6,0,0"/>
                  </StackPanel>
                </ScrollViewer>
              </Border>
            </Grid>
          </Grid>

          <!-- ===================== OTTIMIZZAZIONI ===================== -->
          <ScrollViewer x:Name="pgOpt" Visibility="Collapsed" VerticalScrollBarVisibility="Auto">
            <StackPanel Margin="0,0,10,10">
              <UniformGrid Columns="2" Margin="0,0,0,8">
                <Button x:Name="btnProfMax" Style="{StaticResource Tile}" Padding="20" Margin="0,0,10,0" HorizontalContentAlignment="Stretch">
                  <Grid>
                    <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
                    <Grid Width="52" Height="52" VerticalAlignment="Top" Margin="0,0,16,0">
                      <Ellipse Fill="{StaticResource AccGrad}"/>
                      <TextBlock Text="&#xE945;" FontFamily="{StaticResource Ico}" FontSize="22" Foreground="@ONACC@" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                    </Grid>
                    <StackPanel Grid.Column="1">
                      <TextBlock Text="Massime prestazioni" Style="{StaticResource H1}" FontSize="19"/>
                      <TextBlock Text="Tutto per il gioco: piano Prestazioni elevate, chiude i programmi della lista, alleggerisce la RAM, priorità alta, Modalità Gioco, niente registrazione Game Bar." Style="{StaticResource RowDesc}"/>
                      <TextBlock x:Name="lblProfMaxOn" Text="attivo" Foreground="#00D26A" FontSize="12" FontWeight="SemiBold" Margin="0,8,0,0"/>
                    </StackPanel>
                  </Grid>
                </Button>
                <Button x:Name="btnProfBal" Style="{StaticResource Tile}" Padding="20" Margin="10,0,0,0" HorizontalContentAlignment="Stretch">
                  <Grid>
                    <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
                    <Grid Width="52" Height="52" VerticalAlignment="Top" Margin="0,0,16,0">
                      <Ellipse Fill="#2A173F"/>
                      <TextBlock Text="&#xE9F5;" FontFamily="{StaticResource Ico}" FontSize="22" Foreground="#B66AFF" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                    </Grid>
                    <StackPanel Grid.Column="1">
                      <TextBlock Text="Equilibrato" Style="{StaticResource H1}" FontSize="19"/>
                      <TextBlock Text="Meno aggressivo: piano Prestazioni elevate e Modalità Gioco, rallenta i programmi in background ma non chiude niente e non tocca la RAM." Style="{StaticResource RowDesc}"/>
                      <TextBlock x:Name="lblProfBalOn" Text="" Foreground="#00D26A" FontSize="12" FontWeight="SemiBold" Margin="0,8,0,0"/>
                    </StackPanel>
                  </Grid>
                </Button>
              </UniformGrid>
              <TextBlock x:Name="lblProfState" Text="" Style="{StaticResource Small}" Margin="4,4,0,14"/>

              <TextBlock Text="Cosa fa l'avvio ottimizzato" Style="{StaticResource Sec}"/>
              <Border Style="{StaticResource Card}" Padding="6,4" Margin="0,0,0,18">
                <StackPanel x:Name="spOptRows"/>
              </Border>

              <TextBlock Text="Windows: cambia subito, spegni per tornare come prima" Style="{StaticResource Sec}"/>
              <Border Style="{StaticResource Card}" Padding="6,4" Margin="0,0,0,18">
                <StackPanel x:Name="spWinRows"/>
              </Border>

              <TextBlock Text="Gestione programmi" Style="{StaticResource Sec}"/>
              <Border Style="{StaticResource Card}" Margin="0,0,0,18">
                <StackPanel>
                  <TextBlock Text="Scegli cosa fare con ogni programma quando scegli AVVIA OTTIMIZZATO. I programmi di sistema di Windows sono protetti e non si possono aggiungere." Style="{StaticResource Small}" Margin="0,0,0,12"/>
                  <Grid Margin="10,0,10,8">
                    <Grid.ColumnDefinitions>
                      <ColumnDefinition Width="2*"/><ColumnDefinition Width="1.3*"/><ColumnDefinition Width="1.2*"/><ColumnDefinition Width="1.4*"/><ColumnDefinition Width="170"/>
                    </Grid.ColumnDefinitions>
                    <TextBlock Text="programma" Style="{StaticResource Small}"/>
                    <TextBlock Grid.Column="1" Text="stato" Style="{StaticResource Small}"/>
                    <TextBlock Grid.Column="2" Text="categoria" Style="{StaticResource Small}"/>
                    <TextBlock Grid.Column="3" Text="azione prevista" Style="{StaticResource Small}"/>
                  </Grid>
                  <StackPanel x:Name="spProgs"/>
                  <Border CornerRadius="12" Background="#0C0A14" BorderBrush="#2A173F" BorderThickness="1" Padding="14" Margin="0,10,0,0">
                    <StackPanel>
                      <TextBlock x:Name="lblProgForm" Text="Aggiungi un programma" Style="{StaticResource CardHead}" Margin="0,0,0,10"/>
                      <Grid Margin="0,0,0,10">
                        <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                        <TextBox x:Name="txtProgName" Style="{StaticResource Input}" ToolTip="Nome del programma senza .exe, per esempio Spotify"/>
                        <Button x:Name="btnProgPick" Grid.Column="1" Style="{StaticResource BtnSmall}" Content="Scegli tra i programmi aperti" Margin="10,0,0,0"/>
                      </Grid>
                      <TextBlock Text="categoria" Style="{StaticResource Small}" Margin="0,0,0,6"/>
                      <WrapPanel x:Name="wpProgCat"/>
                      <TextBlock Text="azione" Style="{StaticResource Small}" Margin="0,4,0,6"/>
                      <WrapPanel x:Name="wpProgAct"/>
                      <StackPanel Orientation="Horizontal" Margin="0,6,0,0">
                        <Button x:Name="btnProgSave" Style="{StaticResource BtnSmallAcc}" Content="Aggiungi"/>
                        <Button x:Name="btnProgCancel" Style="{StaticResource BtnSmall}" Content="Annulla" Visibility="Collapsed"/>
                        <TextBlock x:Name="lblProgMsg" Text="" Style="{StaticResource Small}" VerticalAlignment="Center" Margin="8,0,0,0"/>
                      </StackPanel>
                    </StackPanel>
                  </Border>
                </StackPanel>
              </Border>

              <TextBlock Text="Sicurezza e ripristino" Style="{StaticResource Sec}"/>
              <Border Style="{StaticResource Card}" Padding="6,4">
                <StackPanel>
                  <Grid Margin="12,12,12,12">
                    <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                    <StackPanel>
                      <TextBlock Text="Punto di ripristino di Windows" Style="{StaticResource RowTitle}"/>
                      <TextBlock Text="Salva lo stato di Windows prima di cambiare impostazioni. Windows chiede il permesso e ne crea al massimo uno al giorno." Style="{StaticResource RowDesc}"/>
                    </StackPanel>
                    <Button x:Name="btnRestorePt" Grid.Column="1" Style="{StaticResource BtnSmallAcc}" Content="Crea" VerticalAlignment="Center"/>
                  </Grid>
                  <Rectangle Height="1" Fill="#1A1526" Margin="12,0"/>
                  <Grid Margin="12,12,12,12">
                    <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                    <StackPanel>
                      <TextBlock Text="Rimetti tutto come prima adesso" Style="{StaticResource RowTitle}"/>
                      <TextBlock x:Name="lblRestoreInfo" Text="Piano energetico, Modalità Gioco, Game Bar e priorità tornano come erano prima dell'ultimo avvio ottimizzato. Succede anche da solo quando chiudi il gioco." Style="{StaticResource RowDesc}"/>
                    </StackPanel>
                    <Button x:Name="btnRestoreNow" Grid.Column="1" Style="{StaticResource BtnSmall}" Content="Ripristina" VerticalAlignment="Center"/>
                  </Grid>
                </StackPanel>
              </Border>
            </StackPanel>
          </ScrollViewer>

          <!-- ===================== PRESTAZIONI ===================== -->
          <ScrollViewer x:Name="pgPerf" Visibility="Collapsed" VerticalScrollBarVisibility="Auto">
            <StackPanel Margin="0,0,10,10">
              <Border Style="{StaticResource Card}" Margin="0,0,0,16">
                <Grid>
                  <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="*"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
                  <StackPanel>
                    <TextBlock Text="processore" Style="{StaticResource Small}"/>
                    <TextBlock x:Name="lblPerfCpu" Text="--" Style="{StaticResource Big}"/>
                  </StackPanel>
                  <StackPanel Grid.Column="1">
                    <TextBlock Text="memoria RAM" Style="{StaticResource Small}"/>
                    <TextBlock x:Name="lblPerfRam" Text="--" Style="{StaticResource Big}"/>
                  </StackPanel>
                  <StackPanel Grid.Column="2">
                    <TextBlock Text="di cui Stellar" Style="{StaticResource Small}"/>
                    <TextBlock x:Name="lblPerfOwn" Text="--" Style="{StaticResource Big}"/>
                    <TextBlock x:Name="lblPerfOwnCpu" Text="" Style="{StaticResource Small}"/>
                  </StackPanel>
                </Grid>
              </Border>
              <Border Style="{StaticResource Card}" Padding="6,4" Margin="0,0,0,16"><StackPanel x:Name="spPerfRows"/></Border>
              <Border Style="{StaticResource Card}">
                <StackPanel>
                  <Grid Margin="0,0,0,12">
                    <TextBlock Text="Programmi più pesanti adesso" Style="{StaticResource CardHead}"/>
                    <WrapPanel x:Name="wpPerfSort" HorizontalAlignment="Right"/>
                  </Grid>
                  <StackPanel x:Name="spPerfList"/>
                  <TextBlock Text="Con Rallenta in gioco il programma resta aperto ma lascia la precedenza alla partita. Lo ritrovi nella pagina Ottimizzazioni, dove puoi toglierlo. Queste misure restano su questo PC." Style="{StaticResource Small}" Margin="0,8,0,0"/>
                </StackPanel>
              </Border>
            </StackPanel>
          </ScrollViewer>

          <!-- ===================== STRUMENTI ===================== -->
          <ScrollViewer x:Name="pgTools" Visibility="Collapsed" VerticalScrollBarVisibility="Auto">
            <StackPanel Margin="0,0,10,10">
              <WrapPanel x:Name="wpTools"/>
              <Grid Margin="0,8,0,0">
                <Grid.ColumnDefinitions><ColumnDefinition Width="320"/><ColumnDefinition Width="16"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
                <Border Style="{StaticResource Card}" VerticalAlignment="Top">
                  <StackPanel>
                    <TextBlock Text="Memoria in questo momento" Style="{StaticResource CardHead}" Margin="0,0,0,12"/>
                    <TextBlock x:Name="lblMemPct" Text="--" Style="{StaticResource Big}"/>
                    <Grid Height="8" Margin="0,10,0,10" ClipToBounds="True">
                      <Border CornerRadius="4" Background="#1D1828"/>
                      <Border x:Name="memBar" CornerRadius="4" HorizontalAlignment="Left" Width="0" Background="{StaticResource AccGrad}"/>
                    </Grid>
                    <TextBlock x:Name="lblMemUsed" Text="" Style="{StaticResource Small}"/>
                    <TextBlock x:Name="lblMemAvail" Text="" Style="{StaticResource Small}" Margin="0,2,0,0"/>
                    <TextBlock x:Name="lblMemLast" Text="" Style="{StaticResource Small}" Margin="0,10,0,0" Foreground="#B66AFF"/>
                  </StackPanel>
                </Border>
                <Border x:Name="cardTop" Grid.Column="2" Style="{StaticResource Card}">
                  <StackPanel>
                    <Grid Margin="0,0,0,10">
                      <TextBlock Text="Programmi che usano più RAM" Style="{StaticResource CardHead}"/>
                      <Button x:Name="btnTopRefresh" Style="{StaticResource BtnLink}" Content="Aggiorna"/>
                    </Grid>
                    <StackPanel x:Name="spTop"/>
                  </StackPanel>
                </Border>
              </Grid>
            </StackPanel>
          </ScrollViewer>

          <!-- ===================== IL TUO PC ===================== -->
          <ScrollViewer x:Name="pgPc" Visibility="Collapsed" VerticalScrollBarVisibility="Auto">
            <StackPanel Margin="0,0,10,10">
              <Grid Margin="0,0,0,12">
                <TextBlock x:Name="lblPcWhen" Text="Lettura dei componenti in corso" Style="{StaticResource Small}" VerticalAlignment="Center"/>
                <Button x:Name="btnPcRefresh" Style="{StaticResource BtnSmall}" Content="Rileggi i componenti" HorizontalAlignment="Right" Margin="0"/>
              </Grid>
              <Grid>
                <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="16"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
                <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
                <Border Style="{StaticResource Card}" Margin="0,0,0,16">
                  <StackPanel>
                    <StackPanel Orientation="Horizontal" Margin="0,0,0,12"><TextBlock Text="&#xE950;" Style="{StaticResource IconText}" Margin="0,0,10,0"/><TextBlock Text="Processore" Style="{StaticResource CardHead}"/></StackPanel>
                    <StackPanel x:Name="spCpu"/>
                  </StackPanel>
                </Border>
                <Border Grid.Column="2" Style="{StaticResource Card}" Margin="0,0,0,16">
                  <StackPanel>
                    <StackPanel Orientation="Horizontal" Margin="0,0,0,12"><TextBlock Text="&#xE7F4;" Style="{StaticResource IconText}" Margin="0,0,10,0"/><TextBlock Text="Scheda video" Style="{StaticResource CardHead}"/></StackPanel>
                    <StackPanel x:Name="spGpu"/>
                  </StackPanel>
                </Border>
                <Border Grid.Row="1" Style="{StaticResource Card}" Margin="0,0,0,16">
                  <StackPanel>
                    <StackPanel Orientation="Horizontal" Margin="0,0,0,12"><TextBlock Text="&#xE964;" Style="{StaticResource IconText}" Margin="0,0,10,0"/><TextBlock Text="Memoria RAM" Style="{StaticResource CardHead}"/></StackPanel>
                    <StackPanel x:Name="spRam"/>
                  </StackPanel>
                </Border>
                <Border Grid.Row="1" Grid.Column="2" Style="{StaticResource Card}" Margin="0,0,0,16">
                  <StackPanel>
                    <StackPanel Orientation="Horizontal" Margin="0,0,0,12"><TextBlock Text="&#xE770;" Style="{StaticResource IconText}" Margin="0,0,10,0"/><TextBlock Text="Sistema" Style="{StaticResource CardHead}"/></StackPanel>
                    <StackPanel x:Name="spSys"/>
                  </StackPanel>
                </Border>
                <Border Grid.Row="2" Style="{StaticResource Card}">
                  <StackPanel>
                    <StackPanel Orientation="Horizontal" Margin="0,0,0,12"><TextBlock Text="&#xEDA2;" Style="{StaticResource IconText}" Margin="0,0,10,0"/><TextBlock Text="Dischi" Style="{StaticResource CardHead}"/></StackPanel>
                    <StackPanel x:Name="spDisks"/>
                  </StackPanel>
                </Border>
                <Border Grid.Row="2" Grid.Column="2" Style="{StaticResource Card}">
                  <StackPanel>
                    <Grid Margin="0,0,0,12">
                      <StackPanel Orientation="Horizontal"><TextBlock Text="&#xE912;" Style="{StaticResource IconText}" Margin="0,0,10,0"/><TextBlock Text="Servizi per i giochi" Style="{StaticResource CardHead}"/></StackPanel>
                      <Button x:Name="btnServices" Style="{StaticResource BtnLink}" Content="Apri Servizi di Windows"/>
                    </Grid>
                    <StackPanel x:Name="spSvc"/>
                  </StackPanel>
                </Border>
              </Grid>
            </StackPanel>
          </ScrollViewer>

          <!-- ===================== FPS ===================== -->
          <ScrollViewer x:Name="pgFps" Visibility="Collapsed" VerticalScrollBarVisibility="Auto">
            <StackPanel Margin="0,0,10,10">
              <Border Style="{StaticResource Card}" Margin="0,0,0,16">
                <Grid>
                  <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                  <StackPanel>
                    <TextBlock x:Name="lblFpsState" Text="Misura FPS non attiva" Style="{StaticResource H1}" FontSize="19"/>
                    <TextBlock x:Name="lblFpsTool" Text="" Style="{StaticResource RowDesc}" Margin="0,6,20,0"/>
                  </StackPanel>
                  <WrapPanel Grid.Column="1" VerticalAlignment="Center" MaxWidth="460" HorizontalAlignment="Right">
                    <Button x:Name="btnFpsStart" Style="{StaticResource BtnSmallAcc}" Content="Avvia la misura" Margin="0,0,8,8"/>
                    <Button x:Name="btnFpsStop" Style="{StaticResource BtnSmall}" Content="Ferma" Margin="0,0,8,8"/>
                    <Button x:Name="btnFpsPick" Style="{StaticResource BtnSmall}" Content="Scegli PresentMon.exe" Margin="0,0,8,8"/>
                    <Button x:Name="btnFpsGet" Style="{StaticResource BtnSmall}" Content="Scarica PresentMon" Margin="0,0,8,8"/>
                  </WrapPanel>
                </Grid>
              </Border>
              <UniformGrid Columns="4" Margin="0,0,0,16">
                <Border Style="{StaticResource Card}" Margin="0,0,12,0"><StackPanel><TextBlock Text="FPS adesso" Style="{StaticResource Small}"/><TextBlock x:Name="lblFps" Text="--" Style="{StaticResource Big}" FontSize="40"/></StackPanel></Border>
                <Border Style="{StaticResource Card}" Margin="0,0,12,0"><StackPanel><TextBlock Text="1% più lenti" Style="{StaticResource Small}"/><TextBlock x:Name="lblFpsLow" Text="--" Style="{StaticResource Big}" FontSize="40"/></StackPanel></Border>
                <Border Style="{StaticResource Card}" Margin="0,0,12,0"><StackPanel><TextBlock Text="tempo per fotogramma" Style="{StaticResource Small}"/><TextBlock x:Name="lblFpsFt" Text="--" Style="{StaticResource Big}" FontSize="40"/></StackPanel></Border>
                <Border Style="{StaticResource Card}"><StackPanel><TextBlock Text="media della sessione" Style="{StaticResource Small}"/><TextBlock x:Name="lblFpsAvg" Text="--" Style="{StaticResource Big}" FontSize="40"/></StackPanel></Border>
              </UniformGrid>
              <Border Style="{StaticResource Card}" Margin="0,0,0,16">
                <StackPanel>
                  <TextBlock Text="Andamento FPS (ultimo minuto)" Style="{StaticResource CardHead}" Margin="0,0,0,10"/>
                  <Canvas x:Name="cvFps" Height="140" ClipToBounds="True">
                    <Polygon x:Name="polyFpsFill" Fill="#337A00FF"/>
                    <Polyline x:Name="polyFps" Stroke="#B66AFF" StrokeThickness="2" StrokeLineJoin="Round"/>
                  </Canvas>
                </StackPanel>
              </Border>
              <Grid>
                <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="16"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
                <Border Style="{StaticResource Card}">
                  <StackPanel>
                    <TextBlock Text="Contatori FPS già pronti, senza installare niente" Style="{StaticResource CardHead}" Margin="0,0,0,10"/>
                    <TextBlock Text="Xbox Game Bar: premi Win + G nel gioco, widget Prestazioni, poi fissalo sullo schermo." Style="{StaticResource Small}" Margin="0,0,0,8"/>
                    <TextBlock Text="Steam: Impostazioni, In gioco, Contatore FPS. Funziona con tutti i giochi avviati da Steam." Style="{StaticResource Small}" Margin="0,0,0,8"/>
                    <TextBlock Text="NVIDIA: con l'app NVIDIA premi Alt + R per l'overlay delle statistiche." Style="{StaticResource Small}" Margin="0,0,0,12"/>
                    <WrapPanel>
                      <Button x:Name="btnAltGameBar" Style="{StaticResource BtnSmall}" Content="Impostazioni Game Bar" Margin="0,0,8,8"/>
                      <Button x:Name="btnAltSteam" Style="{StaticResource BtnSmall}" Content="Impostazioni di Steam" Margin="0,0,8,8"/>
                    </WrapPanel>
                  </StackPanel>
                </Border>
                <Border Grid.Column="2" Style="{StaticResource Card}">
                  <StackPanel>
                    <TextBlock Text="FPS delle ultime sessioni misurate" Style="{StaticResource CardHead}" Margin="0,0,0,10"/>
                    <StackPanel x:Name="spFpsHist"/>
                  </StackPanel>
                </Border>
              </Grid>
            </StackPanel>
          </ScrollViewer>

          <!-- ===================== DISCORD ===================== -->
          <ScrollViewer x:Name="pgDisc" Visibility="Collapsed" VerticalScrollBarVisibility="Auto">
            <StackPanel Margin="0,0,10,10">
              <Border x:Name="cardDiscSetup" Style="{StaticResource Card}" Margin="0,0,0,16" BorderBrush="#66FFB547" Visibility="Collapsed">
                <TextBlock Text="Il collegamento ufficiale di Stellar con Discord non è ancora attivo. Appena viene attivato queste funzioni si accendono da sole, senza reinstallare niente." Foreground="#FFB547" FontSize="13" TextWrapping="Wrap"/>
              </Border>
              <Grid Margin="0,0,0,16">
                <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="16"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
                <Border Style="{StaticResource Card}">
                  <Grid>
                    <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
                    <TextBlock Text="Il tuo account" Style="{StaticResource CardHead}" Margin="0,0,0,14"/>
                    <StackPanel Grid.Row="1" Orientation="Horizontal" VerticalAlignment="Top">
                      <Grid Width="46" Height="46" Margin="0,0,14,0" VerticalAlignment="Top">
                        <Ellipse Fill="{StaticResource AccGrad}"/>
                        <TextBlock Text="&#xE77B;" FontFamily="{StaticResource Ico}" FontSize="19" Foreground="@ONACC@" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        <Ellipse x:Name="discAvatar"/>
                      </Grid>
                      <StackPanel VerticalAlignment="Center">
                        <TextBlock x:Name="lblDiscName" Text="Non collegato" Style="{StaticResource RowTitle}" FontSize="16"/>
                        <TextBlock x:Name="lblDiscInfo" Text="" Style="{StaticResource Small}" MaxWidth="320" HorizontalAlignment="Left" Margin="0,3,0,0"/>
                      </StackPanel>
                    </StackPanel>
                    <WrapPanel Grid.Row="2" Margin="0,16,0,0">
                      <Button x:Name="btnDiscLogin" Style="{StaticResource BtnSmallAcc}" Content="Collega Discord" Margin="0,0,8,0"/>
                      <Button x:Name="btnDiscLogout" Style="{StaticResource BtnSmall}" Content="Scollega" Margin="0,0,8,0" Visibility="Collapsed"/>
                      <Button x:Name="btnDiscOpen" Style="{StaticResource BtnSmall}" Content="Apri Discord" Margin="0"/>
                    </WrapPanel>
                  </Grid>
                </Border>
                <Border Grid.Column="2" Style="{StaticResource Card}">
                  <Grid>
                    <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
                    <Grid Margin="0,0,0,10">
                      <TextBlock x:Name="lblDiscServer" Text="Comunità di Stellar" Style="{StaticResource CardHead}"/>
                      <TextBlock x:Name="lblDiscOnline" Text="" Foreground="#00D26A" FontSize="12" HorizontalAlignment="Right" VerticalAlignment="Center"/>
                    </Grid>
                    <StackPanel Grid.Row="1">
                      <TextBlock x:Name="lblDiscServerInfo" Text="" Style="{StaticResource Small}"/>
                      <WrapPanel x:Name="wpDiscMembers" Margin="0,8,0,0"/>
                    </StackPanel>
                    <Button x:Name="btnDiscJoin" Grid.Row="2" Style="{StaticResource BtnSmallAcc}" Content="Entra nel server" HorizontalAlignment="Left" Margin="0,16,0,0" Visibility="Collapsed"/>
                  </Grid>
                </Border>
              </Grid>
              <TextBlock Text="Cosa vedono i tuoi amici" Style="{StaticResource Sec}"/>
              <Border Style="{StaticResource Card}" Padding="6,4" Margin="0,0,0,18">
                <StackPanel>
                  <StackPanel x:Name="spDiscRows"/>
                  <TextBlock x:Name="lblDiscPresence" Text="" Style="{StaticResource Small}" Margin="12,0,12,12" Visibility="Collapsed"/>
                </StackPanel>
              </Border>
              <TextBlock Text="Novità di Stellar" Style="{StaticResource Sec}"/>
              <Border Style="{StaticResource Card}"><StackPanel x:Name="spNews"/></Border>
            </StackPanel>
          </ScrollViewer>

          <!-- ===================== CLOUD ===================== -->
          <ScrollViewer x:Name="pgCloud" Visibility="Collapsed" VerticalScrollBarVisibility="Auto">
            <StackPanel Margin="0,0,10,10">
              <TextBlock Text="Cloud gaming" Style="{StaticResource Sec}"/>
              <UniformGrid x:Name="wpCloud" Columns="3" Margin="0,0,0,18"/>
              <TextBlock Text="Collegamenti" Style="{StaticResource Sec}"/>
              <UniformGrid x:Name="wpLinks" Columns="5" Margin="0,0,0,12"/>
              <WrapPanel x:Name="wpShortcuts" Margin="0,0,0,18"/>
              <TextBlock Text="Backup delle impostazioni di Stellar" Style="{StaticResource Sec}"/>
              <Border Style="{StaticResource Card}">
                <Grid>
                  <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                  <StackPanel>
                    <TextBlock Text="Libreria, ore di gioco, sessioni, preferiti e ottimizzazioni in una cartella a tua scelta, per esempio OneDrive o il NAS." Style="{StaticResource RowDesc}"/>
                    <TextBlock x:Name="lblBackupCloud" Text="" Style="{StaticResource Small}" Margin="0,6,0,0" Foreground="#B66AFF"/>
                  </StackPanel>
                  <WrapPanel Grid.Column="1" VerticalAlignment="Center">
                    <Button x:Name="btnBackup" Style="{StaticResource BtnSmallAcc}" Content="Crea backup"/>
                    <Button x:Name="btnRestore" Style="{StaticResource BtnSmall}" Content="Ripristina backup"/>
                    <Button x:Name="btnOneDrive" Style="{StaticResource BtnSmall}" Content="Apri OneDrive" Margin="0"/>
                  </WrapPanel>
                </Grid>
              </Border>
            </StackPanel>
          </ScrollViewer>

          <!-- ===================== IMPOSTAZIONI ===================== -->
          <ScrollViewer x:Name="pgSet" Visibility="Collapsed" VerticalScrollBarVisibility="Auto">
            <StackPanel Margin="0,0,10,10">
              <TextBlock Text="Generale" Style="{StaticResource Sec}"/>
              <Border Style="{StaticResource Card}" Padding="6,4" Margin="0,0,0,18"><StackPanel x:Name="spSetGeneral"/></Border>

              <TextBlock Text="Aspetto" Style="{StaticResource Sec}"/>
              <Border Style="{StaticResource Card}" Margin="0,0,0,18">
                <StackPanel>
                  <TextBlock Text="Tema" Style="{StaticResource RowTitle}"/>
                  <TextBlock Text="Il colore principale di Stellar. Si applica riavviando il launcher (due secondi)." Style="{StaticResource RowDesc}" Margin="0,3,0,10"/>
                  <WrapPanel x:Name="wpThemes" Margin="0,0,0,16"/>
                  <TextBlock Text="Intensità del bagliore" Style="{StaticResource RowTitle}"/>
                  <WrapPanel x:Name="wpGlow" Margin="0,8,0,10"/>
                  <StackPanel x:Name="spSetLook"/>
                </StackPanel>
              </Border>

              <TextBlock Text="Finestra" Style="{StaticResource Sec}"/>
              <Border Style="{StaticResource Card}" Margin="0,0,0,18">
                <StackPanel>
                  <TextBlock Text="Come si apre Stellar" Style="{StaticResource RowTitle}"/>
                  <TextBlock Text="Compatta: barra laterale solo icone e Home ridotta, per schermi piccoli o per tenerlo accanto ad altre finestre." Style="{StaticResource RowDesc}" Margin="0,3,0,10"/>
                  <WrapPanel x:Name="wpWinMode"/>
                </StackPanel>
              </Border>

              <TextBlock Text="Giochi" Style="{StaticResource Sec}"/>
              <Border Style="{StaticResource Card}" Margin="0,0,0,18">
                <StackPanel>
                  <Grid Margin="0,0,0,12">
                    <StackPanel>
                      <TextBlock Text="Libreria" Style="{StaticResource RowTitle}"/>
                      <TextBlock x:Name="lblScanInfo" Text="" Style="{StaticResource RowDesc}"/>
                    </StackPanel>
                    <Button x:Name="btnSetScan" Style="{StaticResource BtnSmall}" Content="Cerca di nuovo i giochi" HorizontalAlignment="Right" VerticalAlignment="Center" Margin="0"/>
                  </Grid>
                  <TextBlock Text="Percorsi di scansione" Style="{StaticResource RowTitle}"/>
                  <TextBlock Text="Dove Stellar cerca i giochi. Le cartelle dei negozi si trovano da sole; puoi aggiungere cartelle tue (ogni sottocartella con un .exe diventa un gioco)." Style="{StaticResource RowDesc}" Margin="0,3,0,8"/>
                  <StackPanel x:Name="spPaths" Margin="0,0,0,8"/>
                  <Button x:Name="btnAddDir" Style="{StaticResource BtnSmall}" Content="+ Aggiungi una cartella" HorizontalAlignment="Left" Margin="0,0,0,14"/>
                  <StackPanel x:Name="spSetGames"/>
                </StackPanel>
              </Border>

              <TextBlock Text="Aggiornamenti" Style="{StaticResource Sec}"/>
              <Border Style="{StaticResource Card}" Margin="0,0,0,18">
                <StackPanel>
                  <UniformGrid Columns="2" Margin="0,0,0,14">
                    <StackPanel><TextBlock Text="versione installata" Style="{StaticResource Small}"/><TextBlock x:Name="lblVerInst" Text="" Style="{StaticResource Big}" FontSize="24"/></StackPanel>
                    <StackPanel><TextBlock Text="versione disponibile su GitHub" Style="{StaticResource Small}"/><TextBlock x:Name="lblVerAvail" Text="non controllata" Style="{StaticResource Big}" FontSize="24"/></StackPanel>
                  </UniformGrid>
                  <Grid Margin="0,0,0,12">
                    <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                    <StackPanel>
                      <TextBlock Text="Controlla GitHub all'apertura" Style="{StaticResource RowTitle}"/>
                      <TextBlock Text="Se c'è una versione più nuova te lo chiede: senza il tuo sì non cambia niente." Style="{StaticResource RowDesc}"/>
                    </StackPanel>
                    <CheckBox x:Name="chkAutoUpdate" Grid.Column="1" Style="{StaticResource Switch}"/>
                  </Grid>
                  <TextBlock Text="Indirizzo degli aggiornamenti (cartella che contiene update.json, solo https)" Style="{StaticResource Small}" Margin="0,0,0,6"/>
                  <TextBox x:Name="txtUpdateUrl" Style="{StaticResource Input}" Margin="0,0,0,12"/>
                  <WrapPanel>
                    <Button x:Name="btnCheckUpdate" Style="{StaticResource BtnSmallAcc}" Content="Controlla ora" Margin="0,0,8,8"/>
                    <Button x:Name="btnUpdDownload" Style="{StaticResource BtnSmall}" Content="Aggiorna da Download" Margin="0,0,8,8"/>
                    <Button x:Name="btnRollback" Style="{StaticResource BtnSmall}" Content="Torna alla versione precedente" Margin="0,0,8,8"/>
                  </WrapPanel>
                  <TextBlock x:Name="lblUpdInfo" Text="" Style="{StaticResource Small}" Margin="0,4,0,0"/>
                  <Grid Margin="0,12,0,0">
                    <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                    <StackPanel>
                      <TextBlock Text="File del programma" Style="{StaticResource RowTitle}"/>
                      <TextBlock x:Name="lblIntegrity" Text="Non ancora controllati." Style="{StaticResource RowDesc}"/>
                    </StackPanel>
                    <WrapPanel Grid.Column="1" VerticalAlignment="Center">
                      <Button x:Name="btnRepair" Style="{StaticResource BtnSmallAcc}" Content="Ripara" Visibility="Collapsed"/>
                      <Button x:Name="btnIntegrity" Style="{StaticResource BtnSmall}" Content="Controlla i file" Margin="0"/>
                    </WrapPanel>
                  </Grid>
                </StackPanel>
              </Border>

              <TextBlock Text="Backup" Style="{StaticResource Sec}"/>
              <Border Style="{StaticResource Card}" Margin="0,0,0,18">
                <StackPanel>
                  <TextBlock Text="Percorso di salvataggio" Style="{StaticResource RowTitle}"/>
                  <TextBlock x:Name="lblBackupDir" Text="" Style="{StaticResource RowDesc}" Margin="0,3,0,10"/>
                  <WrapPanel>
                    <Button x:Name="btnBackupDir" Style="{StaticResource BtnSmall}" Content="Scegli la cartella" Margin="0,0,8,8"/>
                    <Button x:Name="btnBackup2" Style="{StaticResource BtnSmallAcc}" Content="Crea backup" Margin="0,0,8,8"/>
                    <Button x:Name="btnRestore2" Style="{StaticResource BtnSmall}" Content="Ripristina backup" Margin="0,0,8,8"/>
                  </WrapPanel>
                  <Rectangle Height="1" Fill="#1A1526" Margin="0,8,0,14"/>
                  <Grid>
                    <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                    <StackPanel>
                      <TextBlock Text="Backup automatico ogni giorno" Style="{StaticResource RowTitle}"/>
                      <TextBlock Text="Copia libreria, ore e impostazioni in una seconda cartella, per esempio sul server di casa. Se il server è spento Stellar funziona lo stesso e riprova più tardi. Restano le ultime 14 copie." Style="{StaticResource RowDesc}"/>
                    </StackPanel>
                    <CheckBox x:Name="chkAutoBackup" Grid.Column="1" Style="{StaticResource Switch}"/>
                  </Grid>
                  <TextBlock Text="Cartella (per esempio \\server\Stellar\Backup)" Style="{StaticResource Small}" Margin="0,12,0,6"/>
                  <TextBox x:Name="txtAutoDir" Style="{StaticResource Input}" Margin="0,0,0,12"/>
                  <WrapPanel>
                    <Button x:Name="btnAutoNow" Style="{StaticResource BtnSmallAcc}" Content="Fai una copia adesso" Margin="0,0,8,8"/>
                    <Button x:Name="btnAutoPick" Style="{StaticResource BtnSmall}" Content="Sfoglia" Margin="0,0,8,8"/>
                  </WrapPanel>
                  <TextBlock x:Name="lblAutoState" Text="" Style="{StaticResource Small}" Foreground="#B66AFF" Margin="0,4,0,0"/>
                </StackPanel>
              </Border>

              <TextBlock Text="Privacy" Style="{StaticResource Sec}"/>
              <Border Style="{StaticResource Card}" Margin="0,0,0,18">
                <StackPanel>
                  <TextBlock Text="Stellar non raccoglie dati su di te e non ha pubblicità. Libreria, ore, misure e registro restano su questo PC." Style="{StaticResource RowTitle}" TextWrapping="Wrap" Margin="0,0,0,8"/>
                  <TextBlock Text="Si collega a Internet solo per queste cose: GitHub per aggiornamenti e novità (si spegne con Controlla GitHub all'apertura), Steam per nomi e copertine dei giochi, Discord solo quando apri la sua pagina o accendi le sue funzioni." Style="{StaticResource Small}" Margin="0,0,0,8"/>
                  <TextBlock Text="Il rapporto errori è un file di testo che crei tu, con nomi e indirizzi di rete nascosti. Stellar non lo manda a nessuno." Style="{StaticResource Small}"/>
                </StackPanel>
              </Border>

              <TextBlock Text="Informazioni e statistiche del launcher" Style="{StaticResource Sec}"/>
              <Border Style="{StaticResource Card}">
                <StackPanel>
                  <TextBlock x:Name="lblUsage" Text="" Style="{StaticResource Small}" Margin="0,0,0,12"/>
                  <WrapPanel>
                    <Button x:Name="btnOpenLog" Style="{StaticResource BtnSmall}" Content="Apri il registro dettagliato" Margin="0,0,8,8"/>
                    <Button x:Name="btnReport" Style="{StaticResource BtnSmall}" Content="Crea rapporto errori" Margin="0,0,8,8"/>
                    <Button x:Name="btnOpenData" Style="{StaticResource BtnSmall}" Content="Apri la cartella dei dati" Margin="0,0,8,8"/>
                  </WrapPanel>
                  <TextBlock Text="Stellar Launcher 3.6. Gioca. Ottimizza. Supera i limiti." Style="{StaticResource Small}" Margin="0,8,0,0" Opacity="0.7"/>
                </StackPanel>
              </Border>
            </StackPanel>
          </ScrollViewer>
        </Grid>

        <!-- NOTIFICHE A COMPARSA (entrano da destra) -->
        <StackPanel x:Name="spToasts" Grid.RowSpan="2" Grid.ColumnSpan="2" HorizontalAlignment="Right" VerticalAlignment="Top" Margin="0,74,26,0" Width="340"/>

        <!-- PANNELLI A DISCESA: notifiche e impostazioni rapide -->
        <Border x:Name="popScrim" Grid.RowSpan="2" Grid.ColumnSpan="2" Background="#01000000" Visibility="Collapsed"/>
        <Border x:Name="pnlNotif" Grid.RowSpan="2" Grid.ColumnSpan="2" Width="380" MaxHeight="460" HorizontalAlignment="Right" VerticalAlignment="Top" Margin="0,58,170,0" CornerRadius="16" Background="#100D19" BorderBrush="#2A173F" BorderThickness="1" Padding="16" Visibility="Collapsed">
          <Border.Effect><DropShadowEffect Color="#000000" BlurRadius="30" ShadowDepth="4" Opacity="0.7"/></Border.Effect>
          <Grid>
            <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="*"/></Grid.RowDefinitions>
            <Grid Margin="0,0,0,10">
              <TextBlock Text="Notifiche" Style="{StaticResource CardHead}"/>
              <Button x:Name="btnNotifClear" Style="{StaticResource BtnLink}" Content="Svuota"/>
            </Grid>
            <ScrollViewer Grid.Row="1" VerticalScrollBarVisibility="Auto"><StackPanel x:Name="spNotif"/></ScrollViewer>
          </Grid>
        </Border>
        <Border x:Name="pnlQuick" Grid.RowSpan="2" Grid.ColumnSpan="2" Width="320" HorizontalAlignment="Right" VerticalAlignment="Top" Margin="0,58,120,0" CornerRadius="16" Background="#100D19" BorderBrush="#2A173F" BorderThickness="1" Padding="16" Visibility="Collapsed">
          <Border.Effect><DropShadowEffect Color="#000000" BlurRadius="30" ShadowDepth="4" Opacity="0.7"/></Border.Effect>
          <StackPanel>
            <TextBlock Text="Impostazioni rapide" Style="{StaticResource CardHead}" Margin="0,0,0,8"/>
            <StackPanel x:Name="spQuick"/>
            <Button x:Name="btnQuickAll" Style="{StaticResource BtnLink}" Content="Tutte le impostazioni &#x203A;" HorizontalAlignment="Left" Margin="0,10,0,0"/>
          </StackPanel>
        </Border>

        <!-- FINESTRA "AVVIA GIOCO": a sinistra i giochi installati, a destra il gioco scelto e i due modi di avviarlo -->
        <Grid x:Name="launchLayer" Grid.RowSpan="2" Grid.ColumnSpan="2" Visibility="Collapsed">
          <Border x:Name="launchScrim" Background="#E0050309" CornerRadius="22"/>
          <Border x:Name="launchCard" MaxWidth="1160" MaxHeight="740" Margin="34,30" CornerRadius="20" Background="#0E0C17" BorderBrush="#2A173F" BorderThickness="1" Padding="26,22,26,24">
            <Border.RenderTransform><TranslateTransform x:Name="launchCardY" Y="0"/></Border.RenderTransform>
            <Grid>
              <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="*"/></Grid.RowDefinitions>
              <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="364"/></Grid.ColumnDefinitions>
              <Grid Grid.ColumnSpan="2" Margin="0,0,0,18">
                <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                <Button x:Name="btnLaunchBack" Style="{StaticResource BtnSmall}" Height="40" Margin="0,0,20,0">
                  <StackPanel Orientation="Horizontal"><TextBlock Text="&#xE72B;" FontFamily="{StaticResource Ico}" Margin="0,0,8,0" VerticalAlignment="Center"/><TextBlock Text="Torna alla Home" VerticalAlignment="Center"/></StackPanel>
                </Button>
                <StackPanel Grid.Column="1" VerticalAlignment="Center">
                  <TextBlock x:Name="lblLaunchHead" Text="Scegli il gioco" Style="{StaticResource H1}" FontSize="25"/>
                  <TextBlock x:Name="lblLaunchCount" Text="" Style="{StaticResource Small}" Margin="1,1,0,0"/>
                </StackPanel>
                <Border Grid.Column="2" CornerRadius="12" Background="#0C0A14" BorderBrush="#2A173F" BorderThickness="1" Width="260" Height="40">
                  <Grid>
                    <TextBlock Text="&#xE721;" FontFamily="{StaticResource Ico}" Foreground="#AFA3C7" FontSize="13" VerticalAlignment="Center" Margin="14,0,0,0"/>
                    <TextBox x:Name="txtLaunchSearch" Background="Transparent" Foreground="White" CaretBrush="White" BorderThickness="0" Padding="2,0" FontSize="13" VerticalContentAlignment="Center" Margin="36,0,10,0"/>
                    <TextBlock x:Name="lblLaunchHint" Text="Cerca un gioco" Foreground="#6E6290" FontSize="13" VerticalAlignment="Center" Margin="40,0,0,0" IsHitTestVisible="False"/>
                  </Grid>
                </Border>
              </Grid>
              <ScrollViewer Grid.Row="1" VerticalScrollBarVisibility="Auto" Margin="0,0,14,0"><WrapPanel x:Name="wpLaunch" Margin="8,22,0,0"/></ScrollViewer>
              <StackPanel x:Name="launchEmpty" Grid.Row="1" VerticalAlignment="Center" HorizontalAlignment="Center" MaxWidth="380" Visibility="Collapsed">
                <TextBlock x:Name="lblLaunchEmpty" Text="" Style="{StaticResource H1}" FontSize="19" TextWrapping="Wrap" TextAlignment="Center"/>
                <TextBlock x:Name="lblLaunchEmptySub" Text="" Style="{StaticResource Small}" TextAlignment="Center" Margin="0,8,0,16"/>
                <WrapPanel x:Name="wpLaunchEmpty" HorizontalAlignment="Center">
                  <Button x:Name="btnLaunchScan" Style="{StaticResource BtnSmallAcc}" Content="Cerca di nuovo" Height="38"/>
                  <Button x:Name="btnLaunchAdd" Style="{StaticResource BtnSmall}" Content="Aggiungi un file .exe" Height="38"/>
                </WrapPanel>
              </StackPanel>
              <Border Grid.Row="1" Grid.Column="1" CornerRadius="16" Background="#12101B" BorderBrush="#1F1A2C" BorderThickness="1">
                <Grid>
                  <StackPanel x:Name="launchHint" VerticalAlignment="Center" Margin="34,0">
                    <TextBlock Text="&#xE7FC;" FontFamily="{StaticResource Ico}" FontSize="38" Foreground="#B66AFF" HorizontalAlignment="Center"/>
                    <TextBlock Text="Seleziona un gioco" Style="{StaticResource H1}" FontSize="19" HorizontalAlignment="Center" Margin="0,14,0,6"/>
                    <TextBlock Text="Qui vedrai le sue informazioni e sceglierai come avviarlo. Finché non scegli non parte niente." Style="{StaticResource Small}" TextAlignment="Center"/>
                  </StackPanel>
                  <Grid x:Name="launchInfo" Visibility="Collapsed">
                    <Grid.RenderTransform><TranslateTransform x:Name="launchInfoY" Y="0"/></Grid.RenderTransform>
                    <Grid.RowDefinitions><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
                    <ScrollViewer VerticalScrollBarVisibility="Auto">
                      <StackPanel Margin="16,16,16,6">
                        <Border x:Name="lImg" Height="152" CornerRadius="12" Background="#2A173F"/>
                        <Grid Margin="0,14,0,0">
                          <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
                          <Image x:Name="lIcon" Width="34" Height="34" Margin="0,0,12,0" VerticalAlignment="Center"/>
                          <StackPanel Grid.Column="1" VerticalAlignment="Center">
                            <TextBlock x:Name="lName" Text="" Style="{StaticResource H1}" FontSize="21" TextWrapping="Wrap" MaxHeight="54" TextTrimming="CharacterEllipsis"/>
                            <TextBlock x:Name="lSource" Text="" Style="{StaticResource Small}"/>
                          </StackPanel>
                        </Grid>
                        <UniformGrid Columns="3" Margin="0,14,0,14">
                          <StackPanel><TextBlock x:Name="lHours" Text="0 h" Style="{StaticResource Big}" FontSize="18"/><TextBlock Text="giocate" Style="{StaticResource Small}"/></StackPanel>
                          <StackPanel><TextBlock x:Name="lLast" Text="mai" Style="{StaticResource Big}" FontSize="18" TextTrimming="CharacterEllipsis"/><TextBlock Text="ultima volta" Style="{StaticResource Small}"/></StackPanel>
                          <StackPanel><TextBlock x:Name="lSess" Text="0" Style="{StaticResource Big}" FontSize="18"/><TextBlock Text="sessioni" Style="{StaticResource Small}"/></StackPanel>
                        </UniformGrid>
                        <Grid Margin="0,0,0,6"><TextBlock x:Name="lOptHead" Text="" Style="{StaticResource CardHead}" FontSize="13"/><Button x:Name="btnLaunchOpts" Style="{StaticResource BtnLink}" Content="Cambia"/></Grid>
                        <StackPanel x:Name="spLaunchOpts"/>
                      </StackPanel>
                    </ScrollViewer>
                    <StackPanel Grid.Row="1" Margin="16,8,16,16">
                      <Button x:Name="btnLOpt" Style="{StaticResource BtnPrimary}" Height="52" FontSize="15" Content="AVVIA OTTIMIZZATO" ToolTip="Prepara il PC con le ottimizzazioni qui sopra, avvia il gioco e a fine partita rimette tutto come prima"/>
                      <Button x:Name="btnLPlain" Style="{StaticResource BtnGhost}" Height="46" FontSize="14" Margin="0,10,0,0" Content="AVVIA NORMALE" ToolTip="Avvia il gioco senza toccare niente. Le ore vengono contate lo stesso"/>
                    </StackPanel>
                  </Grid>
                </Grid>
              </Border>
            </Grid>
          </Border>
        </Grid>

        <!-- FINESTRA DI DIALOGO (conferme, scelta del gioco, cronologia) -->
        <Grid x:Name="dlgLayer" Grid.RowSpan="2" Grid.ColumnSpan="2" Visibility="Collapsed">
          <Border x:Name="dlgScrim" Background="#C2050309" CornerRadius="22"/>
          <Border x:Name="dlgCard" Width="460" MaxHeight="620" HorizontalAlignment="Center" VerticalAlignment="Center" CornerRadius="18" Background="#100D19" BorderBrush="#2A173F" BorderThickness="1" Padding="24" RenderTransformOrigin="0.5,0.5">
            <Border.RenderTransform><TransformGroup><ScaleTransform x:Name="dlgScale" ScaleX="1" ScaleY="1"/><TranslateTransform x:Name="dlgShift" Y="0"/></TransformGroup></Border.RenderTransform>
            <Border.Effect><DropShadowEffect Color="#7A00FF" BlurRadius="40" ShadowDepth="0" Opacity="0.35"/></Border.Effect>
            <Grid>
              <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
              <TextBlock x:Name="dlgTitle" Text="" Style="{StaticResource H1}" FontSize="21" TextWrapping="Wrap"/>
              <TextBlock x:Name="dlgText" Grid.Row="1" Text="" Foreground="#D6CDEB" FontSize="13" TextWrapping="Wrap" Margin="0,10,0,0"/>
              <ScrollViewer Grid.Row="2" VerticalScrollBarVisibility="Auto" Margin="0,14,0,0"><StackPanel x:Name="dlgBody"/></ScrollViewer>
              <StackPanel Grid.Row="3" Orientation="Horizontal" HorizontalAlignment="Right" Margin="0,18,0,0">
                <Button x:Name="dlgCancel" Style="{StaticResource BtnSmall}" Content="Annulla" Height="38"/>
                <Button x:Name="dlgOk" Style="{StaticResource BtnSmallAcc}" Content="Conferma" Height="38" Margin="0"/>
              </StackPanel>
            </Grid>
          </Border>
        </Grid>
      </Grid>
    </Border>
    <!-- BORDO LED: una luce viola percorre il contorno -->
    <Border x:Name="ledBorder" CornerRadius="22" BorderThickness="1.6" BorderBrush="#2A173F" IsHitTestVisible="False"/>
    <Grid x:Name="ledLayer" IsHitTestVisible="False" Visibility="Collapsed">
      <Grid x:Name="ledTop" Height="2" VerticalAlignment="Top" ClipToBounds="True"/>
      <Grid x:Name="ledRight" Width="2" HorizontalAlignment="Right" ClipToBounds="True"/>
      <Grid x:Name="ledBottom" Height="2" VerticalAlignment="Bottom" ClipToBounds="True"/>
      <Grid x:Name="ledLeft" Width="2" HorizontalAlignment="Left" ClipToBounds="True"/>
    </Grid>
  </Grid>
</Window>
'@

using System;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Interop;
using System.Windows.Media;

namespace TimeLeft
{
    /// <summary>The small lock shown outside the widget on hover, plus a settings button when unlocked.</summary>
    public class LockBar : Window
    {
        readonly Border lockButton, gearButton;
        readonly TextBlock lockIcon;

        public LockBar(Action toggleLock, Action openSettings)
        {
            Title = "Time Left - Lock";
            WindowStyle = WindowStyle.None;
            ResizeMode = ResizeMode.NoResize;
            AllowsTransparency = true;
            Background = Brushes.Transparent;
            ShowActivated = false;
            Topmost = true;
            SizeToContent = SizeToContent.WidthAndHeight;
            WindowStartupLocation = WindowStartupLocation.Manual;
            Left = Top = -10000;

            lockIcon = MakeIcon();
            TextBlock gear = MakeIcon();
            gear.Text = "\uE713";
            gearButton = Button(gear, openSettings);
            gearButton.ToolTip = "Settings";
            lockButton = Button(lockIcon, toggleLock);

            var row = new StackPanel { Orientation = Orientation.Horizontal };
            row.Children.Add(gearButton);
            row.Children.Add(lockButton);
            Content = new Border
            {
                Margin = new Thickness(0, 3, 0, 3),
                Padding = new Thickness(2),
                CornerRadius = new CornerRadius(8),
                Background = new SolidColorBrush(Color.FromArgb(240, 32, 35, 42)),
                BorderBrush = new SolidColorBrush(Color.FromArgb(90, 255, 255, 255)),
                BorderThickness = new Thickness(1),
                Child = row
            };
        }

        static TextBlock MakeIcon()
        {
            return new TextBlock
            {
                FontFamily = new FontFamily("Segoe Fluent Icons, Segoe MDL2 Assets"),
                FontSize = 14,
                Foreground = Brushes.White,
                HorizontalAlignment = HorizontalAlignment.Center,
                VerticalAlignment = VerticalAlignment.Center
            };
        }

        static Border Button(TextBlock icon, Action click)
        {
            var b = new Border { Width = 28, Height = 26, CornerRadius = new CornerRadius(6), Background = Brushes.Transparent, Cursor = Cursors.Hand, Child = icon };
            b.MouseEnter += delegate { b.Background = new SolidColorBrush(Color.FromArgb(50, 255, 255, 255)); };
            b.MouseLeave += delegate { b.Background = Brushes.Transparent; };
            b.MouseLeftButtonUp += delegate(object s, MouseButtonEventArgs e) { e.Handled = true; click(); };
            return b;
        }

        protected override void OnSourceInitialized(EventArgs e)
        {
            base.OnSourceInitialized(e);
            Native.SetExStyle(new WindowInteropHelper(this).Handle,
                Native.WS_EX_TOOLWINDOW | Native.WS_EX_NOACTIVATE, Native.WS_EX_APPWINDOW);
        }

        public void SetLocked(bool locked)
        {
            lockIcon.Text = locked ? "\uE72E" : "\uE785";
            lockButton.ToolTip = locked ? "Locked. Click to unlock" : "Unlocked. Click to lock";
            gearButton.Visibility = locked ? Visibility.Collapsed : Visibility.Visible;
            if (IsVisible) UpdateLayout();
        }

        public Size PixelSize()
        {
            UpdateLayout();
            RECT r = PixelRect();
            return new Size(r.Width, r.Height);
        }

        public RECT PixelRect()
        {
            RECT r;
            Native.GetWindowRect(new WindowInteropHelper(this).Handle, out r);
            return r;
        }

        public void MoveTo(int x, int y)
        {
            Native.SetWindowPos(new WindowInteropHelper(this).Handle, Native.HWND_TOPMOST, x, y, 0, 0,
                                Native.SWP_NOSIZE | Native.SWP_NOACTIVATE);
        }
    }
}

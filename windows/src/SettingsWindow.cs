using System;
using System.Reflection;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Markup;
using System.Windows.Media;

namespace TimeLeft
{
    /// <summary>The settings window. Its layout is in SettingsWindow.xaml; every change applies at once and is saved.</summary>
    public class SettingsWindow
    {
        readonly App app;
        readonly AppSettings s;
        readonly Window window;
        bool loading;

        public event EventHandler Closed { add { window.Closed += value; } remove { window.Closed -= value; } }
        public WindowState WindowState { get { return window.WindowState; } set { window.WindowState = value; } }
        public void Activate() { window.Activate(); }

        public SettingsWindow(App app)
        {
            this.app = app;
            s = app.Settings;
            using (var stream = Assembly.GetExecutingAssembly().GetManifestResourceStream("SettingsWindow.xaml"))
                window = (Window)XamlReader.Load(stream);
            window.MaxHeight = SystemParameters.WorkArea.Height;

            Find<TextBox>("TargetName").TextChanged += delegate { Set(delegate { s.TargetName = Find<TextBox>("TargetName").Text; }); };
            WireTime(Find<TextBox>("TargetTime"), delegate { return s.TargetMinutes; }, delegate(int m) { s.TargetMinutes = m; });
            WireTime(Find<TextBox>("ResetTime"), delegate { return s.ResetMinutes; }, delegate(int m) { s.ResetMinutes = m; });

            WireSwitch("ShowLabel", delegate(bool v) { s.ShowLabel = v; });
            WireSwitch("ShowClock", delegate(bool v) { s.ShowClock = v; });
            WireSwitch("ShowBar", delegate(bool v) { s.ShowBar = v; });
            WireSwitch("ShowSeconds", delegate(bool v) { s.ShowSeconds = v; });
            WireSwitch("ColorAlert", delegate(bool v) { s.ColorAlert = v; });
            WireSwitch("Locked", delegate(bool v) { s.Locked = v; });
            WireSwitch("FadeOnHover", delegate(bool v) { s.FadeOnHover = v; });
            WireSwitch("AutoStart", delegate(bool v) { App.AutoStart = v; });
            WireSwitch("StartMenu", delegate(bool v) { App.InStartMenu = v; });

            Find<RadioButton>("LayerTop").Checked += delegate { Set(delegate { s.OnTop = true; }); };
            Find<RadioButton>("LayerBottom").Checked += delegate { Set(delegate { s.OnTop = false; }); };
            Find<RadioButton>("ThemeLight").Checked += delegate { Set(delegate { s.LightTheme = true; }); };
            Find<RadioButton>("ThemeDark").Checked += delegate { Set(delegate { s.LightTheme = false; }); };
            Find<Slider>("BackgroundOpacity").ValueChanged += delegate
            {
                Set(delegate { s.BackgroundOpacity = Math.Round(Find<Slider>("BackgroundOpacity").Value, 2); });
            };

            Find<Button>("AddExtra").Click += delegate
            {
                Set(delegate { s.Extras.Add(new TimePoint { Name = "Dinner", Minutes = 18 * 60 }); });
                LoadExtras();
            };
            Find<Button>("ResetPosition").Click += delegate { app.ResetPosition(); };
            Find<Button>("Quit").Click += delegate { app.Shutdown(); };

            Find<TextBlock>("VersionText").Text = "Time Left " + App.Version;
            LoadValues();
        }

        public void Show() { window.Show(); }

        T Find<T>(string name) where T : class { return (T)window.FindName(name); }

        void Set(Action change)
        {
            if (loading) return;
            change();
            app.Changed();
            UpdateHints();
        }

        void WireSwitch(string name, Action<bool> set)
        {
            var box = Find<CheckBox>(name);
            // State changes rather than Click, so assistive tools can toggle it too.
            RoutedEventHandler changed = delegate { Set(delegate { set(box.IsChecked == true); }); };
            box.Checked += changed;
            box.Unchecked += changed;
        }

        void WireTime(TextBox box, Func<int> get, Action<int> set)
        {
            InputMethod.SetIsInputMethodEnabled(box, false);
            box.TextChanged += delegate
            {
                if (loading) return;
                int m;
                bool ok = Countdown.TryParseTime(box.Text, out m);
                box.Tag = ok ? null : "bad";
                box.ToolTip = ok ? null : "Enter a 24-hour time, e.g. 23:30";
                if (ok) Set(delegate { set(m); });
            };
            // On leaving the box, tidy 2330 into 23:30, or restore the old time if invalid.
            box.LostKeyboardFocus += delegate { ShowTime(box, get()); };
            box.KeyDown += delegate(object o, KeyEventArgs e) { if (e.Key == Key.Enter) ShowTime(box, get()); };
        }

        void ShowTime(TextBox box, int minutes)
        {
            bool was = loading;
            loading = true;
            box.Text = Countdown.FormatTime(minutes);
            box.Tag = box.ToolTip = null;
            loading = was;
        }

        public void LoadValues()
        {
            loading = true;
            Find<TextBox>("TargetName").Text = s.TargetName;
            ShowTime(Find<TextBox>("TargetTime"), s.TargetMinutes);
            ShowTime(Find<TextBox>("ResetTime"), s.ResetMinutes);
            Find<CheckBox>("ShowLabel").IsChecked = s.ShowLabel;
            Find<CheckBox>("ShowClock").IsChecked = s.ShowClock;
            Find<CheckBox>("ShowBar").IsChecked = s.ShowBar;
            Find<CheckBox>("ShowSeconds").IsChecked = s.ShowSeconds;
            Find<CheckBox>("ColorAlert").IsChecked = s.ColorAlert;
            Find<CheckBox>("Locked").IsChecked = s.Locked;
            Find<CheckBox>("FadeOnHover").IsChecked = s.FadeOnHover;
            Find<CheckBox>("AutoStart").IsChecked = App.AutoStart;
            Find<CheckBox>("StartMenu").IsChecked = App.InStartMenu;
            Find<RadioButton>(s.OnTop ? "LayerTop" : "LayerBottom").IsChecked = true;
            Find<RadioButton>(s.LightTheme ? "ThemeLight" : "ThemeDark").IsChecked = true;
            Find<Slider>("BackgroundOpacity").Value = s.BackgroundOpacity;
            LoadExtras();
            loading = false;
            UpdateHints();
        }

        void UpdateHints()
        {
            Find<TextBlock>("OpacityText").Text = Math.Round(s.BackgroundOpacity * 100) + "%";
            Find<CheckBox>("FadeOnHover").IsEnabled = s.OnTop;
            var hint = Find<TextBlock>("ResetHint");
            // An early-morning target with a midnight reset would read as overdue all day.
            bool early = s.TargetMinutes > s.ResetMinutes && s.TargetMinutes <= 6 * 60;
            hint.Text = early
                ? "Your target is after midnight. Set the time above to something like 06:00, or the widget will read as overdue all day."
                : "After the target it shows how far past you are, then starts again at " + Countdown.FormatTime(s.ResetMinutes) + ".";
            hint.Foreground = early ? new SolidColorBrush(Color.FromRgb(0xB2, 0x36, 0x1F)) : (Brush)window.FindResource("Dim");
        }

        void LoadExtras()
        {
            bool was = loading;
            loading = true;
            var list = Find<StackPanel>("ExtraList");
            list.Children.Clear();
            foreach (TimePoint item in s.Extras) list.Children.Add(ExtraRow(item));
            loading = was;
        }

        UIElement ExtraRow(TimePoint item)
        {
            var row = new DockPanel { MinHeight = 40 };
            var remove = new Button { Content = "Remove", Padding = new Thickness(10, 0, 10, 0) };
            var time = new TextBox { Width = 76, MaxLength = 5, Margin = new Thickness(0, 0, 10, 0) };
            var on = new CheckBox { IsChecked = item.Enabled, VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(0, 0, 10, 0), ToolTip = "Show on the widget" };
            var name = new TextBox { Text = item.Name, MaxLength = 12, Margin = new Thickness(0, 0, 10, 0) };
            System.Windows.Automation.AutomationProperties.SetName(on, "Show " + item.Name);
            DockPanel.SetDock(on, Dock.Left);
            DockPanel.SetDock(remove, Dock.Right);
            DockPanel.SetDock(time, Dock.Right);
            row.Children.Add(on);
            row.Children.Add(remove);
            row.Children.Add(time);
            row.Children.Add(name);
            ShowTime(time, item.Minutes);

            name.TextChanged += delegate { Set(delegate { item.Name = name.Text; }); };
            RoutedEventHandler toggled = delegate { Set(delegate { item.Enabled = on.IsChecked == true; }); };
            on.Checked += toggled;
            on.Unchecked += toggled;
            WireTime(time, delegate { return item.Minutes; }, delegate(int m) { item.Minutes = m; });
            remove.Click += delegate { Set(delegate { s.Extras.Remove(item); }); LoadExtras(); };
            return row;
        }
    }
}

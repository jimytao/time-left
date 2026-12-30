using System;
using System.Collections.Generic;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Documents;
using System.Windows.Input;
using System.Windows.Interop;
using System.Windows.Media;
using System.Windows.Media.Animation;
using System.Windows.Media.Effects;
using System.Windows.Shapes;
using System.Windows.Threading;

namespace TimeLeft
{
    /// <summary>The countdown on the desktop. Position and size use physical pixels throughout, to stay correct across monitors with different scaling.</summary>
    public class WidgetWindow : Window
    {
        public const string UiFont = "Segoe UI Variable Display, Segoe UI";
        const double MinWidthDip = 70, MinHeightDip = 22, EdgeDip = 9;
        const int DwellMs = 250, LingerMs = 400;

        readonly AppSettings settings;
        readonly Action saveSoon, openSettings;
        readonly LockBar lockBar;
        readonly DispatcherTimer timer;
        readonly Native.WinEventProc foregroundProc;
        IntPtr hwnd, foregroundHook;
        bool movingZ;
        int ticks;

        // UI
        readonly Border card = new Border { BorderThickness = new Thickness(1.5) };
        readonly Viewbox viewbox = new Viewbox { Stretch = Stretch.Uniform };
        StackPanel panel;
        TextBlock label, clock, main;
        Border barFill;
        ColumnDefinition barLeft, barRest;
        readonly List<KeyValuePair<TimePoint, TextBlock[]>> rows = new List<KeyValuePair<TimePoint, TextBlock[]>>();
        Size natural;
        long shownSecond = -1;

        // Hover
        DateTime? overSince, awaySince;
        bool faded;

        // Move / resize: -1, 0 or 1 says which vertical and horizontal edge is moving
        bool dragging;
        int edgeX, edgeY;
        POINT dragFrom;
        RECT dragRect;

        public WidgetWindow(AppSettings s, Action saveSoon, Action openSettings, Action toggleLock)
        {
            settings = s;
            this.saveSoon = saveSoon;
            this.openSettings = openSettings;
            Title = "Time Left";
            WindowStyle = WindowStyle.None;
            ResizeMode = ResizeMode.NoResize;
            AllowsTransparency = true;
            Background = Brushes.Transparent;
            ShowActivated = false;
            WindowStartupLocation = WindowStartupLocation.Manual;
            FontFamily = new FontFamily(UiFont);
            UseLayoutRounding = true;
            card.Child = viewbox;
            Content = card;

            lockBar = new LockBar(toggleLock, openSettings);
            foregroundProc = delegate { EnsureLayer(); };
            timer = new DispatcherTimer(DispatcherPriority.Normal) { Interval = TimeSpan.FromMilliseconds(100) };
            timer.Tick += delegate { Tick(); };
            SizeChanged += delegate { UpdateCorners(); };

            if (settings.Width > 0 && settings.ContentHeight <= 0)
            {
                // Before 1.1.1 every enabled time had a row, also after it had passed.
                BuildContent(settings.Extras.FindAll(delegate(TimePoint p) { return p.Enabled; }));
                settings.ContentWidth = natural.Width;
                settings.ContentHeight = natural.Height;
            }
            BuildContent(ComingTimes());
        }

        // ---------- Window setup and layer ----------

        protected override void OnSourceInitialized(EventArgs e)
        {
            base.OnSourceInitialized(e);
            hwnd = new WindowInteropHelper(this).Handle;
            HwndSource.FromHwnd(hwnd).AddHook(WndProc);
            Native.SetExStyle(hwnd, Native.WS_EX_TOOLWINDOW | Native.WS_EX_NOACTIVATE, Native.WS_EX_APPWINDOW);
            PlaceFromSettings();
            foregroundHook = Native.SetWinEventHook(Native.EVENT_SYSTEM_FOREGROUND, Native.EVENT_SYSTEM_FOREGROUND,
                                                    IntPtr.Zero, foregroundProc, 0, 0, 0);
        }

        protected override void OnContentRendered(EventArgs e)
        {
            base.OnContentRendered(e);
            ApplyMode();
            timer.Start();
        }

        protected override void OnClosed(EventArgs e)
        {
            timer.Stop();
            if (foregroundHook != IntPtr.Zero) Native.UnhookWinEvent(foregroundHook);
            lockBar.Close();
            base.OnClosed(e);
        }

        IntPtr WndProc(IntPtr h, int msg, IntPtr wp, IntPtr lp, ref bool handled)
        {
            if (msg == Native.WM_MOUSEACTIVATE)
            {
                handled = true;
                return new IntPtr(Native.MA_NOACTIVATE);
            }
            if (msg == Native.WM_WINDOWPOSCHANGING && !settings.OnTop && !movingZ)
            {
                // On the desktop layer, nobody but us may raise the window.
                var pos = (WINDOWPOS)System.Runtime.InteropServices.Marshal.PtrToStructure(lp, typeof(WINDOWPOS));
                if ((pos.flags & Native.SWP_NOZORDER) == 0)
                {
                    pos.flags |= Native.SWP_NOZORDER;
                    System.Runtime.InteropServices.Marshal.StructureToPtr(pos, lp, false);
                }
            }
            return IntPtr.Zero;
        }

        void SetZ(IntPtr after)
        {
            movingZ = true;
            Native.SetWindowPos(hwnd, after, 0, 0, 0, 0,
                Native.SWP_NOMOVE | Native.SWP_NOSIZE | Native.SWP_NOACTIVATE | Native.SWP_NOOWNERZORDER);
            movingZ = false;
        }

        /// <summary>Call after the lock state or layer changes.</summary>
        public void ApplyMode()
        {
            if (hwnd == IntPtr.Zero) return;
            // Locked = clicks fall through to whatever is underneath.
            if (settings.Locked) Native.SetExStyle(hwnd, Native.WS_EX_TRANSPARENT, 0);
            else Native.SetExStyle(hwnd, 0, Native.WS_EX_TRANSPARENT);
            if (!settings.OnTop) SetZ(Native.HWND_NOTOPMOST);
            else SetZ(Native.HWND_TOPMOST);
            EnsureLayer();
            ApplyColors();
            lockBar.SetLocked(settings.Locked);
            if (lockBar.IsVisible) PlaceLockBar();
        }

        void EnsureLayer()
        {
            if (hwnd == IntPtr.Zero || !IsVisible) return;
            if (settings.OnTop) { SetZ(Native.HWND_TOPMOST); return; }

            // Goal: directly above the desktop icons and below every normal window.
            // Show Desktop (Win+D) raises the whole desktop; following it keeps the widget visible.
            IntPtr desktop = Native.FindDesktop();
            if (desktop == IntPtr.Zero) { SetZ(Native.HWND_BOTTOM); return; }
            RECT mine;
            Native.GetWindowRect(hwnd, out mine);
            for (IntPtr w = Native.GetWindow(hwnd, Native.GW_HWNDNEXT); w != IntPtr.Zero; w = Native.GetWindow(w, Native.GW_HWNDNEXT))
            {
                if (w == desktop) return; // already in place
                RECT r;
                if (Native.IsShown(w) && Native.GetWindowRect(w, out r) && r.Overlaps(mine)) break;
            }
            IntPtr above = Native.GetWindow(desktop, Native.GW_HWNDPREV);
            if (above == hwnd) above = Native.GetWindow(hwnd, Native.GW_HWNDPREV);
            bool aboveIsTopmost = above != IntPtr.Zero && (Native.GetExStyle(above) & Native.WS_EX_TOPMOST) != 0;
            SetZ(above == IntPtr.Zero || aboveIsTopmost ? Native.HWND_TOP : above);
        }

        // ---------- Position and size ----------

        double Dpi { get { return VisualTreeHelper.GetDpi(this).DpiScaleX; } }

        RECT Rect { get { RECT r; Native.GetWindowRect(hwnd, out r); return r; } }

        void MoveTo(RECT r)
        {
            Native.SetWindowPos(hwnd, IntPtr.Zero, r.Left, r.Top, r.Width, r.Height,
                                Native.SWP_NOZORDER | Native.SWP_NOACTIVATE);
        }

        void Remember(RECT r)
        {
            settings.X = r.Left; settings.Y = r.Top;
            settings.Width = r.Width; settings.Height = r.Height;
            settings.ContentWidth = natural.Width; settings.ContentHeight = natural.Height;
            saveSoon();
        }

        static RECT KeepOnScreen(RECT r)
        {
            return DragMath.Keep(r, Native.MonitorOf(r).rcMonitor);
        }

        /// <summary>
        /// Applies the saved position. If its monitor is gone the widget moves on screen for now, but the saved value stays, so it returns when the monitor does.
        /// </summary>
        public void PlaceFromSettings()
        {
            if (settings.Width <= 0 || settings.Height <= 0) { ResetPosition(); return; }
            FollowContent();
            MoveTo(KeepOnScreen(RECT.Of(settings.X, settings.Y, settings.Width, settings.Height)));
        }

        /// <summary>The window grows and shrinks with its rows, so the text size stays the same.</summary>
        void FollowContent()
        {
            if (Math.Abs(settings.ContentWidth - natural.Width) <= 0.5 && Math.Abs(settings.ContentHeight - natural.Height) <= 0.5) return;
            RECT r = RECT.Of(settings.X, settings.Y, settings.Width, settings.Height);
            Remember(DragMath.Scale(r, natural.Width / settings.ContentWidth, natural.Height / settings.ContentHeight, Native.MonitorOf(r).rcMonitor));
        }

        public void ResetPosition()
        {
            RECT area = Native.MonitorOf(RECT.Of(0, 0, 1, 1)).rcWork;
            double k = Dpi;
            int w = (int)(natural.Width * k), h = (int)(natural.Height * k), gap = (int)(32 * k);
            RECT r = RECT.Of(area.Right - w - gap, area.Top + gap + (int)(24 * k), w, h);
            MoveTo(r);
            Remember(r);
        }

        void PlaceLockBar()
        {
            RECT r = Rect, m = Native.MonitorOf(r).rcMonitor;
            Size size = lockBar.PixelSize();
            int w = (int)Math.Ceiling(size.Width), h = (int)Math.Ceiling(size.Height);
            // Outside, at the bottom right: over a window's top-right corner, the lock must not cover its caption buttons.
            int y = r.Bottom;
            if (y + h > m.Bottom) y = r.Top - h;
            if (y < m.Top) y = m.Bottom - h;
            int x = Math.Max(m.Left, Math.Min(m.Right - w, r.Right - w));
            lockBar.MoveTo(x, y);
        }

        // ---------- Mouse ----------

        void HitEdges(POINT p, out int ex, out int ey)
        {
            RECT r = Rect;
            double k = Dpi;
            int bx = (int)Math.Min(EdgeDip * k, r.Width / 4.0), by = (int)Math.Min(EdgeDip * k, r.Height / 4.0);
            ex = p.X < r.Left + bx ? -1 : p.X >= r.Right - bx ? 1 : 0;
            ey = p.Y < r.Top + by ? -1 : p.Y >= r.Bottom - by ? 1 : 0;
        }

        protected override void OnMouseLeftButtonDown(MouseButtonEventArgs e)
        {
            base.OnMouseLeftButtonDown(e);
            if (settings.Locked) return;
            if (e.ClickCount == 2) { openSettings(); return; }
            Native.GetCursorPos(out dragFrom);
            dragRect = Rect;
            HitEdges(dragFrom, out edgeX, out edgeY);
            dragging = CaptureMouse();
        }

        protected override void OnMouseMove(MouseEventArgs e)
        {
            base.OnMouseMove(e);
            POINT p;
            Native.GetCursorPos(out p);
            if (dragging) { Drag(p); return; }
            int ex, ey;
            HitEdges(p, out ex, out ey);
            Cursor = ex == 0 && ey == 0 ? Cursors.SizeAll
                   : ex == 0 ? Cursors.SizeNS
                   : ey == 0 ? Cursors.SizeWE
                   : ex == ey ? Cursors.SizeNWSE : Cursors.SizeNESW;
        }

        void Drag(POINT p)
        {
            int dx = p.X - dragFrom.X, dy = p.Y - dragFrom.Y;
            double k = Dpi;
            if (edgeX == 0 && edgeY == 0)
            {
                RECT screen = Native.MonitorOf(RECT.Of(dragRect.Left + dx, dragRect.Top + dy, dragRect.Width, dragRect.Height)).rcMonitor;
                MoveTo(DragMath.Move(dragRect, dx, dy, screen, (int)(10 * k)));
            }
            else MoveTo(DragMath.Resize(dragRect, edgeX, edgeY, dx, dy, MinWidthDip * k, MinHeightDip * k));
            if (lockBar.IsVisible) PlaceLockBar();
        }

        protected override void OnMouseLeftButtonUp(MouseButtonEventArgs e)
        {
            base.OnMouseLeftButtonUp(e);
            if (dragging) ReleaseMouseCapture();
        }

        protected override void OnLostMouseCapture(MouseEventArgs e)
        {
            base.OnLostMouseCapture(e);
            if (!dragging) return;
            dragging = false;
            RECT now = Rect;
            // A plain click without movement saves nothing.
            if (now.Left == dragRect.Left && now.Top == dragRect.Top && now.Width == dragRect.Width && now.Height == dragRect.Height) return;
            RECT r = KeepOnScreen(now);
            MoveTo(r);
            Remember(r);
            if (lockBar.IsVisible) PlaceLockBar();
        }

        void UpdateHover()
        {
            POINT p;
            Native.GetCursorPos(out p);
            bool onWidget = Rect.Contains(p);
            if (onWidget && !settings.OnTop)
            {
                // On the desktop layer, being covered by a window does not count as hovering.
                IntPtr root = Native.RootAt(p);
                onWidget = root == hwnd || Native.IsDesktop(root);
            }
            bool over = onWidget || (lockBar.IsVisible && lockBar.PixelRect().Contains(p));
            DateTime now = DateTime.UtcNow;
            if (over)
            {
                awaySince = null;
                if (overSince == null) overSince = now;
                bool pressed = Native.GetAsyncKeyState(Native.VK_LBUTTON) < 0; // something else is being dragged past
                if (!lockBar.IsVisible && !pressed && (now - overSince.Value).TotalMilliseconds >= DwellMs)
                {
                    lockBar.Show();
                    PlaceLockBar();
                }
            }
            else
            {
                overSince = null;
                if (awaySince == null) awaySince = now;
                if (lockBar.IsVisible && (now - awaySince.Value).TotalMilliseconds >= LingerMs) lockBar.Hide();
            }

            bool fade = over && settings.OnTop && settings.Locked && settings.FadeOnHover;
            if (fade != faded)
            {
                faded = fade;
                card.BeginAnimation(OpacityProperty, new DoubleAnimation(fade ? 0.15 : 1, TimeSpan.FromMilliseconds(120)));
            }
        }

        void Tick()
        {
            if (dragging) return;
            UpdateHover();
            if (RowsAreOutdated()) ApplySettings();
            UpdateTime();
            ticks++;
            if (settings.OnTop ? ticks % 30 == 0 : ticks % 3 == 0) EnsureLayer();
        }

        // ---------- Content ----------

        TextBlock MakeText(double size, FontWeight weight)
        {
            return new TextBlock
            {
                FontSize = size, FontWeight = weight,
                VerticalAlignment = VerticalAlignment.Center,
                TextTrimming = TextTrimming.CharacterEllipsis
            };
        }

        void BuildContent(List<TimePoint> times)
        {
            panel = new StackPanel { Width = settings.ShowSeconds ? 270 : 210 };
            rows.Clear();
            label = clock = null;
            barFill = null;

            if (settings.ShowLabel || settings.ShowClock)
            {
                var head = new DockPanel { Margin = new Thickness(0, 0, 0, 1) };
                if (settings.ShowClock)
                {
                    clock = MakeText(13, FontWeights.Normal);
                    clock.HorizontalAlignment = HorizontalAlignment.Right;
                    DockPanel.SetDock(clock, Dock.Right);
                    head.Children.Add(clock);
                }
                label = MakeText(13, FontWeights.Normal);
                label.Margin = new Thickness(0, 0, 8, 0);
                if (!settings.ShowLabel) label.Visibility = Visibility.Hidden;
                head.Children.Add(label);
                panel.Children.Add(head);
            }

            main = new TextBlock { FontSize = 46, FontWeight = FontWeights.SemiBold, LineHeight = 56,
                                   LineStackingStrategy = LineStackingStrategy.BlockLineHeight };
            panel.Children.Add(main);

            if (settings.ShowBar)
            {
                var track = new Grid { Height = 5, Margin = new Thickness(0, 5, 0, 3) };
                barLeft = new ColumnDefinition();
                barRest = new ColumnDefinition();
                track.ColumnDefinitions.Add(barLeft);
                track.ColumnDefinitions.Add(barRest);
                var back = new Border { CornerRadius = new CornerRadius(2.5), Background = new SolidColorBrush(Color.FromArgb(70, 128, 134, 145)) };
                Grid.SetColumnSpan(back, 2);
                barFill = new Border { CornerRadius = new CornerRadius(2.5) };
                track.Children.Add(back);
                track.Children.Add(barFill);
                panel.Children.Add(track);
            }

            foreach (TimePoint point in times)
            {
                var row = new DockPanel { Margin = new Thickness(0, 6, 0, 0) };
                TextBlock left = MakeText(13.5, FontWeights.SemiBold), at = MakeText(12, FontWeights.Normal), name = MakeText(13.5, FontWeights.Normal);
                DockPanel.SetDock(left, Dock.Right);
                DockPanel.SetDock(at, Dock.Left);
                at.Margin = new Thickness(0, 0, 7, 0);
                name.Margin = new Thickness(0, 0, 8, 0);
                at.Text = Countdown.FormatTime(point.Minutes);
                name.Text = point.Name;
                row.Children.Add(left);
                row.Children.Add(at);
                row.Children.Add(name);
                if (rows.Count == 0) row.Margin = new Thickness(0, 8, 0, 0);
                panel.Children.Add(row);
                rows.Add(new KeyValuePair<TimePoint, TextBlock[]>(point, new[] { left, at, name }));
            }

            var padded = new Border { Padding = new Thickness(16, 10, 16, 12), Child = panel };
            viewbox.Child = padded;
            shownSecond = -1;
            UpdateTime();
            padded.Measure(new Size(double.PositiveInfinity, double.PositiveInfinity));
            natural = padded.DesiredSize;
        }

        /// <summary>The other times still to come today, next one first.</summary>
        List<TimePoint> ComingTimes()
        {
            DateTime now = DateTime.Now;
            List<TimePoint> list = settings.Extras.FindAll(delegate(TimePoint p) { return p.Enabled && Countdown.IsComing(now, settings.ResetMinutes, p.Minutes); });
            list.Sort(delegate(TimePoint a, TimePoint b)
            {
                DateTime s, ta, tb;
                Countdown.GetDay(now, settings.ResetMinutes, a.Minutes, out s, out ta);
                Countdown.GetDay(now, settings.ResetMinutes, b.Minutes, out s, out tb);
                return ta.CompareTo(tb);
            });
            return list;
        }

        /// <summary>True when a time has just passed, or a new day has brought it back.</summary>
        bool RowsAreOutdated()
        {
            List<TimePoint> times = ComingTimes();
            if (times.Count != rows.Count) return true;
            foreach (KeyValuePair<TimePoint, TextBlock[]> row in rows) if (!times.Contains(row.Key)) return true;
            return false;
        }

        /// <summary>Rebuilds after a settings change, or when the rows change by themselves.</summary>
        public void ApplySettings()
        {
            BuildContent(ComingTimes());
            if (hwnd != IntPtr.Zero) PlaceFromSettings();
            ApplyMode();
        }

        static Color Rgb(string hex) { return (Color)ColorConverter.ConvertFromString(hex); }

        static Brush Solid(Color c)
        {
            var b = new SolidColorBrush(c);
            b.Freeze();
            return b;
        }

        void UpdateCorners()
        {
            double radius = Math.Min(16, Math.Min(ActualWidth, ActualHeight) * 0.16);
            card.CornerRadius = new CornerRadius(radius);
        }

        void ApplyColors()
        {
            Color back = Rgb(settings.LightTheme ? "#FAFAF7" : "#1B1E24");
            // Fully transparent pixels cannot be clicked, so keep a trace of background while unlocked.
            double alpha = settings.Locked ? settings.BackgroundOpacity : Math.Max(0.02, settings.BackgroundOpacity);
            back.A = (byte)Math.Round(alpha * 255);
            card.Background = Solid(back);
            card.BorderBrush = settings.Locked ? Brushes.Transparent : Solid(Rgb("#4C9DFF"));
            // With a faint background, a shadow keeps the text readable on any wallpaper.
            viewbox.Effect = settings.BackgroundOpacity >= 0.45 ? null : new DropShadowEffect
            {
                ShadowDepth = 0, BlurRadius = 8, Opacity = 0.9,
                Color = settings.LightTheme ? Colors.White : Colors.Black
            };
            shownSecond = -1;
            UpdateTime();
        }

        void UpdateTime()
        {
            DateTime now = DateTime.Now;
            long second = now.Ticks / TimeSpan.TicksPerSecond;
            if (second == shownSecond) return;
            shownSecond = second;

            DateTime start, target;
            Countdown.GetDay(now, settings.ResetMinutes, settings.TargetMinutes, out start, out target);
            TimeSpan left = Countdown.Remaining(now, target);
            bool over = left <= TimeSpan.Zero;

            Brush text = Solid(Rgb(settings.LightTheme ? "#1E2126" : "#F4F5F7"));
            Brush dim = Solid(Rgb(settings.LightTheme ? "#62676F" : "#A9AFB9"));
            Brush accent = Solid(Rgb(settings.LightTheme ? "#1F9D88" : "#5EC8B5"));
            Brush number = text;
            if (settings.ColorAlert && left < TimeSpan.FromMinutes(30))
                number = accent = Solid(Rgb(settings.LightTheme ? "#CB3A2A" : "#FF7A6B"));
            else if (settings.ColorAlert && left < TimeSpan.FromHours(2))
                number = accent = Solid(Rgb(settings.LightTheme ? "#A96500" : "#F7B955"));

            if (label != null)
            {
                string name = settings.TargetName.Trim();
                if (name.Length == 0) name = Countdown.FormatTime(settings.TargetMinutes);
                label.Text = over ? "Past " + name : "Until " + name;
                label.Foreground = dim;
            }
            if (clock != null)
            {
                clock.Text = "Now " + now.ToString("HH:mm", System.Globalization.CultureInfo.InvariantCulture);
                clock.Foreground = dim;
            }

            main.Inlines.Clear();
            foreach (TimePart part in Countdown.Split(left, settings.ShowSeconds))
            {
                main.Inlines.Add(new Run(part.Number) { Foreground = number });
                main.Inlines.Add(new Run("\u200A" + part.Unit + " ") { Foreground = number, FontSize = 17 });
            }

            if (barFill != null)
            {
                double f = Countdown.Fraction(now, start, target);
                barLeft.Width = new GridLength(f, GridUnitType.Star);
                barRest.Width = new GridLength(1 - f, GridUnitType.Star);
                barFill.Background = accent;
            }

            foreach (KeyValuePair<TimePoint, TextBlock[]> row in rows)
            {
                Countdown.GetDay(now, settings.ResetMinutes, row.Key.Minutes, out start, out target);
                TimeSpan rest = Countdown.Remaining(now, target);
                row.Value[0].Text = Countdown.Text(rest, false) + " left";
                row.Value[0].Foreground = row.Value[2].Foreground = text;
                row.Value[1].Foreground = dim;
            }
        }
    }
}

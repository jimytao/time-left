using System;
using System.Diagnostics;
using System.IO;
using System.Reflection;
using System.Threading;
using System.Windows;
using System.Windows.Threading;
using Microsoft.Win32;
using Forms = System.Windows.Forms;

[assembly: AssemblyTitle("Time Left")]
[assembly: AssemblyProduct("Time Left")]
[assembly: System.Runtime.Versioning.TargetFramework(".NETFramework,Version=v4.8")]

namespace TimeLeft
{
    public class App : Application
    {
        const string RunKey = @"Software\Microsoft\Windows\CurrentVersion\Run", RunName = "TimeLeft";

        public readonly AppSettings Settings = AppSettings.Load();
        WidgetWindow widget;
        SettingsWindow settingsWindow;
        Forms.NotifyIcon tray;
        DispatcherTimer saveTimer;
        bool saveFailedShown;

        [STAThread]
        static void Main()
        {
            bool first;
            using (var mutex = new Mutex(true, @"Local\TimeLeft.Widget", out first))
            using (var wake = new EventWaitHandle(false, EventResetMode.AutoReset, @"Local\TimeLeft.Widget.Open"))
            {
                // Already running: starting the exe again opens settings.
                if (!first) { wake.Set(); return; }
                var app = new App();
                ThreadPool.RegisterWaitForSingleObject(wake,
                    delegate { app.Dispatcher.BeginInvoke(new Action(app.OpenSettings)); }, null, -1, false);
                app.Run();
            }
        }

        protected override void OnStartup(StartupEventArgs e)
        {
            base.OnStartup(e);
            ShutdownMode = ShutdownMode.OnExplicitShutdown;
            DispatcherUnhandledException += delegate(object s, DispatcherUnhandledExceptionEventArgs a)
            {
                try { File.AppendAllText(Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "error.log"), DateTime.Now + "\r\n" + a.Exception + "\r\n\r\n"); }
                catch (Exception) { }
                a.Handled = true;
            };

            saveTimer = new DispatcherTimer { Interval = TimeSpan.FromMilliseconds(400) };
            saveTimer.Tick += delegate { SaveNow(); };

            widget = new WidgetWindow(Settings, SaveSoon, OpenSettings, ToggleLock);
            widget.Show();
            CreateTray();
            RefreshPaths();

            SystemEvents.DisplaySettingsChanged += OnDisplayChanged;
            SystemEvents.TimeChanged += OnTimeChanged;
        }

        protected override void OnSessionEnding(SessionEndingCancelEventArgs e)
        {
            SaveNow();
            base.OnSessionEnding(e);
        }

        protected override void OnExit(ExitEventArgs e)
        {
            SystemEvents.DisplaySettingsChanged -= OnDisplayChanged;
            SystemEvents.TimeChanged -= OnTimeChanged;
            if (saveTimer.IsEnabled) SaveNow();
            tray.Visible = false;
            tray.Dispose();
            base.OnExit(e);
        }

        void OnDisplayChanged(object s, EventArgs e) { Dispatcher.BeginInvoke(new Action(widget.PlaceFromSettings)); }
        void OnTimeChanged(object s, EventArgs e) { TimeZoneInfo.ClearCachedData(); }

        // ---------- Actions ----------

        public void SaveSoon() { saveTimer.Stop(); saveTimer.Start(); }

        void SaveNow()
        {
            saveTimer.Stop();
            try { Settings.Save(); }
            catch (Exception ex)
            {
                if (saveFailedShown) return;
                saveFailedShown = true;
                tray.ShowBalloonTip(5000, "Settings were not saved", ex.Message, Forms.ToolTipIcon.Warning);
            }
        }

        /// <summary>Called after any change in the settings window; takes effect at once.</summary>
        public void Changed() { widget.ApplySettings(); SaveSoon(); }

        public void ToggleLock()
        {
            Settings.Locked = !Settings.Locked;
            widget.ApplyMode();
            SaveSoon();
            if (settingsWindow != null) settingsWindow.LoadValues();
        }

        void SetOnTop(bool onTop)
        {
            Settings.OnTop = onTop;
            widget.ApplyMode();
            SaveSoon();
            if (settingsWindow != null) settingsWindow.LoadValues();
        }

        public void ResetPosition()
        {
            widget.ResetPosition();
        }

        public void OpenSettings()
        {
            if (settingsWindow == null)
            {
                settingsWindow = new SettingsWindow(this);
                settingsWindow.Closed += delegate { settingsWindow = null; };
                settingsWindow.Show();
            }
            if (settingsWindow.WindowState == WindowState.Minimized) settingsWindow.WindowState = WindowState.Normal;
            settingsWindow.Activate();
        }

        /// <summary>From the VERSION file, compiled in by build.ps1.</summary>
        public static string Version { get { return Assembly.GetExecutingAssembly().GetName().Version.ToString(3); } }

        // ---------- Start with Windows ----------

        static string RunCommand { get { return "\"" + Assembly.GetExecutingAssembly().Location + "\""; } }

        public static bool AutoStart
        {
            get
            {
                using (RegistryKey k = Registry.CurrentUser.OpenSubKey(RunKey)) return k != null && k.GetValue(RunName) != null;
            }
            set
            {
                using (RegistryKey k = Registry.CurrentUser.CreateSubKey(RunKey))
                {
                    if (value) k.SetValue(RunName, RunCommand);
                    else k.DeleteValue(RunName, false);
                }
            }
        }

        // ---------- Start menu ----------

        static string ShortcutPath
        {
            get { return Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.Programs), "Time Left.lnk"); }
        }

        public static bool InStartMenu
        {
            get { return File.Exists(ShortcutPath); }
            set
            {
                if (!value) { File.Delete(ShortcutPath); return; }
                string exe = Assembly.GetExecutingAssembly().Location;
                Type type = Type.GetTypeFromProgID("WScript.Shell");
                object shell = Activator.CreateInstance(type);
                object link = type.InvokeMember("CreateShortcut", BindingFlags.InvokeMethod, null, shell, new object[] { ShortcutPath });
                Type linkType = link.GetType();
                linkType.InvokeMember("TargetPath", BindingFlags.SetProperty, null, link, new object[] { exe });
                linkType.InvokeMember("WorkingDirectory", BindingFlags.SetProperty, null, link, new object[] { Path.GetDirectoryName(exe) });
                linkType.InvokeMember("Description", BindingFlags.SetProperty, null, link, new object[] { "How much of your day is left" });
                linkType.InvokeMember("Save", BindingFlags.InvokeMethod, null, link, null);
            }
        }

        /// <summary>Points the startup entry and shortcut at the new place if the folder was moved.</summary>
        static void RefreshPaths()
        {
            if (AutoStart) AutoStart = true;
            if (InStartMenu) InStartMenu = true;
        }

        // ---------- Tray icon ----------

        void CreateTray()
        {
            var menu = new Forms.ContextMenuStrip();
            var locked = new Forms.ToolStripMenuItem("Lock (click-through)", null, delegate { ToggleLock(); });
            var top = new Forms.ToolStripMenuItem("Always on top", null, delegate { SetOnTop(true); });
            var bottom = new Forms.ToolStripMenuItem("On the desktop", null, delegate { SetOnTop(false); });
            menu.Items.AddRange(new Forms.ToolStripItem[]
            {
                new Forms.ToolStripMenuItem("Settings\u2026", null, delegate { OpenSettings(); }),
                new Forms.ToolStripSeparator(), locked, top, bottom,
                new Forms.ToolStripMenuItem("Reset position", null, delegate { ResetPosition(); }),
                new Forms.ToolStripSeparator(),
                new Forms.ToolStripMenuItem("Quit", null, delegate { Shutdown(); })
            });
            menu.Opening += delegate
            {
                locked.Checked = Settings.Locked;
                top.Checked = Settings.OnTop;
                bottom.Checked = !Settings.OnTop;
            };
            tray = new Forms.NotifyIcon
            {
                Icon = System.Drawing.Icon.ExtractAssociatedIcon(Assembly.GetExecutingAssembly().Location),
                Text = "Time Left",
                ContextMenuStrip = menu,
                Visible = true
            };
            tray.MouseClick += delegate(object s, Forms.MouseEventArgs e) { if (e.Button == Forms.MouseButtons.Left) OpenSettings(); };
        }
    }
}
